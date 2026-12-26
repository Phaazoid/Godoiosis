# The dev window's Load, from everywhere the game can be (#1769): the title screen it used to load behind,
# a level, a campaign, and every surface that refuses it. The real button on the real window over the real
# game, and the title screen is the one the game opens for itself at boot.
#
# Which board gets loaded is whatever Scenarios/ lists first, and nothing is asserted about what it holds:
# only that it is the board standing, in the state a Load inside a level leaves.
#
# Scratch missions and the campaign live in memory and user:// (test_mission_verdict.gd's setup).
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const FIRST := "user://__dev_load_1769_a.tres"
const SECOND := "user://__dev_load_1769_b.tres"
const NOWHERE := "res://Scenarios/missions/__no_such_mission_1769.tres"
const TEST_SAVE_DIR := "user://__test_saves_1769/"

const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)   # walkable=true in the shipped tileset
const ROW_WIDTH := 10
const ZONE_CELLS := 5
const CAP := 2

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController
var header: ScenarioHeader


func before_test() -> void:
	PlayerSettings.reset_for_test()
	ScenarioManager.save_dir = TEST_SAVE_DIR
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await _frames()
	game = _main.get_node("GameContainer/GameView/Game")
	mc = game.mission_controller
	sm = game.scenario_manager
	header = game.dev_overlay.scenario_header
	# A first-launch notice may stand over the title; it is not what these cases are about.
	for card: Node in game.card_layer.get_children():
		if not card is MissionSelectScreen:
			card.queue_free()
	await _frames()


func after_test() -> void:
	await DialogFixtures.end_all_dialog(self)
	for card: Node in game.card_layer.get_children():
		card.queue_free()
	sm.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()
	for path: String in [FIRST, SECOND]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	ScenarioManager.save_dir = ScenarioManager.DEFAULT_SAVE_DIR


# --- Fixture ---------------------------------------------------------------------------

func _frames(count := 3) -> void:
	for i in count:
		await await_idle_frame()


func _card(type: Script) -> Node:
	for child: Node in game.card_layer.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			return child
	return null


# The first board in the dropdown, or "" when none ships: a content precondition, never an assertion.
func _target() -> String:
	header.refresh_dropdown()
	if header.scenario_dropdown.item_count == 0:
		push_warning("no scenarios are shipped, so there is nothing to load")
		return ""
	return header.scenario_dropdown.get_item_text(0)


func _press_load(target: String) -> void:
	header.refresh_dropdown(target)
	(header.get_node("HeaderVbox/ExistingRow/LoadScenarioButton") as Button).pressed.emit()
	await _frames()


# What a Load leaves behind, apart from the board itself.
func _standing() -> Dictionary:
	return {
		"loaded": sm.last_loaded_path, "state": game.game_state, "title": mc.mission_select_is_up(),
		"locked": game._board_locked_for_player(), "deploying": mc.is_deploying(), "begun": mc._battle_begun,
		"over": mc.is_over(), "run": mc.in_campaign(), "weather": sm.current_weather,
		"units": game.units_root.get_child_count(), "status": header.status_label.text,
	}


# A two-mission run at its first loadout screen. False when the shipped rosters cannot carry it.
func _open_run() -> bool:
	var rosters: Array[String] = RosterCatalog.saved_rosters()
	if rosters.is_empty():
		push_warning("no rosters are shipped, so a run cannot be exercised")
		return false
	for path: String in [FIRST, SECOND]:
		sm.clear_board()
		for x in range(ROW_WIDTH):
			game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
		for x in range(ZONE_CELLS):
			game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
		sm.current_roster = rosters[0]
		sm.current_deployment_cap = CAP
		assert_int(ResourceSaver.save(sm.capture_scenario("dev_load_1769", true), path)).is_equal(OK)
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, true), CampaignStep.of(SECOND, false)]
	assert_str(mc.start_run(campaign)).is_empty()
	await _frames()
	if not mc.is_deploying():
		push_warning("the shipped roster stood nobody")
		return false
	return true


func _start_battle() -> bool:
	if not await _open_run():
		return false
	assert_bool(mc.commit_deployment()).is_true()
	await _frames()
	return true


# The press changes nothing and the status line says why, in the controller's words.
func _assert_refused(case: String, target: String) -> void:
	var generation: int = sm.board_generation
	var run := mc.run
	var title := mc.mission_select_is_up()
	var reason := mc.board_swap_block_reason()
	assert_str(reason).override_failure_message("%s: a board may be loaded" % case).is_not_empty()
	await _press_load(target)
	assert_int(sm.board_generation).override_failure_message("%s: the board was replaced" % case).is_equal(generation)
	assert_object(mc.run).override_failure_message("%s: the run was touched" % case).is_same(run)
	assert_bool(mc.mission_select_is_up()).override_failure_message("%s: the title moved" % case).is_equal(title)
	assert_str(header.status_label.text).override_failure_message("%s: refused in silence" % case).is_equal(reason)


# --- The title screen --------------------------------------------------------------------

func test_a_load_from_the_title_shows_the_board_as_a_load_in_a_level_does() -> void:
	var target := _target()
	if target == "":
		return
	assert_bool(mc.mission_select_is_up()).override_failure_message("fixture: the game opened no title").is_true()

	await _press_load(target)

	assert_bool(mc.mission_select_is_up()).override_failure_message("the title still covers the board").is_false()
	assert_str(sm.last_loaded_path).is_equal(ScenarioManager.scenario_path(target))
	assert_bool(mc.is_deploying() or mc._battle_begun).override_failure_message("Load started the mission").is_false()
	var from_title := _standing()
	await _press_load(target)   # and again, from inside the level it left
	assert_dict(_standing()).is_equal(from_title)


func test_a_card_over_the_title_refuses_until_it_closes() -> void:
	var target := _target()
	if target == "":
		return
	SettingsScreen.show_screen(game)
	await _frames()
	await _assert_refused("Settings is open", target)

	(_card(SettingsScreen) as SettingsScreen).closed.emit()
	await _frames()
	await _press_load(target)
	assert_bool(mc.mission_select_is_up()).is_false()
	assert_str(header.status_label.text).override_failure_message("the old refusal is still shown").is_empty()


func test_a_file_that_will_not_load_leaves_the_title_up() -> void:
	assert_str(mc.load_board(NOWHERE)).is_not_empty()
	await _frames()
	assert_bool(mc.mission_select_is_up()).is_true()
	assert_int(game.game_state).is_equal(game.GameState.MENU)


# --- A campaign --------------------------------------------------------------------------

func test_a_load_ends_the_run_from_the_loadout_screen_and_from_a_battle() -> void:
	var target := _target()
	if target == "" or not await _open_run():
		return
	await _press_load(target)
	assert_bool(mc.in_campaign()).override_failure_message("the run is alive behind another board").is_false()
	assert_bool(mc.is_deploying()).is_false()
	assert_object(_card(PreMissionScreen)).override_failure_message("the loadout screen stayed up").is_null()

	if not await _start_battle():
		return
	await _press_load(target)
	assert_bool(mc.in_campaign()).override_failure_message("the run is alive behind another board").is_false()
	assert_str(sm.last_loaded_path).is_equal(ScenarioManager.scenario_path(target))


func test_an_ending_and_the_camp_refuse() -> void:
	var target := _target()
	if target == "" or not await _start_battle():
		return
	assert_str(mc.declare(MissionRules.Outcome.VICTORY)).is_empty()
	await _assert_refused("the banner", target)
	(_card(MissionEndBanner) as MissionEndBanner).chosen.emit(MissionEndBanner.Choice.MISSION_SELECT)
	await _frames()
	await _assert_refused("the results card", target)
	(_card(BetweenMissionsCard) as BetweenMissionsCard).done.emit()
	await _frames()
	assert_bool(mc.at_camp()).override_failure_message("fixture: no camp opened").is_true()
	await _assert_refused("the camp", target)


# --- A card in a level -------------------------------------------------------------------

func test_the_pause_menu_refuses_until_it_closes() -> void:
	var target := _target()
	if target == "" or not await _start_battle():
		return
	game._open_pause_menu()
	await _frames()
	assert_object(_card(PauseMenu)).is_not_null()   # setup
	await _assert_refused("the pause menu", target)
	(_card(PauseMenu) as PauseMenu).chosen.emit(PauseMenu.Choice.RESUME)
	await _frames()
	await _press_load(target)
	assert_str(sm.last_loaded_path).is_equal(ScenarioManager.scenario_path(target))
