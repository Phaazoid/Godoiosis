# Assignments (#1731) and Recovery (#1733): placing carried units at camp, and what Recovery does at the
# camp's Next. The rules are CampaignRun's and Assignment's, so most cases build a run in memory; the
# camp's own Next is driven on the real scene once, since that wire is what a player relies on.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")
const MAIN_SCENE := "res://Scenes/Main.tscn"
const FIRST := "user://__assignments_1731_a.tres"
const SECOND := "user://__assignments_1731_b.tres"
const SAVE_PATH := "user://__assignments_1731_save.tres"
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const ARM := UnitInstance.LimbSlot.ARM_R

var _main: Node


func after_test() -> void:
	if _main != null:
		await DialogFixtures.end_all_dialog(self)
		var game: Node = _main.get_node("GameContainer/GameView/Game")
		for card: Node in game.card_layer.get_children():
			card.free()
		game.scenario_manager.clear_board()
		await await_idle_frame()
		get_tree().root.remove_child(_main)
		_main.free()
		_main = null
	for path: String in [FIRST, SECOND, SAVE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _data(name: String) -> UnitData:
	var data := H.make_unit_data({}, Team.Faction.PLAYER)
	data.display_name = name
	data.base_affinity = [Elemental.Element.FIRE]
	data.base_aura = {Elemental.Element.FIRE: 3}
	return data


# A carried snapshot with `lost` limbs gone, each having taxed the FIRE pool.
static func _entry(name: String, lost: Array[UnitInstance.LimbSlot]) -> ScenarioUnitEntry:
	var entry := ScenarioUnitEntry.new()
	entry.unit_data = _data(name)
	entry.state_saved = true
	entry.affinity = [Elemental.Element.FIRE]
	entry.affinity_saved = true
	entry.aura = {Elemental.Element.FIRE: 3 - lost.size()}
	for slot: UnitInstance.LimbSlot in UnitInstance.LIMB_SHORT:
		entry.limb_states[slot] = UnitInstance.LimbState.NATURAL
	for slot: UnitInstance.LimbSlot in lost:
		entry.limb_states[slot] = UnitInstance.LimbState.EMPTY
		entry.limb_aura_taken[slot] = Elemental.Element.FIRE
	return entry


static func _prosthetic(kind: WeaponData.LimbKind) -> WeaponInstance:
	var template := WeaponData.new()
	template.weapon_type = WeaponData.WeaponType.PROSTHETIC
	template.main_attack = WeaponAttackData.new()
	template.built_in_stat = 4
	var item := WeaponInstance.make(template)
	item.limb_kind = kind
	item.display_name = "Brass Arm" if kind == WeaponData.LimbKind.ARM else "Brass Leg"
	return item


static func _items(list: Array) -> Array[Item]:
	var items: Array[Item] = []
	for item: Item in list:
		items.append(item)
	return items


static func _run(entries: Array[ScenarioUnitEntry]) -> CampaignRun:
	var campaign := Campaign.new()
	campaign.steps = [CampaignStep.of(FIRST, true), CampaignStep.of(SECOND)]
	var run := CampaignRun.new(campaign)
	run.index = 1
	for entry: ScenarioUnitEntry in entries:
		run.carried[entry.unit_data.display_name] = entry
	run.owns_stash = true
	return run


func test_one_placement_per_unit_and_placing_again_moves_it() -> void:
	var run := _run([_entry("Aster", [ARM])])
	assert_str(run.place("Aster", Assignment.Kind.RECOVERY)).is_empty()
	assert_str(run.place("Aster", Assignment.Kind.RECOVERY)).is_empty()
	assert_int(run.placements.size()).is_equal(1)
	assert_array(run.placed_in(Assignment.Kind.RECOVERY)).is_equal(["Aster"])
	run.unplace("Aster")
	assert_bool(run.placements.has("Aster")).is_false()
	assert_bool(run.recovery_picks.has("Aster")).override_failure_message("freeing a unit left its pick") \
		.is_false()


func test_a_kinds_slots_cap_it() -> void:
	var entries: Array[ScenarioUnitEntry] = []
	var slots: int = Assignment.SLOTS[Assignment.Kind.RECOVERY]
	for i in slots + 1:
		entries.append(_entry("Unit%d" % i, [ARM]))
	var run := _run(entries)
	for i in slots:
		assert_str(run.place("Unit%d" % i, Assignment.Kind.RECOVERY)).is_empty()
	assert_str(run.place("Unit%d" % slots, Assignment.Kind.RECOVERY)).is_equal("Recovery is full.")
	assert_str(run.place("Unit0", Assignment.Kind.RECOVERY)).override_failure_message(
		"a placed unit counted its own seat against a full kind").is_empty()


func test_an_unbuilt_kind_refuses_with_its_reason() -> void:
	var run := _run([_entry("Aster", [ARM])])
	for kind: Assignment.Kind in [Assignment.Kind.TRAINING, Assignment.Kind.BONDING, Assignment.Kind.CONTRACT]:
		var refused := run.place("Aster", kind)
		assert_str(refused).override_failure_message("%s took a placement" % Assignment.NAMES[kind]) \
			.starts_with("Not built yet: ")
		assert_str(refused).is_equal(Assignment.block_reason(kind))
	assert_bool(run.placements.is_empty()).is_true()


func test_recovery_refuses_a_unit_with_no_lost_limb() -> void:
	var run := _run([_entry("Whole", [])])
	assert_str(run.place("Whole", Assignment.Kind.RECOVERY)).is_equal("Whole has no lost limb to recover.")


func test_the_pick_cycles_regrow_then_each_fitting_prosthetic() -> void:
	var run := _run([_entry("Aster", [ARM]), _entry("Bram", [ARM])])
	run.stash = _items([_prosthetic(WeaponData.LimbKind.LEG), _prosthetic(WeaponData.LimbKind.ARM)])
	run.place("Aster", Assignment.Kind.RECOVERY)
	assert_that(run.recovery_picks["Aster"]).is_equal(Vector2i(ARM, -1))
	assert_array(run.recovery_options("Aster")).override_failure_message("a leg was offered for an arm") \
		.is_equal([Vector2i(ARM, -1), Vector2i(ARM, 1)])
	run.cycle_recovery("Aster")
	assert_that(run.recovery_picks["Aster"]).is_equal(Vector2i(ARM, 1))
	run.place("Bram", Assignment.Kind.RECOVERY)
	assert_array(run.recovery_options("Bram")).override_failure_message("one prosthetic was offered twice") \
		.is_equal([Vector2i(ARM, -1)])
	run.cycle_recovery("Aster")
	assert_that(run.recovery_picks["Aster"]).is_equal(Vector2i(ARM, -1))


func test_regrowing_takes_its_camps_and_returns_the_aura() -> void:
	var entry := _entry("Aster", [ARM])
	var run := _run([entry])
	var camps: int = Assignment.REGROW_CAMPS
	for camp in camps:
		assert_str(run.place("Aster", Assignment.Kind.RECOVERY)).is_empty()
		run.end_interval()
		assert_bool(run.placements.is_empty()).override_failure_message("the placements outlived the interval") \
			.is_true()
		if camp < camps - 1:
			assert_int(run.regrowth("Aster", ARM)).is_equal(camp + 1)
			assert_int(entry.limb_states[ARM]).is_equal(UnitInstance.LimbState.EMPTY)
	assert_int(entry.limb_states[ARM]).override_failure_message("the limb did not grow back").is_equal(
		UnitInstance.LimbState.NATURAL)
	assert_int(entry.aura[Elemental.Element.FIRE]).override_failure_message("the aura point did not come back") \
		.is_equal(3)
	assert_bool(entry.limb_aura_taken.has(ARM)).is_false()
	assert_bool(run.regrowing.has("Aster")).override_failure_message("a regrown limb kept its progress") \
		.is_false()


func test_placements_and_regrowth_survive_a_camp_save() -> void:
	var run := _run([_entry("Aster", [ARM, UnitInstance.LimbSlot.LEG_L])])
	run.stash = _items([_prosthetic(WeaponData.LimbKind.ARM)])
	run.set_regrowth("Aster", UnitInstance.LimbSlot.LEG_L, 1)
	run.place("Aster", Assignment.Kind.RECOVERY)
	run.cycle_recovery("Aster")
	var pick: Vector2i = run.recovery_picks["Aster"]
	assert_int(ResourceSaver.save(run.to_save(), SAVE_PATH)).is_equal(OK)
	var save := ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE) as CampaignSave
	var back := CampaignRun.from_save(save)
	assert_int(back.placements.get("Aster", -1)).is_equal(Assignment.Kind.RECOVERY)
	assert_that(back.recovery_picks.get("Aster")).is_equal(pick)
	assert_int(back.regrowth("Aster", UnitInstance.LimbSlot.LEG_L)).is_equal(1)
	assert_int(back.carried["Aster"].limb_aura_taken.get(ARM, Elemental.Element.NONE)).is_equal(
		Elemental.Element.FIRE)


# The entry a Fit writes is the shape a capture writes: it lands on a real unit as a fitted limb.
func test_a_fitted_entry_loads_as_a_fitted_unit() -> void:
	var entry := _entry("Aster", [ARM])
	var arm := _prosthetic(WeaponData.LimbKind.ARM)
	assert_bool(entry.fit_prosthetic(ARM, arm)).is_true()
	var unit := H.spawn_unit(self, Team.Faction.PLAYER, Vector2i.ZERO, {}, false)
	entry.apply_unit_state(unit)
	var fitting: UnitInstance.LimbFitting = unit.unit_instance.limbs[ARM]
	assert_int(fitting.state).is_equal(UnitInstance.LimbState.PROSTHETIC)
	assert_object(fitting.prosthetic_item).override_failure_message("the fitted limb did not re-link its item") \
		.is_not_null()
	assert_bool(unit.inventory.has(fitting.prosthetic_item)).is_true()
	assert_int(unit.unit_instance.limb_stat(ARM)).is_equal(4)


# Which pool a loss taxed rides the unit's capture and its load, or regrowth could not return it.
func test_the_taxed_pool_rides_a_capture_and_a_load() -> void:
	var unit := H.spawn_unit(self, Team.Faction.PLAYER, Vector2i.ZERO, {}, false)
	unit.unit_instance.affinity = [Elemental.Element.WATER]
	unit.unit_instance.aura = {Elemental.Element.WATER: 2}
	assert_bool(unit.unit_instance.sever_next_limb()).is_true()
	var slot: UnitInstance.LimbSlot = UnitInstance.MAIM_ROTATION[0]
	assert_int(unit.unit_instance.limbs[slot].aura_taken).is_equal(Elemental.Element.WATER)
	var entry := ScenarioUnitEntry.new()
	entry.unit_data = unit.unit_data
	entry.capture_unit_state(unit)
	assert_int(entry.limb_aura_taken.get(slot, Elemental.Element.NONE)).is_equal(Elemental.Element.WATER)
	var other := H.spawn_unit(self, Team.Faction.PLAYER, Vector2i.ZERO, {}, false)
	entry.apply_unit_state(other)
	assert_int(other.unit_instance.limbs[slot].aura_taken).is_equal(Elemental.Element.WATER)


# THE WIRE: the camp's own Next is what fits the prosthetic and takes it out of the stash.
func test_fit_happens_at_the_camps_next() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	var game: Node = _main.get_node("GameContainer/GameView/Game")
	var mc: MissionController = game.mission_controller
	var sm: ScenarioManager = game.scenario_manager
	mc._close_mission_select()
	sm.clear_board()
	for x in range(6):
		game.grid.paint(Vector2i(x, 0), GRASS_SOURCE, GRASS_ATLAS)
	assert_int(ResourceSaver.save(sm.capture_scenario("assignments_1731", true), SECOND)).is_equal(OK)
	sm.clear_board()
	await await_idle_frame()

	var entry := _entry("Aster", [ARM])
	var run := _run([entry])
	var arm := _prosthetic(WeaponData.LimbKind.ARM)
	run.stash = _items([arm])
	run.place("Aster", Assignment.Kind.RECOVERY)
	run.cycle_recovery("Aster")
	assert_that(run.recovery_picks["Aster"]).override_failure_message("fixture: the pick is not the Fit") \
		.is_equal(Vector2i(ARM, 0))
	mc.run = run
	mc._open_camp()
	await await_idle_frame()
	var hub: HubCard = null
	for child: Node in game.card_layer.get_children():
		if child is HubCard:
			hub = child
	assert_object(hub).override_failure_message("the camp did not open").is_not_null()
	assert_int(entry.limb_states[ARM]).override_failure_message("the arm was fitted before the camp's Next") \
		.is_equal(UnitInstance.LimbState.EMPTY)
	hub.next_button.pressed.emit()
	await await_idle_frame()
	assert_int(entry.limb_states[ARM]).override_failure_message("the camp's Next fitted nothing") \
		.is_equal(UnitInstance.LimbState.PROSTHETIC)
	assert_bool(run.stash.has(arm)).override_failure_message("the fitted prosthetic stayed in the stash") \
		.is_false()
	assert_bool(run.placements.is_empty()).is_true()
