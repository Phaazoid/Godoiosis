# The dev window's Win mission and Lose mission (#1753), on the real game scene: a verdict from a battle
# and from the loadout screen, through the real ending (banner, results, camp, next mission), and every
# case that refuses one.
#
# Two things here are easy to get wrong and invisible afterwards. From the loadout screen nothing may
# start a TURN: its hand-off beat outlives the banner's arrival and then unlocks the finished board. A
# headless beat is instant, so game_state alone cannot see that here; "no turn began" is what is asserted.
# And the mission log must OPEN there, or the results card reads the mission before this one.
#
# Scratch missions and the campaign live in memory and user://, never in Scenarios/ or
# Resources/Campaigns/ (test_campaign_boundary.gd's setup, for its reasons).
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const FIRST := "user://__verdict_1753_a.tres"
const SECOND := "user://__verdict_1753_b.tres"
const TEST_SAVE_DIR := "user://__test_saves_1753/"

const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)   # walkable=true in the shipped tileset
const ROW_WIDTH := 10
const ZONE_CELLS := 6
const CAP := 2
const SPARE_CELL := Vector2i(ZONE_CELLS - 1, 0)   # in the zone, past anything the draw fills
const FOE_CELL := Vector2i(ROW_WIDTH - 1, 0)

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
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	mc = game.mission_controller
	sm = game.scenario_manager
	header = game.dev_overlay.scenario_header
	mc._close_mission_select()
	sm.clear_board()
	game.game_state = game.GameState.IDLE
	await await_idle_frame()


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

func _author(roster: String, path: String) -> void:
	sm.clear_board()
	for x in range(ROW_WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	for x in range(ZONE_CELLS):
		game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
	sm.current_roster = roster
	sm.current_deployment_cap = CAP
	assert_int(ResourceSaver.save(sm.capture_scenario("verdict_1753", true), path)).is_equal(OK)


# Mission 1's loadout screen, in a two-mission run. False when the shipped roster cannot carry the case:
# a content precondition, never an assertion (the content razor).
func _open_run(hub := false) -> bool:
	var rosters: Array[String] = RosterCatalog.saved_rosters()
	if rosters.is_empty():
		push_warning("no rosters are shipped, so a run cannot be exercised")
		return false
	_author(rosters[0], FIRST)
	_author(rosters[0], SECOND)
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, hub), CampaignStep.of(SECOND, false)]
	mc.start_run(campaign)
	await _frames()
	if not mc.is_deploying() or _standing().size() < CAP:
		push_warning("the shipped roster stood fewer than %d units" % CAP)
		return false
	return true


func _start_battle(hub := false) -> bool:
	if not await _open_run(hub):
		return false
	assert_bool(mc.commit_deployment()).is_true()
	await _frames()
	return true


func _frames(count := 3) -> void:
	for i in count:
		await await_idle_frame()


func _standing() -> Array[Unit]:
	var units: Array[Unit] = []
	for unit: Unit in mc.roster_units():
		if is_instance_valid(unit) and game.is_deployed(unit):
			units.append(unit)
	return units


func _named(unit_name: String) -> Unit:
	for unit: Unit in mc.roster_units():
		if is_instance_valid(unit) and unit.get_unit_name() == unit_name:
			return unit
	return null


func _card(type: Script) -> Node:
	for child: Node in game.card_layer.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			return child
	return null


func _banner() -> MissionEndBanner:
	return _card(MissionEndBanner) as MissionEndBanner


# Press the real button, as the dev does: greyed is refused here, since emitting would walk past it.
func _press(button: Button) -> void:
	header.refresh_verdict_buttons()
	assert_bool(button.disabled).override_failure_message(
		"%s is greyed: %s" % [button.text, button.tooltip_text]).is_false()
	button.pressed.emit()
	await _frames()


# The banner's Continue and the results card's button; what follows (camp or mission) is left up.
func _continue() -> void:
	_banner().chosen.emit(MissionEndBanner.Choice.MISSION_SELECT)
	await _frames()
	var card := _card(BetweenMissionsCard) as BetweenMissionsCard
	assert_object(card).override_failure_message("Continue opened no results card").is_not_null()
	card.done.emit()
	await _frames()


func _mission_end() -> Dictionary:
	for line: Dictionary in game.mission_log.events():
		if line.get("event") == "mission_end":
			return line
	return {}


# The act and both buttons refuse, for the one reason the controller gives, and nothing ends.
func _assert_refused(case: String) -> void:
	var before: MissionRules.Outcome = mc.outcome
	var reason := mc.verdict_block_reason()
	assert_str(reason).override_failure_message("%s: a verdict is allowed" % case).is_not_empty()
	header.refresh_verdict_buttons()
	for button: Button in [header.win_button, header.lose_button]:
		assert_bool(button.disabled).override_failure_message("%s: %s is not greyed" % [case, button.text]).is_true()
		assert_str(button.tooltip_text).is_equal(reason)
	for verdict: MissionRules.Outcome in [MissionRules.Outcome.VICTORY, MissionRules.Outcome.DEFEAT]:
		assert_str(mc.declare(verdict)).override_failure_message("%s: declare went ahead" % case).is_equal(reason)
	assert_int(mc.outcome).override_failure_message("%s: the outcome moved" % case).is_equal(before)


# --- A battle ----------------------------------------------------------------------------

func test_winning_a_battle_carries_the_company_as_it_stands() -> void:
	if not await _start_battle(true):
		return
	var maimed := _standing()[0]
	var maimed_name := maimed.get_unit_name()
	var hp := maimed.get_current_hp()
	assert_bool(maimed.unit_instance.sever_next_limb()).is_true()
	var lost_slot: int = UnitInstance.MAIM_ROTATION[0]
	var spoils := H.make_weapon()
	spoils.display_name = "Verdict Spoils"
	if maimed.add_block_reason(spoils) != "":
		maimed.inventory[maimed.inventory.size() - 1] = null
	assert_bool(maimed.add_item(spoils)).is_true()

	await _press(header.win_button)

	assert_object(_banner()).override_failure_message("Win drew no banner").is_not_null()
	assert_int(mc.outcome).is_equal(MissionRules.Outcome.VICTORY)
	assert_int(maimed.get_current_hp()).override_failure_message("the verdict hurt somebody").is_less_equal(hp)
	assert_bool(maimed.is_downed() or maimed.is_dead()).is_false()
	var end := _mission_end()
	assert_str(end.get("outcome", "")).is_equal("VICTORY")
	assert_bool(end.get("dev_touched", false)).override_failure_message(
		"the recorded run passes for real play").is_true()
	_assert_refused("the banner is up")

	await _continue()
	assert_object(_card(HubCard)).override_failure_message("the camp did not open").is_not_null()
	_assert_refused("the camp is up")
	(_card(HubCard) as HubCard).next_button.pressed.emit()
	await _frames()

	assert_bool(mc.is_deploying()).override_failure_message("mission 2 did not open").is_true()
	assert_int(mc.run.index).is_equal(1)
	var carried := _named(maimed_name)
	assert_object(carried).is_not_null()
	assert_int(carried.unit_instance.limbs[lost_slot].state).override_failure_message(
		"the missing limb did not carry").is_equal(UnitInstance.LimbState.EMPTY)
	assert_bool(carried.inventory.any(func(i: Item) -> bool:
		return i != null and i.display_name == "Verdict Spoils")).override_failure_message(
		"the gear did not carry").is_true()


func test_a_verdict_closes_an_open_aim() -> void:
	if not await _start_battle():
		return
	var unit := _standing()[0]
	game.select_unit(unit, unit.movement.cell)
	game.game_state = game.GameState.ATTACK_TARGETING
	await _press(header.win_button)
	assert_object(game.selected_unit).override_failure_message("the aim outlived the mission").is_null()
	assert_int(game.game_state).is_equal(game.GameState.MISSION_OVER)


func test_a_verdict_cuts_a_conversation_short() -> void:
	if not await _start_battle():
		return
	assert_bool(game.scenario_director.preview(_line())).is_true()
	await _frames()
	assert_bool(game.scenario_director.is_talking()).is_true()   # setup
	await _press(header.lose_button)
	await _frames()
	assert_bool(game.scenario_director.is_talking()).override_failure_message(
		"the conversation went on behind the banner").is_false()
	assert_bool(Dialogic.Styles.has_active_layout_node()).override_failure_message(
		"the dialogue box is still drawn").is_false()
	assert_object(_banner()).is_not_null()


static func _line() -> DialogicTimeline:
	var timeline := DialogicTimeline.new()
	timeline.from_text("torv: The road north is longer than it looks.")
	return timeline


# --- The loadout screen --------------------------------------------------------------------

func test_winning_from_the_loadout_screen() -> void:
	if not await _start_battle():
		return
	# Mission 1 leaves numbers in the log, for mission 2 to be caught showing.
	var foe: Unit = game.spawn_unit(H.make_unit_data({}, Team.Faction.ENEMY), FOE_CELL)
	foe.die()
	await _press(header.win_button)
	await _continue()
	assert_int(mc.run.results["enemies_felled"]).override_failure_message(
		"fixture: mission 1 recorded no kill, so a stale log could not show").is_equal(1)
	assert_bool(mc.is_deploying()).is_true()
	var placed := _standing().size()
	var company := mc.roster_units().size()
	if company <= placed:
		push_warning("the shipped roster leaves nobody in reserve")

	await _press(header.win_button)

	assert_bool(mc.is_deploying()).is_false()
	assert_bool(mc.deployment_menu_is_up()).is_false()
	assert_object(_banner()).override_failure_message("Win drew no banner").is_not_null()
	assert_bool(mc._battle_begun).override_failure_message(
		"a turn started: its hand-off would unlock the board behind the banner").is_false()
	assert_int(game.game_state).override_failure_message("the finished board is not locked") \
		.is_equal(game.GameState.MISSION_OVER)
	var end := _mission_end()
	assert_bool(end.get("dev_touched", false)).is_true()

	var run := mc.run   # the last mission: Mission Select ends the run
	await _continue()
	assert_int(run.report.size()).override_failure_message("the reserve or the placed were not carried") \
		.is_equal(company)
	assert_int(run.carried.size()).is_equal(company)
	assert_int(run.results["enemies_felled"]).override_failure_message(
		"the results card shows the mission before this one").is_equal(0)
	assert_int((run.results["fielded"] as Array).size()).is_equal(placed)


func test_losing_from_the_loadout_screen_and_retrying() -> void:
	if not await _open_run():
		return
	var moved := _standing()[0]
	var moved_name := moved.get_unit_name()
	assert_bool(mc.reposition(moved, SPARE_CELL)).is_true()

	await _press(header.lose_button)

	assert_int(mc.outcome).is_equal(MissionRules.Outcome.DEFEAT)
	var texts: Array[String] = []
	for label: Node in _banner().find_children("*", "Label", true, false):
		texts.append((label as Label).text)
	assert_array(texts).contains(["DEFEAT"])
	assert_str(_mission_end().get("outcome", "")).is_equal("DEFEAT")

	_banner().chosen.emit(MissionEndBanner.Choice.RETRY)
	await _frames()
	assert_bool(mc.is_deploying()).override_failure_message("Retry did not reopen the loadout").is_true()
	assert_int(mc.outcome).is_equal(MissionRules.Outcome.ONGOING)
	assert_int(mc.run.index).is_equal(0)
	assert_vector(_named(moved_name).movement.cell).override_failure_message(
		"Retry forgot the placement").is_equal(SPARE_CELL)
	assert_str(mc.verdict_block_reason()).is_empty()


# A briefing withholds the loadout screen until it goes quiet; cut short, it must not bring it back.
func test_a_verdict_during_the_briefing_leaves_no_loadout_screen() -> void:
	if not await _open_run():
		return
	var beat := DialogBeat.new()
	beat.trigger = DialogBeat.Trigger.PRE_MISSION_START
	beat.timeline = _line()
	sm.current_dialog_beats.assign([beat])
	mc._close_deployment_menu()
	mc._open_deployment()   # the phase's own entry, now with something to say
	await _frames()
	assert_bool(mc._briefing).is_true()   # setup
	assert_bool(game.scenario_director.is_talking()).is_true()

	await _press(header.win_button)
	await _frames()
	assert_bool(game.scenario_director.is_talking()).is_false()
	assert_bool(mc.deployment_menu_is_up()).override_failure_message("the loadout screen came back").is_false()
	assert_object(_banner()).is_not_null()


# --- Refusals ------------------------------------------------------------------------------

func test_no_mission_refuses() -> void:
	_assert_refused("a board nobody has begun")
	mc.open_mission_select()
	_assert_refused("the title screen")


func test_a_battle_refuses_while_something_plays_or_a_card_is_open() -> void:
	if not await _start_battle():
		return
	assert_str(mc.verdict_block_reason()).override_failure_message("fixture: a resting battle refuses").is_empty()

	game.camera_controller.set_playback_locked(true)
	_assert_refused("orders or an enemy turn are playing")
	game.camera_controller.set_playback_locked(false)

	game.game_state = game.GameState.BETWEEN_TURNS
	_assert_refused("the turn hand-off")
	game.game_state = game.GameState.IDLE

	game._open_pause_menu()
	await _frames()
	assert_object(_card(PauseMenu)).is_not_null()   # setup
	_assert_refused("the pause menu is open")
	(_card(PauseMenu) as PauseMenu).chosen.emit(PauseMenu.Choice.RESUME)
	await _frames()
	assert_str(mc.verdict_block_reason()).override_failure_message("closing the menu did not free it").is_empty()


func test_a_finished_mission_refuses_after_stay() -> void:
	if not await _start_battle():
		return
	await _press(header.lose_button)
	_banner().chosen.emit(MissionEndBanner.Choice.STAY)
	await _frames()
	_assert_refused("the finished board, inspected")


func test_an_empty_loadout_refuses_with_the_screens_own_words() -> void:
	if not await _open_run():
		return
	for unit: Unit in _standing():
		game.undeploy_unit(unit)
	if not _standing().is_empty():
		push_warning("the shipped roster forces somebody onto the board")
		return
	_assert_refused("nobody is placed")
	assert_str(mc.verdict_block_reason()).is_equal(mc.commit_block_reason())
	assert_bool(mc.is_deploying()).is_true()


# --- The window ----------------------------------------------------------------------------

func test_the_open_window_follows_the_game_and_takes_a_click() -> void:
	if not await _start_battle():
		return
	game.dev_overlay.show()
	await _frames()
	assert_bool(header.win_button.disabled).is_false()
	game.game_state = game.GameState.BETWEEN_TURNS
	await _frames()
	assert_bool(header.win_button.disabled).override_failure_message(
		"the buttons do not follow the game while the window is open").is_true()
	game.game_state = game.GameState.IDLE
	await _frames()

	# A real click, through the window's own input. A Button presses only while hovered, and a headless
	# window tracks no pointer, so the hover is handed over; the click still has to reach the button.
	var at := header.lose_button.get_global_rect().get_center()
	header.lose_button.notification(Control.NOTIFICATION_MOUSE_ENTER)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		click.position = at
		click.global_position = at
		click.pressed = pressed
		game.dev_overlay.push_input(click)
	await _frames()
	assert_int(mc.outcome).override_failure_message("a click on Lose mission did nothing") \
		.is_equal(MissionRules.Outcome.DEFEAT)
	game.dev_overlay.hide()
