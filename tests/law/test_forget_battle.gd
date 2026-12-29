# ScenarioUnitEntry.forget_battle is the ONE statement of what a campaign's mission boundary drops (#1724).
#
# Two halves. Every @export field is classified PLACEMENT, BATTLE or CARRIED, so a field added later
# cannot slip past the boundary unsorted. And a unit captured mid-battle, forgotten and applied to a fresh
# spawn reads like a fresh unit on every battle-scoped reading, while what it carries survives.
extends GdUnitTestSuite

const H := preload("res://tests/support/squad_fixtures.gd")


func _exported_fields() -> Array[StringName]:
	var names: Array[StringName] = []
	for prop: Dictionary in ScenarioUnitEntry.new().get_property_list():
		var usage: int = prop["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			names.append(StringName(prop["name"]))
	return names


func test_every_field_is_classified_once() -> void:
	var lists: Array = [ScenarioUnitEntry.PLACEMENT_FIELDS, ScenarioUnitEntry.BATTLE_FIELDS,
		ScenarioUnitEntry.CARRIED_FIELDS]
	for field: StringName in _exported_fields():
		var homes := lists.filter(func(list: Array) -> bool: return list.has(field)).size()
		assert_int(homes).override_failure_message(
			"ScenarioUnitEntry.%s is in %d of the three field lists; a boundary must know what to do with it" % [field, homes]
		).is_equal(1)
	var all: Array[StringName] = _exported_fields()
	for list: Array in lists:
		for field: StringName in list:
			assert_bool(all.has(field)).override_failure_message(
				"%s is listed but is not an @export field" % field).is_true()


func _carbine_with_watch() -> CarbineWeaponInstance:
	var template := WeaponData.new()
	template.weapon_type = WeaponData.WeaponType.CARBINE
	template.main_attack = WeaponAttackData.new()
	var watch := WeaponAttackData.new()
	watch.display_name = "Overwatch"
	watch.can_overwatch = true
	template.extra_attacks = [watch]
	return WeaponInstance.make(template) as CarbineWeaponInstance


func test_a_forgotten_unit_reads_like_a_fresh_one() -> void:
	var a: Unit = H.spawn_unit(self, Team.Faction.PLAYER, Vector2i.ZERO, {}, false)
	var carbine := _carbine_with_watch()
	a.add_item(carbine)
	var vial := VialData.new()
	vial.element = Elemental.Element.EARTH
	a.add_item(vial)
	assert_str(a.use_vial(a.inventory.find(vial))).is_equal("")
	a.unit_instance.sever_next_limb()
	var footprint: Array[Vector2i] = [Vector2i(2, 0), Vector2i(3, 0)]
	a.arm_watch(Vector2i.ZERO, Vector2i(2, 0), footprint, carbine.template.extra_attacks[0])
	assert_object(a.watch).is_not_null()   # setup
	carbine.shots_remaining = 1
	a.element_states.append(Elemental.State.WET)
	a.apply_stat_effect(StatEffect.make("Tonic", {Stats.Stat.CON: 6}, 3))
	a.wounded = true
	a.in_crisis = true
	a.crisis_surge_pending = true
	a.set_current_hp(1)
	a.restore_lifecycle(Unit.LifecycleState.DOWNED, 2, 1)

	var entry := ScenarioUnitEntry.new()
	entry.capture_unit_state(a)
	entry.forget_battle()
	var carried: Unit = H.spawn_unit(self, Team.Faction.PLAYER, Vector2i(9, 9), {}, false)
	entry.apply_unit_state(carried)
	var fresh: Unit = H.spawn_unit(self, Team.Faction.PLAYER, Vector2i(5, 5), {}, false)

	# The battle half reads like a fresh unit's.
	assert_int(carried.lifecycle_state).is_equal(fresh.lifecycle_state)
	assert_int(carried.downed_turns_remaining).is_equal(fresh.downed_turns_remaining)
	assert_int(carried.water_turns_remaining).is_equal(fresh.water_turns_remaining)
	assert_bool(carried.wounded).override_failure_message("a carried unit arrived Wounded").is_false()
	assert_bool(carried.in_crisis).is_false()
	assert_bool(carried.crisis_surge_pending).is_false()
	assert_array(carried.element_states).is_empty()
	assert_array(carried.stat_effects).is_empty()
	assert_object(carried.watch).is_null()
	assert_int(carried.get_current_hp()).override_failure_message("a carried unit did not arrive at full HP") \
		.is_equal(carried.get_max_hp())
	var reloaded := carried.inventory.filter(func(i: Item) -> bool: return i is CarbineWeaponInstance)
	assert_int(reloaded.size()).is_equal(1)
	assert_int((reloaded[0] as CarbineWeaponInstance).shots_remaining) \
		.is_equal(_carbine_with_watch().shots_remaining)

	# The carried half survives: the limb, and the vial's charge (#1724 ruling).
	assert_int(carried.unit_instance.limbs[UnitInstance.MAIM_ROTATION[0]].state) \
		.is_equal(UnitInstance.LimbState.EMPTY)
	assert_object(carried.attunement).override_failure_message("the vial's charge did not carry").is_not_null()


func test_placed_as_takes_the_roster_entrys_placement_and_keeps_the_unit() -> void:
	var authored := ScenarioUnitEntry.new()
	authored.must_survive = true
	authored.ai_profile = "Cautious"
	authored.squad_id = 2
	authored.is_leader = true
	authored.squad_name = "Escort"
	var snapshot := ScenarioUnitEntry.new()
	snapshot.jobs = ["Scout"]
	snapshot.limb_states = {UnitInstance.LimbSlot.ARM_R: UnitInstance.LimbState.EMPTY}

	var placed := snapshot.placed_as(authored)

	for field: StringName in ScenarioUnitEntry.PLACEMENT_FIELDS:
		assert_that(placed.get(field)).override_failure_message("%s was not taken from the roster entry" % field) \
			.is_equal(authored.get(field))
	assert_array(placed.jobs).is_equal(["Scout"])
	assert_int(placed.limb_states.size()).is_equal(1)
	assert_bool(snapshot.must_survive).override_failure_message("placed_as wrote into the carried snapshot").is_false()
