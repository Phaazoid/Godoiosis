# Starting a campaign at a later mission, or at the camp after one (#1754), on the real game scene: the
# missions before it are walked through as wins, with no board loaded for any of them.
#
# THE FIRST TWO CASES ARE THE FEATURE'S RISKIEST ASSUMPTION: the run the walk builds is the run that
# really winning those missions unhurt builds. Both are taken as a CampaignSave, which holds every field a
# run keeps, and compared by content.
#
# The page's cases press the Campaigns page's own row buttons, on the real dev window over the real game.
# The scratch missions live in user://, never in Scenarios/, and no campaign is saved anywhere.
extends GdUnitTestSuite

const DIFF := preload("res://tests/support/content_diff.gd")
const MAIN_SCENE := "res://Scenes/Main.tscn"
const PATHS: Array[String] = ["user://__skip_1754_a.tres", "user://__skip_1754_b.tres", "user://__skip_1754_c.tres"]
const TEST_SAVE_DIR := "user://__test_saves_1754/"
const NOWHERE := "res://Scenarios/missions/__no_such_mission_1754.tres"

const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)   # walkable=true in the shipped tileset
const ROW_WIDTH := 10
const ZONE_CELLS := 5
const CAP := 3

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController
var page: CampaignTool


func before_test() -> void:
	PlayerSettings.reset_for_test()   # the interlude honours SHOW_DIALOG, which reads disk otherwise
	ScenarioManager.save_dir = TEST_SAVE_DIR
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	mc = game.mission_controller
	sm = game.scenario_manager
	page = game.dev_overlay.campaign_tool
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
	for path: String in PATHS:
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
	assert_int(ResourceSaver.save(sm.capture_scenario("skip_1754", true), path)).is_equal(OK)


static func _keys_of(roster: String) -> Array[String]:
	var keys: Array[String] = []
	for entry: ScenarioUnitEntry in RosterCatalog.resolve(roster).offered_entries():
		if entry != null and entry.unit_data != null and entry.unit_data.resource_path != "":
			keys.append(entry.unit_data.resource_path)
	return keys


# Two shipped rosters where the first names somebody the second does not, so a company that skipped
# mission 1 differs from one that played it. [] when none do: a precondition, never an assertion.
static func _two_rosters() -> Array[String]:
	var names := RosterCatalog.saved_rosters()
	for first: String in names:
		for second: String in names:
			var later := _keys_of(second)
			if _keys_of(first).any(func(key: String) -> bool: return not later.has(key)):
				return [first, second]
	push_warning("no shipped roster names a character another leaves out, so a walk cannot be exercised")
	return []


# Three missions: the first roster's, then the second's twice. Null when the shipped rosters cannot do it.
func _campaign(hubs: Array[bool] = [false, false, false]) -> Campaign:
	var rosters := _two_rosters()
	if rosters.is_empty():
		return null
	var campaign := Campaign.new()
	for i in PATHS.size():
		_author(rosters[mini(i, 1)], PATHS[i])
		campaign.steps.append(CampaignStep.of(PATHS[i], hubs[i]))
	sm.clear_board()
	return campaign


func _frames(count := 4) -> void:
	for i in count:
		await await_idle_frame()


func _card(type: Script) -> Node:
	for child: Node in game.card_layer.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			return child
	return null


# Win the mission whose loadout screen is open, for real and unhurt, up to whatever follows its results.
func _win_for_real() -> void:
	assert_bool(mc.commit_deployment()).override_failure_message("fixture: the mission would not begin").is_true()
	await _frames()
	assert_str(mc.declare(MissionRules.Outcome.VICTORY)).is_empty()
	await _frames()
	(_card(MissionEndBanner) as MissionEndBanner).chosen.emit(MissionEndBanner.Choice.MISSION_SELECT)
	await _frames()
	(_card(BetweenMissionsCard) as BetweenMissionsCard).done.emit()
	await _frames()


func _press_next() -> void:
	(_card(HubCard) as HubCard).next_button.pressed.emit()
	await _frames()


# Back at the title, with no run: where a tester would press either button next.
func _to_title() -> void:
	var hub := _card(HubCard) as HubCard
	if hub != null:
		hub.chosen.emit(HubCard.Choice.TITLE)
	else:
		mc.abandon_mission()
	await _frames()
	assert_object(mc.run).is_null()
	assert_bool(mc.mission_select_is_up()).is_true()


# `real` is what playing left in the run. The CARRIED fields first, by name, so a miss says whose.
func _assert_same_run(skipped: CampaignSave, real: CampaignSave) -> void:
	assert_int(real.carried.size()).override_failure_message("fixture: the real run carried nobody").is_greater(0)
	assert_bool(real.owns_stash).is_true()
	assert_array(skipped.carried_order).override_failure_message("a different company, or in another order") \
		.is_equal(real.carried_order)
	if skipped.carried_order != real.carried_order:
		return   # nothing to compare unit by unit
	for key: String in real.carried:
		for field: StringName in ScenarioUnitEntry.CARRIED_FIELDS:
			assert_str(DIFF.between(real.carried[key].get(field), skipped.carried[key].get(field),
				"%s.%s" % [key, field])).is_empty()
	assert_str(DIFF.between(real.stash, skipped.stash, "stash")).is_empty()
	assert_str(DIFF.between(real, skipped, "run")).is_empty()   # and whatever else a run keeps


# --- The walk matches a played run -------------------------------------------------------

func test_playing_from_a_mission_brings_the_company_a_real_run_brings() -> void:
	var campaign := _campaign([true, false, false])
	if campaign == null:
		return
	mc.start_run(campaign)
	await _frames()
	await _win_for_real()
	await _press_next()   # the camp after mission 1, left with nothing placed
	await _win_for_real()
	assert_int(mc.run.index).is_equal(2)
	var real := mc.run.to_save()
	await _to_title()

	assert_str(mc.start_run(campaign, "", 2)).is_empty()
	await _frames()

	_assert_same_run(mc.run.to_save(), real)
	assert_bool(mc.is_deploying()).override_failure_message("mission 3's loadout screen did not open").is_true()
	assert_str(sm.last_loaded_path).is_equal(PATHS[2])
	assert_bool(mc.mission_select_is_up()).override_failure_message("the title is still up").is_false()


func test_opening_a_camp_finds_the_company_a_real_run_finds() -> void:
	var campaign := _campaign([false, true, false])
	if campaign == null:
		return
	mc.start_run(campaign)
	await _frames()
	await _win_for_real()
	await _win_for_real()
	assert_object(_card(HubCard)).override_failure_message("fixture: the real run reached no camp").is_not_null()
	var real := mc.run.to_save()
	await _to_title()

	assert_str(mc.open_camp_after(campaign, "", 1)).is_empty()
	await _frames()

	assert_object(_card(HubCard)).override_failure_message("the camp did not open").is_not_null()
	assert_bool(mc.at_camp()).is_true()
	assert_bool(mc.mission_select_is_up()).override_failure_message("the title is still up").is_false()
	_assert_same_run(mc.run.to_save(), real)

	await _press_next()
	assert_str(sm.last_loaded_path).override_failure_message("Next began the wrong mission").is_equal(PATHS[2])
	assert_bool(mc.is_deploying()).is_true()


func test_someone_only_in_mission_1_is_at_mission_2s_camp() -> void:
	var campaign := _campaign([false, true, false])
	if campaign == null:
		return
	var rosters := _two_rosters()
	var later := _keys_of(rosters[1])
	mc.open_camp_after(campaign, "", 1)
	await _frames()
	for key: String in _keys_of(rosters[0]):
		if not later.has(key):
			assert_bool(mc.run.carried.has(key)).override_failure_message(
				"%s joined in mission 1 and was not at mission 2's camp" % key).is_true()


# --- Nothing left behind -----------------------------------------------------------------

func test_the_walk_leaves_no_units_behind() -> void:
	var campaign := _campaign([false, true, false])
	if campaign == null:
		return
	mc.open_camp_after(campaign, "", 1)
	assert_int(game.reserve_root.get_child_count()).override_failure_message("the walk left units in the reserve") \
		.is_equal(0)
	assert_int(game.units_root.get_child_count()).is_equal(0)
	await _frames()
	await _to_title()
	mc.start_run(campaign, "", 1)
	assert_int(game.reserve_root.get_child_count() + game.units_root.get_child_count()).is_equal(
		mc.roster_units().size())


# A commit leaves a buffer that a fresh start of the same mission replays (#763), gear and stash included.
# Walked missions replace it, as their own commits would have.
func test_an_earlier_attempt_does_not_dress_the_company() -> void:
	var campaign := _campaign()
	if campaign == null:
		return
	mc.start_run(campaign, "", 1)
	await _frames()
	var before: int = mc.loadout().stash.size()
	if before == 0:
		push_warning("the shipped rosters' stash is empty, so an earlier attempt cannot show")
		return
	mc.loadout().stash.clear()
	assert_bool(mc.commit_deployment()).is_true()
	await _frames()

	mc.start_run(campaign, "", 1)   # from the middle of that battle
	await _frames()
	assert_int(mc.loadout().stash.size()).override_failure_message("the last attempt's stash came back") \
		.is_equal(before)


# --- What refuses ------------------------------------------------------------------------

# The act and the greyed buttons say the same thing, and the run in progress is left alone.
func _assert_refused(case: String, campaign: Campaign) -> void:
	var before := mc.run
	var reason := mc.run_block_reason(campaign)
	assert_str(reason).override_failure_message("%s: a run may start" % case).is_not_empty()
	assert_str(mc.start_run(campaign, "", 1)).is_equal(reason)
	assert_str(mc.open_camp_after(campaign, "", 0)).is_equal(reason)
	assert_object(mc.run).override_failure_message("%s: the run was replaced" % case).is_same(before)
	page.refresh_run_buttons()
	for button: Button in [_row_button(0, "Play from here"), _row_button(0, "Open camp")]:
		assert_bool(button.disabled).override_failure_message("%s: %s is not greyed" % [case, button.text]).is_true()
		assert_str(button.tooltip_text).is_equal(reason)


func test_a_card_and_an_ending_refuse() -> void:
	var campaign := _campaign([true, false, false])
	if campaign == null:
		return
	campaign.steps[0].interlude = DialogicTimeline.new()
	campaign.steps[0].interlude.from_text("torv: The road north is longer than it looks.")
	_show(campaign)
	mc.start_run(campaign)
	await _frames()
	assert_bool(mc.commit_deployment()).is_true()
	await _frames()
	mc.declare(MissionRules.Outcome.VICTORY)
	_assert_refused("the banner is on its way", campaign)
	await _frames()
	_assert_refused("the banner is up", campaign)
	(_card(MissionEndBanner) as MissionEndBanner).chosen.emit(MissionEndBanner.Choice.MISSION_SELECT)
	await _frames()
	(_card(BetweenMissionsCard) as BetweenMissionsCard).done.emit()
	await _frames()
	assert_bool(game.scenario_director.is_talking()).override_failure_message("fixture: no cutscene").is_true()
	_assert_refused("the cutscene is playing", campaign)
	Dialogic.end_timeline(true)
	await Dialogic.timeline_ended
	await _frames()
	assert_object(_card(HubCard)).is_not_null()
	_assert_refused("the camp is up", campaign)


func test_a_missing_mission_refuses() -> void:
	var campaign := _campaign([true, false, false])
	if campaign == null:
		return
	campaign.steps[2].mission = NOWHERE
	_show(campaign)
	_assert_refused("a mission is missing", campaign)


func test_a_camp_needs_its_box_and_a_mission_after_it() -> void:
	var campaign := _campaign([false, true, true])
	if campaign == null:
		return
	for step: int in [0, 2]:
		assert_str(mc.camp_block_reason(campaign, step)).is_not_empty()
		assert_str(mc.open_camp_after(campaign, "", step)).is_not_empty()
	assert_object(mc.run).is_null()
	assert_str(mc.camp_block_reason(campaign, 1)).is_empty()


# --- The page ----------------------------------------------------------------------------

func _show(campaign: Campaign) -> void:
	page.current = campaign.duplicate(true)
	page._rebuild()


func _row_button(row: int, caption: String) -> Button:
	for child in page.mission_rows.get_child(row).get_children():
		if child is Button and child.text == caption:
			return child
	return null


func _press(row: int, caption: String) -> void:
	page.refresh_run_buttons()
	var button := _row_button(row, caption)
	assert_bool(button.disabled).override_failure_message("%s is greyed: %s" % [caption, button.tooltip_text]).is_false()
	button.pressed.emit()
	await _frames()


# What is on screen, saved or not; and a copy, so the page and the run share nothing afterwards.
func test_the_page_plays_what_is_on_screen_and_later_edits_stay_on_it() -> void:
	var campaign := _campaign()
	if campaign == null:
		return
	_show(campaign)
	page._move_mission(2, -1)   # an edit nothing has saved: a, c, b
	await _frames()

	await _press(1, "Play from here")
	assert_str(sm.last_loaded_path).override_failure_message("the page played some other order").is_equal(PATHS[2])
	assert_int(mc.run.index).is_equal(1)

	page._remove_mission(2)
	page.current.steps[1].hub_after = true
	await _frames()
	assert_array(mc.run.campaign.mission_paths()).override_failure_message("an edit reached the run") \
		.is_equal([PATHS[0], PATHS[2], PATHS[1]])
	assert_bool(mc.run.campaign.steps[1].hub_after).override_failure_message("an edit reached the run").is_false()


func test_open_camp_follows_the_hub_box() -> void:
	var campaign := _campaign()
	if campaign == null:
		return
	_show(campaign)
	page.refresh_run_buttons()
	assert_bool(_row_button(0, "Open camp").disabled).override_failure_message("a camp with no Hub after").is_true()
	assert_str(_row_button(0, "Open camp").tooltip_text).is_equal(mc.camp_block_reason(page.current, 0))
	assert_bool(_row_button(0, "Play from here").disabled).is_false()

	var box: CheckBox = _row_button(0, "Hub after")
	box.button_pressed = true   # emits toggled, as a click does; no rebuild and no frame follows it
	assert_bool(_row_button(0, "Open camp").disabled).override_failure_message("the tick left Open camp greyed") \
		.is_false()
	box.button_pressed = false
	assert_bool(_row_button(0, "Open camp").disabled).is_true()

	box.button_pressed = true
	await _press(0, "Open camp")
	assert_object(_card(HubCard)).override_failure_message("Open camp opened none").is_not_null()
	assert_int(mc.run.index).is_equal(1)
