# A campaign carries its roster across a mission boundary (#1724), on the real game scene: win mission 1
# with a unit that lost a limb and picked up gear, one downed and one killed, go through the
# between-missions card, and ask mission 2's roster. A defeat and its Retry leave the run untouched.
#
# The victory is the controller's Continue door (continue_campaign), not a clicked banner: the banner is
# a label change, and what this suite pins is the boundary behind it.
#
# The scratch missions and the campaign are authored IN MEMORY and saved to user://, never into
# Scenarios/ or Resources/Campaigns/ (test_pre_mission_restart.gd's setup, for its reasons).
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const FIRST := "user://__campaign_1724_a.tres"
const SECOND := "user://__campaign_1724_b.tres"

const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)   # walkable=true in the shipped tileset
const ROW_WIDTH := 10
const ZONE_CELLS := 5
const CAP := 3
const TEST_SAVE_DIR := "user://__test_saves_1724/"

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController
# What the last _continue saw: the log at the Continue, and the card's results labels (#1729).
var _events_at_continue: Array[Dictionary] = []
var _card_tallies := 0
var _card_mission_line := ""
# The hub (#1730): whether the last _continue met one, and whether mission 2 had begun while it was up.
var _hub_seen := false
var _deploying_under_hub := false


func before_test() -> void:
	PlayerSettings.reset_for_test()   # the interlude honours SHOW_DIALOG, which reads disk otherwise
	ScenarioManager.save_dir = TEST_SAVE_DIR   # the save-refusal case must never reach the dev's own slots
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
	for card: Node in game.card_layer.get_children():
		card.queue_free()
	sm.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()
	for path: String in [FIRST, SECOND]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if DirAccess.dir_exists_absolute(TEST_SAVE_DIR):
		for file in DirAccess.get_files_at(TEST_SAVE_DIR):
			DirAccess.remove_absolute(TEST_SAVE_DIR + file)
	ScenarioManager.save_dir = ScenarioManager.DEFAULT_SAVE_DIR


# The one roster on disk, or "" -- a content precondition, never an assertion (the content razor).
func _a_roster() -> String:
	var names: Array[String] = RosterCatalog.saved_rosters()
	return "" if names.is_empty() else names[0]


func _author(roster: String, path: String) -> void:
	sm.clear_board()
	for x in range(ROW_WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	for x in range(ZONE_CELLS):
		game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
	sm.current_roster = roster
	sm.current_deployment_cap = CAP
	assert_int(ResourceSaver.save(sm.capture_scenario("campaign_1724", true), path)).is_equal(OK)


# Into mission 1's phase of a two-mission run, committed. False when the shipped roster cannot carry the
# case (fewer than three units, or repeated names -- identity here is by name across board teardowns).
func _start_run(hubs: Array[bool] = [false, false], interlude: DialogicTimeline = null) -> bool:
	if not await _open_run(hubs, interlude):
		return false
	assert_bool(mc.commit_deployment()).is_true()
	await await_idle_frame()
	return true


# _start_run short of the commit: mission 1's pre-mission phase, open.
func _open_run(hubs: Array[bool] = [false, false], interlude: DialogicTimeline = null) -> bool:
	var roster := _a_roster()
	if roster == "":
		push_warning("no rosters are shipped, so a run cannot be exercised")
		return false
	_author(roster, FIRST)
	_author(roster, SECOND)
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, hubs[0]), CampaignStep.of(SECOND, hubs[1])]
	campaign.steps[0].interlude = interlude
	mc.start_run(campaign)
	await await_idle_frame()
	game.scenario_director.disarm()
	var seen: Dictionary = {}
	for unit: Unit in mc.roster_units():
		if seen.has(unit.get_unit_name()):
			push_warning("the shipped roster draws two characters of one name")
			return false
		seen[unit.get_unit_name()] = true
	if _standing().size() < CAP:
		push_warning("the shipped roster stood fewer than three units")
		return false
	return true


func _standing() -> Array[Unit]:
	var units: Array[Unit] = []
	for unit: Unit in mc.roster_units():
		if is_instance_valid(unit) and game.is_deployed(unit):
			units.append(unit)
	return units


func _named(name: String) -> Unit:
	for unit: Unit in mc.roster_units():
		if is_instance_valid(unit) and unit.get_unit_name() == name:
			return unit
	return null


func _a_spare_weapon() -> WeaponInstance:
	var template := WeaponData.new()
	template.weapon_type = WeaponData.WeaponType.CARBINE
	template.main_attack = WeaponAttackData.new()
	var weapon := WeaponInstance.make(template)
	weapon.display_name = "Campaign Spoils"
	return weapon


# Continue, then press the card's button, and the hub's Next when one opens (unless press_next is false,
# which leaves the hub up). Returns the card's report as it stood.
func _continue(press_next := true) -> Array[Dictionary]:
	_events_at_continue = game.mission_log.events()
	mc.continue_campaign()
	await await_idle_frame()
	var card: BetweenMissionsCard = null
	for child: Node in game.card_layer.get_children():
		if child is BetweenMissionsCard:
			card = child
	assert_object(card).override_failure_message("Continue opened no between-missions card").is_not_null()
	assert_object(_hub()).override_failure_message("the hub opened before the results card closed").is_null()
	var report: Array[Dictionary] = mc.run.report.duplicate()
	_card_tallies = card.tallies.size()
	_card_mission_line = card.mission_line.text if card.mission_line != null else ""
	card.done.emit()
	for i in 3:
		await await_idle_frame()
	var hub := _hub()
	_hub_seen = hub != null
	_deploying_under_hub = hub != null and mc.is_deploying()
	if hub != null and press_next:
		hub.next_button.pressed.emit()
		for i in 3:
			await await_idle_frame()
	return report


func _hub() -> HubCard:
	for child: Node in game.card_layer.get_children():
		if child is HubCard and not child.is_queued_for_deletion():
			return child
	return null


func _confirm() -> ConfirmCard:
	for child: Node in game.card_layer.get_children():
		if child is ConfirmCard and not child.is_queued_for_deletion():
			return child
	return null


func test_the_roster_carries_into_the_next_mission() -> void:
	if not await _start_run():
		return
	var standing := _standing()
	var maimed := standing[0]
	var downed := standing[1]
	var killed := standing[2]
	var names := [maimed.get_unit_name(), downed.get_unit_name(), killed.get_unit_name()]

	assert_bool(maimed.unit_instance.sever_next_limb()).is_true()
	var lost_slot: int = UnitInstance.MAIM_ROTATION[0]
	if maimed.add_block_reason(_a_spare_weapon()) != "":
		maimed.inventory[maimed.inventory.size() - 1] = null   # room for the spoils; the drop is the point
	assert_bool(maimed.add_item(_a_spare_weapon())).is_true()
	downed.take_damage(downed.get_current_hp())
	assert_bool(downed.is_downed()).is_true()   # setup
	killed.die()
	assert_bool(killed.unit_instance.permadead).override_failure_message("Unit.die() did not set permadead").is_true()

	var report := await _continue()

	var fell: Array = report.filter(func(line: Dictionary) -> bool: return line["fallen"])
	assert_int(fell.size()).is_equal(1)
	assert_str(fell[0]["name"]).is_equal(names[2])
	assert_bool(mc.is_deploying()).override_failure_message("mission 2's pre-mission screen did not open").is_true()
	assert_int(mc.run.index).is_equal(1)

	var maimed_line: Array = report.filter(func(line: Dictionary) -> bool: return line["name"] == names[0])
	assert_array(maimed_line[0]["lost_limbs"]).override_failure_message("the card does not name the lost limb") \
		.contains([lost_slot])

	var carried := _named(names[0])
	assert_object(carried).is_not_null()
	assert_int(carried.unit_instance.limbs[lost_slot].state).override_failure_message("the lost limb did not carry") \
		.is_equal(UnitInstance.LimbState.EMPTY)
	var held: Array = carried.inventory.filter(func(i: Item) -> bool: return i != null and i.display_name == "Campaign Spoils")
	assert_int(held.size()).override_failure_message("the gear picked up in mission 1 did not carry").is_equal(1)

	var risen := _named(names[1])
	assert_object(risen).is_not_null()
	assert_int(risen.lifecycle_state).is_equal(Unit.LifecycleState.ACTIVE)
	assert_bool(risen.wounded).override_failure_message("the downed unit arrived Wounded").is_false()
	assert_int(risen.get_current_hp()).is_equal(risen.get_max_hp())

	assert_object(_named(names[2])).override_failure_message("the killed unit was offered again").is_null()


func test_a_defeat_and_retry_leave_the_run_untouched() -> void:
	if not await _start_run():
		return
	var killed := _standing()[0]
	var name := killed.get_unit_name()
	killed.die()

	mc.restart_mission()   # the defeat banner's Retry
	await await_idle_frame()

	assert_int(mc.run.index).is_equal(0)
	assert_bool(mc.run.owns_stash).override_failure_message("a retried mission took the stash").is_false()
	assert_array(mc.run.stash).is_empty()
	assert_array(mc.run.fallen).override_failure_message("a retried mission wrote the run").is_empty()
	assert_object(_named(name)).override_failure_message("a unit killed in a retried attempt stayed dead") \
		.is_not_null()


func test_a_carried_unit_keeps_its_roster_entrys_placement() -> void:
	var run := CampaignRun.new(Campaign.new())
	var character := UnitData.new()
	character.take_over_path("res://__campaign_1724_character.tres")
	var authored := ScenarioUnitEntry.new()
	authored.unit_data = character
	authored.state_saved = false
	authored.must_survive = true
	authored.ai_profile = "Cautious"
	var snapshot := ScenarioUnitEntry.new()
	snapshot.unit_data = character
	snapshot.jobs = ["Scout"]
	run.carried[character.resource_path] = snapshot

	var offered := run.entries_for([authored] as Array[ScenarioUnitEntry])

	assert_int(offered.size()).is_equal(1)
	assert_bool(offered[0].must_survive).override_failure_message("a carried VIP lost its forced flag").is_true()
	assert_str(offered[0].ai_profile).is_equal("Cautious")
	assert_bool(offered[0].state_saved).override_failure_message("the carried snapshot did not replace the entry").is_true()
	assert_array(offered[0].jobs).is_equal(["Scout"])


func test_the_fallen_are_dropped_and_the_rest_of_the_party_is_offered() -> void:
	var run := CampaignRun.new(Campaign.new())
	var gone := UnitData.new()
	gone.take_over_path("res://__campaign_1724_gone.tres")
	var extra := UnitData.new()
	extra.take_over_path("res://__campaign_1724_extra.tres")
	var authored := ScenarioUnitEntry.new()
	authored.unit_data = gone
	run.fallen.append(gone.resource_path)
	var carried := ScenarioUnitEntry.new()
	carried.unit_data = extra
	run.carried[extra.resource_path] = carried

	var offered := run.entries_for([authored] as Array[ScenarioUnitEntry])

	assert_int(offered.size()).is_equal(1)
	assert_object(offered[0].unit_data).is_same(extra)


func test_a_save_is_refused_during_a_run() -> void:
	if not await _start_run():
		return
	assert_bool(sm.save_to_slot(0)).override_failure_message("a slot was written in the middle of a run").is_false()


# Stay would close a run's victory banner with nothing after it that offers Continue, stranding the run.
# A defeat keeps it: Abandon campaign is what leaves there.
func test_a_runs_victory_banner_offers_no_stay() -> void:
	if not await _start_run():
		return
	mc.mission.outcome = MissionRules.Outcome.VICTORY
	mc._end_mission()   # the real ending, which awaits the banner's choice
	for i in 3:
		await await_idle_frame()
	var banner: MissionEndBanner = null
	for child: Node in game.card_layer.get_children():
		if child is MissionEndBanner:
			banner = child
	assert_object(banner).override_failure_message("a run's victory drew no banner").is_not_null()
	var labels := _button_labels(banner)
	assert_array(labels).override_failure_message("buttons: %s" % [labels]).contains([MissionEndBanner.CONTINUE_TEXT])
	assert_bool(labels.any(func(text: String) -> bool: return text.begins_with("Stay"))) \
		.override_failure_message("a run's victory banner offered Stay: %s" % [labels]).is_false()

	var defeat := MissionEndBanner.new()
	game.card_layer.add_child(defeat)
	defeat._build(false, true, game, "", true)
	var defeat_labels := _button_labels(defeat)
	assert_bool(defeat_labels.any(func(text: String) -> bool: return text.begins_with("Stay"))) \
		.override_failure_message("a run's defeat banner lost Stay: %s" % [defeat_labels]).is_true()
	defeat.queue_free()
	banner.chosen.emit(MissionEndBanner.Choice.STAY)   # releases _end_mission's await
	await await_idle_frame()


func _button_labels(node: Node) -> Array[String]:
	var labels: Array[String] = []
	for child: Node in node.find_children("*", "Button", true, false):
		labels.append((child as Button).text)
	return labels


# Names with counts, sorted: what a stash holds, compared without pinning what the roster authored.
static func _names_of(items: Array[Item]) -> Array[String]:
	var names: Array[String] = []
	for item: Item in items:
		names.append(item.shown_name())
	names.sort()
	return names


# One stash item a roster unit can take, moved onto that unit through the loadout. Returns the unit's
# name and the item's, or {} when nothing in the stash fits anyone.
func _move_one_out_of_the_stash() -> Dictionary:
	var loadout := mc.loadout()
	for item: Item in loadout.stash.duplicate():
		for unit: Unit in mc.roster_units():
			if loadout.move_block_reason(item, null, unit) == "":
				assert_str(loadout.move(item, null, unit)).is_empty()
				return {"unit": unit.get_unit_name(), "item": item.shown_name()}
	return {}


func test_the_stash_carries_into_the_next_mission() -> void:
	if not await _open_run():
		return
	var moved := _move_one_out_of_the_stash()
	if moved.is_empty():
		push_warning("nothing in the shipped roster's stash fits any of its units")
		return
	var left := _names_of(mc.loadout().stash)
	var authored := _names_of(RosterCatalog.resolve(_a_roster()).offered_stash())
	assert_bool(mc.commit_deployment()).is_true()
	await await_idle_frame()

	await _continue()

	assert_bool(mc.is_deploying()).override_failure_message("mission 2's pre-mission screen did not open").is_true()
	var stash := _names_of(mc.loadout().stash)
	assert_array(stash).override_failure_message(
		"mission 2's stash is %s, not what mission 1 left (%s)" % [stash, left]).is_equal(left)
	assert_array(stash).override_failure_message("mission 2's stash is its authored one").is_not_equal(authored)
	var rider := _named(moved["unit"])
	assert_object(rider).is_not_null()
	var held: Array = rider.inventory.filter(func(i: Item) -> bool: return i != null and i.shown_name() == moved["item"])
	assert_int(held.size()).override_failure_message("the item moved onto %s did not ride on" % moved["unit"]) \
		.is_greater_equal(1)


func test_the_runs_stash_is_copies() -> void:
	if not await _start_run():
		return
	await _continue()
	var kept := mc.run.stash.size()
	if mc.loadout().stash.is_empty():
		push_warning("the shipped roster's stash is empty, so a copy cannot be exercised")
		return
	for item: Item in mc.loadout().stash:
		assert_bool(mc.run.stash.has(item)).override_failure_message("the loadout holds the run's own object") \
			.is_false()
	if _move_one_out_of_the_stash().is_empty():
		push_warning("nothing in the shipped roster's stash fits any of its units")
		return
	assert_int(mc.run.stash.size()).override_failure_message("moving out of mission 2's stash shrank the run's") \
		.is_equal(kept)


# THE WIRE (#1729): every report line's tally is MissionSummary.results' row for the id the log names it
# by, so a mismatched id or an unpassed log reads zero where the log says otherwise. One real attack
# lands first, so the log holds a hit to disagree about.
func test_each_units_tally_is_the_logs() -> void:
	if not await _open_run():
		return
	# The foe stands before the commit, as a mission's own enemies do, so mission_start names its
	# faction; one spawned mid-battle is in no line the summary reads factions from.
	var hero: Unit = _standing()[0]
	for unit: Unit in _standing():
		if unit.movement.cell.x > hero.movement.cell.x:
			hero = unit
	var cell: Vector2i = hero.movement.cell + Vector2i(1, 0)
	var foe: Unit = game.spawn_unit(H.make_unit_data({Stats.Stat.LDR: 10}, Team.Faction.ENEMY), cell) \
			if cell.x < ROW_WIDTH and game.get_unit_at_cell(cell) == null else null
	if foe == null:
		push_warning("no open cell east of the standing units, so no hit can land")
		return
	assert_bool(mc.commit_deployment()).is_true()
	await await_idle_frame()
	hero.equipped_weapon = H.make_weapon(4)
	foe.unit_instance.stats[Stats.Stat.MHP] = 200
	foe.set_current_hp(200)
	var action := AttackAction.declare(hero, hero.movement.cell, foe.movement.cell)
	assert_bool(game.squad_manager.queue_action(hero.squad, action)).override_failure_message(
		"fixture: the attack never queued").is_true()
	await game.order_executor.execute_orders(hero)

	var report := await _continue()

	var expected: Dictionary = MissionSummary.results(_events_at_continue)
	var dealt := 0
	for line: Dictionary in report:
		var want: Dictionary = expected["units"].get(line["id"], {"dealt": 0, "felled": 0, "healed": 0, "taken": 0})
		assert_dict(line["tally"]).override_failure_message("%s's tally is not the log's" % line["name"]).is_equal(want)
		dealt += int(line["tally"]["dealt"])
	assert_int(dealt).override_failure_message(
		"the log held a hit but no unit's tally dealt anything -- the id or the log is not wired").is_greater(0)
	assert_int(_card_tallies).override_failure_message("the card drew a tally per row").is_equal(report.size())
	assert_str(_card_mission_line).starts_with("Won in ")


# --- The hub (#1730) ---

func test_the_hub_opens_after_the_results_and_next_begins_mission_2() -> void:
	if not await _start_run([true, false]):
		return
	var name := _standing()[0].get_unit_name()
	await _continue()
	assert_bool(_hub_seen).override_failure_message("a step marked hub_after opened no hub").is_true()
	assert_bool(_deploying_under_hub).override_failure_message("mission 2 began while the hub was still up") \
		.is_false()
	assert_object(_hub()).override_failure_message("Next did not close the hub").is_null()
	assert_bool(mc.is_deploying()).override_failure_message("Next did not open mission 2's pre-mission screen") \
		.is_true()
	assert_int(mc.run.index).is_equal(1)
	assert_object(_named(name)).override_failure_message("the roster did not carry through the hub").is_not_null()


func test_no_flag_opens_no_hub() -> void:
	if not await _start_run():
		return
	await _continue()
	assert_bool(_hub_seen).is_false()
	assert_bool(mc.is_deploying()).is_true()


func test_a_flag_on_the_last_step_opens_no_hub() -> void:
	if not await _start_run([false, true]):
		return
	await _continue()
	assert_bool(mc.commit_deployment()).override_failure_message("fixture: mission 2 would not begin").is_true()
	await await_idle_frame()
	await _continue()
	assert_bool(_hub_seen).override_failure_message("a hub opened after the last mission").is_false()
	assert_object(mc.run).override_failure_message("Campaign complete did not end the run").is_null()
	assert_bool(is_instance_valid(mc._select_screen)).override_failure_message("Mission Select is not up").is_true()


func test_return_to_title_asks_first() -> void:
	if not await _start_run([true, false]):
		return
	await _continue(false)
	var hub := _hub()
	assert_object(hub).is_not_null()

	hub.title_button.pressed.emit()
	await await_idle_frame()
	assert_object(_confirm()).override_failure_message("Return to Title did not ask").is_not_null()
	_confirm().answered.emit(false)
	for i in 3:
		await await_idle_frame()
	assert_object(_hub()).override_failure_message("answering No left the hub").is_not_null()
	assert_object(mc.run).is_not_null()

	hub.title_button.pressed.emit()
	await await_idle_frame()
	_confirm().answered.emit(true)
	for i in 3:
		await await_idle_frame()
	assert_object(_hub()).is_null()
	assert_object(mc.run).override_failure_message("Return to Title did not end the run").is_null()
	assert_bool(is_instance_valid(mc._select_screen)).override_failure_message("Mission Select is not up").is_true()


# --- The interlude (#1730 slice 3) ---

static func _line() -> DialogicTimeline:
	var timeline := DialogicTimeline.new()
	timeline.from_text("torv: The road north is longer than it looks.")
	return timeline


# Continue and close the results card, leaving whatever follows it (the interlude, the camp) running.
func _close_results() -> void:
	mc.continue_campaign()
	await await_idle_frame()
	var card: BetweenMissionsCard = null
	for child: Node in game.card_layer.get_children():
		if child is BetweenMissionsCard:
			card = child
	assert_object(card).override_failure_message("Continue opened no between-missions card").is_not_null()
	card.done.emit()
	for i in 4:
		await await_idle_frame()


# End the interlude the way Dialogic ends a timeline, so went_quiet fires through the real signal.
func _end_interlude() -> void:
	Dialogic.end_timeline(true)
	await Dialogic.timeline_ended
	for i in 4:
		await await_idle_frame()


func test_an_interlude_plays_before_the_camp() -> void:
	if not await _start_run([true, false], _line()):
		return
	await _close_results()
	assert_bool(game.scenario_director.is_talking()).override_failure_message("the interlude did not play") \
		.is_true()
	assert_object(_hub()).override_failure_message("the camp opened while the interlude was talking").is_null()
	await _end_interlude()
	assert_object(_hub()).override_failure_message("the camp did not open once the interlude ended").is_not_null()


func test_an_interlude_before_the_next_mission_without_a_camp() -> void:
	if not await _start_run([false, false], _line()):
		return
	await _close_results()
	assert_bool(game.scenario_director.is_talking()).is_true()
	assert_bool(mc.is_deploying()).override_failure_message("mission 2 began while the interlude was talking") \
		.is_false()
	await _end_interlude()
	assert_bool(mc.is_deploying()).override_failure_message("mission 2 did not begin after the interlude").is_true()


func test_dialog_off_skips_the_interlude() -> void:
	PlayerSettings.set_on(PlayerSettings.Setting.SHOW_DIALOG, false)
	if not await _start_run([true, false], _line()):
		return
	await _close_results()
	assert_bool(game.scenario_director.is_talking()).override_failure_message("dialog off, and it talked") \
		.is_false()
	assert_object(_hub()).override_failure_message("the camp waited on an interlude that never played") \
		.is_not_null()


func test_no_interlude_talks_nothing() -> void:
	if not await _start_run([true, false]):
		return
	await _close_results()
	assert_bool(game.scenario_director.is_talking()).is_false()
	assert_object(_hub()).is_not_null()


# Where a board cell sits in the WINDOW: through GameView's stretch and out through GameContainer.
func _window_point(cell: Vector2i) -> Vector2:
	var view := game.get_viewport()
	var world: Vector2 = game.grid.to_global(game.grid.map_to_local(cell))
	var container := _main.get_node("GameContainer") as Control
	return container.get_global_rect().position + view.get_final_transform() * (view.get_canvas_transform() * world)


func _click_cell(cell: Vector2i) -> void:
	var at := _window_point(cell)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await await_idle_frame()
	await await_idle_frame()


func test_a_board_click_during_the_interlude_selects_nothing() -> void:
	get_tree().root.size = Vector2i(1280, 720)
	get_tree().root.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	if not await _start_run([true, false], _line()):
		return
	var unit: Unit = _standing()[0]
	var cell: Vector2i = unit.movement.cell
	await _click_cell(cell)   # the click reaches the board at all: without this the case proves nothing
	if game.selected_unit != unit:
		push_warning("a real click on %s's cell did not select it, so the interlude's lock cannot be seen" % cell)
		return
	game.exit_current_mode()
	await _close_results()
	assert_bool(game.scenario_director.is_talking()).is_true()
	# The lock itself: in a suite Dialogic's layout sits on the root viewport and catches the click first,
	# so the real click below cannot tell a locked board from an open one. This line can.
	assert_bool(game._board_locked_for_player()).override_failure_message(
		"the board is open to the player while the interlude plays").is_true()
	await _click_cell(cell)
	assert_object(game.selected_unit).override_failure_message("a board click during the interlude selected a unit") \
		.is_null()
