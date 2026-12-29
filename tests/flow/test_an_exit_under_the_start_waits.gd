# An exit painted under the start tiles waits for turn 1 (#1130). While units are being placed, an
# EXTRACTION zone with every cell inside a DEPLOYMENT zone is on MissionController.hidden_zone_names;
# it draws once turn 1 starts, when the start tiles stop. One cell elsewhere and it draws throughout,
# and a dev editing the board (nothing being placed, no turn begun) sees both.
#
# Read off OverlayManager.drawn_zones, the store both views draw from, rather than the name list alone:
# the load drew the zones BEFORE the phase opened, so the list can be right while the board is stale.
#
# The board is built in memory; the one shipped file it leans on is a roster, a precondition only.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const SCRATCH := "user://__exit_under_the_start_1130.tres"
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)   # walkable=true in the shipped tileset
const WIDTH := 10
const START := "landing"
const EXIT := "way out"
const START_CELLS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
const SHARED_CELL := Vector2i(0, 0)

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController


func before_test() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	mc = game.mission_controller
	sm = game.scenario_manager
	mc._close_mission_select()
	sm.clear_board()
	game.game_state = game.GameState.IDLE
	await await_idle_frame()


func after_test() -> void:
	await DialogFixtures.end_all_dialog(self)
	sm.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()
	if FileAccess.file_exists(SCRATCH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH))


# A board whose player force is a shipped roster's, starting on START_CELLS and leaving by `exit_cells`.
# "" when nothing shipped can fill it, so a caller skips rather than asserting about content.
func _author(exit_cells: Array[Vector2i]) -> String:
	var rosters: Array[String] = RosterCatalog.saved_rosters()
	if rosters.is_empty():
		push_warning("no rosters are shipped, so the phase cannot be exercised")
		return ""
	for x in range(WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	for cell in START_CELLS:
		game.zone_manager.paint_cell(START, ZoneManager.Kind.DEPLOYMENT, cell)
	for cell in exit_cells:
		game.zone_manager.paint_cell(EXIT, ZoneManager.Kind.EXTRACTION, cell)
	sm.current_roster = rosters[0]
	sm.current_deployment_cap = 1
	assert_int(ResourceSaver.save(sm.capture_scenario("exit_1130", true), SCRATCH)).is_equal(OK)
	return SCRATCH


func _place(exit_cells: Array[Vector2i]) -> bool:
	var path := _author(exit_cells)
	if path == "":
		return false
	mc.begin_mission(path)
	await await_idle_frame()
	assert_bool(mc.is_deploying()).override_failure_message(
			"precondition: the mission did not stop for placement").is_true()
	return true


func _drawn() -> Array[String]:
	var names: Array[String] = []
	for zone: Dictionary in game.overlay_manager.drawn_zones:
		names.append(zone["name"])
	return names


# Every zone name the tile card for `cell` would print.
func _carded(cell: Vector2i) -> Array[String]:
	var names: Array[String] = []
	for section: TileReadout.Section in TileReadout._zone_sections(game, cell):
		for zone_name: String in game.zone_manager.zone_names():
			if section.rows.any(func(row: TileReadout.Row) -> bool: return row.text == zone_name):
				names.append(zone_name)
	return names


func test_an_exit_under_the_start_waits_for_turn_one() -> void:
	if not await _place([Vector2i(0, 0), Vector2i(1, 0)]):
		return
	assert_array(_drawn()).override_failure_message(
			"while placing, the board should draw the start tiles alone").contains_exactly([START])
	assert_array(_carded(SHARED_CELL)).override_failure_message(
			"while placing, the tile card should name the start tiles alone").contains_exactly([START])

	assert_bool(mc.commit_deployment()).is_true()
	await await_idle_frame()

	assert_array(_drawn()).override_failure_message(
			"on turn 1 the board should draw the exit alone").contains_exactly([EXIT])
	assert_array(_carded(SHARED_CELL)).override_failure_message(
			"on turn 1 the tile card should name the exit alone").contains_exactly([EXIT])


func test_an_exit_with_one_cell_elsewhere_draws_while_placing() -> void:
	if not await _place([Vector2i(0, 0), Vector2i(WIDTH - 1, 0)]):
		return
	assert_array(_drawn()).contains_exactly_in_any_order([START, EXIT])
	assert_array(_carded(SHARED_CELL)).contains_exactly_in_any_order([START, EXIT])


# Two start zones side by side cover an exit laid across both: the question is about the tiles.
func test_two_start_zones_cover_an_exit_between_them() -> void:
	var beside := Vector2i(START_CELLS.size(), 0)
	game.zone_manager.paint_cell("second landing", ZoneManager.Kind.DEPLOYMENT, beside)
	if not await _place([START_CELLS[-1], beside]):
		return
	assert_array(_drawn()).contains_exactly_in_any_order([START, "second landing"])


func test_a_board_being_edited_draws_both() -> void:
	var path := _author([Vector2i(0, 0), Vector2i(1, 0)])
	if path == "":
		return
	sm.load_scenario(path)   # the dev window's Load: no mission, so nothing is being placed
	await await_idle_frame()
	assert_bool(mc.is_deploying()).is_false()
	assert_array(_drawn()).contains_exactly_in_any_order([START, EXIT])


# The dev window's Win and Lose leave placement without starting a turn, so _begin_turn's redraw never
# comes. Driven through _leave_phase alone: the ending behind it would tidy up regardless.
func test_leaving_placement_without_a_turn_redraws_too() -> void:
	if not await _place([Vector2i(0, 0)]):
		return
	mc._leave_phase()
	var expected: Array[String] = game.zone_manager.zone_names()
	for zone_name: String in mc.hidden_zone_names():
		expected.erase(zone_name)
	assert_array(expected).override_failure_message("precondition: nothing changed on the way out").contains([EXIT])
	assert_array(_drawn()).override_failure_message(
			"the board still draws what placing drew").contains_exactly_in_any_order(expected)
