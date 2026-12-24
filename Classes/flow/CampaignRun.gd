extends RefCounted
class_name CampaignRun

# A campaign in progress (#1724): which mission is next, who carries, who fell, and the stash (#1727).
# Held by MissionController and null outside a run. Saved only at camp, as a CampaignSave (#186):
# to_save()/from_save() are its two doors, and every field is SAVED or SESSION below.
#
# THE STASH: mission 1's roster seeds it, and from the first victory on the run owns it, so a later
# mission's authored stash is ignored (new gear arrives as rewards, #1728). The fallen's gear is lost
# with them (#1736).
#
# WRITTEN ONLY AT A VICTORY (close_mission) and at the camp after one: Assignments, and the Roster screen
# (CampRoster.close). A defeat, a Retry or a restart touches nothing, so a retry
# replays the mission from the run's start-of-mission state.
#
# A character is keyed by its character FILE (Unit.unit_data_source). A unit with no file never merges
# with a roster entry; it is carried under a key of its own and still offered.

# Every field, sorted by what a save at camp does with it (#186). A law test refuses one in neither.
const SAVED_FIELDS: Array[StringName] = [&"campaign", &"campaign_name", &"index", &"carried", &"fallen",
	&"stash", &"owns_stash", &"placements", &"recovery_picks", &"regrowing"]
const SESSION_FIELDS: Array[StringName] = [&"report", &"results", &"_began"]

var campaign: Campaign
# The campaign file's name, for the save slot's label; "" for one built in memory.
var campaign_name := ""
var index := 0
# key -> the unit's snapshot entry, battle half already forgotten. Insertion order is offer order.
var carried: Dictionary[String, ScenarioUnitEntry] = {}
var fallen: Array[String] = []
# What the pre-mission stash held when the last victory closed; copies, so no loadout shares them.
var stash: Array[Item] = []
var owns_stash := false
# The camp's assignments (#1731): key -> where that unit is placed, until the camp's Next resolves them.
var placements: Dictionary[String, Assignment.Kind] = {}
# A Recovery placement's pick: key -> (limb slot, stash index of the prosthetic to fit; -1 = regrow).
var recovery_picks: Dictionary[String, Vector2i] = {}
# key -> {limb slot: camps spent regrowing it}. Kept between camps, cleared when the limb comes back.
var regrowing: Dictionary[String, Dictionary] = {}
# What the last close_mission saw, one row per roster unit, for the between-missions card.
var report: Array[Dictionary] = []
# MissionSummary.results over the last cleared mission's log (#1729), for the card's mission line.
var results: Dictionary = {}

# The roster as the battle began: one row per unit, with what it held then.
var _began: Array[Dictionary] = []


func _init(chain: Campaign, chain_name := "") -> void:
	campaign = chain
	campaign_name = chain_name


# The run's file form. Copies throughout, so the run and the file share nothing.
func to_save() -> CampaignSave:
	var save := CampaignSave.new()
	save.campaign = campaign.duplicate(true)   # steps only: no WeaponInstance inside a Campaign
	save.campaign_name = campaign_name
	save.index = index
	for key: String in carried:
		save.carried[key] = _copy_entry(carried[key])
		save.carried_order.append(key)
	save.fallen = fallen.duplicate()
	save.stash = _copy_items(stash)
	save.owns_stash = owns_stash
	save.placements = placements.duplicate()
	save.recovery_picks = recovery_picks.duplicate()
	save.regrowing = regrowing.duplicate(true)
	return save


# The run a save holds, copied out of it: load() serves the slot from the cache, so a second load of
# the same slot must not hand this run's objects to another.
static func from_save(save: CampaignSave) -> CampaignRun:
	var run := CampaignRun.new(save.campaign.duplicate(true), save.campaign_name)
	run.index = save.index
	for key: String in save.carried_order:
		run.carried[key] = _copy_entry(save.carried[key])
	run.fallen = save.fallen.duplicate()
	run.stash = _copy_items(save.stash)
	run.owns_stash = save.owns_stash
	run.placements = save.placements.duplicate()
	run.recovery_picks = save.recovery_picks.duplicate()
	run.regrowing = save.regrowing.duplicate(true)
	return run


# The run's entry copy (entries_for's duplicate()), with its inventory copied by copy_for_grant, index
# for index: equipped_index and the prosthetic links point into it.
static func _copy_entry(entry: ScenarioUnitEntry) -> ScenarioUnitEntry:
	var copy := entry.duplicate() as ScenarioUnitEntry
	var items: Array[Item] = []
	for item: Item in entry.inventory:
		items.append(item.copy_for_grant() if item != null else null)
	copy.inventory = items
	return copy


static func _copy_items(items: Array[Item]) -> Array[Item]:
	var out: Array[Item] = []
	for item: Item in items:
		var copy: Item = item.copy_for_grant() if item != null else null
		if copy != null:   # copy_for_grant answers null for an unmapped family
			out.append(copy)
	return out


func mission_path() -> String:
	var paths := campaign.mission_paths()
	return paths[index] if index < paths.size() else ""


func is_complete() -> bool:
	return index >= campaign.steps.size()


# Whether the hub opens before the next mission (#1730): asked after close_mission advanced index, so
# it reads the CLEARED step. Never after the last mission, whatever its flag says.
func hub_follows() -> bool:
	if index <= 0 or is_complete():
		return false
	var cleared := campaign.steps[index - 1]
	return cleared != null and cleared.hub_after


# The cleared step's interlude (#1730), asked like hub_follows: null for none, and after the last mission.
func interlude() -> DialogicTimeline:
	if index <= 0 or is_complete():
		return null
	var cleared := campaign.steps[index - 1]
	return cleared.interlude if cleared != null else null


# The stash a mission's loadout starts from: the run's once it owns one, else the roster's.
func stash_for(authored: Array[Item]) -> Array[Item]:
	return stash if owns_stash else authored


static func key_of(unit: Unit) -> String:
	return unit.unit_data_source.resource_path if unit.unit_data_source != null else ""


# The mission's authored entries, as this run offers them: a carried character stands where its roster
# entry stands, the fallen are dropped, and carried characters the roster does not name are offered too.
func entries_for(authored: Array[ScenarioUnitEntry]) -> Array[ScenarioUnitEntry]:
	var out: Array[ScenarioUnitEntry] = []
	var used: Dictionary[String, bool] = {}
	for entry: ScenarioUnitEntry in authored:
		var key := _entry_key(entry)
		if key != "" and fallen.has(key):
			continue
		if key != "" and carried.has(key) and not used.has(key):
			out.append(carried[key].placed_as(entry))
			used[key] = true
		else:
			out.append(entry)
	for key: String in carried:
		if not used.has(key):
			out.append(carried[key].duplicate() as ScenarioUnitEntry)
	return out


# The baseline the card compares against, taken as the battle begins (MissionController._battle_begins).
func note_battle_begins(units: Array[Unit]) -> void:
	_began.clear()
	for unit: Unit in units:
		if not is_instance_valid(unit):
			continue
		var held: Array[Item] = []
		for item: Item in unit.inventory:
			if item != null:
				held.append(item)
		var intact: Array[int] = []
		for slot: int in unit.unit_instance.limbs:
			if unit.unit_instance.limbs[slot].state != UnitInstance.LimbState.EMPTY:
				intact.append(slot)
		# `id` is the instance id the mission log names this unit by (#1729).
		_began.append({"unit": unit, "instance": unit.unit_instance, "key": key_of(unit),
			"name": unit.get_unit_name(), "sprite": unit.unit_data.map_sprite, "held": held,
			"id": unit.get_instance_id(), "intact": intact})


# The boundary, at a victory: the killed fall, everyone else is captured and forgets the battle.
#
# carried is REBUILT from the units that fought, since every carried character is offered and drawn;
# a mission that drew no roster leaves it as it was.
# `events` is the cleared mission's log; each line's tally is MissionSummary.results' row for its id.
func close_mission(left_in_stash: Array[Item], events: Array[Dictionary]) -> void:
	report.clear()
	results = MissionSummary.results(events)
	var tallies: Dictionary = results["units"]
	var next: Dictionary[String, ScenarioUnitEntry] = {}
	var serial := 0
	for row: Dictionary in _began:
		var key: String = row["key"]
		if key == "":
			key = "%s#%d#%d" % [row["name"], index, serial]   # no character file: a key of its own
			serial += 1
		var instance: UnitInstance = row["instance"]
		var unit: Unit = row["unit"] if is_instance_valid(row["unit"]) else null
		var line := {"name": row["name"], "sprite": row["sprite"], "unit": unit, "fallen": false,
			"downed": false, "gained": [] as Array[Item], "lost": [] as Array[Item], "id": row["id"],
			"tally": tallies.get(row["id"], {"dealt": 0, "felled": 0, "healed": 0, "taken": 0}),
			"lost_limbs": [] as Array[int]}
		if instance.permadead:
			if not fallen.has(key):
				fallen.append(key)
			line["fallen"] = true
		elif unit != null:
			var entry := ScenarioUnitEntry.new()
			entry.unit_data = unit.unit_data_source if unit.unit_data_source != null \
					else unit.unit_data.duplicate(true)
			entry.capture_unit_state(unit)
			line["downed"] = entry.lifecycle_state != Unit.LifecycleState.ACTIVE
			entry.forget_battle()
			next[key] = entry
			var now: Array[Item] = []
			for item: Item in unit.inventory:
				if item != null:
					now.append(item)
			var held: Array[Item] = row["held"]
			line["gained"] = now.filter(func(i: Item) -> bool: return not held.has(i))
			line["lost"] = held.filter(func(i: Item) -> bool: return not now.has(i))
			var intact: Array[int] = row["intact"]
			line["lost_limbs"] = intact.filter(func(slot: int) -> bool:
				return instance.limbs[slot].state == UnitInstance.LimbState.EMPTY)
		elif carried.has(key):
			push_warning("Campaign: %s left the board without dying; carried as before" % row["name"])
			next[key] = carried[key]
		report.append(line)
	if not _began.is_empty():
		carried = next
		stash = _copy_items(left_in_stash)
		owns_stash = true
	_began.clear()
	index += 1


# --- Assignments (#1731) ---
# A placement does not bench a unit: it still deploys in the next mission.

# Who can be placed: the carried, minus the fallen, in offer order.
func workers() -> Array[String]:
	var keys: Array[String] = []
	for key: String in carried:
		if not fallen.has(key):
			keys.append(key)
	return keys


func placed_in(kind: Assignment.Kind) -> Array[String]:
	var keys: Array[String] = []
	for key: String in placements:
		if placements[key] == kind:
			keys.append(key)
	return keys


# "" = `key` may be placed on `kind`. Placing a unit again moves it, so its own seat never counts.
func place_block_reason(key: String, kind: Assignment.Kind) -> String:
	if not workers().has(key):
		return "Only the company's living members take assignments."
	var refused := Assignment.unit_block_reason(kind, carried[key])
	if refused != "":
		return refused
	var taken := placed_in(kind).filter(func(other: String) -> bool: return other != key).size()
	if taken >= Assignment.SLOTS[kind]:
		return "%s is full." % Assignment.NAMES[kind]
	return ""


func place(key: String, kind: Assignment.Kind) -> String:
	var refused := place_block_reason(key, kind)
	if refused != "":
		return refused
	unplace(key)
	placements[key] = kind
	if kind == Assignment.Kind.RECOVERY:
		recovery_picks[key] = recovery_options(key)[0]
	return ""


func unplace(key: String) -> void:
	placements.erase(key)
	recovery_picks.erase(key)


# What a Recovery placement can do, in cycling order: per lost limb, regrow it, then fit each stash
# prosthetic of its kind that no other placement has picked.
func recovery_options(key: String) -> Array[Vector2i]:
	var options: Array[Vector2i] = []
	if not carried.has(key):
		return options
	var entry: ScenarioUnitEntry = carried[key]
	for slot: UnitInstance.LimbSlot in entry.lost_limbs():
		options.append(Vector2i(slot, -1))
		for i in stash.size():
			var item := stash[i] as WeaponInstance
			if item != null and entry.fit_block_reason(slot, item) == "" and not _picked_by_another(key, i):
				options.append(Vector2i(slot, i))
	return options


func cycle_recovery(key: String) -> void:
	var options := recovery_options(key)
	if options.is_empty():
		return
	var at := options.find(recovery_picks.get(key, Vector2i(-1, -1)))
	recovery_picks[key] = options[(at + 1) % options.size()]


func _picked_by_another(key: String, stash_index: int) -> bool:
	for other: String in recovery_picks:
		if other != key and recovery_picks[other].y == stash_index:
			return true
	return false


# The camp roster's write-back of the stash (CampRoster.close, #1730). A pick is a POSITION in the stash and
# moving gear shifts those, so each is re-found from the item it chose: `chosen` is key -> that item.
func restock(items: Array[Item], chosen: Dictionary[String, Item]) -> void:
	stash = items
	for key: String in chosen:
		recovery_picks[key] = Vector2i(recovery_picks[key].x, stash.find(chosen[key]))


func regrowth(key: String, slot: UnitInstance.LimbSlot) -> int:
	var progress: Dictionary = regrowing.get(key, {})
	return progress.get(slot, 0)


func set_regrowth(key: String, slot: UnitInstance.LimbSlot, camps: int) -> void:
	var progress: Dictionary = regrowing.get(key, {}).duplicate()
	if camps > 0:
		progress[slot] = camps
	else:
		progress.erase(slot)
	if progress.is_empty():
		regrowing.erase(key)
	else:
		regrowing[key] = progress


# The camp's Next (MissionController._open_camp): every placement does its work, the stash gives up what
# was fitted, and the placements clear. Items are removed after every placement has read its index.
func end_interval() -> void:
	var used: Array[Item] = []
	for key: String in placements:
		var item := Assignment.resolve(placements[key], self, key)
		if item != null:
			used.append(item)
	var kept: Array[Item] = []
	for item: Item in stash:
		if not used.has(item):
			kept.append(item)
	stash = kept
	placements.clear()
	recovery_picks.clear()


static func _entry_key(entry: ScenarioUnitEntry) -> String:
	if entry == null or entry.unit_data == null:
		return ""
	var path := entry.unit_data.resource_path
	return "" if path.contains("::") else path
