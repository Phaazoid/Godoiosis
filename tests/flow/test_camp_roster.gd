# The camp's live company (#1730): CampRoster stands a run's carried units up as real Units and writes them
# back. Run on the real game scene, since the spawn is game.gd's, over runs built in memory.
#
# THE FIRST CASE IS THE FEATURE'S RISKIEST ASSUMPTION: opening and closing with no edits loses nothing. It
# walks CARRIED_FIELDS, so a field added later is covered by being classified. Items compare by content,
# since a capture copies them.
#
# save_dir is redirected before the scene boots, so no case can touch the dev's own slots.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")
const MAIN_SCENE := "res://Scenes/Main.tscn"
const FIRST := "user://__camp_roster_1730_a.tres"
const SECOND := "user://__camp_roster_1730_b.tres"
const TEST_SAVE_DIR := "user://__test_saves_1730_roster/"
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const ZONE_CELLS := 5
const ARM := UnitInstance.LimbSlot.ARM_R
const LEG := UnitInstance.LimbSlot.LEG_L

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


# --- fixtures -------------------------------------------------------------------------------------

func _run() -> CampaignRun:
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, true), CampaignStep.of(SECOND)]
	var run := CampaignRun.new(campaign, "CampTest")
	run.index = 1   # as close_mission leaves it after the first step
	run.owns_stash = true
	return run


static func _weapon(name: String, kind := WeaponData.WeaponType.CARBINE) -> WeaponInstance:
	var template := WeaponData.new()
	template.weapon_type = kind
	template.main_attack = WeaponAttackData.new()
	var weapon := WeaponInstance.make(template)
	weapon.display_name = name
	return weapon


static func _prosthetic(name: String, kind := WeaponData.LimbKind.ARM) -> WeaponInstance:
	var item := _weapon(name, WeaponData.WeaponType.PROSTHETIC)
	item.template.built_in_stat = 4
	item.limb_kind = kind
	return item


# A unit as a victory hands it over: spawned, dressed by `dress`, captured, its battle forgotten.
func _carry(run: CampaignRun, key: String, dress := Callable()) -> void:
	var data := H.make_unit_data({}, Team.Faction.PLAYER)
	data.display_name = key
	data.base_affinity = [Elemental.Element.FIRE]
	data.base_aura = {Elemental.Element.FIRE: 3}
	_carry_data(run, key, data, dress)


func _carry_data(run: CampaignRun, key: String, data: UnitData, dress := Callable()) -> void:
	var unit: Unit = game.spawn_reserve_unit(data)
	if dress.is_valid():
		dress.call(unit)
	var entry := ScenarioUnitEntry.new()
	entry.unit_data = data
	entry.capture_unit_state(unit)
	entry.forget_battle()
	run.carried[key] = entry
	unit.get_parent().remove_child(unit)
	unit.free()


# Loses `slot` to a blow, its aura point with it, then wears `item` there.
static func _fit(unit: Unit, slot: UnitInstance.LimbSlot, item: WeaponInstance) -> void:
	_lose(unit, slot)
	unit.add_item(item)
	unit.unit_instance.install_prosthetic(slot, item)


static func _lose(unit: Unit, slot: UnitInstance.LimbSlot) -> void:
	while unit.unit_instance.limbs[slot].state == UnitInstance.LimbState.NATURAL:
		unit.unit_instance.sever_next_limb()


# --- equality by content ---------------------------------------------------------------------------

# "" when the two hold the same content, else the path to the first difference.
static func _diff(a: Variant, b: Variant, at: String) -> String:
	if typeof(a) != typeof(b):
		return "%s: %s became %s" % [at, a, b]
	if a is Array:
		if a.size() != b.size():
			return "%s: %d entries became %d" % [at, a.size(), b.size()]
		for i in a.size():
			var inner := _diff(a[i], b[i], "%s[%d]" % [at, i])
			if inner != "":
				return inner
		return ""
	if a is Dictionary:
		if a.size() != b.size():
			return "%s: %s became %s" % [at, a, b]
		for key: Variant in a:
			if not b.has(key):
				return "%s lost %s" % [at, key]
			var inner := _diff(a[key], b[key], "%s{%s}" % [at, key])
			if inner != "":
				return inner
		return ""
	if a is Resource and b is Resource and a != b:
		if a.get_script() != b.get_script():
			return "%s changed class" % at
		for property: Dictionary in a.get_property_list():
			if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var name: String = property["name"]
				var inner := _diff(a.get(name), b.get(name), "%s.%s" % [at, name])
				if inner != "":
					return inner
		return ""
	return "" if a == b else "%s: %s became %s" % [at, a, b]


# Every carried field of every unit, as it was.
static func _copy_carried(run: CampaignRun) -> Dictionary:
	var copy: Dictionary = {}
	for key: String in run.carried:
		copy[key] = CampaignRun._copy_entry(run.carried[key])
	return copy


static func _names(items: Array) -> Array[String]:
	var out: Array[String] = []
	for item: Item in items:
		if item != null:
			out.append(item.shown_name())
	return out


# --- the round trip ---------------------------------------------------------------------------------

func test_opening_and_closing_with_no_edits_loses_nothing() -> void:
	var run := _run()
	# Every carried field away from its default: a job, a trained stat, a reduced proficiency, a lost limb
	# and a fitted one, a gun in hand that is not the first thing carried, worn armour, a burned vial.
	var jobs := JobCatalog.get_jobs().keys()
	_carry(run, "Zed", func(unit: Unit) -> void:
		unit.unit_instance.stats[Stats.Stat.STR] = 9
		unit.unit_instance.set_proficiency(WeaponData.WeaponType.CARBINE, 1)
		unit.unit_instance.is_alkahest_affine = true
		if not jobs.is_empty():
			unit.set_sole_job(String(jobs[0]))
		_fit(unit, ARM, _prosthetic("Brass Arm"))
		_lose(unit, LEG)
		unit.add_item(_weapon("First"))
		unit.add_item(_weapon("Second"))
		var plate := ArmorData.new()
		plate.display_name = "Plate"
		unit.add_item(plate)
		unit.equipped_weapon = unit.inventory[2] as EquippableData
		unit.worn_armor = plate
		unit.attunement = VialData.new())
	_carry(run, "Aster")
	# ...and the shipped cast, whose kits the fixture cannot guess at.
	var characters := UnitCatalog.get_characters()
	for key: Variant in characters:
		_carry_data(run, String(key), characters[key])
	run.stash.append(_weapon("Loose"))
	run.stash.append(_prosthetic("Spare Arm"))

	var before := _copy_carried(run)
	var stash := CampaignRun._copy_items(run.stash)
	var zed: ScenarioUnitEntry = before["Zed"]
	assert_int(zed.equipped_index).override_failure_message("fixture: the hand is not on the third item").is_equal(2)
	assert_int(zed.worn_armor_index).is_equal(3)
	assert_dict(zed.limb_prosthetic_items).is_not_empty()
	assert_dict(zed.limb_aura_taken).is_not_empty()

	var camp := CampRoster.open(game, run)
	assert_int(camp.units.size()).is_equal(before.size())
	camp.close()

	assert_array(run.carried.keys()).override_failure_message("the offer order moved").is_equal(before.keys())
	for key: String in before:
		for field: StringName in ScenarioUnitEntry.CARRIED_FIELDS:
			assert_str(_diff(before[key].get(field), run.carried[key].get(field), "%s.%s" % [key, field])).is_empty()
	assert_str(_diff(stash, run.stash, "stash")).is_empty()
	assert_bool(run.owns_stash).is_true()
	# The comparison itself can fail: two different kits read as different.
	assert_str(_diff(before["Zed"].inventory, before["Aster"].inventory, "kits")).is_not_empty()


# --- what an edit reaches ---------------------------------------------------------------------------

# The next mission's board, on the first shipped roster. False when none ships.
func _author_next() -> bool:
	var names: Array[String] = RosterCatalog.saved_rosters()
	if names.is_empty():
		push_warning("no rosters are shipped, so the next mission's draw cannot be exercised")
		return false
	for x in range(ZONE_CELLS * 2):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	for x in range(ZONE_CELLS):
		game.zone_manager.paint_cell("landing", ZoneManager.Kind.DEPLOYMENT, Vector2i(x, 0))
	sm.current_roster = names[0]
	sm.current_deployment_cap = 2
	assert_int(ResourceSaver.save(sm.capture_scenario("camp_1730", true), SECOND)).is_equal(OK)
	sm.clear_board()
	return true


# A mod with a weapon family it fits, and that weapon.
static func _fitting(mods: Array[WeaponModData]) -> WeaponInstance:
	for item: Item in ItemCatalog.everything():
		var weapon := item.copy_for_grant() as WeaponInstance
		if weapon == null or weapon is ProstheticWeaponInstance:
			continue
		for mod: WeaponModData in mods:
			if weapon.can_fit(0, mod):
				weapon.display_name = "Fitted"
				return weapon
	return null


func test_gear_a_mod_and_a_job_reach_the_next_mission_through_a_camp_save() -> void:
	if not _author_next():
		return
	var run := _run()
	run.stash.append(_weapon("Handed Over"))
	_carry(run, "Aster", func(unit: Unit) -> void: unit.add_item(_weapon("Put Away")))
	var mods := WeaponModCatalog.all_mods()
	var rifle := _fitting(mods)
	if rifle != null:
		run.stash.append(rifle)

	var camp := CampRoster.open(game, run)
	var unit := camp.units[0]
	assert_str(camp.loadout.move(camp.loadout.stash[0], null, unit)).is_empty()
	assert_str(camp.loadout.move(unit.inventory[0], unit, null)).is_empty()
	var fitted: WeaponModData = null
	if rifle != null:
		var held := camp.loadout.stash.filter(func(i: Item) -> bool: return i.shown_name() == "Fitted")[0] as WeaponInstance
		for mod: WeaponModData in mods:
			if held.fit(0, mod):
				fitted = mod
				break
		assert_str(camp.loadout.move(held, null, unit)).is_empty()
	var job := "" if camp.loadout.available_jobs.is_empty() else camp.loadout.available_jobs[0]
	assert_str(camp.loadout.set_job(unit, job)).is_empty()
	camp.close()
	assert_array(_names(run.stash)).is_equal(["Put Away"])

	mc.run = run
	mc._at_camp = true
	assert_bool(sm.save_to_slot(1)).override_failure_message("the camp did not save").is_true()
	mc._at_camp = false
	mc.run = CampaignRun.from_save(sm.load_slot(1).run)
	mc.begin_mission(SECOND)
	await await_idle_frame()
	var drawn: Unit = null
	for candidate: Unit in mc.roster_units():
		if candidate.get_unit_name() == "Aster":
			drawn = candidate
	assert_object(drawn).override_failure_message("the next mission did not draw the unit").is_not_null()
	assert_array(_names(drawn.inventory)).contains(["Handed Over"])
	assert_array(_names(drawn.inventory)).not_contains(["Put Away"])
	assert_array(_names(mc.loadout().stash)).is_equal(["Put Away"])
	if job != "":
		assert_array(drawn.unit_instance.jobs).is_equal([job])
	if fitted != null:
		var carried := drawn.inventory.filter(func(i: Item) -> bool:
			return i != null and i.shown_name() == "Fitted")[0] as WeaponInstance
		assert_int(carried.space_holding(fitted)).override_failure_message("the fitted mod was lost").is_equal(0)


# The next board names no roster: the stash is still the run's, and still there afterwards.
func test_a_next_mission_with_no_roster_keeps_the_stash() -> void:
	var run := _run()
	_carry(run, "Aster")
	run.stash.append(_weapon("Loose"))
	var camp := CampRoster.open(game, run)
	assert_array(_names(camp.loadout.stash)).is_equal(["Loose"])
	camp.close()
	assert_array(_names(run.stash)).is_equal(["Loose"])


# The finished mission's reserve is still standing when the camp opens, and it is not the camp's to free.
func test_closing_frees_only_the_camps_own_units() -> void:
	var data := H.make_unit_data({}, Team.Faction.PLAYER)
	var bystander: Unit = game.spawn_reserve_unit(data)
	var run := _run()
	_carry(run, "Aster")
	var camp := CampRoster.open(game, run)
	camp.close()
	assert_array(game.reserve_root.get_children()).is_equal([bystander])


# --- taking a prosthetic off (#1733) -----------------------------------------------------------------

func test_a_limb_taken_off_goes_to_the_stash_costs_no_aura_and_regrows() -> void:
	var run := _run()
	_carry(run, "Isaac", func(unit: Unit) -> void: _fit(unit, ARM, _prosthetic("Brass Arm")))
	var taxed: int = run.carried["Isaac"].aura[Elemental.Element.FIRE]
	assert_int(taxed).override_failure_message("fixture: the loss taxed nothing").is_equal(2)

	var camp := CampRoster.open(game, run)
	var unit := camp.units[0]
	var arm := unit.inventory[0]
	assert_bool(camp.loadout.is_fitted_limb(arm, unit)).is_true()
	var with_arm := unit.get_effective_stat(Stats.Stat.STR)
	assert_str(camp.loadout.move(arm, unit, null)).is_empty()
	assert_bool(unit.unit_instance.has_missing_arm()).is_true()
	assert_int(unit.get_effective_stat(Stats.Stat.STR)).is_less(with_arm)
	assert_bool(unit.inventory.has(arm)).is_false()
	camp.close()

	var entry := run.carried["Isaac"]
	assert_array(_names(run.stash)).is_equal(["Brass Arm"])
	assert_array(entry.lost_limbs()).is_equal([ARM])
	assert_int(entry.aura[Elemental.Element.FIRE]).override_failure_message("the limb was taxed twice").is_equal(taxed)
	assert_dict(entry.limb_prosthetic_items).is_empty()
	assert_bool(entry.regrow_limb(ARM)).is_true()
	assert_int(entry.aura[Elemental.Element.FIRE]).override_failure_message(
		"regrowing did not give the point back").is_equal(taxed + 1)


# The other half of the switch: a Loadout nobody told otherwise still refuses.
func test_only_the_camp_lifts_a_fitted_limb() -> void:
	var run := _run()
	_carry(run, "Isaac", func(unit: Unit) -> void: _fit(unit, ARM, _prosthetic("Brass Arm")))
	var camp := CampRoster.open(game, run)
	var unit := camp.units[0]
	camp.loadout.limbs_come_off = false
	assert_str(camp.loadout.lift_block_reason(unit.inventory[0], unit)).is_equal(unit.remove_block_reason(0))
	assert_str(camp.loadout.move(unit.inventory[0], unit, null)).is_not_empty()
	assert_bool(unit.unit_instance.has_missing_arm()).is_false()
	camp.close()


# --- Recovery's picks ----------------------------------------------------------------------------------

# A run whose Isaac waits on Recovery for the second of two arms, behind a loose gun.
func _recovering() -> CampaignRun:
	var run := _run()
	_carry(run, "Isaac", func(unit: Unit) -> void: _lose(unit, ARM))
	_carry(run, "Marco", func(unit: Unit) -> void: unit.add_item(_weapon("Marco's Gun")))
	run.stash.append(_weapon("Loose"))
	run.stash.append(_prosthetic("Tin Arm"))
	run.stash.append(_prosthetic("Brass Arm"))
	assert_str(run.place("Isaac", Assignment.Kind.RECOVERY)).is_empty()
	run.recovery_picks["Isaac"] = Vector2i(ARM, 2)
	return run


func test_recovery_still_fits_the_chosen_arm_after_the_stash_moves() -> void:
	var run := _recovering()
	var camp := CampRoster.open(game, run)
	var marco := camp.units[1]
	assert_str(camp.loadout.move(camp.loadout.stash[0], null, marco)).is_empty()
	camp.close()
	assert_array(_names(run.stash)).is_equal(["Tin Arm", "Brass Arm"])
	run.end_interval()
	assert_array(_names(run.carried["Isaac"].inventory)).override_failure_message(
		"Recovery fitted something else, or nothing").is_equal(["Brass Arm"])
	assert_array(_names(run.stash)).is_equal(["Tin Arm"])


func test_the_arm_recovery_chose_stays_in_the_stash_and_says_why() -> void:
	var run := _recovering()
	var camp := CampRoster.open(game, run)
	var brass := camp.loadout.stash[2]
	var refusal := camp.loadout.lift_block_reason(brass, null)
	assert_str(refusal).contains("Isaac")
	assert_str(camp.loadout.move(brass, null, camp.units[1])).is_equal(refusal)
	assert_bool(camp.loadout.stash.has(brass)).is_true()
	assert_str(camp.loadout.lift_block_reason(camp.loadout.stash[1], null)).override_failure_message(
		"the arm nobody chose is held too").is_empty()
	camp.close()


func test_the_waiting_unit_keeps_a_free_slot_and_says_why() -> void:
	var run := _recovering()
	var camp := CampRoster.open(game, run)
	var isaac := camp.units[0]
	while isaac.inventory.count(null) > 1:
		camp.loadout.stash.append(_weapon("Filler"))
		assert_str(camp.loadout.move(camp.loadout.stash.back(), null, isaac)).is_empty()
	var refusal := camp.loadout.move_block_reason(camp.loadout.stash[0], null, isaac)
	assert_str(refusal).contains("Isaac")
	assert_str(camp.loadout.move(camp.loadout.stash[0], null, isaac)).is_equal(refusal)
	camp.close()
	run.end_interval()
	assert_array(_names(run.carried["Isaac"].inventory)).contains(["Brass Arm"])


# --- the hub's row ------------------------------------------------------------------------------------

func _on_card_layer(type) -> Node:
	for child: Node in game.card_layer.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			return child
	return null


# After a camp save loads there is no board at all; the Roster row opens there just the same.
func test_the_roster_opens_after_a_camp_save_loads() -> void:
	var run := _run()
	_carry(run, "Aster", func(unit: Unit) -> void: unit.add_item(_weapon("Kept")))
	mc.run = run
	mc._at_camp = true
	assert_bool(sm.save_to_slot(1)).is_true()
	mc._at_camp = false
	mc.resume_from_slot(1)
	await await_idle_frame()
	var hub: HubCard = _on_card_layer(HubCard)
	assert_object(hub).is_not_null()
	hub.roster_button.pressed.emit()
	await await_idle_frame()
	var screen: CampRosterScreen = _on_card_layer(CampRosterScreen)
	assert_object(screen).override_failure_message("the Roster row opened nothing").is_not_null()
	assert_array(_names(screen._units()[0].inventory)).is_equal(["Kept"])
	screen.back_button.pressed.emit()
	await await_idle_frame()
	assert_object(_on_card_layer(CampRosterScreen)).is_null()
	assert_array(_names(mc.run.carried["Aster"].inventory)).is_equal(["Kept"])
	assert_int(game.reserve_root.get_child_count()).is_equal(0)
