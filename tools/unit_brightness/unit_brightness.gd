extends Node

# The render probe for the minimum units are kept at (#1758). UnitBrightness works that minimum out from a
# hand copy of the engine's sky, haze and tone curves; the suite can only hold the copy to itself. This
# stands the cast on a real board in the real Battle3D, reads the drawn units back off the screen, and
# holds them to it:
#
#   - moods: every mood in Resources/LookPresets, in clear weather and the five darkest, from all four
#     sides. No unit average may fall under the minimum by more than TOLERANCE. Over it is not a failure:
#     a mood can be brighter than asked, and haze and falling flakes lie over a unit and lighten it.
#   - shade: by Day a unit in the sun reads the same with the minimum on or off, and one in full shadow
#     is brought up.
#   - strike: lightning still brightens units over the minimum.
#   - order: an aurora's light that joins late changes nothing, and the same with the unit light left out
#     of order, as a control: that one MUST move, or the check could not have seen the fault.
#   - clothes: prints UnitBrightness.CLOTHES as the cast's art is now. Needs no window.
#
#     godot --path . --fixed-fps 30 res://tools/unit_brightness/unit_brightness.tscn [-- only=moods]
#
# It needs a real window, runs about a minute, and writes nothing under res://. Re-run it after an engine
# upgrade, a new mood, or an edit to the unit shader. Add --audio-driver Dummy to run it silent.

const BOARD := "res://Scenarios/missions/Level_1.tres"
const UNITS_DIR := "res://Resources/Units/"
const MOODS_DIR := "res://Resources/LookPresets/"
const UNUSED_MOODS: Array[String] = ["Opus 1 Nigredo"]   # an old test look, too dark to play on (dev)
const WEATHERS: Array[Weather.Kind] = [Weather.Kind.CLEAR, Weather.Kind.THUNDERSTORM, Weather.Kind.ASHFALL,
		Weather.Kind.ASH_STORM, Weather.Kind.AETHERIC_STORM, Weather.Kind.BLIZZARD]
const TOLERANCE := 4.0
const EIGHTHS := 8
const SCRATCH := "user://unit_brightness"
const FLAT := """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://Classes/presentation/sprite_material.gdshaderinc"
uniform vec3 paint;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * sprite_billboard(MAIN_CAM_INV_VIEW_MATRIX, MODEL_MATRIX); }
void fragment() { if (texture(texture_albedo, UV).a < 0.5) discard; ALBEDO = paint; }"""

var _scene: Node3D
var _game
var _cast: Array[Unit] = []
var _middle := Vector2.ZERO
var _masks: Array[PackedInt32Array] = []   # per side, the byte offset of every unit pixel in a frame


func _ready() -> void:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		only = arg.trim_prefix("only=")
	if only == "clothes":
		_print_clothes()
		get_tree().quit()
		return
	# Before the game loads: a probe leaves the player's settings, telemetry and saves alone.
	PlayerSettings.persistence_enabled = false
	TelemetryStore.persistence_enabled = false
	ReleaseNotes.persistence_enabled = false
	Experiments.persistence_enabled = false
	ScenarioManager.save_dir = SCRATCH + "/saves/"
	get_tree().root.size = Vector2i(1280, 720)
	_scene = (load("res://Scenes/Battle3D/Battle3D.tscn") as PackedScene).instantiate() as Node3D
	_scene.auto_play = false
	add_child(_scene)
	await _frames(20)
	_game = _scene.game
	StatusLook.outline_strength = 0.0   # the line round a unit is not the unit
	await _stand_the_cast()
	for side in 4:
		await _turn(side)
		_masks.append(await _mask())
	var checks: Dictionary[String, Callable] = {"moods": _moods, "shade": _shade, "strike": _strike, "order": _order}
	var failures := 0
	for check in checks:
		if only == "" or only == check:
			failures += await checks[check].call()
	print("UNIT BRIGHTNESS: %s" % ("OK" if failures == 0 else "%d CHECK(S) FAILED" % failures))
	get_tree().quit(1 if failures > 0 else 0)


func _moods() -> int:
	var least := UnitBrightness.minimum_brightness
	print("  the minimum is %d. Each mood from its four sides; the light added is what units are filled to." % least)
	var low := 0
	for weather in WEATHERS:
		print("  %s" % Weather.name_of(weather))
		await _weather(weather)
		for file in ResourceDir.files_with_extension(MOODS_DIR, ".tres"):
			var mood := file.get_basename()
			if mood in UNUSED_MOODS:
				continue
			_wear(mood)
			var seen: Array[float] = []
			for side in 4:
				await _turn(side)
				await _frames(8 if side == 0 else 2)   # the haze is blended over several frames
				seen.append(_brightness(await _picture(), side))
			var short: bool = seen.min() < least - TOLERANCE
			low += int(short)
			print("    %-20s %s   filled to %.3f, colour %.2f%s" % [mood,
					"  ".join(seen.map(func(v: float) -> String: return "%5.1f" % v)),
					_scene._unit_mirror.light_fill, _scene._unit_mirror.colour_back, "   TOO DARK" if short else ""])
	await _weather(Weather.Kind.CLEAR)
	return low


# The whole cast in the sun, then under one slab that only casts a shadow, with the minimum on and off.
func _shade() -> int:
	_wear("Day")
	await _turn(0)
	var sunlit := await _on_and_off()
	var slab := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(30.0, 0.1, 30.0)
	slab.mesh = box
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_scene.add_child(slab)
	slab.global_position = _scene._rig.global_position + (_scene.get_node("Sun") as Node3D).global_basis.z * 6.0
	var shaded := await _on_and_off()
	slab.queue_free()
	await _frames(8)
	print("  shade: Day in the sun %.1f (%.1f with the minimum off), in full shadow %.1f (%.1f with it off)"
			% [sunlit.x, sunlit.y, shaded.x, shaded.y])
	return 0 if absf(sunlit.x - sunlit.y) < 1.0 and shaded.x > UnitBrightness.minimum_brightness - TOLERANCE \
			and shaded.y < shaded.x - 2.0 else 1


# How bright the cast is with the minimum on (x) and off (y).
func _on_and_off() -> Vector2:
	await _frames(20)
	var on := _brightness(await _picture(), 0)
	var least := UnitBrightness.minimum_brightness
	UnitBrightness.minimum_brightness = 0.0
	await _frames(20)
	var off := _brightness(await _picture(), 0)
	UnitBrightness.minimum_brightness = least
	return Vector2(on, off)


# The side the bolt falls on is drawn per strike, and a sprite is lit from the front alone, so the best of
# several strikes is what is asked for.
func _strike() -> int:
	_wear("Night")
	await _weather(Weather.Kind.THUNDERSTORM)
	await _turn(0)
	var before := _brightness(await _picture(), 0)
	var weather: WeatherMirror = _scene._weather
	var best := 0.0
	for i in 6:
		weather._strike()
		weather._next_strike = INF
		await _frames(1)
		best = maxf(best, _brightness(await _picture(), 0))
		await _frames(40)
	await _weather(Weather.Kind.CLEAR)
	print("  strike: Night in a thunderstorm %.1f, in the flash %.1f" % [before, best])
	return 0 if best > before + 3.0 else 1


func _order() -> int:
	_wear("Night")
	await _weather(Weather.Kind.AETHERIC_STORM)
	await _turn(0)
	var aurora: DirectionalLight3D = _scene._weather.aurora()._light
	var unit_light := _scene.get_node("CameraRig/UnitLight") as UnitLight
	var before := _brightness(await _picture(), 0)
	await _join_again(aurora)
	var late := _brightness(await _picture(), 0)
	unit_light.get_tree().node_added.disconnect(unit_light._on_node_added)
	await _join_again(aurora)
	var wrong := _brightness(await _picture(), 0)
	unit_light.get_tree().node_added.connect(unit_light._on_node_added)
	await _join_again(aurora)
	await _weather(Weather.Kind.CLEAR)
	print("  order: under an aetheric storm %.1f, its light joining late %.1f, left out of order %.1f" % [before, late, wrong])
	return 0 if absf(late - before) < 1.5 and wrong > late + 2.0 else 1


func _join_again(light: DirectionalLight3D) -> void:
	var home := light.get_parent()
	home.remove_child(light)
	home.add_child(light)
	await _frames(4)


# --- the stage ------------------------------------------------------------------------------------------

func _stand_the_cast() -> void:
	_game.mission_controller._close_mission_select()
	_game.scenario_manager.apply_scenario(load(BOARD))
	_game.game_state = _game.GameState.IDLE
	await _frames(8)
	for unit in _game.units_root.get_children():
		_game.undeploy_unit(unit)
	for card in _game.card_layer.get_children():
		if not card is MissionSelectScreen:
			card.queue_free()
	_scene.demo_mode = true
	_scene._game_container.visible = false
	_scene._checkout.visible = false
	_scene._plate.visible = false
	_scene.set_process_input(false)
	_scene.set_process_unhandled_input(false)
	var files := ResourceDir.files_with_extension(UNITS_DIR, ".tres")
	const ACROSS := 7
	var corner := _flat_ground(Vector2i(ACROSS, ceili(files.size() / float(ACROSS))))
	for i in files.size():
		var data := (load(UNITS_DIR + files[i]) as UnitData).duplicate() as UnitData
		var unit: Unit = _game.spawn_unit(data, corner + Vector2i(i % ACROSS, i / ACROSS))
		if unit != null:
			_cast.append(unit)
	_middle = Vector2(corner) + Vector2(ACROSS, files.size() / float(ACROSS)) * 0.5
	print("  %d of %d units stand on the board" % [_cast.size(), files.size()])
	_aim()
	await _frames(40)


# The level, dry, open rectangle this big nearest the middle of the board, where the camera can centre it.
func _flat_ground(size: Vector2i) -> Vector2i:
	var middle := Vector2(_game.grid.get_used_rect().get_center()) - Vector2(size) * 0.5
	var best := GridUtils.NO_CELL
	for cell: Vector2i in _game.grid.get_used_cells():
		if best != GridUtils.NO_CELL and Vector2(cell).distance_to(middle) >= Vector2(best).distance_to(middle):
			continue
		var level: Vector4i = _game.board_heights.corners_at(cell)
		var open := level == Vector4i.ONE * level.x
		for y in size.y:
			for x in size.x:
				var at := cell + Vector2i(x, y)
				open = open and _game.can_spawn_at(at) and _game.board_heights.corners_at(at) == level \
						and not _scene._unit_mirror._is_water(at)
		if open:
			best = cell
	if best == GridUtils.NO_CELL:
		print("  no level ground for the cast on this board")
	return best


func _wear(mood: String) -> void:
	LookKnobs.apply(_scene, LookKnobs.resolve(mood))
	_aim()


# One shot for every mood, since a mood also owns the camera's tilt and lens and the masks are of this one.
func _aim() -> void:
	var rig: CameraRig3D = _scene._rig
	var ground := BoardSpace.surface_point(Vector2i(_middle), _game.board_heights).y
	rig.board_pitch_degrees = -40.0
	get_viewport().get_camera_3d().fov = 30.0
	rig.hold_at(Vector3(_middle.x, ground + 0.3, _middle.y))
	rig._target_distance = 14.0
	rig._camera.position.z = 14.0


func _weather(kind: Weather.Kind) -> void:
	_game.scenario_manager.current_weather = kind
	await _frames(110)
	_scene._weather._next_strike = INF


func _turn(side: int) -> void:
	_scene._rig.manual_input_enabled = false
	_scene._rig._target_yaw_degrees = side * 90.0
	_scene._rig.rotation_degrees.y = side * 90.0
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


# --- reading it back ------------------------------------------------------------------------------------

func _picture() -> Image:
	await RenderingServer.frame_post_draw
	var image := get_tree().root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


# Where the units are: the same frame with every one painted flat black, then flat white.
func _mask() -> PackedInt32Array:
	var shader := Shader.new()
	shader.code = FLAT
	var pictures: Array[PackedByteArray] = []
	for paint in [Vector3.ZERO, Vector3.ONE]:
		var paints: Dictionary[UnitSprite3D, ShaderMaterial] = {}
		for unit in _cast:
			var sprite: UnitSprite3D = _scene._unit_mirror.sprite_for(unit)
			var flat := ShaderMaterial.new()
			flat.shader = shader
			flat.set_shader_parameter("paint", paint)
			flat.set_shader_parameter("texture_albedo", sprite.texture)
			paints[sprite] = flat
		var put_on := func() -> void:
			for sprite in paints:
				sprite.material_override = paints[sprite]
		RenderingServer.frame_pre_draw.connect(put_on)
		await _frames(3)
		pictures.append((await _picture()).get_data())
		RenderingServer.frame_pre_draw.disconnect(put_on)
		for sprite in paints:
			sprite._sync_material()
	var found := PackedInt32Array()
	for at in range(0, pictures[0].size(), 3):
		if pictures[1][at] - pictures[0][at] > 120:
			found.append(at)
	return found


func _brightness(image: Image, side: int) -> float:
	var bytes := image.get_data()
	var sum := 0.0
	for at in _masks[side]:
		sum += bytes[at] * 0.299 + bytes[at + 1] * 0.587 + bytes[at + 2] * 0.114
	return sum / maxi(_masks[side].size(), 1)


# --- the clothes ----------------------------------------------------------------------------------------

func _print_clothes() -> void:
	var pixels: Array[Color] = []
	var seen: Array[Texture2D] = []
	for file in ResourceDir.files_with_extension(UNITS_DIR, ".tres"):
		var art := (load(UNITS_DIR + file) as UnitData).map_sprite
		if art == null or art in seen:
			continue
		seen.append(art)
		var image := art.get_image()
		if image.is_compressed():
			image.decompress()
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a >= 0.5:
					pixels.append(image.get_pixel(x, y))
	pixels.sort_custom(func(a: Color, b: Color) -> bool: return _level(a) < _level(b))
	print("  %d pixels off %d sprites" % [pixels.size(), seen.size()])
	for i in EIGHTHS:
		var sum := Vector3.ZERO
		var from := pixels.size() * i / EIGHTHS
		var to := pixels.size() * (i + 1) / EIGHTHS
		for at in range(from, to):
			var linear := pixels[at].srgb_to_linear()
			sum += Vector3(linear.r, linear.g, linear.b)
		sum /= to - from
		print("	Vector3(%.4f, %.4f, %.4f)," % [sum.x, sum.y, sum.z])


static func _level(color: Color) -> float:
	return Vector3(color.r, color.g, color.b).dot(UnitBrightness.LUMA)
