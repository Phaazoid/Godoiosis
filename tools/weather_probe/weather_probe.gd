extends Node

# The render probe for the weather (#1260). The suite pins what WeatherMirror decides on the CPU --
# the mask, the box arithmetic, the puddle cells, the strike plans -- and none of what the GPU then
# does with it: a particles shader, a decal and a white-out are never read back, and the dummy
# renderer draws nothing. This loads a real mission into the real Battle3D and measures:
#
#   - that the RAIN draws at all (pixels that move against a clear control frame);
#   - that the GROUND changes under it with the drops switched off (the decals alone);
#   - that a STORM strike reaches the screen (the white-out) and draws its bolt;
#   - that each SNOW strength draws flakes, more of them the harder it snows (#1269), and that its cold
#     grade greys the board while the HUD's pixels stay exactly as they were;
#   - that the blizzard's whiteout has no seams (#1278): drawn alone, no step between neighbours;
#   - that each FOG strength changes the board, leaves the HUD alone and puts nothing in the void well
#     past the board's edge (#1285: fog never hangs over nothing), and what it costs the GPU;
#   - that each WIND strength (#1286) changes a clear board on its own -- specks and cloud shadows --
#     more the harder it blows, leaves the HUD alone and the void past the edge untouched, and what the
#     cloud pass costs the GPU;
#   - that each AURORA strength (#1298) changes more of the board than the one below it, leaves the HUD
#     alone and, zoomed out with its grade and strikes held off, leaves the void past the edge untouched
#     (its curtains skip the sky and its motes die over the void), and what it costs the GPU;
#   - that a storm's BALL LIGHTNING (#1308) draws: the pixels round each orb in view change when the orbs
#     are hidden, by more than they do on their own;
#   - that each SAND and ASH strength (#1302) changes more of the board than the one below it and leaves
#     the HUD alone; that, zoomed out with the grade held and the falling specks or ash off (they fill the
#     view by design), the grit, dust, drift, soot and embers leave the void untouched; and how much the
#     dust stands over the river with the look's water_haze against at 1 (the river ruling);
#   - that a wheel sweep out and back under the slow falls (#1304) re-sizes no system born in the
#     camera's box and stalls no frame past ZOOM_STALL_MS, and that switching from one snow to another
#     starts the new one already falling (the held flakes' restart replays a lifetime);
#   - that zoomed out to the widest, the falling flakes stay around the board (#1305): as many on screen
#     as at the opening shot, within COVER_KEPT;
#   - that the DUST MOTES of a clear board (#551) draw, more of the board changed the denser they are, with
#     the HUD and the void past the edge untouched and the middle of every unit unmoved, and what they cost
#     the GPU at 1080p.
#
#     godot --path . res://tools/weather_probe/weather_probe.tscn [-- only=motes]
#
# `only=` runs one check: rain, ground, storm, snow, veil, fog, wind, aurora, ball_lightning, sand, ash,
# zoom, switch_fills, zoomed_out_cover or motes. Add --audio-driver Dummy to run it silent.
# It needs a real window, prints one verdict line per check, and saves each frame to
# user://weather_probe/ for an eye check. It writes nothing under res://.

const MISSION := "res://Scenarios/missions/TheFord.tres"
# Snow is measured on grass: the Ford's pale stone hides a snow cover.
const SNOW_MISSION := "res://Scenarios/missions/Level_1.tres"
# Fog is measured on Terraces: it pools in the low field and the high terraces stand clear.
const FOG_MISSION := "res://Scenarios/missions/Terraces.tres"
# How far past the board's edge the void must be untouched, cells: a card is a little under three wide.
const FOG_CLEAR_MARGIN := 3.0
# A void pixel counts as touched past this much luminance: a card or the pass moves it far more.
const FOG_VOID_TOLERANCE := 0.02
# A frame slower than this while zooming is a stall: before #1304 a re-size replayed a flake's whole
# lifetime in one frame (229-1363 ms measured); held, the worst was 30 ms.
const ZOOM_STALL_MS := 100.0
# The share of the opening shot's falling flakes the widest view must keep (#1305): before the ceiling,
# Ashfall kept 22% and Ash Storm 17%; with it, 133-264% were measured.
const COVER_KEPT := 0.75
const OUT_DIR := "user://weather_probe"

var _scene: Node3D
var _game
var _clock := 0.0


func _process(delta: float) -> void:
	_clock += delta


func _ready() -> void:
	# Before the game loads: a probe leaves the player's settings, telemetry and saves alone.
	PlayerSettings.persistence_enabled = false
	TelemetryStore.persistence_enabled = false
	ReleaseNotes.persistence_enabled = false
	Experiments.persistence_enabled = false
	ScenarioManager.save_dir = OUT_DIR + "/saves/"
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	get_tree().root.size = Vector2i(1280, 720)
	_scene = (load("res://Scenes/Battle3D/Battle3D.tscn") as PackedScene).instantiate() as Node3D
	_scene.auto_play = false
	add_child(_scene)
	await _wait(0.5)
	_game = _scene.game
	await _open(MISSION)
	var failures := 0
	var clear := await _grab("clear")
	# The board moves on its own (water, flames, idle units), so the rain is measured against how much
	# two CLEAR frames the same time apart already differ.
	await _wait(2.0)
	var baseline := _diff(clear, await _grab("clear_later"))
	print("  baseline: %d px differ between two clear frames" % baseline)
	var checks: Dictionary[String, Callable] = {"rain": _rain.bind(clear, baseline), "ground": _ground.bind(clear),
			"storm": _storm, "snow": _snow.bind(clear), "veil": _veil, "fog": _fog, "wind": _wind, "aurora": _aurora,
			"ball_lightning": _ball_lightning, "sand": _sand, "ash": _ash, "zoom": _zoom,
			"switch_fills": _switch_fills, "zoomed_out_cover": _zoomed_out_cover, "motes": _motes}
	var only := ""
	for arg in OS.get_cmdline_user_args():
		only = arg.trim_prefix("only=") if arg.begins_with("only=") else only
	if only != "" and not checks.has(only):
		print("  no check named '%s'" % only)
		failures += 1
	for check: String in checks:
		if only == "" or only == check:
			failures += await checks[check].call()
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	print("WEATHER PROBE: %s" % ("OK" if failures == 0 else "%d CHECK(S) FAILED" % failures))
	get_tree().quit(1 if failures > 0 else 0)


func _rain(clear: Image, baseline: int) -> int:
	_game.scenario_manager.current_weather = Weather.Kind.HEAVY_RAIN
	await _wait(2.0)
	var rain := await _grab("heavy_rain")
	var moved := _diff(clear, rain)
	var mirror: WeatherMirror = _scene._weather
	print("  rain: %d px differ from the clear frame (baseline %d); a system of %d drops"
			% [moved, baseline, mirror._rain.amount])
	for kind: Weather.Kind in [Weather.Kind.LIGHT_RAIN, Weather.Kind.RAIN]:
		_game.scenario_manager.current_weather = kind
		await _wait(1.5)
		await _grab(Weather.name_of(kind).to_lower())
	return 0 if moved > baseline * 2 + 2000 else 1


# The decals alone: drops and rings switched off, so what is left differing is the ground.
func _ground(clear: Image) -> int:
	_game.scenario_manager.current_weather = Weather.Kind.HEAVY_RAIN
	var look := WeatherLook.for_kind(Weather.Kind.HEAVY_RAIN)
	var density := look.density
	var splashes := look.splashes
	look.density = 0.0
	look.splashes = false
	await _wait(1.6)
	var wet := await _grab("ground_only")
	var darker := 0
	for y in range(0, clear.get_height(), 2):
		for x in range(0, clear.get_width(), 2):
			if wet.get_pixel(x, y).get_luminance() < clear.get_pixel(x, y).get_luminance() - 0.03:
				darker += 1
	look.density = density
	look.splashes = splashes
	print("  ground: %d sampled px darker with only the decals on" % darker)
	return 0 if darker > 500 else 1


func _storm() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.THUNDERSTORM
	await _wait(1.0)
	var mirror: WeatherMirror = _scene._weather
	mirror._next_strike = mirror._clock
	await _wait(0.03)
	var flash := mirror.flash_level()
	var lit: bool = _scene._whiteout != null and _scene._whiteout.visible
	var bolts := mirror._bolts.bolts_drawn
	await _grab("strike")
	await _wait(0.2)
	await _grab("strike_after")
	print("  storm: flash %.2f, white-out showing %s, %d bolt surface(s) drawn, side light %s"
			% [flash, lit, bolts, mirror._side.visible])
	return 0 if flash > 0.0 and lit and bolts > 0 else 1


# Flakes are near-white pixels the clear frame did not have; a blizzard must draw more than light snow,
# and every strength must whiten more than its flakes alone do (the cover).
func _snow(_ford_clear: Image) -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	await _open(SNOW_MISSION)
	var clear := await _grab("snow_clear")
	var counts := {}
	var greyed := 0
	var hud_moved := 0
	var clear_sat := _saturation(clear)
	var mirror: WeatherMirror = _scene._weather
	for kind: Weather.Kind in [Weather.Kind.LIGHT_SNOW, Weather.Kind.SNOW, Weather.Kind.BLIZZARD]:
		_game.scenario_manager.current_weather = kind
		await _wait(3.0)
		var frame := await _grab(Weather.name_of(kind).to_lower())
		_save_zoom(frame, Weather.name_of(kind).to_lower() + "_zoom")
		_save_unit(frame, Weather.name_of(kind).to_lower() + "_unit")
		var flakes := 0
		for y in range(0, clear.get_height(), 2):
			for x in range(0, clear.get_width(), 2):
				var now := frame.get_pixel(x, y)
				if now.get_luminance() > clear.get_pixel(x, y).get_luminance() + 0.15 and now.s < 0.25:
					flakes += 1
		counts[kind] = flakes
		var sat := _saturation(frame)
		var moved := _hud_moved(clear, frame)
		hud_moved += moved
		if sat < clear_sat - 0.01:
			greyed += 1
		print("  %s: board saturation %.3f (clear %.3f), grade %s, veil %.2f, %d HUD px moved" % [
				Weather.name_of(kind), sat, clear_sat, mirror.grade().rect().visible, mirror.grade().veil, moved])
		var look := WeatherLook.for_kind(kind)
		var box: Dictionary = mirror.view_box(maxf(look.fall_speed, 0.5), mirror._wind(),
				look.swirl_scale + look.flake_sway)
		var wanted := look.density * float(box["area"]) * mirror._snow.lifetime
		var keep := float(mirror._snow_process.get_shader_parameter("keep"))
		print("  %s: %d sampled px whitened; flakes held at %d, keep %.3f, so %d of %d wanted (box %.0f m2, fall %.1fs)"
				% [Weather.name_of(kind), flakes, mirror._snow.amount, keep, int(keep * mirror._snow.amount),
				int(wanted), box["area"], box["fall"]])
	var light: int = counts[Weather.Kind.LIGHT_SNOW]
	var blizzard: int = counts[Weather.Kind.BLIZZARD]
	return 0 if light > 20 and blizzard > light and greyed == 3 and hud_moved == 0 else 1


# Each fog strength (#1285) changes the board against a clear frame and leaves the End Turn button's
# pixels as they were. Then, zoomed out with the grade held at identity, the void left of the board --
# past FOG_CLEAR_MARGIN cells -- must not change: fog never hangs over nothing. "Change" is past
# FOG_VOID_TOLERANCE in luminance, because the look's own volumetric fog dithers the background by a
# level from frame to frame (measured: one level, scattered, with no weather at all). A frame with no
# such void to look at fails rather than passing on nothing. GPU time is printed.
func _fog() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	await _open(FOG_MISSION)
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await _wait(1.0)
	var clear := await _grab("fog_clear")
	var clear_gpu := await _gpu_ms(60)
	print("  fog: clear GPU %.2f ms" % clear_gpu)
	var failures := 0
	for kind: Weather.Kind in [Weather.Kind.MIST, Weather.Kind.FOG, Weather.Kind.THICK_FOG]:
		_game.scenario_manager.current_weather = kind
		await _wait(4.0)
		var name := Weather.name_of(kind).to_lower()
		var frame := await _grab(name)
		_save_zoom(frame, name + "_zoom")
		var gpu := await _gpu_ms(60)
		var changed := 0
		for y in range(0, clear.get_height(), 2):
			for x in range(0, clear.get_width(), 2):
				if absf(frame.get_pixel(x, y).get_luminance() - clear.get_pixel(x, y).get_luminance()) > 0.04:
					changed += 1
		var hud := _hud_moved(clear, frame)
		print("  %s: %d sampled px changed, %d HUD px moved; GPU %.2f ms (+%.2f)"
				% [Weather.name_of(kind), changed, hud, gpu, gpu - clear_gpu])
		if changed < 500 or hud > 0:
			failures += 1
	failures += await _fog_void()
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	return 0 if failures == 0 else 1


# The wind (#1286), on grass under a clear sky: each strength against two calm frames the same time apart
# (the water and the idle units move on their own), more of the board moved the harder it blows, the HUD
# untouched, and then the void past the edge untouched by a gale.
func _wind() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _open(SNOW_MISSION)
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await _wait(1.0)
	var calm := await _grab("wind_calm")
	var calm_gpu := await _gpu_ms(60)
	await _wait(4.0)
	var baseline := _lum_changed(calm, await _grab("wind_calm_later"))
	print("  wind: calm GPU %.2f ms, %d sampled px move on their own" % [calm_gpu, baseline])
	var failures := 0
	var counts := {}
	for kind: Wind.Kind in [Wind.Kind.BREEZE, Wind.Kind.STRONG_WIND, Wind.Kind.GALE]:
		_game.scenario_manager.current_wind = kind
		await _wait(4.0)
		var frame := await _grab("wind_" + Wind.name_of(kind).to_lower())
		var gpu := await _gpu_ms(60)
		var changed := _lum_changed(calm, frame)
		var hud := _hud_moved(calm, frame)
		counts[kind] = changed
		print("  %s: %d sampled px changed (calm moves %d), %d HUD px moved; GPU %.2f ms (%+.2f)"
				% [Wind.name_of(kind), changed, baseline, hud, gpu, gpu - calm_gpu])
		if changed < baseline + 300 or hud > 0:
			failures += 1
	if int(counts[Wind.Kind.GALE]) <= int(counts[Wind.Kind.BREEZE]):
		print("  wind: FAILED -- a gale moves no more of the board than a breeze")
		failures += 1
	failures += await _wind_void()
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	return 0 if failures == 0 else 1


# On the fog's board, zoomed out as its void check is (Level_1 fills the frame even zoomed out): a gale's
# specks die over the void and its shadows skip the sky, so the void past the edge is as calm left it.
func _wind_void() -> int:
	await _open(FOG_MISSION)
	var rig: CameraRig3D = _scene._rig
	var opening := rig._target_distance
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	rig.set_zoom(opening * 2.0)
	await _wait(2.0)
	var calm := await _grab("wind_calm_wide")
	var void_rect := _void_left_of_board(FOG_CLEAR_MARGIN)
	var failures := 0
	if not void_rect.has_area():
		print("  wind void: FAILED -- no void left of the board in the wide frame to check")
		failures += 1
	else:
		_game.scenario_manager.current_wind = Wind.Kind.GALE
		await _wait(4.0)
		var frame := await _grab("wind_gale_wide")
		var in_void := 0
		var checked := 0
		for y in range(int(void_rect.position.y), int(void_rect.end.y), 2):
			for x in range(int(void_rect.position.x), int(void_rect.end.x), 2):
				checked += 1
				if absf(frame.get_pixel(x, y).get_luminance() - calm.get_pixel(x, y).get_luminance()) > FOG_VOID_TOLERANCE:
					in_void += 1
		print("  GALE void: %d of %d sampled px past the board's edge touched" % [in_void, checked])
		if in_void > 0:
			failures += 1
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	rig.set_zoom(opening)
	return failures


const AURORAS: Array[Weather.Kind] = [Weather.Kind.FAINT_AURORA, Weather.Kind.AURORA, Weather.Kind.AETHERIC_STORM]


# The aurora (#1298), on the fog's board: each strength against the clear frame, more of the board changed
# the stronger it is, the HUD untouched; then the void past the edge, zoomed out, untouched by each.
func _aurora() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _open(FOG_MISSION)
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	await _wait(1.0)
	var clear := await _grab("aurora_clear")
	var clear_gpu := await _gpu_ms(60)
	print("  aurora: clear GPU %.2f ms" % clear_gpu)
	var failures := 0
	var last := -1
	for kind: Weather.Kind in AURORAS:
		_game.scenario_manager.current_weather = kind
		await _wait(4.0)
		var name := Weather.name_of(kind).to_lower()
		var frame := await _grab(name)
		_save_zoom(frame, name + "_zoom")
		var gpu := await _gpu_ms(60)
		var changed := _lum_changed(clear, frame)
		var hud := _hud_moved(clear, frame)
		print("  %s: %d sampled px changed, %d HUD px moved; GPU %.2f ms (%+.2f)"
				% [Weather.name_of(kind), changed, hud, gpu, gpu - clear_gpu])
		if changed < 500 or hud > 0 or changed <= last:
			failures += 1
		last = changed
	failures += await _aurora_void()
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	return 0 if failures == 0 else 1


# Zoomed out as the fog's void check is, each aurora with its grade at identity and its strikes off (a
# bolt lands past the edge on purpose): what is left in the void would be the curtains or the motes.
func _aurora_void() -> int:
	var rig: CameraRig3D = _scene._rig
	var opening := rig._target_distance
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	rig.set_zoom(opening * 2.0)
	await _wait(2.0)
	var clear := await _grab("aurora_clear_wide")
	var void_rect := _void_left_of_board(FOG_CLEAR_MARGIN)
	var failures := 0
	if not void_rect.has_area():
		print("  aurora void: FAILED -- no void left of the board in the wide frame to check")
		failures += 1
	for kind: Weather.Kind in ([] as Array[Weather.Kind] if failures > 0 else AURORAS):
		var look := WeatherLook.for_kind(kind)
		var held := [look.grade_saturation, look.grade_brightness, look.grade_tint, look.lightning]
		look.grade_saturation = 1.0
		look.grade_brightness = 1.0
		look.grade_tint = Color(1.0, 1.0, 1.0, 0.0)
		look.lightning = false
		_game.scenario_manager.current_weather = kind
		await _wait(4.0)
		var frame := await _grab(Weather.name_of(kind).to_lower() + "_wide")
		look.grade_saturation = held[0]
		look.grade_brightness = held[1]
		look.grade_tint = held[2]
		look.lightning = held[3]
		var in_void := 0
		var checked := 0
		for y in range(int(void_rect.position.y), int(void_rect.end.y), 2):
			for x in range(int(void_rect.position.x), int(void_rect.end.x), 2):
				checked += 1
				if absf(frame.get_pixel(x, y).get_luminance() - clear.get_pixel(x, y).get_luminance()) > FOG_VOID_TOLERANCE:
					in_void += 1
		print("  %s void: %d of %d sampled px past the board's edge touched" % [Weather.name_of(kind), in_void, checked])
		if in_void > 0:
			failures += 1
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	rig.set_zoom(opening)
	return failures


# Ball lightning (#1308) on the fog's board, with the aurora hidden, the strikes off and the wind calm so
# little else moves: round every orb in view, the frame with the orbs against the one without, over how
# far two frames without them differ.
func _ball_lightning() -> int:
	var mirror: WeatherMirror = _scene._weather
	var look := WeatherLook.for_kind(Weather.Kind.AETHERIC_STORM)
	var held := [look.orbs, look.orb_life, look.lightning]
	look.orbs = 3.0
	look.orb_life = 60.0
	look.lightning = false
	mirror.aurora().visible = false
	_game.scenario_manager.current_weather = Weather.Kind.AETHERIC_STORM
	await _wait(look.grade_fade + 1.5)
	var camera := get_viewport().get_camera_3d()
	var with_orbs := await _grab("ball_lightning")
	var spots: Array[Rect2i] = []
	var frame := Rect2i(Vector2i.ZERO, with_orbs.get_size())
	for orb in mirror._orbs._orbs:
		var at := Vector3(orb.at.x, orb.y, orb.at.y)
		if orb.wait <= 0.0 and camera.is_position_in_frustum(at):
			spots.append(Rect2i(Vector2i(camera.unproject_position(at)) - Vector2i(24, 24), Vector2i(48, 48)).intersection(frame))
	mirror._orbs.visible = false
	var without := await _grab("ball_lightning_hidden")
	var later := await _grab("ball_lightning_hidden_later")
	mirror._orbs.visible = true
	mirror.aurora().visible = true
	look.orbs = held[0]
	look.orb_life = held[1]
	look.lightning = held[2]
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	var drawn := 0
	for spot in spots:
		var moved := _diff(with_orbs.get_region(spot), without.get_region(spot), 0.05)
		var idle := _diff(without.get_region(spot), later.get_region(spot), 0.05)
		if moved > idle + 40:
			drawn += 1
	print("  ball lightning: %d orb(s) in view, %d drawn" % [spots.size(), drawn])
	return 0 if spots.size() > 0 and drawn == spots.size() else 1


const SANDS: Array[Weather.Kind] = [Weather.Kind.DUST, Weather.Kind.SANDSTORM, Weather.Kind.DUST_WALL]
const ASHES: Array[Weather.Kind] = [Weather.Kind.LIGHT_ASHFALL, Weather.Kind.ASHFALL, Weather.Kind.ASH_STORM]


# Sand (#1302) on the fog's board in a strong wind, against a calm clear frame: each strength changes
# more than the one below and leaves the HUD; then the void and the river.
func _sand() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _open(FOG_MISSION)
	var failures := await _strengths("sand", SANDS, Wind.Kind.STRONG_WIND)
	failures += await _held_void("sand", SANDS, Wind.Kind.STRONG_WIND)
	failures += await _sand_river()
	return failures


# Ash on grass, where the soot shows, calm: each strength changes more than the one below, the HUD stays.
func _ash() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _open(FOG_MISSION)
	var failures := await _strengths("ash", ASHES, Wind.Kind.CALM)
	failures += await _held_void("ash", ASHES, Wind.Kind.CALM)
	return failures


# Each kind against a calm clear frame, in `wind`: more of the board changed the stronger it is, the
# HUD untouched, and the GPU cost printed.
func _strengths(family: String, kinds: Array[Weather.Kind], wind: Wind.Kind) -> int:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _wait(1.0)
	var clear := await _grab(family + "_clear")
	var clear_gpu := await _gpu_ms(60)
	print("  %s: clear GPU %.2f ms" % [family, clear_gpu])
	_game.scenario_manager.current_wind = wind
	var failures := 0
	var last := -1
	for kind: Weather.Kind in kinds:
		_game.scenario_manager.current_weather = kind
		await _wait(4.0)
		var name := Weather.name_of(kind).to_lower()
		var frame := await _grab(name)
		_save_zoom(frame, name + "_zoom")
		var gpu := await _gpu_ms(60)
		var changed := _lum_changed(clear, frame)
		var hud := _hud_moved(clear, frame)
		print("  %s: %d sampled px changed, %d HUD px moved; GPU %.2f ms (%+.2f)"
				% [Weather.name_of(kind), changed, hud, gpu, gpu - clear_gpu])
		if changed < 500 or hud > 0 or changed <= last:
			failures += 1
		last = changed
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	return failures


# Zoomed out, each kind with its grade and veil held at identity and its falling specks or ash off (they
# are born over the view and fill it by design, the snow's way): what is left in the void past the board
# would be grit, dust, drift, soot or embers, every one of which belongs to the board.
func _held_void(family: String, kinds: Array[Weather.Kind], wind: Wind.Kind) -> int:
	var rig: CameraRig3D = _scene._rig
	var opening := rig._target_distance
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	rig.set_zoom(opening * 2.0)
	await _wait(2.0)
	var clear := await _grab(family + "_clear_wide")
	var void_rect := _void_left_of_board(FOG_CLEAR_MARGIN)
	var failures := 0
	if not void_rect.has_area():
		print("  %s void: FAILED -- no void left of the board in the wide frame to check" % family)
		failures += 1
	_game.scenario_manager.current_wind = wind
	for kind: Weather.Kind in ([] as Array[Weather.Kind] if failures > 0 else kinds):
		var look := WeatherLook.for_kind(kind)
		var held := [look.grade_saturation, look.grade_brightness, look.grade_tint, look.veil, look.density,
				look.grade_fade]
		look.grade_saturation = 1.0
		look.grade_brightness = 1.0
		look.grade_tint = Color(1.0, 1.0, 1.0, 0.0)
		look.veil = 0.0
		look.density = 0.0
		look.grade_fade = 0.0
		_game.scenario_manager.current_weather = kind
		await _wait(4.0)
		var frame := await _grab(Weather.name_of(kind).to_lower() + "_wide")
		look.grade_saturation = held[0]
		look.grade_brightness = held[1]
		look.grade_tint = held[2]
		look.veil = held[3]
		look.density = held[4]
		look.grade_fade = held[5]
		var touched := _void_touched(void_rect, clear, frame)
		print("  %s void: %d of %d sampled px past the board's edge touched" % [Weather.name_of(kind), touched.x,
				touched.y])
		if touched.x > 0:
			failures += 1
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	rig.set_zoom(opening)
	return failures


# The river under a sandstorm (#1302's ruling: the dust turned it pale): on Level_1, the mean luminance
# moved over the water's pixels against a clear frame, with the look's water_haze and with 1 (the dust
# as thick over water as over land), the grade, veil and specks held off. The dial must thin it.
func _sand_river() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _open(SNOW_MISSION)
	await _wait(1.0)
	var clear := await _grab("river_clear")
	var water := _water_pixels()
	if water.size() < 20:
		print("  river: FAILED -- the board shows %d water pixels to measure" % water.size())
		return 1
	# The water moves on its own: how far it drifts between two clear frames is the floor.
	await _wait(4.0)
	var later := await _grab("river_clear_later")
	var floor_moved := 0.0
	for at: Vector2i in water:
		floor_moved += absf(later.get_pixelv(at).get_luminance() - clear.get_pixelv(at).get_luminance())
	floor_moved /= water.size()
	var look := WeatherLook.for_kind(Weather.Kind.SANDSTORM)
	var held := [look.grade_saturation, look.grade_brightness, look.grade_tint, look.veil, look.density,
			look.water_haze]
	look.grade_saturation = 1.0
	look.grade_brightness = 1.0
	look.grade_tint = Color(1.0, 1.0, 1.0, 0.0)
	look.veil = 0.0
	look.density = 0.0
	_game.scenario_manager.current_wind = Wind.Kind.STRONG_WIND
	_game.scenario_manager.current_weather = Weather.Kind.SANDSTORM
	var moved := {}
	for haze: float in [1.0, float(held[5])]:
		look.water_haze = haze
		await _wait(4.0)
		var frame := await _grab("river_haze_%d" % int(haze * 100.0))
		var total := 0.0
		for at: Vector2i in water:
			total += absf(frame.get_pixelv(at).get_luminance() - clear.get_pixelv(at).get_luminance())
		moved[haze] = total / water.size()
	look.grade_saturation = held[0]
	look.grade_brightness = held[1]
	look.grade_tint = held[2]
	look.veil = held[3]
	look.density = held[4]
	look.water_haze = held[5]
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	var full: float = moved[1.0]
	var thin: float = moved[float(held[5])]
	print("  river: the water's pixels moved %.3f in luminance with the dust as thick as over land, %.3f at"
			% [full, thin] + " the look's water_haze %.2f; %.3f on their own (%d px)" % [float(held[5]), floor_moved,
			water.size()])
	return 0 if thin - floor_moved < (full - floor_moved) * 0.8 else 1


# A wheel sweep out to the widest view and back (#1304), a notch every three frames, under each slow
# fall: no system born in the camera's box may take another amount on any frame, and no frame may stall
# past ZOOM_STALL_MS. On Level_1, whose opening shot is close and whose widest is the whole board.
func _zoom() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _open(SNOW_MISSION)
	var mirror: WeatherMirror = _scene._weather
	var rig: CameraRig3D = _scene._rig
	var opening := rig._target_distance
	var failures := 0
	for c: Array in [[Weather.Kind.LIGHT_SNOW, Wind.Kind.BREEZE], [Weather.Kind.BLIZZARD, Wind.Kind.STRONG_WIND],
			[Weather.Kind.SANDSTORM, Wind.Kind.STRONG_WIND], [Weather.Kind.DUST_WALL, Wind.Kind.GALE],
			[Weather.Kind.ASH_STORM, Wind.Kind.GALE]]:
		_game.scenario_manager.current_weather = c[0]
		_game.scenario_manager.current_wind = c[1]
		await _wait(3.0)
		var held := _held_amounts(mirror)
		var resized := 0
		var frames: Array[float] = []
		var last := Time.get_ticks_usec()
		for direction: int in [1, -1]:
			for notch in 17:
				rig.zoom_by(direction)
				for f in 3:
					await get_tree().process_frame
					var now := Time.get_ticks_usec()
					frames.append(float(now - last) / 1000.0)
					last = now
					if _held_amounts(mirror) != held:
						resized += 1
		frames.sort()
		var name := "%s / %s" % [Weather.name_of(c[0]), Wind.name_of(c[1])]
		print("  zoom %s: worst frame %.0f ms, median %.1f ms over %d frames; %d frame(s) re-sized a held system"
				% [name, frames[-1], frames[frames.size() / 2], frames.size(), resized])
		if frames[-1] > ZOOM_STALL_MS or resized > 0:
			print("  zoom: FAILED under %s" % name)
			failures += 1
		rig.set_zoom(opening)
		await _wait(2.0)
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	return 0 if failures == 0 else 1


# The amount of every system born in the camera's box, -1 for one that is not drawing.
func _held_amounts(mirror: WeatherMirror) -> Array[int]:
	var wind: WindMirror = _scene._wind
	var amounts: Array[int] = []
	for system: GPUParticles3D in [mirror._rain, mirror._splash, mirror._snow, mirror._drift, wind._specks]:
		amounts.append(system.amount if system.emitting else -1)
	return amounts


const MOTE_DENSITIES: Array[float] = [1.0, 3.0, 8.0]


# The dust in a clear board's air (#551), on the fog's board: each density changes more of it than the one
# below, against how much a mote-less board moves on its own. The dust sorts under the units, so the middle
# of each sprite must hold even with the thickest dust in front of it. Then the void, zoomed out.
func _motes() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _open(FOG_MISSION)
	var dust: DustMotes = _scene.get_node("DustMotes")
	var authored := dust.density
	dust.density = 0.0
	await _wait(1.0)
	var clear := await _grab("motes_none")
	var hearts := _unit_hearts()
	var baseline := _lum_changed(clear, await _grab("motes_none_later"))
	var failures := 0
	var last := baseline
	for density: float in MOTE_DENSITIES:
		dust.density = density
		await _wait(1.0)
		var frame := await _grab("motes_%d" % int(density))
		_save_zoom(frame, "motes_%d_zoom" % int(density))
		var changed := _lum_changed(clear, frame)
		var hud := _hud_moved(clear, frame)
		var on_units := 0
		for at: Vector2i in hearts:
			if absf(frame.get_pixelv(at).get_luminance() - clear.get_pixelv(at).get_luminance()) > 0.04:
				on_units += 1
		print("  motes %.0f a cell: %d sampled px changed (none moves %d), %d HUD px moved, %d of %d unit px moved"
				% [density, changed, baseline, hud, on_units, hearts.size()])
		if changed <= last or hud > 0 or on_units > 0 or hearts.is_empty():
			failures += 1
		last = changed
	failures += await _motes_void(dust)
	await _motes_cost(dust)
	dust.density = authored
	return 0 if failures == 0 else 1


func _motes_void(dust: DustMotes) -> int:
	var rig: CameraRig3D = _scene._rig
	var opening := rig._target_distance
	dust.density = 0.0
	rig.set_zoom(opening * 2.0)
	await _wait(2.0)
	var clear := await _grab("motes_none_wide")
	var void_rect := _void_left_of_board(FOG_CLEAR_MARGIN)
	dust.density = MOTE_DENSITIES[-1]
	await _wait(1.0)
	var touched := _void_touched(void_rect, clear, await _grab("motes_wide"))
	rig.set_zoom(opening)
	print("  motes void: %d of %d sampled px past the board's edge touched" % [touched.x, touched.y])
	return 0 if touched.y > 0 and touched.x == 0 else 1


# Median GPU time with no dust and with each density, taken turn about, there and back, so another program's
# load and the card's own changes of clock land on all of them.
func _motes_cost(dust: DustMotes) -> void:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var vsync := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_tree().root.size = Vector2i(1920, 1080)
	var rig: CameraRig3D = _scene._rig
	var opening := rig._target_distance
	for shot: Array in [["close", 7.0], ["zoomed out", rig.max_distance]]:
		rig.set_zoom(shot[1])
		await _wait(1.0)
		var ms: Dictionary[float, Array] = {0.0: []}
		for density in MOTE_DENSITIES:
			ms[density] = []
		for turn in 8:
			var order := ms.keys()
			if turn % 2 == 1:
				order.reverse()
			for density: float in order:
				dust.density = density
				for i in 12:
					await RenderingServer.frame_post_draw
				for i in 10:
					await RenderingServer.frame_post_draw
					ms[density].append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		var line := "  motes cost, 1080p %s:" % shot[0]
		for density: float in ms:
			ms[density].sort()
			line += "  %.0f a cell %.2f ms" % [density, ms[density][ms[density].size() / 2]]
		print(line)
	rig.set_zoom(opening)
	get_tree().root.size = Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(vsync)


# Screen pixels in the middle of each unit on screen, where its art is opaque.
func _unit_hearts() -> Array[Vector2i]:
	var units: UnitMirror = _scene.get_node("UnitMirror")
	var camera := get_viewport().get_camera_3d()
	var frame := Rect2i(Vector2i.ZERO, Vector2i(get_viewport().get_visible_rect().size)).grow(-8)
	var hearts: Array[Vector2i] = []
	for child in _game.units_root.get_children():
		var unit := child as Unit
		var sprite := units.sprite_for(unit) if unit != null else null
		if sprite == null or not sprite.visible:
			continue
		var at := Vector2i(camera.unproject_position(sprite.global_position + Vector3.UP * 0.35))
		for step: Vector2i in [Vector2i.ZERO, Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
			if frame.has_point(at + step):
				hearts.append(at + step)
	return hearts


# Switching from one snow to another restarts the held flakes (#1304), and the restart must replay a
# lifetime so the new weather starts already falling: straight after the switch at least half as much
# moves as once it has settled. Pixels that change between two consecutive frames are the flakes (the
# ground holds still); a restart that replayed nothing leaves only the first births, above the camera.
# The switch's own two frames are printed, since they pay for that replay. Runs on _zoom's board.
func _switch_fills() -> int:
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	_game.scenario_manager.current_weather = Weather.Kind.LIGHT_SNOW
	await _wait(4.0)
	var before := Time.get_ticks_usec()
	_game.scenario_manager.current_weather = Weather.Kind.BLIZZARD
	await get_tree().process_frame
	await get_tree().process_frame
	var stall := float(Time.get_ticks_usec() - before) / 1000.0
	var fresh := await _moving()
	await _wait(5.0)
	var settled := await _moving()
	print("  switch Light Snow -> Blizzard: %d moving px straight after, %d settled; the switch's two frames took %.0f ms"
			% [fresh, settled, stall])
	return 0 if settled > 200 and fresh * 2 >= settled else 1


# Zoomed out, the flakes stay around the board (#1305): on Level_1 the falling flakes are counted at the
# opening shot and at the widest, tinted magenta so grey ash shows on soot, and the widest must keep
# COVER_KEPT of the opening's count. Each weather is switched to at its zoom, so the restart fills it.
# Sand is left out: its moving dust swamps the count.
func _zoomed_out_cover() -> int:
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _open(SNOW_MISSION)
	var mirror: WeatherMirror = _scene._weather
	var rig: CameraRig3D = _scene._rig
	var opening := rig._target_distance
	var falls := [[Weather.Kind.LIGHT_SNOW, Wind.Kind.BREEZE], [Weather.Kind.BLIZZARD, Wind.Kind.STRONG_WIND],
			[Weather.Kind.ASHFALL, Wind.Kind.STRONG_WIND], [Weather.Kind.ASH_STORM, Wind.Kind.GALE]]
	var tints := {}
	for c: Array in falls:
		var look := WeatherLook.for_kind(c[0])
		tints[c[0]] = look.flake_color
		look.flake_color = Color(1.0, 0.0, 1.0, 1.0)
	var counts := {}
	for distance: float in [opening, rig.max_distance]:
		rig.set_zoom(distance)
		await _wait(2.5)
		for c: Array in falls:
			_game.scenario_manager.current_weather = c[0]
			_game.scenario_manager.current_wind = c[1]
			await _wait(5.0)
			var label := "cover_%s_%s" % [Weather.name_of(c[0]).to_lower(), "opening" if distance == opening else "widest"]
			counts[label] = await _flake_pixels(mirror, label)
	for c: Array in falls:
		WeatherLook.for_kind(c[0]).flake_color = tints[c[0]]
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	rig.set_zoom(opening)
	var failures := 0
	for c: Array in falls:
		var name := Weather.name_of(c[0]).to_lower()
		var near: int = counts["cover_%s_opening" % name]
		var wide: int = counts["cover_%s_widest" % name]
		print("  cover %s: %d flake px at the opening shot, %d at the widest (%.0f%%)"
				% [Weather.name_of(c[0]), near, wide, 100.0 * wide / maxf(near, 1.0)])
		if near < 200 or wide < near * COVER_KEPT:
			print("  cover: FAILED under %s" % Weather.name_of(c[0]))
			failures += 1
	return 0 if failures == 0 else 1


# Sampled pixels the flakes paint: a frame with them drawn against the next with only them hidden, less
# what two consecutive hidden frames already differ by (the board moves on its own).
func _flake_pixels(mirror: WeatherMirror, label: String) -> int:
	var drawn := await _grab(label)
	mirror._snow.visible = false
	await RenderingServer.frame_post_draw
	var bare := get_viewport().get_texture().get_image()
	await RenderingServer.frame_post_draw
	var bare_next := get_viewport().get_texture().get_image()
	mirror._snow.visible = true
	return maxi(_diff(drawn, bare, 0.12) - _diff(bare, bare_next, 0.12), 0)


# Sampled pixels whose luminance changes between two consecutive frames.
func _moving() -> int:
	await RenderingServer.frame_post_draw
	var a := get_viewport().get_texture().get_image()
	await RenderingServer.frame_post_draw
	var b := get_viewport().get_texture().get_image()
	var count := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			if absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance()) > 0.08:
				count += 1
	return count


# The screen pixels of every water cell's centre on the board, where the frame shows it.
func _water_pixels() -> Array[Vector2i]:
	var camera := get_viewport().get_camera_3d()
	var size := Vector2i(get_viewport().get_visible_rect().size)
	var pixels: Array[Vector2i] = []
	for cell: Vector2i in BoardSpace._basin_cells:
		var at := BoardSpace.surface_point(cell, _game.board_heights) - Vector3(0.0, BoardSpace.basin_drop(cell), 0.0)
		if camera.is_position_behind(at):
			continue
		var px := Vector2i(camera.unproject_position(at))
		if Rect2i(Vector2i(0, 40), size - Vector2i(0, 140)).has_point(px):
			pixels.append(px)
	return pixels


# (touched, checked): sampled pixels in `rect` whose luminance moved past FOG_VOID_TOLERANCE.
func _void_touched(rect: Rect2, clear: Image, frame: Image) -> Vector2i:
	var touched := 0
	var checked := 0
	for y in range(int(rect.position.y), int(rect.end.y), 2):
		for x in range(int(rect.position.x), int(rect.end.x), 2):
			checked += 1
			if absf(frame.get_pixel(x, y).get_luminance() - clear.get_pixel(x, y).get_luminance()) > FOG_VOID_TOLERANCE:
				touched += 1
	return Vector2i(touched, checked)


# Sampled pixels whose luminance moved past the fog's own threshold.
func _lum_changed(a: Image, b: Image) -> int:
	var changed := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			if absf(b.get_pixel(x, y).get_luminance() - a.get_pixel(x, y).get_luminance()) > 0.04:
				changed += 1
	return changed


# Zoomed out to twice the opening distance so there is void beside the board to look at.
func _fog_void() -> int:
	var rig: CameraRig3D = _scene._rig
	var opening := rig._target_distance
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	rig.set_zoom(opening * 2.0)
	await _wait(2.0)
	var clear := await _grab("fog_clear_wide")
	var void_rect := _void_left_of_board(FOG_CLEAR_MARGIN)
	var failures := 0
	if not void_rect.has_area():
		print("  fog void: FAILED -- no void left of the board in the wide frame to check")
		failures += 1
	for kind: Weather.Kind in ([] if failures > 0 else [Weather.Kind.MIST, Weather.Kind.FOG, Weather.Kind.THICK_FOG]):
		var look := WeatherLook.for_kind(kind)
		var grade := [look.grade_saturation, look.grade_brightness, look.grade_tint, look.grade_fade]
		look.grade_saturation = 1.0
		look.grade_brightness = 1.0
		look.grade_tint = Color(1.0, 1.0, 1.0, 0.0)
		look.grade_fade = 0.0
		_game.scenario_manager.current_weather = kind
		await _wait(4.0)
		var frame := await _grab(Weather.name_of(kind).to_lower() + "_wide")
		look.grade_saturation = grade[0]
		look.grade_brightness = grade[1]
		look.grade_tint = grade[2]
		look.grade_fade = grade[3]
		var in_void := 0
		var checked := 0
		for y in range(int(void_rect.position.y), int(void_rect.end.y), 2):
			for x in range(int(void_rect.position.x), int(void_rect.end.x), 2):
				checked += 1
				if absf(frame.get_pixel(x, y).get_luminance() - clear.get_pixel(x, y).get_luminance()) > FOG_VOID_TOLERANCE:
					in_void += 1
		print("  %s void: %d of %d sampled px past the board's edge touched" % [Weather.name_of(kind), in_void, checked])
		if in_void > 0:
			failures += 1
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	rig.set_zoom(opening)
	return failures


# The screen columns left of the board grown by `margin` cells, under the checkout label and above the
# HUD corner: void a fog must never reach. Empty when the board fills the frame's left side.
func _void_left_of_board(margin: float) -> Rect2:
	var camera := get_viewport().get_camera_3d()
	var board: AABB = _scene._board_volume().grow(margin)
	var left := INF
	for i in 8:
		var corner := board.get_endpoint(i)
		if not camera.is_position_behind(corner):
			left = minf(left, camera.unproject_position(corner).x)
	var width := clampf(left, 0.0, float(get_viewport().get_visible_rect().size.x))
	return Rect2(0.0, 40.0, width, get_viewport().get_visible_rect().size.y - 140.0) if width > 8.0 else Rect2()


# The mean GPU time of the next `frames` frames, ms.
func _gpu_ms(frames: int) -> float:
	var total := 0.0
	var rid := get_viewport().get_viewport_rid()
	for i in frames:
		await RenderingServer.frame_post_draw
		total += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	return total / frames


# Mean HSV saturation over the frame, the End Turn corner left out.
func _saturation(frame: Image) -> float:
	var hud := _hud_rect()
	var total := 0.0
	var count := 0
	for y in range(0, frame.get_height(), 4):
		for x in range(0, frame.get_width(), 4):
			if hud.has_point(Vector2(x, y)):
				continue
			total += frame.get_pixel(x, y).s
			count += 1
	return total / maxf(count, 1)


# How many of the End Turn button's pixels differ from the clear frame: the grade must leave the HUD.
func _hud_moved(clear: Image, frame: Image) -> int:
	var hud := _hud_rect().grow(-2)
	var moved := 0
	for y in range(int(hud.position.y), int(hud.end.y)):
		for x in range(int(hud.position.x), int(hud.end.x)):
			if not clear.get_pixel(x, y).is_equal_approx(frame.get_pixel(x, y)):
				moved += 1
	return moved


# The End Turn button itself -- its holder is a full-rect Control, so the rect is its Button child's.
func _hud_rect() -> Rect2:
	var holder: Control = _game.end_turn_button
	var button := holder.get_node_or_null("Button") as Control if holder != null else null
	if button == null or not button.is_visible_in_tree():
		return Rect2()
	return button.get_global_rect()


# The middle of the frame at 4x, for an eye check of pixel-sized things.
func _save_zoom(frame: Image, label: String) -> void:
	var w := frame.get_width() / 4
	var h := frame.get_height() / 4
	var crop := frame.get_region(Rect2i((frame.get_width() - w) / 2, (frame.get_height() - h) / 2, w, h))
	crop.resize(w * 4, h * 4, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s.png" % [OUT_DIR, label])


# The board, unobstructed: no lesson dialog over it, no title or pre-mission screen in front of it.
func _open(mission: String) -> void:
	_scene.load_mission(mission)
	await _wait(0.5)
	Dialogic.end_timeline()
	_game.mission_controller.call("_close_mission_select")
	if _game.mission_controller.has_method("commit_deployment") and _game.mission_controller.get("_deploying"):
		_game.mission_controller.commit_deployment()
	await _wait(1.5)


# The first unit's sprite at 6x, for an eye check of its cap and breath.
func _save_unit(frame: Image, label: String) -> void:
	var units: UnitMirror = _scene.get_node("UnitMirror")
	var camera := get_viewport().get_camera_3d()
	for child in _game.units_root.get_children():
		var unit := child as Unit
		var sprite := units.sprite_for(unit) if unit != null else null
		if sprite == null or not sprite.visible:
			continue
		var at := camera.unproject_position(sprite.global_position + Vector3.UP * 0.5)
		var box := Rect2i(Vector2i(at) - Vector2i(40, 40), Vector2i(80, 80)).intersection(
				Rect2i(Vector2i.ZERO, frame.get_size()))
		if box.size.x < 8 or box.size.y < 8:
			continue
		var crop := frame.get_region(box)
		crop.resize(box.size.x * 6, box.size.y * 6, Image.INTERPOLATE_NEAREST)
		crop.save_png("%s/%s.png" % [OUT_DIR, label])
		return


# The whiteout alone (#1278): drawn full strength over flat grey in a viewport of its own, its
# smooth noise moves a channel only a few levels from one pixel to the next. A seam -- two cells
# disagreeing about a shared corner -- is a jump far past that.
const VEIL_SEAM := 24.0

func _veil() -> int:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var back := CanvasLayer.new()
	back.layer = -2
	var grey := ColorRect.new()
	grey.color = Color(0.4, 0.4, 0.4)
	grey.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.add_child(grey)
	viewport.add_child(back)
	var grade := WeatherGrade.new()
	viewport.add_child(grade)
	var look := WeatherLook.new()
	look.veil = 1.0
	look.veil_color = Color(1.0, 1.0, 1.0)
	look.grade_fade = 0.0
	grade.drive(look, Vector2(1.0, 0.0), 1.0)
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.save_png("%s/veil_alone.png" % OUT_DIR)
	var worst := 0.0
	for y in range(0, image.get_height() - 1):
		for x in range(0, image.get_width() - 1):
			var here := image.get_pixel(x, y).r * 255.0
			worst = maxf(worst, absf(image.get_pixel(x + 1, y).r * 255.0 - here))
			worst = maxf(worst, absf(image.get_pixel(x, y + 1).r * 255.0 - here))
	viewport.queue_free()
	print("  veil: the largest step between neighbouring pixels is %.0f levels (a seam is past %.0f)"
			% [worst, VEIL_SEAM])
	return 0 if worst <= VEIL_SEAM else 1


func _grab(label: String) -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/%s.png" % [OUT_DIR, label])
	print("  saved %s" % ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, label]))
	return image


func _diff(a: Image, b: Image, threshold := 4.0 / 255.0) -> int:
	var count := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var d := a.get_pixel(x, y) - b.get_pixel(x, y)
			if maxf(maxf(absf(d.r), absf(d.g)), absf(d.b)) > threshold:
				count += 1
	return count


func _wait(seconds: float) -> void:
	var until := _clock + seconds
	while _clock < until:
		await get_tree().process_frame
