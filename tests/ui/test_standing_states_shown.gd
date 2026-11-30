extends GdUnitTestSuite

# A STATE HELD ONLY WHILE STANDING SOMEWHERE IS LISTED WITH THE REST (#1319 slice 8). Smoke's Smoked is
# stored nowhere (GasRules.while_standing), so a panel reading unit.element_states could not see it:
# the hover card and the inspect panel's states bar now ask GasRules.states_of, the 3D row's own list.
#
# The gas and its level come from the rules files, never a literal: which gas blinds, and from how
# thick, is authored. Icons are COUNTED against the same panel on clear air, never against a number.

const MAIN_SCENE := "res://Scenes/Main.tscn"

var _main: Node
var game: Node2D


func before_test() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	game.spawn_sandbox()
	game.game_state = game.GameState.IDLE
	await await_idle_frame()


func after_test() -> void:
	get_tree().root.remove_child(_main)
	_main.free()


func test_a_standing_state_is_listed_once_and_only_with_a_board() -> void:
	var kind := _standing_kind()
	if kind < 0:
		return
	var state := GasRules.for_kind(kind).state
	var unit := _live_units()[0]
	_fill(unit.movement.cell, kind)

	assert_bool(GasRules.states_of(unit, game._board()).has(state)).override_failure_message(
		"standing in the gas did not list its state").is_true()
	assert_bool(GasRules.states_of(unit, null).has(state)).override_failure_message(
		"a state stored nowhere was listed with no board to ask").is_false()

	unit.add_element_state(state)
	assert_int(GasRules.states_of(unit, game._board()).count(state)).override_failure_message(
		"a state both held and stood in was listed twice").is_equal(1)


func test_the_inspect_bar_shows_a_state_the_unit_stands_in() -> void:
	var kind := _standing_kind()
	if kind < 0:
		return
	var unit := _live_units()[0]
	var panel: UnitInfoPanelControl = game.unit_info_panel
	panel.set_unit(unit, true, game._board())
	var clear := await _icons(panel.states_bar)
	panel.clear()

	_fill(unit.movement.cell, kind)
	panel.set_unit(unit, true, game._board())
	assert_int(await _icons(panel.states_bar)).override_failure_message(
		"the inspect bar drew no icon for the state the unit stands in").is_equal(clear + 1)


# The real walk, with the panel OPEN: arrival is the only thing that tells the bar its unit moved.
func test_walking_into_the_gas_and_out_moves_the_open_bar() -> void:
	var kind := _standing_kind()
	if kind < 0:
		return
	var pair := _movable_unit_and_destination()
	assert_bool(pair.size() == 2).override_failure_message(
		"no spawned unit could be ordered anywhere, so a walk proves nothing").is_true()
	var unit: Unit = pair[0]
	var home: Vector2i = unit.movement.cell
	var destination: Vector2i = pair[1]
	_fill(destination, kind)

	var panel: UnitInfoPanelControl = game.unit_info_panel
	panel.set_unit(unit, true, game._board())
	var clear := await _icons(panel.states_bar)

	await _walk(unit, destination)
	assert_int(await _icons(panel.states_bar)).override_failure_message(
		"the open bar kept its icons from before the walk into the gas").is_equal(clear + 1)

	await _walk(unit, home)
	assert_int(await _icons(panel.states_bar)).override_failure_message(
		"the open bar kept the gas's icon after the walk out of it").is_equal(clear)


func test_the_hover_card_shows_a_state_the_unit_stands_in() -> void:
	var kind := _standing_kind()
	if kind < 0:
		return
	var unit := _live_units()[0]
	var row: Control = game.hover_info_panel.hover_gridcontainer.states_row
	game.show_unit_card(unit)
	var clear := await _icons(row)
	game.hover_info_panel.clear()

	_fill(unit.movement.cell, kind)
	game.show_unit_card(unit)
	assert_int(await _icons(row)).override_failure_message(
		"the hover card drew no icon for the state the unit stands in").is_equal(clear + 1)


# A pass hides both panels and shows them again. Gas a pass laid under the unit shown must be on the
# card when it comes back: nothing else redraws it, and re-inspecting the same unit is skipped.
func test_the_inspect_bar_is_read_again_when_it_returns_from_a_pass() -> void:
	var kind := _standing_kind()
	if kind < 0:
		return
	var unit := _live_units()[0]
	var panel: UnitInfoPanelControl = game.unit_info_panel
	panel.set_unit(unit, true, game._board())
	var clear := await _icons(panel.states_bar)

	game.set_hud_hidden_for_playback(true)
	_fill(unit.movement.cell, kind)
	game.set_hud_hidden_for_playback(false)
	assert_int(await _icons(panel.states_bar)).override_failure_message(
		"the inspect bar came back from the pass with its old icons").is_equal(clear + 1)


func test_the_hover_card_is_read_again_when_it_returns_from_a_pass() -> void:
	var kind := _standing_kind()
	if kind < 0:
		return
	var unit := _live_units()[0]
	var row: Control = game.hover_info_panel.hover_gridcontainer.states_row
	game.show_unit_card(unit)
	var clear := await _icons(row)

	game.set_hud_hidden_for_playback(true)
	_fill(unit.movement.cell, kind)
	game.set_hud_hidden_for_playback(false)
	assert_int(await _icons(row)).override_failure_message(
		"the hover card came back from the pass with its old icons").is_equal(clear + 1)


# --- helpers -------------------------------------------------------------------------------

# A gas whose rules give a state while standing in it, or -1 with the reason said.
func _standing_kind() -> int:
	for kind: Gas.Kind in Gas.Kind.values():
		var rules := GasRules.for_kind(kind)
		if rules != null and rules.while_standing and rules.state != Elemental.State.NONE:
			return kind
	assert_bool(false).override_failure_message(
		"no gas gives a state while standing in it, so there is nothing to show").is_true()
	return -1


func _fill(cell: Vector2i, kind: int) -> void:
	game.gas_field.set_level(cell, kind, GasRules.for_kind(kind).state_from)


# queue_free() is deferred, so count after a frame, skipping what is on its way out.
func _icons(row: Node) -> int:
	await get_tree().process_frame
	var count := 0
	for child in row.get_children():
		if not child.is_queued_for_deletion():
			count += 1
	return count


func _live_units() -> Array[Unit]:
	var live: Array[Unit] = []
	for child in game.units_root.get_children():
		var unit := child as Unit
		if unit != null:
			live.append(unit)
	return live


func _movable_unit_and_destination() -> Array:
	for unit in _live_units():
		var reach: Dictionary = game.compute_move_range(unit)
		var cells: Array[Vector2i] = game.get_move_range(reach, unit)
		if not cells.is_empty():
			return [unit, cells[0]]
	return []


func _walk(unit: Unit, destination: Vector2i) -> void:
	unit.movement.move_speed = 4000
	unit.movement.move_along_path([unit.movement.cell, destination] as Array[Vector2i])
	await unit.movement.movement_finished
