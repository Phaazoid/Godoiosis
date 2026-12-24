extends Resource
class_name UnitInstance

#This resource represents a runtime instance of a character.  This is where we will store persistent changes to units such as
#stat changes, limb loss, weapon proficiency, job stats, etc. 

@export var data: UnitData

signal died
signal hp_changed(current, max)

#Permanent stat storage (base + growth gains, other permanent additions)
var stats: Dictionary[Stats.Stat, int] = {}

# Per-element aura — persistent damage scaling for runes (docs/design/alchemy-kit.md).
# Mirrors `stats`: seeded from UnitData.base_aura, grows over a unit's life.
var aura: Dictionary[Elemental.Element, int] = {}

# Affinity — genetic, immutable, per-element binary set (audit A3, alchemy-kit.md). Its OWN
# field, NOT derivable from aura >= 1 — the limb tax can zero a pool while the growth right
# persists. Order = rank, [0] first (Unit.affinity_order hands it to the readouts; the limb-tax
# tie-break uses element enum order, not this). Empty = the Rebecca rule: this unit can never
# channel anything.
var affinity: Array[Elemental.Element] = []
var is_alkahest_affine: bool = false   # Isaac's hidden sixth — never surfaced as a bar in UI

#Battle stats
var current_hp: int = 0
#effective str, other things here

const JOBLESS_MOV_BASE := 4       # playtest-tunable; prompt 9 swaps in the main job's base

# --- Weapon proficiency (docs/design/weapons.md, #59) ---
# An absent key means NO REDUCTION: every mod space active, whatever the template's count. That
# is what the default has always meant; it was spelled as the number 3 until #486 made spaces
# authored, at which point a fixed number could no longer stand for "all of them" — a 5-space
# prototype would have had two spaces nobody could ever reach.
const UNREDUCED := -1
var weapon_proficiency: Dictionary[WeaponData.WeaponType, int] = {}

# --- Limb slots (will-and-death.md, the limb-slot model — #56) ---
# Limbs are equipment slots: NATURAL = the unit's own limb (reads innate STR/DEX),
# EMPTY = maimed, PROSTHETIC = fitted gear with its own built-in stat (content: prompt 10).
enum LimbSlot { ARM_L, ARM_R, LEG_L, LEG_R }
enum LimbState { NATURAL, EMPTY, PROSTHETIC }

# What a slot is CALLED, at two lengths -- the chip and its tooltip. Beside the enum rather than in
# a panel, because since #740 two surfaces read it: the inspect panel's limb row during a battle
# and the pre-mission card's before one. Glossary's shape, one domain down.
const LIMB_SHORT: Dictionary[LimbSlot, String] = {
	LimbSlot.ARM_L: "LA",
	LimbSlot.ARM_R: "RA",
	LimbSlot.LEG_L: "LL",
	LimbSlot.LEG_R: "RL",
}
const LIMB_FULL: Dictionary[LimbSlot, String] = {
	LimbSlot.ARM_L: "Left arm",
	LimbSlot.ARM_R: "Right arm",
	LimbSlot.LEG_L: "Left leg",
	LimbSlot.LEG_R: "Right leg",
}

# --- Jobs (docs/design/jobs.md, #61) ---
var jobs: Array[String] = []   # open, uncapped job ids; the unit's entire job state

# Maim order: weapon arm -> off leg -> off arm -> weapon leg; natural limbs first,
# prosthetics only when no natural limb remains (they detach as recoverable gear).
const MAIM_ROTATION: Array[LimbSlot] = [LimbSlot.ARM_R, LimbSlot.LEG_L, LimbSlot.ARM_L, LimbSlot.LEG_R]

class LimbFitting:
	var state: LimbState = LimbState.NATURAL
	var prosthetic_stat: int = 0             # meaningful only when PROSTHETIC and there's no real item (dev/test placeholder fittings)
	var prosthetic_item: WeaponInstance = null   # the specific carried instance, not just its template
	var aura_taken: Elemental.Element = Elemental.Element.NONE   # the pool this slot's loss taxed; regrowth returns it (#1733)

var limbs: Dictionary[LimbSlot, LimbFitting] = {}

func initialize():
	if data == null:
		push_error("UnitInstance has no UnitData assigned.")
		return
	#base current stats off of the data without editing the values in UnitData that we're pulling from
	stats = data.base_stats.duplicate(true)
	for stat in Stats.RETIRED:
		stats.erase(stat)   # a character file written before the stat retired (#1174)
	for stat in Stats.STAT_DEFAULTS:
		if not stats.has(stat):
			stats[stat] = Stats.STAT_DEFAULTS[stat]
	limbs = {}
	for slot in LimbSlot.values():
		limbs[slot] = LimbFitting.new()
	affinity = data.base_affinity.duplicate()
	is_alkahest_affine = data.base_is_alkahest_affine
	aura = {}
	for element in data.base_aura:
		if affinity.has(element):
			aura[element] = data.base_aura[element]
		elif data.base_aura[element] != 0:
			push_warning("%s: base_aura has %s outside affinity — dropped" % [data.display_name, Elemental.Element.keys()[element]])
	#reset battle stats
	# Gear-less CON is correct HERE and only here: initialize() runs from Unit._ready(), before the
	# unit owns a single item. Every max-HP read after this one comes through Unit (#106).
	current_hp = get_max_hp(get_effective_stat(Stats.Stat.CON))

# A resolve pass's copy of this body (#1480), built by UnitState.copy. Hand-written because
# Resource.duplicate skips script vars. `data` is authored and shared; `twins` maps each carried weapon
# to its copy, so a fitted prosthetic names the copy the inventory holds. No signal is carried, so the
# copy's hp_changed and died reach nobody.
func copy(twins: Dictionary[WeaponInstance, WeaponInstance] = {}) -> UnitInstance:
	var c := UnitInstance.new()
	c.data = data
	c.stats = stats.duplicate()
	c.aura = aura.duplicate()
	c.affinity = affinity.duplicate()
	c.is_alkahest_affine = is_alkahest_affine
	c.current_hp = current_hp
	c.weapon_proficiency = weapon_proficiency.duplicate()
	c.jobs = jobs.duplicate()
	c.permadead = permadead
	for slot in limbs:
		var fitting: LimbFitting = limbs[slot]
		var twin := LimbFitting.new()
		twin.state = fitting.state
		twin.prosthetic_stat = fitting.prosthetic_stat
		twin.aura_taken = fitting.aura_taken
		var item := fitting.prosthetic_item
		twin.prosthetic_item = twins[item] if item != null and twins.has(item) else item
		c.limbs[slot] = twin
	return c

func add_job(job_id: String) -> bool:
	if job_id == "" or jobs.has(job_id) or JobCatalog.get_job(job_id) == null:
		return false
	jobs.append(job_id)
	return true

func remove_job(job_id: String) -> bool:
	var had := jobs.has(job_id)
	jobs.erase(job_id)
	return had

func has_job(job_id: String) -> bool:
	return jobs.has(job_id)

# The JOBS-ONLY inner layer. Unit.get_live_abilities() is the answer to "what can this unit
# do" — it adds worn gear. Nothing outside Unit should call this one (docs/design/jobs.md
# "The ability chassis") — holding the job is the whole gate, no training/unlock layer.
func get_live_abilities() -> Array[AbilityData]:
	var live: Array[AbilityData] = []
	if data != null:
		AbilityData.add_live(live, data.innate_abilities)
	for job_id in jobs:
		var job := JobCatalog.get_job(job_id)
		if job == null:
			continue
		AbilityData.add_live(live, job.ability_pool)
	return live

func get_proficiency(family: WeaponData.WeaponType) -> int:
	return weapon_proficiency.get(family, UNREDUCED)

# A negative value ERASES rather than storing, so "back to no reduction" stays expressible —
# the sparse dictionary is what carries the default, and only a deliberate reduction is worth
# recording. There is no upper clamp any more: active_space_count already floors proficiency
# against the template's own count, so a value above what any weapon has is simply unreduced.
func set_proficiency(family: WeaponData.WeaponType, value: int) -> void:
	if value < 0:
		weapon_proficiency.erase(family)
	else:
		weapon_proficiency[family] = value

func get_base_stat(stat_name: Stats.Stat) -> int:
	if stats.has(stat_name):
		return stats[stat_name]
	# Missing key = a stat appended after this unit's data was authored -> its default,
	# never 0. Robust for every future enum append.
	return Stats.STAT_DEFAULTS.get(stat_name, 0)

func get_current_hp() -> int:
	return current_hp

func get_max_hp(effective_con: int) -> int:
	# The one max-HP truth: MHP base + CON band. Takes the FINISHED effective CON — Unit's whole
	# chain, gear included — for the same reason get_mov takes finished DEX. Until #106 it called
	# get_effective_stat itself, which stops one stage short here because gear lives a layer up:
	# a +CON armour moved DEF and never crossed an MHP band. One expression, one answer.
	return get_base_stat(Stats.Stat.MHP) + Stats.con_mhp_band(effective_con)

# get_effective_ldr moved to Unit (#106): BOTH its terms are finished effective stats, so it
# only computes correctly at the layer that can see every stage of the chain.

func get_mov(effective_dex: int, weight: int) -> int:
	# MOV is a READOUT: flat jobless base + DEX band - weight band (#1176), then the leg throttle
	# LAST: one empty leg halves (round up), two pin MOV to 1 flat. Job-driven MOV base is parked
	# (#61, docs/design/jobs.md "Parked") -- audit A4 reopens.
	#
	# Takes the FINISHED effective DEX and the finished weight (Unit.get_weight -- body and gear), not
	# deltas to add on: neither can be derived at this layer, which sees no gear. Until 2026-07-27 it
	# took the DEX delta and rebuilt the sum itself, which meant the chain's last stage was expressed
	# in two places: a stage added to Unit.get_effective_stat later would have reached the stat panel
	# but silently missed MOV. One expression, one answer -- and no default, so no caller can skip one.
	var mov := JOBLESS_MOV_BASE + Stats.dex_mov_band(effective_dex) - Stats.weight_band(weight)
	match empty_leg_count():
		2:
			return 1
		1:
			mov = ceili(mov / 2.0)
	return maxi(1, mov)

func set_current_hp(value: int, max_hp: int) -> void:
	# Takes the ceiling rather than deriving it: max HP depends on gear this layer can't see, so
	# deriving it here would silently clamp a unit to its unarmoured max (#106) — not just a wrong
	# readout but a real one, since the clamp is what a heal has to get past. Unit.set_current_hp
	# is the arg-free front door; nothing outside UnitInstance should call this form.
	current_hp = clamp(value, 0, max_hp)
	emit_signal("hp_changed", current_hp, max_hp)

	if current_hp <= 0:
		emit_signal("died")

func apply_damage(amount: int, max_hp: int) -> void:
	set_current_hp(current_hp - amount, max_hp)

func is_dead() -> bool:
	return current_hp <= 0

# Permadeath. A unit that really dies in a mission never fields again, and that fact has to
# outlive the battle -- so it sits here on the persistent instance, not on the transient Unit.
#
# WIRED by #1724: `Unit.die()` is the setter (it funnels every death path, the dev kill button
# included) and CampaignRun is the reader, at a victory's boundary. Enemies set it too and are
# never asked.
#
# Named for the game term because it is the THIRD distinct "dead" on this seam and the other two
# are both battle-scoped: `is_dead()` above is `current_hp <= 0`, and `Unit.is_dead()` is
# "went down the permanent path THIS mission". Neither answers "gone for good".
var permadead: bool = false

# Take the next limb in the rotation (#1174): what a big enough blow costs. A maimed prosthetic
# detaches to recoverable gear; fully maimed = nothing left to take, and nothing escalates.
func sever_next_limb() -> bool:
	var slot := next_maim_slot()
	if slot == -1:
		return false
	var fitting: LimbFitting = limbs[slot]
	if fitting.state == LimbState.PROSTHETIC and fitting.prosthetic_item != null:
		pass                              # TODO(10): route the detached prosthetic to inventory (recoverable)
	fitting.state = LimbState.EMPTY
	fitting.prosthetic_stat = 0
	fitting.prosthetic_item = null
	fitting.aura_taken = _apply_maim_aura_tax()
	return true

# The pool taxed, NONE when there was none to take from.
func _apply_maim_aura_tax() -> Elemental.Element:
	# Audit A3: each lost limb costs -1 off the HIGHEST aura pool. Ties -> element enum
	# order (deliberately provisional -- a more interesting deterministic tiebreak, e.g.
	# primary affinity or a "humors" selector, is parked design work, see #77).
	# Regrowth gives the point back to this pool (Recovery, #1733), which is why it is returned.
	var best := Elemental.Element.NONE
	var best_val := 0
	for element in Elemental.SIGIL_ELEMENTS:
		var v: int = aura.get(element, 0)
		if v > best_val:
			best_val = v
			best = element
	if best != Elemental.Element.NONE:
		aura[best] = best_val - 1
	return best

func get_element_aura(element: Elemental.Element) -> int:
	return aura.get(element, 0)

func has_affinity(element: Elemental.Element) -> bool:
	return affinity.has(element)

func has_any_affinity() -> bool:
	return not affinity.is_empty()

func limb_stat(slot: LimbSlot) -> int:
	# What this slot contributes: arms carry STR, legs carry DEX; empty = 0.
	var fitting: LimbFitting = limbs[slot]
	match fitting.state:
		LimbState.EMPTY:
			return 0
		LimbState.PROSTHETIC:
			return fitting.prosthetic_item.template.built_in_stat if fitting.prosthetic_item != null else fitting.prosthetic_stat
		_:
			var natural := Stats.Stat.STR if slot == LimbSlot.ARM_L or slot == LimbSlot.ARM_R else Stats.Stat.DEX
			return get_base_stat(natural)

func is_installed_prosthetic(item: WeaponInstance) -> bool:
	# An installed prosthetic weapon can't be swapped out (Unit.gd guards) — it's a limb,
	# not held gear. Taking one off is a between-mission act (uninstall_prosthetic, #1733).
	return prosthetic_slot(item) != -1

# The LimbSlot this item is fitted to, or -1.
func prosthetic_slot(item: WeaponInstance) -> int:
	if item == null:
		return -1
	for slot in limbs:
		var fitting: LimbFitting = limbs[slot]
		if fitting.state == LimbState.PROSTHETIC and fitting.prosthetic_item == item:
			return slot
	return -1

func next_maim_slot() -> int:
	# The deterministic "next at risk" (Law #1 — previewable). -1 = fully maimed.
	var order := maim_order()
	return order[0] if not order.is_empty() else -1

# Every slot a run of limb losses would take, in order: natural limbs by the rotation, then
# prosthetics. Each sever takes its head, so two big hits in one pass take two limbs (#1174).
func maim_order() -> Array[int]:
	var order: Array[int] = []
	for slot in MAIM_ROTATION:
		if limbs[slot].state == LimbState.NATURAL:
			order.append(slot)
	for slot in MAIM_ROTATION:
		if limbs[slot].state == LimbState.PROSTHETIC:
			order.append(slot)
	return order

func is_maimed() -> bool:
	# Maimed = an EMPTY slot. A prosthetic-fitted unit is repaired, not maimed.
	for slot in limbs:
		if limbs[slot].state == LimbState.EMPTY:
			return true
	return false

func has_missing_arm() -> bool:
	return limbs[LimbSlot.ARM_L].state == LimbState.EMPTY or limbs[LimbSlot.ARM_R].state == LimbState.EMPTY

func empty_leg_count() -> int:
	return int(limbs[LimbSlot.LEG_L].state == LimbState.EMPTY) + int(limbs[LimbSlot.LEG_R].state == LimbState.EMPTY)
	
func get_limb_effective_base(stat: Stats.Stat) -> int:
	# Limb substitution: effective STR = mean of arm slots, effective DEX = mean of leg
	# slots, both ROUNDED UP. Everything else passes through untouched.
	match stat:
		Stats.Stat.STR:
			return ceili((limb_stat(LimbSlot.ARM_L) + limb_stat(LimbSlot.ARM_R)) / 2.0)
		Stats.Stat.DEX:
			return ceili((limb_stat(LimbSlot.LEG_L) + limb_stat(LimbSlot.LEG_R)) / 2.0)
		_:
			return get_base_stat(stat)

func get_effective_stat(stat: Stats.Stat) -> int:
	# base → limb substitution → summed job nudges (every held job, not just one). That is the
	# WHOLE of what the persistent instance knows. The two stages above it — temporary effects and
	# gear — are both battle-scoped and live on Unit, so this is deliberately NOT the number the
	# game reads: Unit.get_body_stat adds effects, Unit.get_effective_stat adds gear on top.
	# No ceiling stage (#61 descoped it — docs/design/jobs.md "Parked").
	var value := get_limb_effective_base(stat)
	for job_id in jobs:
		var job := JobCatalog.get_job(job_id)
		if job != null:
			value += job.stat_nudges.get(stat, 0)
	return value

# ARM_L/ARM_R want an arm-kind prosthetic, LEG_L/LEG_R want a leg-kind one.
static func limb_kind_for_slot(slot: LimbSlot) -> WeaponData.LimbKind:
	var is_arm_slot := slot == LimbSlot.ARM_L or slot == LimbSlot.ARM_R
	return WeaponData.LimbKind.ARM if is_arm_slot else WeaponData.LimbKind.LEG

# "May THIS item install into THIS limb slot" -- one answer for install_prosthetic and any
# candidate-listing UI. limb_kind alone isn't enough: it defaults to ARM on every WeaponInstance.
static func can_install_as_prosthetic(slot: LimbSlot, item: WeaponInstance) -> bool:
	if item == null or item.template == null:
		return false
	if not (item is ProstheticWeaponInstance):
		return false
	return item.limb_kind == limb_kind_for_slot(slot)

func install_prosthetic(slot: LimbSlot, item: WeaponInstance) -> bool:
	# built_in_stat feeds limb_stat() LIVE off the template -- no snapshot.
	if not can_install_as_prosthetic(slot, item):
		return false
	var fitting: LimbFitting = limbs[slot]
	fitting.state = LimbState.PROSTHETIC
	fitting.prosthetic_item = item
	return true

# install_prosthetic's opposite (#1733): the slot is a lost limb again. No aura is taxed, since canon
# counts a missing limb and a prosthetic the same, and aura_taken stays, so regrowing still pays it back.
func uninstall_prosthetic(item: WeaponInstance) -> bool:
	var slot := prosthetic_slot(item)
	if slot == -1:
		return false
	var fitting: LimbFitting = limbs[slot]
	fitting.state = LimbState.EMPTY
	fitting.prosthetic_item = null
	fitting.prosthetic_stat = 0
	return true
