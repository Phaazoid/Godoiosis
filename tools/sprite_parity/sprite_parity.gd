extends Node3D

# The parity probe for the status shader (#358). unit_status.gdshaderinc carries a HAND COPY of the
# engine's own Sprite3D material, and nothing headless can check a copy of a renderer: the dummy
# renderer draws nothing. This renders each case twice -- the engine's material, then the status
# material with every state at zero -- and diffs the frames. Zero differing pixels is the pass.
#
# The wind's plant sway (#1286) draws through the same copy (sprite_material.gdshaderinc), so a plant's
# billboard and its snow cap are cases too, against the very material BoardMirror hands them at no lean.
#
# Re-run it after ANY engine upgrade, and after touching the replica half of the include:
#
#     godot --path . res://tools/sprite_parity/sprite_parity.tscn
#
# It needs a real window (it is not a test for that reason), prints one verdict line per case, and
# also saves what a Wet, a Chilled, a bright-tinted (#1251) and a snow-capped (#1269) sprite look like
# to user://sprite_parity/ for an eye check.
# It writes nothing under res://.

const ART := preload("res://Art/Units/MapSprites/Knight Templar.png")
const OUT_DIR := "user://sprite_parity"

var _camera: Camera3D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_stage()
	var failures := 0
	failures += await _parity("real sprite (prepass, shadow, flip, faction tint)", _real_sprite())
	failures += await _parity("ghost (alpha, priority)", _ghost())
	failures += await _parity("atlas frame", _atlas_frame())
	var lights := _more_lights()
	failures += await _parity("real sprite under a second sun, a lamp and a spot", _real_sprite())
	failures += await _parity("ghost under the same", _ghost())
	for light in lights:
		light.queue_free()
	failures += await _sway_parity("plant (prepass, shadow, atlas region)", _plant(), false)
	failures += await _sway_parity("plant's snow cap (alpha, priority)", _plant_cap(), true)
	await _lean()
	for clock: float in [0.3, 1.9]:
		await _look("wet", 1.0, 0.0, 0.0, clock)
		await _look("chilled", 0.0, 1.0, 1.0, clock)
	await _look("bright", 0.0, 0.0, 0.0, 0.3, Color(2.4, 2.4, 2.4))
	await _look("capped", 0.0, 0.0, 0.0, 0.3, Color.WHITE, 1.0)
	await _look("capped_chilled", 0.0, 1.0, 1.0, 0.3, Color.WHITE, 1.0)
	print("SPRITE PARITY: %s" % ("OK" if failures == 0 else "%d CASE(S) DIFFER" % failures))
	get_tree().quit(1 if failures > 0 else 0)


func _stage() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.12, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.6)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6, 6)
	ground.mesh = plane
	add_child(ground)
	_camera = Camera3D.new()
	add_child(_camera)
	_frame(Vector3(0.6, 1.4, 2.2))


# What a unit can stand in besides the sun: an aurora's kind of light, a fire's and a beam. light() in
# unit_status.gdshaderinc restates the engine's lighting (sprite_light.gdshaderinc), so each kind is asked.
func _more_lights() -> Array[Light3D]:
	var second := DirectionalLight3D.new()
	second.rotation_degrees = Vector3(-15, -20, 0)
	second.light_color = Color(0.4, 0.9, 0.7)
	second.light_energy = 0.6
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.5, 0.3, 0.6)
	lamp.light_color = Color(1.0, 0.6, 0.3)
	lamp.omni_range = 2.0
	var beam := SpotLight3D.new()
	beam.position = Vector3(-0.8, 1.2, 1.0)
	beam.spot_range = 4.0
	beam.shadow_enabled = true
	var lights: Array[Light3D] = [second, lamp, beam]
	for light in lights:
		add_child(light)
	beam.look_at(Vector3(0, 0.4, 0))
	return lights


func _frame(from: Vector3) -> void:
	_camera.position = from
	_camera.look_at(Vector3(0, 0.4, 0))


func _real_sprite() -> UnitSprite3D:
	var sprite := UnitSprite3D.new()
	sprite.show_still(ART)
	sprite.flip_h = true
	sprite.modulate = Color(1, 0.6, 0.6)
	return sprite


# UnitMirror.set_ghosts' own recipe for a pooled ghost.
func _ghost() -> UnitSprite3D:
	var ghost := UnitSprite3D.new()
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	ghost.show_still(ART)
	ghost.modulate = Color(1, 1, 1, 0.75)
	return ghost


func _atlas_frame() -> UnitSprite3D:
	var frame := AtlasTexture.new()
	frame.atlas = ART
	frame.region = Rect2(8, 16, 48, 48)
	var sprite := UnitSprite3D.new()
	sprite.show_still(frame)
	return sprite


# Returns 1 when the two renders differ, so the verdict can count cases.
func _parity(label: String, sprite: UnitSprite3D) -> int:
	add_child(sprite)
	var engine := await _grab()
	sprite.show_light(0.0, 1.0)   # the real door, with the minimum (#1758) off
	if sprite.status_material() == null:
		print("  %s: show_light put no unit material on, so nothing was compared" % label)
		return 1
	var replica := await _grab()
	sprite.queue_free()
	var diff := _diff(engine, replica)
	print("  %s: %d differing px, max %.1f/255" % [label, diff.x, diff.y])
	return 0 if diff.x == 0 else 1


# A plant's billboard exactly as BoardMirror._make_prop_billboard builds one (#1286).
func _plant() -> Sprite3D:
	var frame := AtlasTexture.new()
	frame.atlas = ART
	frame.region = Rect2(8, 16, 48, 48)
	var sprite := Sprite3D.new()
	sprite.texture = frame
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.shaded = true
	sprite.pixel_size = 1.0 / float(GridUtils.TILE_SIZE)
	sprite.offset = Vector2(0, frame.region.size.y * 0.5)
	return sprite


# ...and its snow cap, as BoardMirror._make_cap builds one: an alpha blend drawn after the plant.
func _plant_cap() -> Sprite3D:
	var sprite := _plant()
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.render_priority = 1
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.modulate = Color(0.93, 0.95, 0.99)
	return sprite


# Returns 1 when the engine's plant and the sway material at no lean differ.
func _sway_parity(label: String, sprite: Sprite3D, cap: bool) -> int:
	add_child(sprite)
	var engine := await _grab()
	sprite.material_override = BoardMirror.sway_material(sprite.texture, cap, sprite.render_priority)
	var replica := await _grab()
	sprite.queue_free()
	var diff := _diff(engine, replica)
	print("  %s: %d differing px, max %.1f/255" % [label, diff.x, diff.y])
	return 0 if diff.x == 0 else 1


# What a plant leaning in a gale looks like, for an eye check.
func _lean() -> void:
	var sprite := _plant()
	var material := BoardMirror.sway_material(sprite.texture, false)
	material.set_shader_parameter("wind_heading", Vector2(1.0, 0.0))
	material.set_shader_parameter("lean", 0.25)
	sprite.material_override = material
	add_child(sprite)
	var image := await _grab()
	var path := "%s/plant_leaning.png" % OUT_DIR
	image.save_png(path)
	print("  saved %s" % ProjectSettings.globalize_path(path))
	sprite.queue_free()


# A close look at a state on the real art, through the one door the game uses. An untinted sprite,
# unlike the parity cases: a faction tint is a parity question, and here it only muddies the look.
func _look(name_stem: String, wet: float, chill: float, icicles: float, clock: float,
		tint := Color.WHITE, cap := 0.0) -> void:
	var sprite := UnitSprite3D.new()
	sprite.show_still(ART)
	add_child(sprite)
	_frame(Vector3(0.15, 0.55, 0.75))
	sprite.show_status(wet, chill, icicles, clock, 0.3)
	sprite.set_tint(tint)
	sprite.show_cap(cap, Color(0.93, 0.95, 0.99))
	var image := await _grab()
	var path := "%s/%s_%.1f.png" % [OUT_DIR, name_stem, clock]
	image.save_png(path)
	print("  saved %s" % ProjectSettings.globalize_path(path))
	sprite.queue_free()
	_frame(Vector3(0.6, 1.4, 2.2))


func _grab() -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


# x = differing pixels, y = the largest channel difference in 0..255.
func _diff(a: Image, b: Image) -> Vector2:
	var count := 0
	var worst := 0.0
	for y in a.get_height():
		for x in a.get_width():
			var d := a.get_pixel(x, y) - b.get_pixel(x, y)
			var m := maxf(maxf(absf(d.r), absf(d.g)), absf(d.b))
			if m > 0.5 / 255.0:
				count += 1
				worst = maxf(worst, m * 255.0)
	return Vector2(count, worst)
