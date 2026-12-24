class_name Loadout
extends RefCounted

# A gear phase's LIVE gear (#741): the stash, and the one place any move between the stash and a unit, or
# between two units, is judged. The pre-mission phase owns one, and so does the camp (CampRoster, #1730).
#
# WHY THIS EXISTS AT ALL: before it, PreMissionScreen read `roster.stash` straight off the resource
# RosterCatalog.resolve() handed back, and that is Godot's resource CACHE. The first item moved out
# would have mutated the authored Roster for the rest of the session -- every later resolve() in the
# same run returning the depleted one -- which is #731 ruling 3 (edits do not persist between
# missions) broken by the first drag. The unit side never had this problem: ScenarioUnitEntry grants
# gear through copy_for_grant(). The stash simply never got the same treatment, because until this
# ticket nothing could move it.
#
# So the stash here is COPIES, and the phase owns them. PreMissionPhase builds one in its draw --
# where the Roster is already in hand -- and dies with the phase, on the same edges as its roster.
#
# ONE RULE, TWO INPUTS. Clicking and dragging both ask move_block_reason and both act through move();
# a drag that judged for itself would be a second answer to "may this move", which is the exact shape
# #744 collapsed one layer down. The stash is addressed as a NULL unit at both ends, so all four
# directions the dev listed are one function rather than four near-copies.

var stash: Array[Item] = []

# WHICH MODS THIS MISSION OFFERS (#812) -- the fitting card's library, before the family filter.
#
# It lives here because this is the one phase object that OUTLIVES THE DRAW: deploy_roster resolves
# the Roster, builds this, and drops the resource, so a card opened minutes later has nothing else to
# ask. The stash is here for exactly that reason and the mods arrived at the same door.
#
# SHARED REFS, not copies, and that is the opposite of the stash one line up -- deliberately. A stash
# item is OWNED by whoever holds it and moves between owners, so the phase needs its own; a mod is a
# shared authored definition that a weapon POINTS AT, and WeaponModData.copy_for_grant() answers with
# itself precisely so fitting cannot fork one (#732).
var available_mods: Array[WeaponModData] = []

# WHICH JOBS THIS MISSION OFFERS (#964) -- the pre-mission card's picker, before the union with what
# the unit already holds. Here for the same reason the mods are: deploy_roster drops the Roster, and
# a card is built after that.
#
# Ids, matching the roster field it is copied from.
var available_jobs: Array[String] = []

# May a FITTED prosthetic be lifted (#1733)? Only the camp says yes: will-and-death.md makes taking one off
# a between-mission act. The deployment and the battle keep Unit.remove_block_reason's refusal.
var limbs_come_off := false
# The camp's Recovery picks: stash prosthetic -> the unit waiting for it. Assignment.resolve does nothing,
# silently, when the item or the free slot it needs has gone, so both are held here.
var set_aside: Dictionary[Item, Unit] = {}


# Copies, never the authored array -- see the header. A null entry is authoring noise and is dropped
# rather than carried as a hole, since the stash is a list the player reads, not a slot grid.
#
# Every list comes off the ROSTER'S accessors rather than its fields, so "or everything" is resolved
# once, where it is declared, instead of by every reader asking about a flag (#812).
# A campaign `run` (#1727) supplies the stash once it owns one; copying stays here either way. With no
# roster it still does, so a camp before a mission that names none keeps its stash (#1730).
static func from_roster(roster: Roster, run: CampaignRun = null) -> Loadout:
	var made := Loadout.new()
	var offered: Array[Item] = []
	if roster != null:
		offered = roster.offered_stash()
	if run != null:
		offered = run.stash_for(offered)
	for item: Item in offered:
		if item == null:
			continue
		# A TEMPLATE answers copy_for_grant with an instance, and with null for an unmapped family
		# (#835) -- a door this one never had to consider before. Guarded rather than trusted,
		# because Unit.add_item takes a null into the first free slot and answers TRUE.
		var granted := item.copy_for_grant()
		if granted == null:
			push_warning("stash item '%s' could not be granted -- unmapped weapon family?" % item.display_name)
			continue
		made.stash.append(granted)
	if roster == null:
		return made
	for mod: WeaponModData in roster.offered_mods():
		if mod != null:
			made.available_mods.append(mod)
	# APPENDED, never assigned. With its flag off that accessor hands back the resource's OWN array,
	# and load() serves Godot's cache -- so an assignment would have the phase holding the authored
	# file's list, which is the mutation this whole class exists to prevent.
	for id: String in roster.offered_jobs():
		if id != "":
			made.available_jobs.append(id)
	return made


# WHY this move cannot happen -- "" means it can. `from` and `to` are the OWNERS, with null meaning
# the stash; every refusal is the owning end's own sentence rather than one worded here, so the
# reason a card gives and the reason a stash row gives are the same string.
func move_block_reason(item: Item, from: Unit, to: Unit) -> String:
	if item == null:
		return "There is nothing to move."
	if from == to:
		return ""   # a drop back where it started is a no-op, not a refusal
	var refusal := lift_block_reason(item, from)
	if refusal != "":
		return refusal
	if to == null:
		return ""
	var full := to.add_block_reason(item)
	if full != "":
		return full
	if to.inventory.count(null) == 1 and set_aside.values().has(to):
		return "%s needs a free slot for the prosthetic Recovery is fitting." % to.get_unit_name()
	return ""


# WHY this item cannot leave its owner at all, wherever it would go -- "" means it can. The source half
# of the question above, asked alone at a pick-up, before there is a destination to judge.
func lift_block_reason(item: Item, from: Unit) -> String:
	if from == null:
		if set_aside.has(item):
			return "Set aside for %s's Recovery. Change it in Assignments first." % set_aside[item].get_unit_name()
		return "" if stash.has(item) else "That is no longer in the stash."
	var index := from.inventory.find(item)
	if index == -1:
		return "%s is not carrying that." % from.get_unit_name()
	if limbs_come_off and is_fitted_limb(item, from):
		return ""
	return from.remove_block_reason(index)


# Is this the prosthetic `from` is wearing, rather than gear in the pack? The camp's screen asks before it
# takes one off (#1733).
func is_fitted_limb(item: Item, from: Unit) -> bool:
	return from != null and from.unit_instance.is_installed_prosthetic(item as WeaponInstance)


# Performs it, or says why not -- "" on success. The reason is asked FIRST and the act is the same
# call's second half, so nothing can act on a judgement the caller made a frame ago.
func move(item: Item, from: Unit, to: Unit) -> String:
	var refusal := move_block_reason(item, from, to)
	if refusal != "" or from == to:
		return refusal

	# Taken from the source before it is given, so a mid-move failure cannot leave two owners
	# holding one object. Nothing between these can fail: both ends were judged above.
	if from != null:
		if is_fitted_limb(item, from):
			from.take_off_prosthetic(item as WeaponInstance)   # first: remove_item refuses a fitted limb
		from.remove_item(from.inventory.find(item))
	else:
		stash.erase(item)

	if to != null:
		# No copy_for_grant() here, deliberately. The stash was copied when the phase opened and a
		# unit's kit was copied when it spawned, so this object already has exactly one owner --
		# copying again would leave the battle-state identity of a WeaponInstance behind (#87's
		# per-inventory-index states), and two units would carry sibling objects the save cannot
		# tell apart.
		to.add_item(item)
	else:
		stash.append(item)
	return ""


# --- jobs (#742, #964) ---------------------------------------------------------------------------

# WHICH JOBS THIS UNIT MAY PICK: the mission's own list (#964), plus whatever the unit already holds.
# Here rather than on the card since #46, because the headless Play API refuses a pick the card's
# picker would never have listed, and two copies of the list would be two answers.
#
# The union is not politeness. A character authoring a starting_job, or a state_saved roster entry,
# can arrive holding a job the mission does not offer — and without it that unit falls into the
# card's unknown-id branch, which prints the raw id and leaves the job un-re-pickable once dropped.
# Offered ∪ held reads right and stays reversible.
func offered_jobs_for(unit: Unit) -> Array[String]:
	var ids: Array[String] = []
	for id: String in available_jobs:
		if id != "" and not ids.has(id):
			ids.append(id)
	for id: String in unit.unit_instance.jobs:
		if id != "" and not ids.has(id):
			ids.append(id)
	return ids


# WHY this unit cannot take that job here -- "" means it can, and "" (no job) always can. The offer
# clause never speaks on the card, whose picker lists only what offered_jobs_for answers; every other
# sentence is the unit's own.
func job_block_reason(unit: Unit, job_id: String) -> String:
	if job_id != "" and not offered_jobs_for(unit).has(job_id):
		return "This mission does not offer the job '%s'." % job_id
	return unit.job_change_block_reason(job_id)


# Performs the pick, or says why not -- "" on success. move()'s shape: the reason is asked first and
# the act is the same call's second half. set_sole_job settles the stats the job moves.
func set_job(unit: Unit, job_id: String) -> String:
	var refusal := job_block_reason(unit, job_id)
	if refusal != "":
		return refusal
	return unit.set_sole_job(job_id)
