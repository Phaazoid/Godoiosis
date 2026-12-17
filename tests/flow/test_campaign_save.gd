# A campaign run saved at camp (#186), on the real game scene: win mission 1 of a two-mission run whose
# first step opens the camp, save there, leave to the title, load the slot, and the camp comes back with
# the run as it was; its Next begins mission 2 with the roster carried.
#
# The scratch missions are authored IN MEMORY and saved to user://, and save_dir is REDIRECTED before
# the scene boots, so no case can touch the dev's own slots (test_save_slots.gd's rule).
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const FIRST := "user://__campaign_186_a.tres"
const SECOND := "user://__campaign_186_b.tres"
const TEST_SAVE_DIR := "user://__test_saves_186/"
const SLOT := 1

const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const ROW_WIDTH := 10
const ZONE_CELLS := 5
const CAP := 3
const SPOILS := "Camp Spoils"

var _main: Node
var game: Node2D
var sm: ScenarioManager
var mc: MissionController


func before_test() -> void:
	ScenarioManager.save_dir = TEST_SAVE_DIR
	_wipe_saves()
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
	_wipe_saves()
	ScenarioManager.save_dir = ScenarioManager.DEFAULT_SAVE_DIR


static func _wipe_saves() -> void:
	if not DirAccess.dir_exists_absolute(TEST_SAVE_DIR):
		return
	for file in DirAccess.get_files_at(TEST_SAVE_DIR):
		DirAccess.remove_absolute(TEST_SAVE_DIR.path_join(file))
	DirAccess.remove_absolute(TEST_SAVE_DIR)


func _author(roster: String, path: String) -> void:
	sm.clear_board()
	for x in range(ROW_WIDTH):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	for x in range(ZONE_CELLS):
		game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
	sm.current_roster = roster
	sm.current_deployment_cap = CAP
	assert_int(ResourceSaver.save(sm.capture_scenario("campaign_186", true), path)).is_equal(OK)


func _spoils() -> WeaponInstance:
	var template := WeaponData.new()
	template.weapon_type = WeaponData.WeaponType.CARBINE
	template.main_attack = WeaponAttackData.new()
	var weapon := WeaponInstance.make(template)
	weapon.display_name = SPOILS
	return weapon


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


func _card(type) -> Node:
	for child: Node in game.card_layer.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			return child
	return null


func _frames(n := 3) -> void:
	for i in n:
		await await_idle_frame()


# Mission 1 of a run whose first step opens the camp, won with spoils on a unit and an item in the stash.
# Returns the carrier's name, or "" when the shipped roster cannot carry the case.
func _start_run() -> String:
	var names: Array[String] = RosterCatalog.saved_rosters()
	if names.is_empty():
		push_warning("no rosters are shipped, so a run cannot be exercised")
		return ""
	_author(names[0], FIRST)
	_author(names[0], SECOND)
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, true), CampaignStep.of(SECOND)]
	mc.start_run(campaign, "SaveTest")
	await await_idle_frame()
	game.scenario_director.disarm()
	if _standing().is_empty():
		push_warning("the shipped roster stood nobody")
		return ""
	mc.loadout().stash.append(_spoils())
	assert_bool(mc.commit_deployment()).is_true()
	await await_idle_frame()
	var carrier := _standing()[0]
	if carrier.add_block_reason(_spoils()) != "":
		carrier.inventory[carrier.inventory.size() - 1] = null
	assert_bool(carrier.add_item(_spoils())).is_true()
	return carrier.get_unit_name()


# The victory's Continue, through the results card, to the camp.
func _to_camp() -> void:
	mc.continue_campaign()
	await await_idle_frame()
	var results: BetweenMissionsCard = _card(BetweenMissionsCard)
	assert_object(results).override_failure_message("Continue opened no results card").is_not_null()
	results.done.emit()
	await _frames()
	assert_object(_card(HubCard)).override_failure_message("the camp did not open").is_not_null()
	assert_bool(mc.at_camp()).is_true()


# Return to Title from the camp, then the title's Load Game door into SLOT.
func _leave_and_load() -> void:
	var hub: HubCard = _card(HubCard)
	hub.title_button.pressed.emit()
	await await_idle_frame()
	(_card(ConfirmCard) as ConfirmCard).answered.emit(true)
	await _frames()
	assert_object(mc.run).override_failure_message("Return to Title did not end the run").is_null()
	mc._close_mission_select()   # _on_load_game_chosen's two steps, without its slot card
	mc.resume_from_slot(SLOT)
	await _frames()


static func _names(items: Array) -> Array[String]:
	var out: Array[String] = []
	for item in items:
		out.append((item as Item).shown_name() if item != null else "")
	return out


func test_a_run_saved_at_camp_loads_back_as_it_was() -> void:
	if await _start_run() == "":
		return
	await _to_camp()
	var before := mc.run
	assert_bool(sm.save_to_slot(SLOT)).override_failure_message("the camp did not save").is_true()
	var save := sm.load_slot(SLOT)
	assert_object(save).is_not_null()
	assert_object(save.run).override_failure_message("the slot holds no run").is_not_null()
	assert_object(save.scenario).override_failure_message("a camp save wrote a board").is_null()
	assert_str(save.mission_path).is_equal(SECOND)

	var index := before.index
	var keys := before.carried.keys()
	var fallen := before.fallen.duplicate()
	var stash := _names(before.stash)
	var owns := before.owns_stash
	var inventories: Dictionary = {}
	for key: String in before.carried:
		inventories[key] = _names(before.carried[key].inventory)
	assert_bool(stash.has(SPOILS)).override_failure_message("fixture: the stash did not carry the spoils").is_true()

	await _leave_and_load()

	assert_object(_card(HubCard)).override_failure_message("loading a camp save did not open the camp").is_not_null()
	assert_bool(mc.at_camp()).is_true()
	assert_object(mc.run).is_not_same(before)
	assert_int(mc.run.index).is_equal(index)
	assert_array(mc.run.carried.keys()).is_equal(keys)
	assert_array(mc.run.fallen).is_equal(fallen)
	assert_array(_names(mc.run.stash)).is_equal(stash)
	assert_bool(mc.run.owns_stash).is_equal(owns)
	assert_str(mc.run.campaign_name).is_equal("SaveTest")
	for key: String in inventories:
		assert_array(_names(mc.run.carried[key].inventory)).override_failure_message(
			"%s's carried kit changed through the save" % key).is_equal(inventories[key])


func test_the_resumed_camps_next_begins_the_next_mission_with_the_roster() -> void:
	var carrier := await _start_run()
	if carrier == "":
		return
	await _to_camp()
	assert_bool(sm.save_to_slot(SLOT)).is_true()
	await _leave_and_load()
	var hub: HubCard = _card(HubCard)
	assert_object(hub).override_failure_message("loading a camp save did not open the camp").is_not_null()
	hub.next_button.pressed.emit()
	await _frames()
	assert_bool(mc.is_deploying()).override_failure_message("Next did not open mission 2's pre-mission screen") \
		.is_true()
	assert_str(sm.last_loaded_path).is_equal(SECOND)
	var unit := _named(carrier)
	assert_object(unit).override_failure_message("the carried unit was not offered").is_not_null()
	var held: Array = unit.inventory.filter(func(i: Item) -> bool: return i != null and i.shown_name() == SPOILS)
	assert_int(held.size()).override_failure_message("the spoils did not ride through the save").is_greater_equal(1)


func test_a_save_mid_battle_in_a_run_is_refused() -> void:
	if await _start_run() == "":
		return
	assert_bool(mc.at_camp()).is_false()
	assert_bool(sm.save_to_slot(SLOT)).override_failure_message("a run saved mid-battle").is_false()
	assert_bool(ScenarioManager.slot_exists(SLOT)).is_false()
	assert_str(ScenarioManager.SAVE_REFUSED_CAMPAIGN).contains("camp")


func test_loading_a_board_slot_ends_a_run() -> void:
	if await _start_run() == "":
		return
	var held := mc.run
	mc.run = null   # a board save is taken outside any run
	assert_bool(sm.save_to_slot(SLOT)).override_failure_message("fixture: the board did not save").is_true()
	mc.run = held
	mc.resume_from_slot(SLOT)
	await _frames()
	assert_object(mc.run).override_failure_message("a board slot left the run standing").is_null()


func test_a_slot_loaded_twice_shares_no_item() -> void:
	if await _start_run() == "":
		return
	await _to_camp()
	assert_bool(sm.save_to_slot(SLOT)).is_true()
	var first := CampaignRun.from_save(sm.load_slot(SLOT).run)
	var second := CampaignRun.from_save(sm.load_slot(SLOT).run)
	assert_bool(first.stash.is_empty()).override_failure_message("fixture: the stash is empty").is_false()
	for item: Item in first.stash:
		assert_bool(second.stash.has(item)).override_failure_message("two loads share a stash item").is_false()
	for key: String in first.carried:
		assert_object(first.carried[key]).is_not_same(second.carried[key])
		for item: Item in first.carried[key].inventory:
			if item != null:
				assert_bool(second.carried[key].inventory.has(item)).override_failure_message(
					"two loads share %s's item" % key).is_false()


# The law: every CampaignRun field is SAVED or SESSION, and CampaignSave holds exactly the SAVED ones and
# its own FILE_ONLY_FIELDS.
func test_every_run_field_is_saved_or_session() -> void:
	var declared: Array[StringName] = CampaignRun.SAVED_FIELDS + CampaignRun.SESSION_FIELDS
	var run := CampaignRun.new(Campaign.new())
	for property: Dictionary in run.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			assert_bool(declared.has(StringName(property["name"]))).override_failure_message(
				"CampaignRun.%s is neither SAVED nor SESSION" % property["name"]).is_true()
	var exported: Array[StringName] = []
	for property: Dictionary in CampaignSave.new().get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			exported.append(StringName(property["name"]))
	exported.sort()
	var saved: Array[StringName] = CampaignRun.SAVED_FIELDS + CampaignSave.FILE_ONLY_FIELDS
	saved.sort()
	assert_array(exported).is_equal(saved)
