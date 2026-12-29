extends Resource
class_name ScenarioUnitEntry

# One saved unit's snapshot inside a ScenarioData (the persistence seam, #8): spawn cell,
# squad membership, and the UnitInstance state that survives missions (#83) — stats, HP,
# inventory, limbs, proficiency, aura, jobs. What ScenarioManager reads on save
# and writes back on load.

@export var unit_data: UnitData
# The reference/snapshot fork (#177) — affinity_saved's pattern widened to the whole state block.
# TRUE (the default, so every pre-#177 save reads as the snapshot it is): the fields below are a
# captured snapshot and apply_unit_state replays them. FALSE: this entry is a REFERENCE — unit_data
# points at a standalone character file, nothing below was captured, and the loader must NOT call
# apply_unit_state (the spawn's own initialize + starting kit are the whole answer).
@export var state_saved := true
@export var cell: Vector2i
# Entries sharing an id form one squad; -1 = solo. The id is also the squad's index in
# SquadManager.squads when it was saved, which is the acting order a load restores (#1566).
@export var squad_id := -1
@export var is_leader := false
@export var squad_name := ""
@export var squad_archetype: AIArchetype.Type = AIArchetype.Type.FACTION_DEFAULT
@export var squad_zone := ""   # only meaningful on the leader's entry; "" = none
# The Sentry post (Squad.home_cell, #1564), on the leader's entry beside the zone. A FULL capture writes
# the live post; an authored save writes none, and none is the authored rule: the post is the leader's
# spawn cell. A flag of its own because NO_HOME is a legal live post (a fresh solo's is fixed by its
# first Sentry turn) -- affinity_saved's reason.
@export var squad_home_saved := false
@export var squad_home_cell: Vector2i
# Does the mission END if this unit dies (#572)? Authored per PLACEMENT, not per character: the same
# person can be the VIP on one board and an ordinary soldier on the next, so this belongs here and
# not on UnitData.
#
# NO STABLE ID ANYWHERE, and that is the design. #572 was sized on the premise that a mission has to
# NAME the unit it protects -- which needs an identity field ScenarioUnitEntry does not have. It does
# not: the condition's subject is marked WHERE THE SUBJECT LIVES, exactly as a CAPTURE objective's
# subject is marked by painting a zone rather than by naming one on ScenarioData. "Which person is
# this" is a real question and #501 will ask it; a half-answer built here would be the one to beat.
#
# Read through apply_placement, OUTSIDE the #177 reference/snapshot fork -- a reference entry
# (state_saved = false) never calls apply_unit_state, and a VIP must survive that.
@export var must_survive := false
# Which AI profile this unit plays (#1230), by FILE NAME under AIProfiles.PROFILE_DIR; "" = Hard.
# A name, never a reference: ScenarioData.look_preset's two reasons. Outside the #177 fork with
# must_survive, so a reference entry keeps it.
@export var ai_profile := ""
@export var jobs: Array[String] = []

# --- UnitInstance state (#83). All additive: a pre-#83 save reads defaults, and every
# default below means "not saved — keep initialize()'s result". ---
@export var stats: Dictionary[Stats.Stat, int] = {}
@export var current_hp := -1     # -1 = unsaved; live HP is always >= 1
@export var inventory: Array[Item] = []
@export var equipped_index := -1   # into inventory; -1 = unarmed. Replaced the equipped_weapon copy (#83).
@export var worn_armor_index := -1   # into inventory; -1 = unarmored. Mirrors equipped_index (#65).
@export var weapon_proficiency: Dictionary[WeaponData.WeaponType, int] = {}
@export var aura: Dictionary[Elemental.Element, int] = {}
@export var affinity: Array[Elemental.Element] = []
@export var is_alkahest_affine := false
@export var affinity_saved := false   # sentinel: empty affinity is a LEGAL value, can't double as "unsaved"
@export var limb_states: Dictionary[UnitInstance.LimbSlot, UnitInstance.LimbState] = {}
@export var limb_prosthetic_stats: Dictionary[UnitInstance.LimbSlot, int] = {}   # placeholder fittings (no real item)
@export var limb_prosthetic_items: Dictionary[UnitInstance.LimbSlot, int] = {}   # index into inventory; re-linked on load
@export var limb_aura_taken: Dictionary[UnitInstance.LimbSlot, Elemental.Element] = {}   # LimbFitting.aura_taken, a taxed slot only

# --- Battle-scoped state (#87): a save is a true mid-battle snapshot, captured explicitly
# (not @export'd on Unit/WeaponInstance, so a mission boundary still resets for free). ---
@export var weapon_battle_states: Dictionary[int, Dictionary] = {}   # inventory index -> that weapon's own keys
@export var element_states: Array[Elemental.State] = []
# The burned vial this unit is attuned to (#697), or null. In this block, but a campaign's mission
# boundary CARRIES it (#1724 ruling: a vial is a scarce item), so it is a CARRIED_FIELD.
@export var attunement: VialData = null
@export var stat_effects: Array[StatEffect] = []
@export var lifecycle_state: Unit.LifecycleState = Unit.LifecycleState.ACTIVE   # DEAD never saves: a corpse is absent, not stored
@export var downed_turns_remaining := -1   # -1 = not counting, same sentinel Unit uses
@export var water_turns_remaining := -1   # the water's own countdown (#1779); -1 = not in the water
@export var wounded := false   # went down this battle (#1174)
@export var in_crisis := false
@export var crisis_surge_pending := false
@export var squad_has_acted := false   # LEADER's entry only, beside squad_name/archetype/zone
# The Guard this unit had armed (#414), as an INDEX into ScenarioData.unit_entries — a live Unit ref
# cannot serialize and a name is not unique, so this is the limb_prosthetic_items re-link pattern.
# -1 = guarding nobody. Written and re-linked by ScenarioManager (a pair needs every entry to exist
# first), not by capture_unit_state/apply_unit_state, which only ever see one unit.
@export var guard_ward_index := -1
@export var guard_spent := false
# Arm order (#1565): this Guard's RANK among the board's armed Guards, 1 = oldest, written by a FULL
# capture beside the link. 0 = not saved, which arms in load order: an authored board, a save before it.
@export var guard_sequence := 0

# The Overwatch this unit had armed (#413). Unlike a Guard it names no second unit, so it needs no
# re-link and capture_unit_state/apply_unit_state own it like the rest of the battle state.
#
# `watch_cells` EMPTY is the "no watch" sentinel, and it is the field's own default — a watch with an
# empty footprint is not a thing that can exist (Unit.arm_watch refuses one), so nothing is lost.
# The footprint is STORED rather than re-derived on load: freezing it is the mechanic, and asking
# Reach again would be a second authority for geometry that is deliberately not re-asked.
#
# The attack is an INDEX into the watcher's own selectable attacks rather than a Resource reference —
# equipped_index's pattern, and the reason is #253's: a dangling ext_resource can fail the whole
# scenario load, while a stale index degrades to "no watch". A carving the wielder's aura no longer
# channels is the one way it can drift, and losing the watch is the right answer there anyway.
@export var watch_anchor := Vector2i.ZERO
@export var watch_aim := Vector2i.ZERO
@export var watch_cells: Array[Vector2i] = []
# Where each of the watch's paths ends in watch_cells (#1057) -- Watch.path_lengths saved. Absent in
# every save before it, which reads as ONE path: the line that save always held, single-target.
@export var watch_path_lengths: Array[int] = []
# Where its tile effect lands (#894) -- Watch.effect_cells saved. Empty in every save before it, which
# is right: no attack laid an effect on a shape of its own.
@export var watch_effect_cells: Array[Vector2i] = []
@export var watch_attack_index := -1
@export var watch_spent := false
@export var watch_cancelled := false   # #810: broken by a blow -- a third ending beside spent
# The form it armed with (#695): Watch.empowered and Watch.leans_on_vial saved. False in every save
# before it, which is right: no carving had a form.
@export var watch_empowered := false
@export var watch_leans_on_vial := false
# Arm order (#1565): this watch's RANK among the board's watches, 1 = oldest. A board-wide fact, so
# ScenarioManager writes it once every entry exists, on a FULL capture only; 0 = not saved (guard_sequence's).
@export var watch_sequence := 0

# What this entry says about the unit's place in the MISSION -- the VIP flag, the AI profile, and a
# leader's squad name, AI archetype, zone and post. The ONE writer for both loaders (#46): the headless one never
# copied these, so every saved Sentry rushed and no escort could be lost. Outside the #177 fork,
# since a VIP or a sentry is usually cast. Called right after the spawn, which made the solo squad.
# A THIRD caller since #1456, the pre-mission draw, hands it a RESERVE unit, which has no squad yet:
# the unit's half still lands, the squad's has nothing to land on.
func apply_placement(unit: Unit) -> void:
	unit.must_survive = must_survive
	unit.ai_profile = ai_profile
	if squad_id == -1 or not is_leader or unit.squad == null:
		return
	unit.squad.squad_name = squad_name
	unit.squad.archetype = squad_archetype
	unit.squad.zone_name = squad_zone
	unit.squad.home_cell = squad_home_cell if squad_home_saved else cell

# Every @export field, sorted by what a campaign's mission boundary does with it (#1724).
# tests/law/test_forget_battle.gd refuses a field missing from all three, so a new one is classified.
# PLACEMENT: the board's, never the unit's. A carried unit takes them from the roster entry it replaces.
const PLACEMENT_FIELDS: Array[StringName] = [&"cell", &"squad_id", &"is_leader", &"squad_name",
	&"squad_archetype", &"squad_zone", &"squad_home_saved", &"squad_home_cell", &"must_survive",
	&"ai_profile"]
# BATTLE: what a boundary drops. A field's own default is the reset value (current_hp -1 = full).
const BATTLE_FIELDS: Array[StringName] = [&"current_hp", &"weapon_battle_states", &"element_states",
	&"stat_effects", &"lifecycle_state", &"downed_turns_remaining", &"water_turns_remaining",
	&"wounded", &"in_crisis", &"crisis_surge_pending", &"squad_has_acted", &"guard_ward_index", &"guard_spent", &"guard_sequence",
	&"watch_anchor", &"watch_aim", &"watch_cells", &"watch_path_lengths", &"watch_effect_cells",
	&"watch_attack_index", &"watch_spent", &"watch_cancelled", &"watch_empowered",
	&"watch_leans_on_vial", &"watch_sequence"]
# CARRIED: the unit's own, kept across the boundary. attunement carries by ruling (#1724: a vial is scarce).
const CARRIED_FIELDS: Array[StringName] = [&"unit_data", &"state_saved", &"jobs", &"stats",
	&"inventory", &"equipped_index", &"worn_armor_index", &"weapon_proficiency", &"aura", &"affinity",
	&"is_alkahest_affine", &"affinity_saved", &"limb_states", &"limb_prosthetic_stats",
	&"limb_prosthetic_items", &"limb_aura_taken", &"attunement"]

# What a mission boundary drops (#1724): the ONE statement of it. Every BATTLE field back to its default.
func forget_battle() -> void:
	var fresh := ScenarioUnitEntry.new()
	for field: StringName in BATTLE_FIELDS:
		set(field, fresh.get(field))

# A copy of this entry standing where `authored` stands: its PLACEMENT fields, this entry's unit (#1724).
func placed_as(authored: ScenarioUnitEntry) -> ScenarioUnitEntry:
	var entry := duplicate() as ScenarioUnitEntry
	for field: StringName in PLACEMENT_FIELDS:
		entry.set(field, authored.get(field))
	return entry

# Does this entry spawn as a BODY, RulesService.can_spawn_at's is_body (#116)? A saved DOWNED or DROWNING unit may
# lie on ground nothing may STAND on -- deep water -- and without this a load would silently drop it.
# A reference entry (state_saved false) is authored cast, never mid-drown, so ACTIVE is right. The ONE
# answer both loaders hand the terrain clause, stand_block_reason below (#46, #1597).
func spawns_as_body() -> bool:
	return state_saved and Unit.awaits_rescue_in(lifecycle_state)

# May the unit this entry spawned stand on its cell (#1597)? The spawn gate's terrain clause, asked of
# the FINISHED body: both loaders spawn without it and ask here once the saved state has landed, because
# a saved job (Water Walker) is part of the body and does not exist at spawn time. "" = it stands.
func stand_block_reason(unit: Unit, board: BoardContext) -> String:
	return RulesService.stand_block_reason(board, cell, unit.state, spawns_as_body())

# --- Recovery (#1733): a carried snapshot healed at camp, where no Unit exists ---
# These write this entry's own limb fields in capture_unit_state's shape, judged by UnitInstance's one
# install rule. Every collection is replaced, never edited in place: a shallow duplicate() shares them.

func lost_limbs() -> Array[UnitInstance.LimbSlot]:
	var lost: Array[UnitInstance.LimbSlot] = []
	for slot: UnitInstance.LimbSlot in UnitInstance.LIMB_SHORT:
		if limb_states.get(slot, UnitInstance.LimbState.NATURAL) == UnitInstance.LimbState.EMPTY:
			lost.append(slot)
	return lost


# "" = `item` can be fitted to `slot`.
func fit_block_reason(slot: UnitInstance.LimbSlot, item: WeaponInstance) -> String:
	var limb: String = UnitInstance.LIMB_FULL[slot].to_lower()
	if not lost_limbs().has(slot):
		return "The %s is not lost." % limb
	if not UnitInstance.can_install_as_prosthetic(slot, item):
		return "That does not fit a %s." % limb
	if inventory.filter(func(i: Item) -> bool: return i != null).size() >= Unit.MAX_INVENTORY_SIZE:
		return "Carrying %d of %d: no room for the prosthetic." % [Unit.MAX_INVENTORY_SIZE, Unit.MAX_INVENTORY_SIZE]
	return ""


# The prosthetic joins the inventory and the slot links to it by index, as a capture would write it.
func fit_prosthetic(slot: UnitInstance.LimbSlot, item: WeaponInstance) -> bool:
	if fit_block_reason(slot, item) != "":
		return false
	var items := inventory.duplicate()
	items.append(item)
	inventory = items
	var states := limb_states.duplicate()
	states[slot] = UnitInstance.LimbState.PROSTHETIC
	limb_states = states
	var links := limb_prosthetic_items.duplicate()
	links[slot] = items.size() - 1
	limb_prosthetic_items = links
	var stats_by_slot := limb_prosthetic_stats.duplicate()
	stats_by_slot.erase(slot)
	limb_prosthetic_stats = stats_by_slot
	return true


# The limb is the unit's own again, and the aura point its loss took goes back to that pool.
func regrow_limb(slot: UnitInstance.LimbSlot) -> bool:
	if not lost_limbs().has(slot):
		return false
	var states := limb_states.duplicate()
	states[slot] = UnitInstance.LimbState.NATURAL
	limb_states = states
	var taken: Elemental.Element = limb_aura_taken.get(slot, Elemental.Element.NONE)
	var records := limb_aura_taken.duplicate()
	records.erase(slot)
	limb_aura_taken = records
	if taken != Elemental.Element.NONE:
		var pools := aura.duplicate()
		pools[taken] = pools.get(taken, 0) + 1
		aura = pools
	return true

# Snapshot the unit's persistent side of the seam. Inventory copies via copy_for_grant()
# — never duplicate(true), which would fork a WeaponInstance off its shared template. An
# installed prosthetic saves as the INDEX of its carried instance so load can re-link.
func capture_unit_state(unit: Unit) -> void:
	var inst: UnitInstance = unit.unit_instance
	jobs = inst.jobs.duplicate()
	stats = inst.stats.duplicate()
	current_hp = inst.current_hp
	weapon_proficiency = inst.weapon_proficiency.duplicate()
	aura = inst.aura.duplicate()
	affinity = inst.affinity.duplicate()
	is_alkahest_affine = inst.is_alkahest_affine
	affinity_saved = true

	# Every carried thing, not just the slottable ones. This used to drop a non-EquippableData with
	# a push_warning, which was the narrow authoring type showing through as a rule -- #697 widened
	# the three doors to Item and the refusal went with them. `sources` stays index-parallel with
	# `inventory`, which is what the two find() lookups below depend on.
	var sources: Array[Item] = []   # pre-copy identities, for the index lookups below
	inventory = []
	for item: Item in unit.inventory:
		if item == null:
			continue
		sources.append(item)
		inventory.append(item.copy_for_grant())

	equipped_index = sources.find(unit.get_equipped_weapon())
	if unit.has_equipped_weapon() and equipped_index == -1:
		# equipped directly without an inventory slot (fixtures do this) — save it anyway
		equipped_index = inventory.size()
		inventory.append(unit.get_equipped_weapon().copy_for_grant())
	worn_armor_index = sources.find(unit.worn_armor)
	if unit.worn_armor != null and worn_armor_index == -1:
		# worn without an inventory slot (dev/fixtures do this) — save it anyway
		worn_armor_index = inventory.size()
		inventory.append(unit.worn_armor.copy_for_grant())

	limb_states = {}
	limb_prosthetic_stats = {}
	limb_prosthetic_items = {}
	limb_aura_taken = {}
	for slot in UnitInstance.LimbSlot.values():
		var fitting: UnitInstance.LimbFitting = inst.limbs[slot]
		limb_states[slot] = fitting.state
		if fitting.aura_taken != Elemental.Element.NONE:
			limb_aura_taken[slot] = fitting.aura_taken
		if fitting.state != UnitInstance.LimbState.PROSTHETIC:
			continue
		if fitting.prosthetic_item == null:
			limb_prosthetic_stats[slot] = fitting.prosthetic_stat
			continue
		limb_prosthetic_items[slot] = sources.find(fitting.prosthetic_item)
		for i in sources.size():
			var carried := sources[i] as WeaponInstance
			if carried != null and carried.template == fitting.prosthetic_item:
				limb_prosthetic_items[slot] = i
				break

	# By inventory INDEX, like the prosthetic re-link -- two of one family must stay distinct.
	weapon_battle_states = {}
	for i in sources.size():
		var weapon := sources[i] as WeaponInstance
		if weapon == null:
			continue
		var weapon_state = weapon.capture_battle_state()
		if not weapon_state.is_empty():
			weapon_battle_states[i] = weapon_state

	element_states = unit.element_states.duplicate()
	# The vial charge rides the save (#697): one that evaporated across a mid-battle load would
	# eat a scarce item with no message anywhere. Shared, not copied -- it is already this unit's
	# own burned instance and nothing else holds it.
	attunement = unit.attunement
	stat_effects = []
	for effect in unit.stat_effects:
		stat_effects.append(effect.duplicate(true))
	lifecycle_state = unit.lifecycle_state
	downed_turns_remaining = unit.downed_turns_remaining
	water_turns_remaining = unit.water_turns_remaining
	wounded = unit.wounded
	in_crisis = unit.in_crisis
	crisis_surge_pending = unit.crisis_surge_pending

	# The armed watch (#413). A save taken between a pass and the enemy phase is exactly when a live
	# one is the whole point, which is why it is captured here rather than left to reset.
	# Indexed into the WATCH view, not the fireable one (#590) -- the two lists are disjoint now, so
	# a watch attack is not in get_selectable_attacks() at all and the find would never resolve.
	watch_cells = []
	watch_path_lengths = []
	watch_effect_cells = []
	watch_attack_index = -1
	watch_spent = false
	watch_cancelled = false
	watch_empowered = false
	watch_leans_on_vial = false
	if unit.watch != null and unit.watch.is_intact():
		watch_attack_index = unit.overwatch_attacks().find(unit.watch.attack)
		if watch_attack_index >= 0:
			watch_anchor = unit.watch.anchor_cell
			watch_aim = unit.watch.aim_cell
			watch_cells = unit.watch.footprint.duplicate()
			watch_path_lengths = unit.watch.path_lengths.duplicate()
			watch_effect_cells = unit.watch.effect_cells.duplicate()
			watch_spent = unit.watch.spent
			watch_cancelled = unit.watch.cancelled
			watch_empowered = unit.watch.empowered
			watch_leans_on_vial = unit.watch.leans_on_vial

# Write the snapshot back onto a freshly spawned unit. Runs AFTER initialize() (which
# rebuilds stats/limbs/aura and refills HP), deliberately overriding that reset.
# Order matters: stats before HP (its max may be edited), inventory before
# limbs (the prosthetic re-link reads loaded slots).
func apply_unit_state(unit: Unit) -> void:
	var inst: UnitInstance = unit.unit_instance
	inst.jobs = jobs.duplicate()

	for stat in stats:
		if Stats.RETIRED.has(stat):
			continue                     # a save written before the stat retired (#1174)
		inst.stats[stat] = stats[stat]   # per-key: a stat appended after this save keeps its default

	inst.weapon_proficiency = weapon_proficiency.duplicate()   # empty = all DEFAULT, saved or not

	# Affinity before aura: it's the gate aura's legality is judged against.
	if affinity_saved:
		inst.affinity = affinity.duplicate()
		inst.is_alkahest_affine = is_alkahest_affine

	if not aura.is_empty():
		inst.aura = aura.duplicate()   # whole-dict: the seeded pools + growth/tax, saved together

	# Before gear (settling enforces wear gates) and before HP (a +CON effect moves the max).
	unit.restore_stat_effects(stat_effects)

	# A snapshot is authoritative over whatever the spawn seeded (#177): _seed_starting_kit may
	# have already granted a character's kit, and appending the save's copies on top would double
	# it. Direct clears, not remove_item — the limb loop below rebuilds every fitting anyway.
	unit.inventory.fill(null)
	unit.unequip_weapon()
	unit.worn_armor = null

	for i in inventory.size():
		if inventory[i] == null:
			continue
		# A TEMPLATE in a saved inventory grants an INSTANCE, and null for an unmapped family
		# (#835). Refused here because add_item takes a null into a free slot and answers TRUE.
		var granted := inventory[i].copy_for_grant()
		if granted == null:
			push_warning("Scenario load: could not grant '%s' — unmapped weapon family?" % inventory[i].display_name)
			continue
		if not unit.add_item(granted):
			push_warning("Scenario load: dropped '%s' — %s" % [inventory[i].display_name, unit.add_block_reason(granted)])
	# add_item auto-equips the first equippable; the save's explicit choice wins either way.
	# Direct assign, never the gated door (#157) — a save is authoritative, same as the armor
	# slot below: re-gating would strip a rune off a unit whose aura drifted after saving.
	unit.unequip_weapon()
	if equipped_index >= 0 and equipped_index < unit.inventory.size():
		var chosen := unit.inventory[equipped_index]
		if chosen != null and chosen.equip_slot() == Item.EquipSlot.WEAPON:
			unit.equipped_weapon = chosen as EquippableData
	if worn_armor_index >= 0 and worn_armor_index < unit.inventory.size():
		unit.worn_armor = unit.inventory[worn_armor_index] as ArmorData
	else:
		unit.worn_armor = null

	# After the inventory exists, since the index IS the identity.
	for i: int in weapon_battle_states:
		if i < 0 or i >= unit.inventory.size():
			continue
		var weapon := unit.inventory[i] as WeaponInstance
		if weapon != null:
			weapon.apply_battle_state(weapon_battle_states[i])

	for slot in limb_states:
		var fitting: UnitInstance.LimbFitting = inst.limbs[slot]
		fitting.state = limb_states[slot]
		fitting.prosthetic_stat = limb_prosthetic_stats.get(slot, 0)
		fitting.aura_taken = limb_aura_taken.get(slot, Elemental.Element.NONE)
		fitting.prosthetic_item = null
		var idx: int = limb_prosthetic_items.get(slot, -1)
		if idx >= 0 and idx < unit.inventory.size():
			var carried := unit.inventory[idx] as WeaponInstance
			if carried != null:
				fitting.prosthetic_item = carried   # re-link: the exact carried instance, by index

	unit.element_states = element_states.duplicate()
	unit.attunement = attunement
	unit.wounded = wounded
	unit.in_crisis = in_crisis
	unit.crisis_surge_pending = crisis_surge_pending
	# A drowner saved before #1779 kept its one clock in the down's field: it gets the water's full
	# countdown, since the down's never runs on a unit that is not down.
	if lifecycle_state == Unit.LifecycleState.DROWNING and water_turns_remaining < 0:
		unit.restore_lifecycle(lifecycle_state, -1, Unit.DROWNING_TURNS)
	else:
		unit.restore_lifecycle(lifecycle_state, downed_turns_remaining, water_turns_remaining)

	# The armed watch (#413), after the inventory, because the stored index IS the attack's identity —
	# the same way weapon_battle_states' index is a weapon's. An index that no longer resolves loses
	# the watch rather than failing the load: a stale reference degrades, it never breaks a board.
	# Same list the capture indexed into (#590): the unit's watch view.
	unit.lapse_watch()
	if not watch_cells.is_empty():
		var watchable := unit.overwatch_attacks()
		if watch_attack_index >= 0 and watch_attack_index < watchable.size():
			unit.arm_watch(watch_anchor, watch_aim, watch_cells.duplicate(),
					watchable[watch_attack_index], watch_spent, watch_cancelled,
					watch_path_lengths.duplicate(), watch_effect_cells.duplicate(), watch_sequence,
					watch_empowered, watch_leans_on_vial)

	if current_hp >= 0:
		# Through the UNIT, not inst: armor was restored above, and until #106 this clamp read a
		# gear-less max — so every save/load of an armoured unit quietly shed the band's worth of
		# HP. A data-losing round trip, not just a bad readout.
		unit.set_current_hp(maxi(1, current_hp))   # floor 1: never fire died() out of a load
	else:
		unit.set_current_hp(unit.get_max_hp())   # unsaved = full, against the max the gear above sets (#1724)
