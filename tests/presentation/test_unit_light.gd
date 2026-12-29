# The light aimed at units alone (#1758): UnitLight in Battle3D.tscn, the signal a unit's shader tops itself
# up on. It has to say so (negative), reach units and nothing else, and come round after the sun and an
# aurora but before a strike's own light.
#
# The order here is the order UnitLight PUTS the lights in. That the engine then hands them over that way
# is measured in a window by tools/unit_brightness/ (`only=order`): the dummy renderer lights nothing.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"

var _board := SharedBoard.new(SCENE_PATH)
var _light: UnitLight


func before() -> void:
	await _board.open(self)


func before_test() -> void:
	await _board.reset(self)
	_light = _board.scene.get_node("CameraRig/UnitLight") as UnitLight


func after_test() -> void:
	await _board.check(self)


func after() -> void:
	_board.close()


func test_it_reaches_units_and_nothing_else_on_the_board() -> void:
	assert_int(_light.light_cull_mask).override_failure_message(
			"the unit light reaches layers %d, not the units' own" % _light.light_cull_mask) \
			.is_equal(BoardOverlays.UNIT_RENDER_LAYER)
	var sprite: UnitSprite3D = auto_free(UnitSprite3D.new())
	assert_int(sprite.layers & _light.light_cull_mask).override_failure_message(
			"a unit's sprite is on no layer the unit light reaches").is_not_equal(0)


func test_it_casts_no_shadow_and_stays_out_of_the_fog_and_the_sky() -> void:
	assert_bool(_light.shadow_enabled).is_false()
	assert_float(_light.light_specular).is_equal(0.0)
	assert_float(_light.light_volumetric_fog_energy).is_equal(0.0)
	assert_int(_light.sky_mode).is_equal(DirectionalLight3D.SKY_MODE_LIGHT_ONLY)


func test_it_is_the_one_light_a_unit_reads_as_the_signal() -> void:
	assert_bool(_light.light_negative and _light.visible).override_failure_message(
			"the unit light is hidden or not negative, so no unit is ever topped up").is_true()
	assert_float(_light.light_energy).is_greater(0.0)
	var others := 0
	for node in _board.scene.find_children("*", "Light3D", true, false):
		if node != _light:
			others += 1
			assert_bool((node as Light3D).light_negative).override_failure_message(
					"%s is negative too, so units would top up on it" % node.get_path()).is_false()
	assert_int(others).override_failure_message("fixture: the board has no other light").is_greater(0)


func test_an_aurora_that_joins_late_is_still_counted_and_a_strike_still_adds() -> void:
	var weather := _board.scene.get_node("WeatherMirror") as WeatherMirror
	_assert_order(weather, "as the board opens")
	_board.game.scenario_manager.current_weather = Weather.Kind.AETHERIC_STORM
	await await_idle_frame()
	_assert_order(weather, "with an aurora switched on")
	var aurora := weather.aurora()._light
	var home := aurora.get_parent()
	home.remove_child(aurora)
	home.add_child(aurora)
	_assert_order(weather, "with an aurora's light joining last of all")
	var other: DirectionalLight3D = auto_free(DirectionalLight3D.new())
	_board.scene.add_child(other)
	assert_array(_light.after).override_failure_message(
			"a light that joined late comes after the unit light, so it lights units twice").not_contains([other])
	_board.scene.remove_child(other)


func _assert_order(weather: WeatherMirror, when: String) -> void:
	assert_array(_light.after).override_failure_message(
			"%s, a strike's side light comes before the unit light, so the top-up swallows it" % when) \
			.contains([weather._side])
	assert_array(_light.after).override_failure_message(
			"%s, the aurora comes after the unit light, so it lights units twice" % when) \
			.not_contains([weather.aurora()._light])
