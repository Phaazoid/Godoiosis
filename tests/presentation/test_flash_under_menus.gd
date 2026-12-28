# A storm's flash stays off every menu and card (#1780). The white-out rect draws over the whole window,
# and the board is left standing behind the title, so a strike lit the main menu.
#
# Driven through the real doors (the pause card, a win, the results card, the camp) and through
# battle3d._process, the frame path. Every case first sees a strike reach the screen over the bare board,
# or a flash that never draws would pass it. The missions are authored in memory and saved to user://.
extends GdUnitTestSuite

const SCENE: PackedScene = preload("res://Scenes/Battle3D/Battle3D.tscn")
const H := preload("res://tests/support/squad_fixtures.gd")
const FIRST := "user://__flash_1780_a.tres"
const SECOND := "user://__flash_1780_b.tres"
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const ROW_WIDTH := 10
const ZONE_CELLS := 5

var _scene: Node3D
var game: Node2D
var mc: MissionController


func before_test() -> void:
	PlayerSettings.reset_for_test()
	_scene = SCENE.instantiate() as Node3D
	_scene.auto_play = false
	get_tree().root.add_child(_scene)
	await _frames(2)   # game._ready defers the title screen by a frame
	game = _scene.game
	mc = game.mission_controller
	mc._close_mission_select()
	game.game_state = game.GameState.IDLE


func after_test() -> void:
	BoardSpace.clear_staging()
	for card: Node in get_tree().get_nodes_in_group(ModalLock.GROUP):
		card.free()
	await _frames(1)
	await DialogFixtures.end_all_dialog(self)
	game.scenario_manager.clear_board()
	await _frames(1)
	get_tree().root.remove_child(_scene)
	_scene.free()
	for path: String in [FIRST, SECOND]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# ModalLock freezes the game subtree, so count frames rather than wait on a pausable timer.
func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


# A storm board with one foe; with a roster, a landing zone too, so the loadout page opens on it.
func _author(path: String, roster := "") -> void:
	var sm: ScenarioManager = game.scenario_manager
	sm.clear_board()
	for x in range(ROW_WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	assert_object(game.spawn_unit(H.make_unit_data({}, Team.Faction.ENEMY), Vector2i(ROW_WIDTH - 1, 0))).is_not_null()
	if roster == "":
		assert_object(game.spawn_unit(H.make_unit_data({}, Team.Faction.PLAYER), Vector2i(1, 0))).is_not_null()
	else:
		for x in range(ZONE_CELLS):
			game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
		sm.current_roster = roster
		sm.current_deployment_cap = 3
	sm.current_weather = Weather.Kind.THUNDERSTORM
	var scenario := sm.capture_scenario("flash_1780", true)
	scenario.ai_factions.clear()   # hotseat: the enemy's turn waits rather than playing out
	assert_int(ResourceSaver.save(scenario, path)).is_equal(OK)


# One real strike, and what an ordinary frame then puts on the screen.
func _struck() -> float:
	var mirror: WeatherMirror = _scene._weather
	mirror._process(0.016)
	mirror._next_strike = mirror._clock
	mirror._process(0.016)
	assert_float(mirror.flash_level()).override_failure_message(
			"fixture: the storm did not strike, so nothing here is tested").is_greater(0.0)
	_scene._process(0.0)
	var rect: ColorRect = _scene._whiteout
	return rect.color.a if rect != null and rect.visible else 0.0


func _assert_lit(where: String) -> void:
	assert_float(_struck()).override_failure_message("a strike drew no flash over %s" % where).is_greater(0.0)


func _assert_dark(where: String) -> void:
	assert_float(_struck()).override_failure_message("a strike flashed over %s" % where).is_equal(0.0)


func _card(type: Script) -> Node:
	for child: Node in game.card_layer.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			return child
	return null


func test_no_flash_over_the_pause_card_or_the_title_it_returns_to() -> void:
	_author(FIRST)
	mc.begin_mission(FIRST)
	await _frames(2)
	_assert_lit("the battle")
	game._open_pause_menu()
	await _frames(4)
	var pause: PauseMenu = _card(PauseMenu)
	assert_object(pause).override_failure_message("fixture: no pause card").is_not_null()
	_assert_dark("the pause card")
	pause.chosen.emit(PauseMenu.Choice.TITLE)
	await _frames(4)
	assert_bool(mc.mission_select_is_up()).override_failure_message("fixture: no title screen").is_true()
	_assert_dark("the title")


# The camp opens with the state at rest, so it is a card and nothing else that covers the board there.
func test_no_flash_over_the_loadout_the_ending_or_the_camp() -> void:
	var rosters: Array[String] = RosterCatalog.saved_rosters()
	if rosters.is_empty():
		push_warning("no rosters are shipped, so a run cannot be exercised")
		return
	_author(FIRST, rosters[0])
	_author(SECOND, rosters[0])
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, true), CampaignStep.of(SECOND)]
	assert_str(mc.start_run(campaign, "FlashTest")).is_equal("")
	await _frames(2)
	assert_bool(mc.deployment_menu_is_up()).override_failure_message("fixture: no loadout page").is_true()
	_assert_dark("the loadout page")
	mc.toggle_deployment_menu()
	_assert_lit("the board preview")
	assert_bool(mc.commit_deployment()).is_true()
	await _frames(2)

	assert_str(mc.declare(MissionRules.Outcome.VICTORY)).is_equal("")
	await _frames(4)
	var banner: MissionEndBanner = _card(MissionEndBanner)
	assert_object(banner).override_failure_message("fixture: no ending card").is_not_null()
	_assert_dark("the ending card")
	banner.chosen.emit(MissionEndBanner.Choice.MISSION_SELECT)
	await _frames(4)
	var results: BetweenMissionsCard = _card(BetweenMissionsCard)
	assert_object(results).override_failure_message("fixture: no results card").is_not_null()
	_assert_dark("the results card")
	results.done.emit()
	await _frames(4)
	assert_bool(mc.at_camp()).override_failure_message("fixture: no camp").is_true()
	_assert_dark("the camp")
	(_card(HubCard) as HubCard).roster_button.pressed.emit()
	await _frames(2)
	assert_object(_card(CampRosterScreen)).override_failure_message("fixture: no camp roster").is_not_null()
	_assert_dark("the camp's roster")


# The other flash a board throws shares the rect, so it shares the rule.
func test_no_shock_flash_over_a_menu() -> void:
	_author(FIRST)
	mc.begin_mission(FIRST)
	game.scenario_manager.current_weather = Weather.Kind.CLEAR
	await _frames(2)
	var arc: ArcLightning = _scene._arc
	arc._flash_at = 0.0
	arc._elapsed = 0.0
	assert_float(arc.flash_level()).override_failure_message("fixture: the shock did not flash").is_greater(0.0)
	_scene._process(0.0)
	assert_bool(_scene._whiteout != null and _scene._whiteout.visible).override_failure_message(
			"a shock drew no flash over the battle").is_true()
	mc.open_mission_select()
	arc._flash_at = 0.0
	arc._elapsed = 0.0
	_scene._process(0.0)
	assert_bool(_scene._whiteout.visible).override_failure_message("a shock flashed over the title").is_false()


# The tear-out's white-out hides a swap, so nothing may cut it off half way.
func test_the_tear_outs_white_out_is_not_gated() -> void:
	mc.open_mission_select()
	_scene._transition_flash = 1.0
	_scene._push_whiteout()
	assert_bool(_scene._whiteout != null and _scene._whiteout.visible).override_failure_message(
			"a menu cut the tear-out's white-out").is_true()
