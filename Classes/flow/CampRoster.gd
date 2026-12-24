class_name CampRoster
extends RefCounted

# The camp's live company (#1730): the run's carried units stood up as real Units and its stash as a
# Loadout, so the camp can move gear by the deployment's own rules. PreMissionPhase's counterpart for the
# time between missions; CampRosterScreen draws one.
#
# open() reads the run and close() writes it back; in between the run is untouched. The units wait in
# game.reserve_root, which may still hold the finished mission's, so close() frees only its own.

var units: Array[Unit] = []   # the run's offer order
var loadout: Loadout

var _game   # the Game coordinator, untyped as everywhere
var _run: CampaignRun
var _unit_of: Dictionary[String, Unit] = {}   # the run's key -> its live unit


# The mods and jobs offered are the NEXT mission's roster's, so the camp allows nothing its deployment
# would not.
static func open(game, run: CampaignRun) -> CampRoster:
	var camp := CampRoster.new()
	camp._game = game
	camp._run = run
	camp.loadout = Loadout.from_roster(_next_roster(run), run)
	camp.loadout.limbs_come_off = true
	for key: String in run.carried:
		var entry: ScenarioUnitEntry = run.carried[key]
		var unit: Unit = game.spawn_reserve_unit(entry.unit_data)
		entry.apply_unit_state(unit)
		camp.units.append(unit)
		camp._unit_of[key] = unit
	for key: String in run.recovery_picks:
		var at: int = run.recovery_picks[key].y
		if at >= 0:   # the loadout's stash is the run's, copied index for index
			camp.loadout.set_aside[camp.loadout.stash[at]] = camp._unit_of[key]
	return camp


# Writes the company back into the run and frees the units. A board cleared under the camp (a dev key)
# took the units with it, and then the run keeps what it had: half a write-back would lose gear.
func close() -> void:
	for unit: Variant in _unit_of.values():
		if not is_instance_valid(unit):
			return
	var chosen: Dictionary[String, Item] = {}
	for key: String in _unit_of:
		var unit := _unit_of[key]
		for item: Item in loadout.set_aside:
			if loadout.set_aside[item] == unit:
				chosen[key] = item
		var entry := _run.carried[key].duplicate() as ScenarioUnitEntry
		entry.capture_unit_state(unit)
		entry.forget_battle()
		_run.carried[key] = entry   # an existing key keeps its place, which is the offer order
		unit.get_parent().remove_child(unit)
		unit.queue_free()
	_run.restock(loadout.stash, chosen)
	units.clear()
	_unit_of.clear()


# The next mission's roster, or null: its board names none, or its file is gone.
static func _next_roster(run: CampaignRun) -> Roster:
	var path := run.mission_path()
	if not ResourceLoader.exists(path):
		return null
	var scenario := ContentRepair.load_tolerant(path) as ScenarioData
	return RosterCatalog.resolve(scenario.roster) if scenario != null else null
