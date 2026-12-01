# THE STRIP'S KEY HINTS (#1319 slice 10) -- that the ranges key and the gas key are named on the
# board, in the registry's own key and words, and only while pressing one would show something.
#
# Booted on the real Battle3D scene, because the gas hint's answer is WIRED from there
# (battle3d hands the panel GasMirror.floor_available): a case that set the answer by hand would
# pass against a build with the wire missing. Every state is reached the real way: a unit spawned,
# gas laid through the store, the view switched on the scene.
#
# No case asserts what a mission contains: each clears the board and builds its own.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")
const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const PROLOG := "res://Scenarios/missions/Prolog.tres"

var _board := SharedBoard.new(SCENE_PATH, PROLOG)
var _scene: Node3D
var game: Node2D


func before() -> void:
	await _board.open(self)


func before_test() -> void:
	await _board.reset(self)
	_scene = _board.scene
	game = _board.scene.game
	game.scenario_manager.clear_board()
	await _settle()


func after_test() -> void:
	await _board.check(self)


func after() -> void:
	_board.close()


func _settle() -> void:
	for i in 3:
		await get_tree().process_frame


func _panel() -> MissionStatusPanel:
	return game.mission_status_panel


func _ranges() -> Label:
	return _panel().key_hint(MissionStatusPanel.RANGES_ACTION)


func _gas() -> Label:
	return _panel().key_hint(MissionStatusPanel.GAS_ACTION)


# The first cell of the board the game will stand an enemy on.
func _spawn_enemy() -> Unit:
	for cell: Vector2i in game.grid.get_used_cells():
		if game.can_spawn_at(cell):
			var unit: Unit = game.spawn_unit(H.make_unit_data({}, Team.Faction.ENEMY), cell)
			if unit != null:
				return unit
	return null


func _lay_gas() -> bool:
	for cell: Vector2i in game.grid.get_used_cells():
		game.gas_field.set_level(cell, Gas.Kind.SMOKE, Gas.Level.THICK)
		if not game.gas_field.is_empty():
			return true
	return false


func _rect_of(control: Control) -> Rect2:
	return Rect2(control.global_position, control.size)


func _strip() -> Array[Control]:
	var out: Array[Control] = [_panel().get_node("VersionLabel"), _panel().get_node("ReportHint")]
	for hint: Label in [_gas(), _ranges()]:
		if hint.visible:
			out.append(hint)
	return out


func _assert_strip_is_clear(when: String) -> void:
	var strip := _strip()
	for i in strip.size():
		for j in range(i + 1, strip.size()):
			var a := _rect_of(strip[i])
			var b := _rect_of(strip[j])
			assert_bool(a.intersects(b)).override_failure_message(
				"%s: %s %s overlaps %s %s" % [when, strip[i].name, a, strip[j].name, b]).is_false()


func test_each_hint_names_its_key_and_words_from_the_registry() -> void:
	for action: String in MissionStatusPanel.HINT_ACTIONS:
		var hint := _panel().key_hint(action)
		assert_object(hint).override_failure_message("no hint was built for %s" % action).is_not_null()
		var key := Controls.key_for_action(action)
		var words := Controls.label_for_action(action)
		assert_str(key).override_failure_message("the registry documents no key for %s" % action).is_not_empty()
		assert_str(words).override_failure_message("the registry has no words for %s" % action).is_not_empty()
		assert_str(hint.text).contains(key)
		assert_str(hint.text).contains(words)


func test_a_hint_is_a_sign_and_catches_its_own_click() -> void:
	for action: String in MissionStatusPanel.HINT_ACTIONS:
		var node: Node = _panel().key_hint(action)
		assert_bool(node is BaseButton).is_false()
		assert_int((node as Control).mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)


func test_the_ranges_hint_shows_only_while_an_enemy_stands_on_the_board() -> void:
	assert_bool(_ranges().visible).override_failure_message(
		"the ranges hint is up on a board with nobody on it").is_false()

	var enemy := _spawn_enemy()
	assert_object(enemy).override_failure_message("fixture: no cell took an enemy").is_not_null()
	await _settle()
	assert_bool(_ranges().visible).override_failure_message(
		"an enemy stands on the board and the ranges key is not named").is_true()

	game.scenario_manager.clear_board()
	await _settle()
	assert_bool(_ranges().visible).override_failure_message(
		"the ranges hint outlived the last enemy").is_false()


func test_the_gas_hint_shows_only_with_gas_in_the_3d_view() -> void:
	assert_bool(_gas().visible).override_failure_message(
		"the gas hint is up on a board with no gas").is_false()

	assert_bool(_lay_gas()).override_failure_message("fixture: no cell took gas").is_true()
	await _settle()
	assert_bool(_gas().visible).override_failure_message(
		"gas lies on the board in the 3D view and the gas key is not named").is_true()

	var was: int = _scene.view
	_scene.view = _scene.View.FLAT_2D
	await _settle()
	var up_in_flat: bool = _gas().visible
	_scene.view = was
	await _settle()
	assert_bool(up_in_flat).override_failure_message(
		"the gas hint is up in the flat view, where the key shows nothing").is_false()
	assert_bool(_gas().visible).is_true()

	game.gas_field.clear()
	await _settle()
	assert_bool(_gas().visible).override_failure_message("the gas hint outlived the gas").is_false()


func test_the_strip_overlaps_nothing_in_any_combination() -> void:
	var sign_before := _rect_of(_panel().get_node("ReportHint"))
	_assert_strip_is_clear("neither hint")

	assert_bool(_lay_gas()).override_failure_message("fixture: no cell took gas").is_true()
	await _settle()
	_assert_strip_is_clear("the gas hint alone")

	assert_object(_spawn_enemy()).override_failure_message("fixture: no cell took an enemy").is_not_null()
	await _settle()
	assert_int(_strip().size()).override_failure_message("fixture: both hints should be up").is_equal(4)
	_assert_strip_is_clear("both hints")
	# The strip's other neighbour: the queue dock begins below the band, wherever the row ends.
	var dock := _rect_of(game.squad_action_queue_control.get_node("BackgroundPanel"))
	for hint: Label in [_gas(), _ranges()]:
		assert_bool(_rect_of(hint).intersects(dock)).override_failure_message(
			"%s %s overlaps the action-queue dock %s" % [hint.name, _rect_of(hint), dock]).is_false()
	# Left of the sign, nearest first: the gas hint, then the ranges hint.
	assert_float(_rect_of(_gas()).end.x).is_less_equal(sign_before.position.x)
	assert_float(_rect_of(_ranges()).end.x).is_less_equal(_rect_of(_gas()).position.x)

	game.gas_field.clear()
	await _settle()
	_assert_strip_is_clear("the ranges hint alone")
	assert_float(_rect_of(_ranges()).end.x).is_less_equal(sign_before.position.x)

	assert_bool(_rect_of(_panel().get_node("ReportHint")) == sign_before).override_failure_message(
		"the report sign moved when a hint came or went").is_true()
