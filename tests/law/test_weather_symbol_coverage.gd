# Every weather has a symbol and a strength (#1690). Weather.STRENGTH is a table beside the enum, so a
# new Weather.Kind added without its row would draw with no marks and pass every other test; and a
# kind whose look names a fall with no icon would break the symbol. This is where both red instead.
extends GdUnitTestSuite


func test_every_kind_but_clear_has_a_strength_of_one_to_three() -> void:
	for kind: Weather.Kind in Weather.Kind.values():
		if kind == Weather.Kind.CLEAR:
			assert_bool(Weather.STRENGTH.has(kind)).override_failure_message(
				"CLEAR has a strength, but it is no weather to weigh").is_false()
			continue
		assert_bool(Weather.STRENGTH.has(kind)).override_failure_message(
			"Weather.Kind.%s has no row in Weather.STRENGTH" % Weather.name_of(kind)).is_true()
		assert_int(int(Weather.STRENGTH.get(kind, 0))).is_between(1, 3)


func test_every_kind_has_an_icon_and_one_mark_per_strength() -> void:
	for kind: Weather.Kind in Weather.Kind.values():
		assert_object(WeatherSymbol.icon_of(kind)).override_failure_message(
			"Weather.Kind.%s has no icon" % Weather.name_of(kind)).is_not_null()
		var symbol := WeatherSymbol.make(kind)
		var marks := symbol.get_child(1).get_child_count()
		assert_int(marks).override_failure_message("%s draws %d marks" % [Weather.name_of(kind), marks]) \
				.is_equal(int(Weather.STRENGTH.get(kind, 0)))
		assert_str(symbol.tooltip_text).is_equal(Weather.display_name(kind))
		symbol.free()


func test_every_fall_a_look_can_name_has_an_icon() -> void:
	for fall: WeatherLook.Fall in WeatherLook.Fall.values():
		assert_bool(WeatherSymbol.FALL_ICONS.has(fall)).override_failure_message(
			"WeatherLook.Fall.%s has no icon" % WeatherLook.Fall.keys()[fall]).is_true()
