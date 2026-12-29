# The minimum every unit is kept at (#1758). Two halves:
#
# - UnitBrightness is PURE, so what it asks for is held here on environments and grades built in the case,
#   never on an authored mood (the content razor).
# - The WIRE runs through the real Battle3D: the mood and the weather in, one light out, on units, planning
#   stand-ins and the copy of a body in the ice alike.
#
# What NO case here can see is whether a drawn unit really ends up that bright, since the dummy renderer
# lights nothing: tools/unit_brightness/ measures that in a window, and must be re-run after an engine
# upgrade, because the sum is a copy of the engine's own.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const PLAYER := Team.Faction.PLAYER
const ENEMY := Team.Faction.ENEMY
const CURVES: Array[Environment.ToneMapper] = [Environment.TONE_MAPPER_LINEAR, Environment.TONE_MAPPER_REINHARDT,
		Environment.TONE_MAPPER_FILMIC, Environment.TONE_MAPPER_ACES, Environment.TONE_MAPPER_AGX]
const LEAST := 60.0
const NEAR := 10.0

var _board := SharedBoard.new(SCENE_PATH)
var game: Node2D
var _unit_mirror: UnitMirror
var _authored_minimum := UnitBrightness.minimum_brightness
var _authored_kept := UnitBrightness.colour_kept
var _authored_fade := StatusLook.status_fade_time


func before() -> void:
	await _board.open(self, _clear_the_board)


func _clear_the_board() -> void:
	_board.game.scenario_manager.clear_board()
	_board.game.game_state = _board.game.GameState.IDLE


func before_test() -> void:
	await _board.reset(self)
	UnitBrightness.minimum_brightness = LEAST
	UnitBrightness.colour_kept = 0.5
	StatusLook.status_fade_time = 0.0
	game = _board.game
	_unit_mirror = _board.scene.get_node("UnitMirror") as UnitMirror


func after_test() -> void:
	UnitBrightness.minimum_brightness = _authored_minimum
	UnitBrightness.colour_kept = _authored_kept
	StatusLook.status_fade_time = _authored_fade
	await _board.check(self)


func after() -> void:
	_board.close()


# --- the sum -----------------------------------------------------------------------------------------

# A sky of one grey all round, so its light is that grey.
func _environment(sky_grey := 0.1) -> Environment:
	var grey := Color(sky_grey, sky_grey, sky_grey)
	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = grey
	material.sky_horizon_color = grey
	material.ground_bottom_color = grey
	material.ground_horizon_color = grey
	var environment := Environment.new()
	environment.sky = Sky.new()
	environment.sky.sky_material = material
	return environment


func _weather_grade(saturation := 1.0, brightness := 1.0) -> WeatherGrade:
	var grade: WeatherGrade = auto_free(WeatherGrade.new())
	grade.saturation = saturation
	grade.brightness = brightness
	return grade


func _fill(environment: Environment, grade: WeatherGrade, least := LEAST, distance := NEAR) -> float:
	return UnitBrightness.fill_for(environment, 1.0, distance, grade, least)


func test_whatever_the_tone_curve_the_light_asked_for_gives_the_minimum() -> void:
	for curve in CURVES:
		var environment := _environment()
		environment.tonemap_mode = curve
		environment.tonemap_white = 4.0
		for grade: WeatherGrade in [_weather_grade(), _weather_grade(0.5, 0.7)]:
			var light := UnitBrightness.light_at_the_eye(environment, grade, LEAST)
			assert_float(UnitBrightness.brightness(environment, grade, light)).override_failure_message(
					"tone curve %s: the light asked for gives %s, not the minimum" % [curve,
					UnitBrightness.brightness(environment, grade, light)]).is_equal_approx(LEAST, 0.5)


func test_a_darker_picture_asks_for_more_light() -> void:
	var plain := _fill(_environment(), _weather_grade())
	assert_float(plain).override_failure_message("fixture: the plain mood asks for nothing").is_greater(0.0)
	var dim := _environment()
	dim.tonemap_exposure = 0.5
	assert_float(_fill(dim, _weather_grade())).override_failure_message("a darker exposure").is_greater(plain)
	assert_float(_fill(_environment(0.02), _weather_grade())).override_failure_message("a darker sky").is_greater(plain)
	assert_float(_fill(_environment(), _weather_grade(1.0, 0.6))).override_failure_message(
			"a weather that darkens the picture").is_greater(plain)
	assert_float(_fill(_environment(), _weather_grade(), LEAST + 20.0)).override_failure_message(
			"a higher minimum").is_greater(plain)


func test_the_haze_costs_more_light_the_further_off_the_camera_is() -> void:
	var environment := _environment()
	assert_float(_fill(environment, _weather_grade(), LEAST, NEAR * 3.0)).override_failure_message(
			"with no haze, distance changed the light").is_equal(_fill(environment, _weather_grade()))
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = 0.03
	assert_float(_fill(environment, _weather_grade(), LEAST, NEAR * 3.0)) \
			.is_greater(_fill(environment, _weather_grade()))


func test_a_unit_bright_enough_already_is_given_nothing() -> void:
	assert_float(_fill(_environment(0.95), _weather_grade())).is_equal(0.0)


func test_a_minimum_of_none_gives_nothing_however_dark_it_is() -> void:
	assert_float(_fill(_environment(0.0), _weather_grade(0.5, 0.3), 0.0)).is_equal(0.0)


func test_a_moods_colour_adjustment_counts_only_while_it_is_on() -> void:
	var environment := _environment()
	var plain := _fill(environment, _weather_grade())
	environment.adjustment_brightness = 0.4
	environment.adjustment_enabled = false
	assert_float(_fill(environment, _weather_grade())).is_equal(plain)
	environment.adjustment_enabled = true
	assert_float(_fill(environment, _weather_grade())).is_greater(plain)


# What it hands back between frames is kept, so everything it was worked out from has to be asked after.
func test_the_kept_answer_follows_every_input() -> void:
	var asked := UnitBrightness.new()
	var environment := _environment()
	var grade := _weather_grade()
	var last := asked.fill(environment, 1.0, NEAR, grade)
	var changes: Dictionary[String, Callable] = {
		"the minimum": func() -> void: UnitBrightness.minimum_brightness = LEAST + 30.0,
		"the exposure": func() -> void: environment.tonemap_exposure = 0.7,
		"the tone curve": func() -> void: environment.tonemap_mode = Environment.TONE_MAPPER_AGX,
		"the sky": func() -> void: (environment.sky.sky_material as ProceduralSkyMaterial).sky_top_color = Color.BLACK,
		"the weather": func() -> void: grade.brightness = 0.6,
	}
	for change in changes:
		changes[change].call()
		var now := asked.fill(environment, 1.0, NEAR, grade)
		assert_float(now).override_failure_message("%s changed and the light did not" % change).is_not_equal(last)
		assert_float(now).is_equal_approx(_fill(environment, grade, UnitBrightness.minimum_brightness), 0.0001)
		last = now


func test_colour_is_put_back_as_far_as_the_weather_greys_it() -> void:
	assert_float(UnitBrightness.colour_back(_weather_grade())).override_failure_message(
			"a weather that greys nothing pushed units' colour out").is_equal(1.0)
	var some := UnitBrightness.colour_back(_weather_grade(0.8))
	var most := UnitBrightness.colour_back(_weather_grade(0.4))
	assert_bool(some > 1.0 and most > some).override_failure_message(
			"greyed to 0.8 gives %s and to 0.4 gives %s" % [some, most]).is_true()
	UnitBrightness.colour_kept = 0.0
	assert_float(UnitBrightness.colour_back(_weather_grade(0.4))).is_equal(1.0)


# --- the wire ----------------------------------------------------------------------------------------

func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


func _spawn(cell: Vector2i, faction := PLAYER) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({}, faction), cell)
	assert_object(unit).is_not_null()   # fixture setup, not the claim under test
	return unit


# The light this sprite is DRAWN with, off the material it wears; -1 = none reached it.
func _filled(sprite: UnitSprite3D) -> float:
	var worn := sprite.material_override as ShaderMaterial
	return worn.get_shader_parameter("fill_to") if worn != null else -1.0


# No mood needs this much, whatever is authored, so units are sure to be owed some light.
func _ask_for_a_lot() -> void:
	UnitBrightness.minimum_brightness = 220.0
	await _settle()
	assert_float(_unit_mirror.light_fill).override_failure_message(
			"fixture: the board asks for no light, so nothing below is asked").is_greater(0.0)


func test_every_unit_is_given_it_whoever_it_is() -> void:
	var units: Array[Unit] = [_spawn(Vector2i(2, 2)), _spawn(Vector2i(4, 2), ENEMY), _spawn(Vector2i(6, 2))]
	units[2].force_down()
	await _ask_for_a_lot()
	for unit in units:
		assert_float(_filled(_unit_mirror.sprite_for(unit))).is_equal_approx(_unit_mirror.light_fill, 0.0001)


func test_the_planning_stand_ins_are_given_it_too() -> void:
	var unit := _spawn(Vector2i(2, 2))
	await _ask_for_a_lot()
	game.enter_move_mode(unit)
	game.selected_unit = unit
	game.hover_presenter.update_hover_visuals(Vector2i(4, 2))
	await _settle()
	_assert_ghosts_filled(0)
	game._on_left_click(Vector2i(3, 2))
	await _settle()
	_assert_ghosts_filled(unit.get_instance_id())


func _assert_ghosts_filled(stands_for: int) -> void:
	var shown := 0
	for ghost in _unit_mirror.ghosts():
		if ghost.visible and _unit_mirror.ghost_unit_id(ghost) == stands_for:
			shown += 1
			assert_float(_filled(ghost)).override_failure_message(
					"a stand-in for %d is not kept bright" % stands_for).is_equal_approx(_unit_mirror.light_fill, 0.0001)
	assert_int(shown).override_failure_message(
			"no stand-in for %d is on the board, so nothing was asked" % stands_for).is_greater(0)


func test_a_unit_whose_state_ends_keeps_its_light() -> void:
	var unit := _spawn(Vector2i(2, 2))
	await _ask_for_a_lot()
	var sprite := _unit_mirror.sprite_for(unit)
	unit.add_element_state(Elemental.State.WET)
	await _settle()
	assert_float(sprite.status_material().get_shader_parameter("wet")).override_failure_message(
			"fixture: the unit never wore the state").is_equal(1.0)
	unit.remove_element_state(Elemental.State.WET)
	await _settle()
	assert_float(sprite.status_material().get_shader_parameter("wet")).is_equal(0.0)
	assert_float(_filled(sprite)).override_failure_message(
			"the state ended and took the unit's light with it").is_equal_approx(_unit_mirror.light_fill, 0.0001)


# A strike brightens the sky, and the sky is part of the sum: counted, the flash would take light away
# from every unit in the shade of it.
func test_a_strikes_glow_in_the_sky_takes_no_light_from_units() -> void:
	_spawn(Vector2i(2, 2))
	await _ask_for_a_lot()
	var weather := _board.scene.get_node("WeatherMirror") as WeatherMirror
	game.scenario_manager.current_weather = _a_storm_whose_sky_glows()
	weather._process(0.016)
	weather.grade().drive(WeatherLook.for_kind(game.scenario_manager.current_weather), Vector2.ZERO, 1000.0)
	weather._next_strike = INF
	weather._process(0.016)
	_board.scene._keep_units_bright()
	var before := _unit_mirror.light_fill
	var resting := weather.sky.energy_multiplier
	weather._next_strike = weather._clock
	weather._process(0.001)
	assert_float(weather.sky.energy_multiplier).override_failure_message(
			"fixture: the strike put no glow in the sky").is_greater(resting)
	_board.scene._keep_units_bright()
	assert_float(_unit_mirror.light_fill).override_failure_message(
			"a strike moved the light units are given from %s to %s" % [before, _unit_mirror.light_fill]) \
			.is_equal_approx(before, 0.001)


func _a_storm_whose_sky_glows() -> Weather.Kind:
	for kind: Weather.Kind in Weather.Kind.values():
		var look := WeatherLook.for_kind(kind)
		if look != null and look.lightning and look.cloud_glow > 0.0:
			return kind
	assert_bool(false).override_failure_message("fixture: no weather's sky glows at a strike").is_true()
	return Weather.Kind.CLEAR
