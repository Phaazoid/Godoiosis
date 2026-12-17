extends RefCounted
class_name Assignment

# What a carried unit does between missions (#1731): a small in-code registry, the actions' shape. A
# CampaignRun holds the placements (placements, recovery_picks, regrowing) and resolves them at the
# camp's Next (CampaignRun.end_interval); AssignmentsCard is the one surface that places.
#
# Recovery (#1733) is the one live kind. The rest refuse, naming what each waits on.

enum Kind { RECOVERY, TRAINING, BONDING, CONTRACT }

const NAMES: Dictionary[Kind, String] = {
	Kind.RECOVERY: "Recovery",
	Kind.TRAINING: "Training",
	Kind.BONDING: "Bonding",
	Kind.CONTRACT: "Contract",
}
const BLURBS: Dictionary[Kind, String] = {
	Kind.RECOVERY: "Regrow a lost limb, or fit a prosthetic.",
	Kind.TRAINING: "Practice toward a weapon goal.",
	Kind.BONDING: "Two units grow familiar. Costs both.",
	Kind.CONTRACT: "A bounty: a battle of its own.",
}
const SLOTS: Dictionary[Kind, int] = {
	Kind.RECOVERY: 3,
	Kind.TRAINING: 3,
	Kind.BONDING: 2,
	Kind.CONTRACT: 3,
}
const WAITS_ON: Dictionary[Kind, String] = {
	Kind.TRAINING: "Not built yet: Training waits on the training goals (#62).",
	Kind.BONDING: "Not built yet: Bonding waits on familiarity between units.",
	Kind.CONTRACT: "Not built yet: Contracts wait on the Bounty Board.",
}

# Camps on Recovery before a lost limb is regrown. A Game tab row (Rules, Recovery).
static var REGROW_CAMPS := 2


# "" = this kind takes placements.
static func block_reason(kind: Kind) -> String:
	return WAITS_ON.get(kind, "")


# "" = this unit may go here. The kind's own refusal first.
static func unit_block_reason(kind: Kind, entry: ScenarioUnitEntry) -> String:
	var refused := block_reason(kind)
	if refused != "":
		return refused
	if kind == Kind.RECOVERY and entry.lost_limbs().is_empty():
		return "%s has no lost limb to recover." % entry.unit_data.display_name
	return ""


# One placement's work at the end of the interval. Returns the stash item it used up, else null.
static func resolve(kind: Kind, run: CampaignRun, key: String) -> Item:
	if kind != Kind.RECOVERY or not run.carried.has(key):
		return null
	var entry: ScenarioUnitEntry = run.carried[key]
	var pick: Vector2i = run.recovery_picks.get(key, Vector2i(-1, -1))
	var slot := pick.x as UnitInstance.LimbSlot
	if not entry.lost_limbs().has(slot):
		return null
	if pick.y >= 0:
		var item := run.stash[pick.y] as WeaponInstance if pick.y < run.stash.size() else null
		if item == null or not entry.fit_prosthetic(slot, item):
			return null
		run.set_regrowth(key, slot, 0)
		return item
	var camps := run.regrowth(key, slot) + 1
	if camps >= REGROW_CAMPS:
		entry.regrow_limb(slot)
		camps = 0
	run.set_regrowth(key, slot, camps)
	return null
