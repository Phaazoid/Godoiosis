extends Node2D
class_name Unit

#This is a container for everything that is a unit on the map.  These only exist during combat. 
#It owns a MovementComponent (board position + walk animation) and UnitVisuals, delegates attack
#geometry to the static Reach, and references a UnitInstance for everything that outlives a battle.
#Its battle state and the body rules that read it live on `state`, a UnitState it forwards to (#1480).

#Core stats
@onready var movement: MovementComponent = $MovementComponent
@onready var map_sprite: Sprite2D = $MapSprite
@onready var move_sprite: Sprite2D = $MoveSprite
@onready var downed_sprite: Sprite2D = $DownedSprite
@onready var visuals: UnitVisuals = $UnitVisuals
@export var unit_data: UnitData

signal unit_died(unit: Unit)
signal went_downed(unit: Unit)
# Into water it cannot stand in, alive (#1657): out of the fight like a down, so the same listeners
# answer it (the pass-end ejection, the threat drop), but it is not a down -- telemetry tells them apart.
signal went_under(unit: Unit)

const MAX_INVENTORY_SIZE := 6 #Balance actual size later
const BASE_SPRITE_INDEX = 4

const DOWNED_TURNS := 3     # turns a downed unit survives unrescued; Glossary interpolates it
const DROWNING_TURNS := 3   # turns a body lasts in the water, standing or downed (#1779); Glossary interpolates it

# The live battle state and the body rules that read it (#1480). Built in _init, so it exists before
# _ready and on a Unit that never enters the tree.
#
# SEALED while a resolve pass runs (#1480 stage 4): a pass reads bodies through PlanResolver's doors,
# which read `_state`, so a read of `state` inside one is a live read past them. It counts on
# `seal_breaks` and logs once per pass (the backtrace names the reader); the answer is unchanged.
var _state: UnitState
var state: UnitState:
	get:
		if _sealed > 0:
			_seal_broken()
		return _state

# How many resolve passes are open (SquadManager._resolve_actions opens one), and the live reads they
# met. A static on Unit itself: an own-class static is the cheapest read the getter can make.
static var _sealed := 0
static var seal_breaks := 0
static var _seal_reported := false

static func open_seal() -> void:
	if _sealed == 0:
		_seal_reported = false
	_sealed += 1

static func close_seal() -> void:
	_sealed = maxi(0, _sealed - 1)

static func _seal_broken() -> void:
	seal_breaks += 1
	if not _seal_reported:
		_seal_reported = true
		push_error("A resolve pass read a live body past PlanResolver's doors (#1480); the backtrace names the reader.")

# Forwarded, not copied (MissionController's shape, #46): each hands back the state's own value, so
# an in-place write (`inventory[i] = x`, `element_states.append`) lands in the one store.
var unit_instance: UnitInstance:
	get: return state.instance
	set(value): state.instance = value
var inventory: Array[Item]:
	get: return state.inventory
	set(value): state.inventory = value
var equipped_weapon: EquippableData:
	get: return state.equipped_weapon
	set(value): state.equipped_weapon = value
var worn_armor: ArmorData:
	get: return state.worn_armor
	set(value): state.worn_armor = value
var attunement: VialData:
	get: return state.attunement
	set(value): state.attunement = value
var element_states: Array[Elemental.State]:
	get: return state.element_states
	set(value): state.element_states = value
var stat_effects: Array[StatEffect]:
	get: return state.stat_effects
	set(value): state.stat_effects = value
var lifecycle_state: LifecycleState:
	get: return state.lifecycle_state
	set(value): state.lifecycle_state = value
var wounded: bool:
	get: return state.wounded
	set(value): state.wounded = value
var in_crisis: bool:
	get: return state.in_crisis
	set(value): state.in_crisis = value
var crisis_surge_pending: bool:
	get: return state.crisis_surge_pending
	set(value): state.crisis_surge_pending = value
var downed_turns_remaining: int:
	get: return state.downed_turns_remaining
	set(value): state.downed_turns_remaining = value
var water_turns_remaining: int:
	get: return state.water_turns_remaining
	set(value): state.water_turns_remaining = value

# Provenance (#177): the standalone character FILE this unit was spawned from, when there is one.
# Set by UnitFactory (null for form-built or scenario-embedded UnitData). Authored saves read it
# so a cast member serializes as a reference to its file, never as an inline copy.
var unit_data_source: UnitData = null
# A dev tool wrote this unit (#259 rework, dev-ratified): an authored save SNAPSHOTS a dev-edited
# unit instead of re-referencing its character file, so fixture edits (inventory, team, stats)
# persist through Update. Sticky across loads by construction -- the snapshot entry respawns with
# no unit_data_source. Battle-scoped on purpose: it describes this board's session, not the cast.
var dev_edited := false
# Drawn from the mission's Roster by the pre-mission phase (#737) rather than authored onto this
# board. Battle-scoped and non-@export like dev_edited above, and read at exactly one place: an
# AUTHORED capture SKIPS these units. Without that, playing a roster mission and then pressing
# Update writes the drawn force into the file's own unit_entries, and the next boot draws a second
# force on top of it -- silently, into a mission file, from an ordinary evening's authoring.
#
# A save slot captures them like anything else: a resume has to restore the force that was actually
# standing there, which is why this rides the `authored` fork rather than refusing outright.
var drawn_from_roster := false
# Does the mission end if this unit dies (#572)? Authored content, carried from this unit's
# ScenarioUnitEntry at spawn and written back on save. Not @export'd, for drawn_from_roster's reason:
# a Unit is never serialized directly, and ScenarioManager is the one writer and one reader.
var must_survive := false
# The AI profile this unit plays when its faction is AI-controlled (#1230): a FILE NAME under
# AIProfiles.PROFILE_DIR, "" = unassigned (plays Hard). must_survive's shape and must_survive's
# reason -- authored per placement, carried here at spawn, written back on save; and per UNIT, so it
# survives joining and leaving squads.
var ai_profile := ""
# The squad this unit last left while staying on the board (#1230): SquadManager.eject stamps it, and
# an AI unit regrouping tries it first. Battle-scoped and never saved -- after a load a stray simply
# joins the nearest squad. Untyped and checked with is_instance_valid, because the squad may be freed.
var left_squad = null
var squad: Squad
var pending_grid : TileMapLayer
var pending_cell : Vector2i
var active_attack: AttackData = null   # the specific attack picked to fire this aim — a carving or a weapon attack (#30 C, generalized #72); null = auto

var _projected_knockback_cell: Vector2i
var _has_projected_knockback := false
var _projected_rescue_cell: Vector2i
var _has_projected_rescue := false

# The Guard this unit currently has ARMED (#414) — null when it is guarding nobody. Battle-scoped,
# and captured by ScenarioUnitEntry, because a save taken between a pass and the enemy phase is
# exactly when a live Guard is the whole point.
# Written only through the four doors below.
var guard: GuardWard = null

# The Overwatch this unit currently has ARMED (#413) — null when it is watching nothing. Same
# battle-scoped-but-SAVED reason as `guard` above: a save taken between a pass and the enemy phase
# is exactly when a live watch is the whole point. Written only through the three doors below.
var watch: Watch = null

# Fired once per settled stat change, for READOUTS only. It is not how plan validity is decided —
# "may this be queued?" is a question about the PROJECTED stat and belongs to SquadPlanValidator
# (#113); answering it in a listener would put Law #2 one race away from breaking.
signal stats_changed

# --- Lifecycle (docs/design/will-and-death.md) --- The state itself is battle-scoped and lives on
# `state` (UnitState.lifecycle_state); the type is named here, where every reader already finds it.
# DROWNING (#1657) is in water too deep to stand in, alive: out of action and on a rescue clock like a
# down, but it is NOT a down -- no health lost, no wound, and never the Crisis gambit. APPENDED: a save
# stores the int.
enum LifecycleState { ACTIVE, DOWNED, DEAD, DROWNING }

# Can a rescue answer this body (#1657)? The one predicate: a down or a drowning. Static for the plan's
# copies of a body, which hold only the value.
static func awaits_rescue_in(lifecycle: LifecycleState) -> bool:
	return lifecycle == LifecycleState.DOWNED or lifecycle == LifecycleState.DROWNING

# How far out of the fight a lifecycle is, for "did this get worse". The enum's ints are its SAVE
# order, not this one (DROWNING was appended after DEAD), so never compare the values themselves.
static func fell_rank(lifecycle: LifecycleState) -> int:
	match lifecycle:
		LifecycleState.DROWNING:
			return 1
		LifecycleState.DOWNED:
			return 2
		LifecycleState.DEAD:
			return 3
	return 0

# Which rung a would-be-fatal hit lands on is decided by LethalityRules.predict(), NOT here —
# the resolver has to ask the same question at plan time (Law #2), so the ladder and its tuning
# (OVERKILL_CEILING, the limb thresholds) live in one shared place. Unit owns only what happens
# NEXT: take_damage carries the named rung out, and takes the limb.

signal downed_countdown_changed(turns_remaining: int)

func _init() -> void:
	_state = UnitState.new(self)

func setup(grid : TileMapLayer, cell: Vector2i):
	pending_grid = grid
	pending_cell = cell

# Called when the node enters the scene tree for the first time.
func _ready():
	# Sized before the guard below: bailing out with a zero-length inventory made every later
	# add_item() fail silently rather than just leaving the unit statless.
	inventory.resize(MAX_INVENTORY_SIZE)

	if unit_data == null:
		push_error("Unit missing UnitData.")
		return

	#This exists because node parent/child relations don't exist until node is added to a tree
	if pending_grid:
		movement.set_grid(pending_grid)
		movement.set_cell(pending_cell)

	unit_instance = UnitInstance.new()
	unit_instance.data = unit_data
	unit_instance.initialize()
	unit_instance.died.connect(_on_instance_died)
	_seed_starting_kit(unit_data)
	map_sprite.z_index = BASE_SPRITE_INDEX
	move_sprite.z_index = BASE_SPRITE_INDEX
	downed_sprite.z_index = BASE_SPRITE_INDEX
	
	if unit_data.map_sprite != null:
		map_sprite.texture = unit_data.map_sprite
	if unit_data.move_sprite != null:
		move_sprite.texture = unit_data.move_sprite
	if unit_data.downed_sprite != null:
		downed_sprite.texture = unit_data.downed_sprite
	_apply_faction_visuals()

# Starting kit (#177): grant what the character file says this unit carries into every board.
# Runs once, right after initialize() — aura is already seeded, so the #157 equip gates read real
# values. Everything goes through the gated doors; a refusal is an AUTHORING error and warns loudly
# rather than silently correcting. A kit-less UnitData makes this a no-op.
#
# Takes its SOURCE rather than reading unit_data (#589): a spawn seeds from this unit's own copy, the
# dev re-seed below seeds from the character FILE. One rule, two callers — and it has to be a
# parameter, because `unit_data` is the duplicate(true) UnitFactory makes, which by the 2026-07-27
# ruling there deliberately stopped tracking the file it came from.
func _seed_starting_kit(source: UnitData) -> void:
	if not source.has_starting_kit():
		return

	for job_id in source.starting_jobs:
		if not unit_instance.add_job(job_id):
			push_warning("%s: starting job '%s' unknown or duplicate — skipped" % [get_unit_name(), job_id])

	for family: WeaponData.WeaponType in source.starting_proficiency:
		unit_instance.set_proficiency(family, source.starting_proficiency[family])

	# Grant copies, never the authored resources; remember where each kit index landed so the
	# explicit picks below address the CARRIED instance.
	var slot_for_kit_index: Dictionary[int, int] = {}
	for i in source.starting_inventory.size():
		var authored := source.starting_inventory[i]
		if authored == null:
			continue
		var granted := authored.copy_for_grant()
		# A TEMPLATE authored into the kit answers with an INSTANCE, and with null for an unmapped
		# family (#835). add_item takes a null into the first free slot and answers TRUE, so the
		# refusal has to be here rather than left to the door below.
		if granted == null:
			push_warning("%s: starting item could not be granted -- unmapped weapon family?" % get_unit_name())
			continue
		var weapon := granted as WeaponInstance
		if weapon != null and weapon.get_script() == WeaponInstance and weapon.template != null \
				and weapon.template.weapon_type != WeaponData.WeaponType.NONE:
			# A hand-inlined inspector weapon misses its family subclass (make() never ran) —
			# readiness/signature mechanics would be silently inert. Reference an Item Editor
			# variant .tres instead.
			push_warning("%s: starting item '%s' is a base-class WeaponInstance for a subclassed family" % [get_unit_name(), granted.display_name])
		if not add_item(granted):
			push_warning("%s: starting item '%s' dropped — %s" % [get_unit_name(), authored.display_name, add_block_reason(granted)])
			continue
		slot_for_kit_index[i] = inventory.find(granted)

	if source.starting_equipped_index >= 0:
		var equip_slot: int = slot_for_kit_index.get(source.starting_equipped_index, -1)
		if equip_slot < 0 or not set_equipped_weapon(inventory[equip_slot]):
			push_warning("%s: starting equipped pick %d refused" % [get_unit_name(), source.starting_equipped_index])

	if source.starting_worn_index >= 0:
		var wear_slot: int = slot_for_kit_index.get(source.starting_worn_index, -1)
		if wear_slot < 0 or not wear_armor(wear_slot):
			push_warning("%s: starting worn pick %d refused" % [get_unit_name(), source.starting_worn_index])

	for limb_slot: UnitInstance.LimbSlot in source.starting_prosthetics:
		var kit_index: int = source.starting_prosthetics[limb_slot]
		var item_slot: int = slot_for_kit_index.get(kit_index, -1)
		var prosthetic := (inventory[item_slot] as WeaponInstance) if item_slot >= 0 else null
		if prosthetic == null or not unit_instance.install_prosthetic(limb_slot, prosthetic):
			push_warning("%s: starting prosthetic for slot %s refused" % [get_unit_name(), UnitInstance.LimbSlot.keys()[limb_slot]])

# --- Dev re-seed (#589) ---

# "" = this unit can be re-seeded. The REASON rather than a bool, so the button that greys can SAY
# why (#166's shape): a form-built or scenario-embedded UnitData has no file to re-read.
func reseed_block_reason() -> String:
	if unit_data_source == null:
		return "%s wasn't spawned from a character file, so there is no authored kit to re-read." % get_unit_name()
	if not unit_data_source.has_starting_kit():
		return "%s's character file authors no starting kit." % unit_data_source.display_name
	return ""

func can_reseed_kit() -> bool:
	return reseed_block_reason() == ""

# Throw this unit's gear away and re-grant it from the character FILE, so a mod fitted in the Item
# Editor or a new starting_inventory entry reaches a unit already standing on the board. DEV ONLY —
# no guard for a running pass or a mid-action actor (dev ruling 2026-08-27: misuse is his, not the
# tool's). Read through unit_data_source, never `unit_data`, which is a copy that stopped tracking
# its file.
#
# GEAR only: jobs and proficiency come along because the file authors them as part of the kit, but
# HP, limb STATE, wounds, element states and lifecycle are this unit's battle, not its loadout.
# Battle state (ammo, rev, spring load) resets with the weapons — the grant is a fresh
# copy_for_grant, exactly what a spawn hands back.
#
# The clear is DIRECT rather than remove_item, matching ScenarioUnitEntry.apply_unit_state: an
# installed prosthetic refuses to be dropped, and the seed re-links every fitting anyway. Jobs clear
# so the re-grant's add_job isn't refusing what it just held.
func reseed_kit() -> bool:
	var reason := reseed_block_reason()
	if reason != "":
		push_warning(reason)
		return false
	lapse_watch()          # its stamped attack belongs to a weapon that is about to stop existing
	active_attack = null   # ditto the live aim pick
	for limb_slot: UnitInstance.LimbSlot in unit_instance.limbs:
		unit_instance.limbs[limb_slot].prosthetic_item = null
	inventory.fill(null)
	unequip_weapon()
	worn_armor = null
	unit_instance.jobs.clear()
	_seed_starting_kit(unit_data_source)
	return true

# WHY this unit cannot take another thing -- "" means it can (#741, on #744's shape one layer up).
# The inventory is a FIXED array of MAX_INVENTORY_SIZE nulls, so "full" means every slot is spoken
# for rather than a length check. add_item's bare false is derived from this, so a refusal and the
# sentence explaining it cannot drift.
func add_block_reason(item: Item) -> String:
	# A MOD IS FITTED, NOT CARRIED (#732, dev 2026-09-06: "Maybe later down the line they are lootable
	# on the battlefield, but for now, eh"). It lives on THIS door rather than in the fitting card
	# because this is the one gate a unit takes anything through, so the click path, the drag path and
	# the row tooltip all get the same sentence -- and it names the door that does work instead of only
	# saying no.
	#
	# The two seeding doors, UnitData.starting_inventory and ScenarioUnitEntry.inventory, are both
	# Array[Item] and reach it through add_item (#1412): an authored mod there is dropped with a warning.
	if item is WeaponModData:
		return "A mod is fitted to a weapon, not carried — open the weapon's spaces to fit it."
	for slot: Item in inventory:
		if slot == null:
			return ""
	return "%s is carrying %d of %d." % [get_unit_name(), MAX_INVENTORY_SIZE, MAX_INVENTORY_SIZE]

func add_item(item: Item) -> bool:
	# Derived, the shape remove_item has (#1412): it ran its own free-slot loop and took a loose mod.
	if add_block_reason(item) != "":
		return false
	inventory[inventory.find(null)] = item

	# Auto-equip into an empty HAND only (Item.equip_slot, #1453). Armor is never auto-worn: the wear
	# gate makes silent auto-wear ambiguous, so wearing is always an explicit act. Routed through the
	# one gated door (#157): a dead rune lands carried, not equipped.
	if equipped_weapon == null and item != null and item.equip_slot() == Item.EquipSlot.WEAPON:
		set_equipped_weapon(item)
	return true

func get_map_sprite_texture() -> Texture2D:
	if map_sprite == null:
		return null
	
	return map_sprite.texture 
	
func get_move_texture() -> Texture2D:
	if move_sprite == null:
		return null
	
	return move_sprite.texture
	
func get_unit_name() -> String:
	return unit_data.display_name

# WHY this slot cannot be emptied -- "" means it can (#741). The prosthetic rule used to be a silent
# early return here, which meant anything BUILT on it had to re-ask is_installed_prosthetic and word
# its own refusal: a second gate on one rule, the shape #744 spent a ticket collapsing.
func remove_block_reason(index: int) -> String:
	if index < 0 or index >= inventory.size() or inventory[index] == null:
		return "There is nothing in that slot."
	var weapon := inventory[index] as WeaponInstance
	if weapon != null and unit_instance.is_installed_prosthetic(weapon):
		# shown_name(), never the field (#945): a DERIVED generic carries no name of its own, so the
		# field is "" and the sentence came out headless -- now that the Toss row wears it, visibly.
		return "%s is a fitted limb, not carried gear." % weapon.shown_name()
	return ""

# Takes a fitted prosthetic off, leaving it in the pack and the limb lost (#1733). Loadout.move is the one
# caller, at camp. False = nothing was wearing it. It settles, since an empty slot moves STR or DEX.
func take_off_prosthetic(item: WeaponInstance) -> bool:
	if not unit_instance.uninstall_prosthetic(item):
		return false
	_settle_stat_change()
	return true

func remove_item(index: int):
	# An installed prosthetic is load-bearing gear, not loose inventory — it can't be dropped.
	if remove_block_reason(index) != "":
		return
	var item := inventory[index]
	var vacated := item == equipped_weapon or item == worn_armor
	if item == equipped_weapon:
		equipped_weapon = null
	if item == worn_armor:
		worn_armor = null
	inventory[index] = null
	if vacated:
		_settle_stat_change()   # a worn slot emptied: like remove_armor (#1587)

# The effect doors are UnitState's (#1480 stage 5), shared with the pass's copy; the live body adds the
# readout, and stays silent when nothing moved.
func apply_stat_effect(effect: StatEffect) -> void:
	if state.apply_stat_effect(effect):
		stats_changed.emit()

func remove_stat_effects_from(source: String) -> void:
	if state.remove_stat_effects_from(source):
		stats_changed.emit()

func has_stat_effect_from(source: String) -> bool:
	return state.has_stat_effect_from(source)

# One turn of decay, at the OWNING FACTION's turn start (TurnBoundary.turn_start_ticks), so a 3-turn
# effect covers three of THIS unit's turns rather than three passes of everyone. A state in `standing`
# does not count down (#113): its holder starts the turn beside a source of its element.
func tick_stat_effects(standing: Array[Elemental.State] = []) -> void:
	var held_still: Array[String] = []
	for held in standing:
		held_still.append(Elemental.state_effect_source(held))
	var kept: Array[StatEffect] = []
	for effect in stat_effects:
		if held_still.has(effect.source_name) or not effect.tick():
			kept.append(effect)
	if kept.size() == stat_effects.size():
		return
	stat_effects = kept
	_sync_paired_states()
	_settle_stat_change()

# This unit's turn has ended (TurnBoundary.turn_start_ticks, as the next side's starts): a state that
# lasts to the end of its turn goes with it (#113).
func lapse_turn_end_states() -> void:
	for held in state.states_ending_with_turn():
		remove_element_state(held)

# A paired state's clock expiring ends the state itself — and self-heals any marker left without
# its effect, whatever the cause.
func _sync_paired_states() -> void:
	var kept: Array[Elemental.State] = []
	for held in element_states:
		if not Elemental.carries_effect(held) or has_stat_effect_from(Elemental.state_effect_source(held)):
			kept.append(held)
	if kept.size() != element_states.size():
		element_states = kept

# Everything that has to settle after a stat moves, wherever it moved from. Every mutator ends
# here, so "what happens when a stat changes?" has one answer and one place to extend: the state
# settles (gates, then the HP re-clamp -- UnitState.settle), then the readout hears about it.
func _settle_stat_change() -> void:
	state.settle()
	stats_changed.emit()

func _on_instance_died():
	die()

# --- Body questions (#1480) -----------------------------------------------------------------------
# Answered by `state`, which holds the stat chain, the gear walk and the HP door; forwarded so that
# readers still ask the Unit.

func get_body_stat(stat: Stats.Stat) -> int:
	return state.get_body_stat(stat)

func get_effective_stat(stat: Stats.Stat) -> int:
	return state.get_effective_stat(stat)

func gear_terms(stat: Stats.Stat) -> Array[Array]:
	return state.gear_terms(stat)

func get_current_hp() -> int:
	return state.get_current_hp()

func set_current_hp(value: int) -> void:
	state.set_current_hp(value)

func get_max_hp() -> int:
	return state.get_max_hp()

func get_mov() -> int:
	return state.get_mov()

func get_weight() -> int:
	return state.get_weight()

func get_carried_weight() -> int:
	return state.get_carried_weight()

func get_effective_ldr() -> int:
	return state.get_effective_ldr()

func get_effective_def() -> int:
	return state.get_effective_def()

func previewed_stat(stat: Stats.Stat, candidate: Item) -> int:
	return state.previewed_stat(stat, candidate)

func previewed_def(candidate: Item) -> int:
	return state.previewed_def(candidate)

func previewed_weight(candidate: Item, incoming: bool) -> int:
	return state.previewed_weight(candidate, incoming)

func previewed_mov(candidate: Item, incoming: bool) -> int:
	return state.previewed_mov(candidate, incoming)

func get_weapon_proficiency(family: WeaponData.WeaponType) -> int:
	return state.get_weapon_proficiency(family)

func is_immune_to(element: Elemental.Element) -> bool:
	return state.is_immune_to(element)

func get_live_abilities() -> Array[AbilityData]:
	return state.get_live_abilities()

func has_live_ability(id: Abilities.Id) -> bool:
	return state.has_live_ability(id)

func get_brace_bonus() -> int:
	return state.get_brace_bonus()

func get_element_aura(element: Elemental.Element) -> int:
	return state.get_element_aura(element)

func has_affinity(element: Elemental.Element) -> bool:
	return state.has_affinity(element)

func affinity_order() -> Array[Elemental.Element]:
	return state.affinity_order()

func has_any_affinity() -> bool:
	return state.has_any_affinity()

func attunement_elements() -> Array[Elemental.Element]:
	return state.attunement_elements()


# --- Changing a job (#742) ------------------------------------------------------------------------

# THE one place a job changes for a player. It REPLACES rather than adds, because one-job-at-a-time
# binds at the ROSTER (#731 ruling 10) — the model stays uncapped, since an enemy's held jobs are its
# readable kit (docs/design/jobs.md). "" = done, else why not.
#
# It settles, and that is the whole reason this exists rather than callers reaching into
# unit_instance.jobs: a job moves body stats, and WEAR GATES READ BODY STATS, so a pick can strip the
# armour a unit is standing in. One door means the strip, the HP re-clamp and the signal are not three
# things every caller has to remember.
func set_sole_job(job_id: String) -> String:
	var refusal := job_change_block_reason(job_id)
	if refusal != "":
		return refusal
	unit_instance.jobs.clear()
	if job_id != "":
		unit_instance.add_job(job_id)
	_settle_stat_change()
	return ""

# "" = this unit's job may be set to that. The REASON rather than a bool (#166's shape), so a picker
# that greys can say why it did.
func job_change_block_reason(job_id: String) -> String:
	if unit_instance.jobs.size() > 1:
		return "%s holds %d jobs. This picker sets one, so changing it here would quietly drop the rest." % [
			get_unit_name(), unit_instance.jobs.size()]
	if job_id != "" and JobCatalog.get_job(job_id) == null:
		return "No job with the id '%s' is in the catalogue." % job_id
	return ""


# --- What a job WOULD do (#742) -------------------------------------------------------------------

# Ask a question of this unit as if it held these jobs: the job list is swapped, THE GEAR THE NEW BODY
# CANNOT HOLD IS TAKEN OFF, the question is asked, and all three are put back.
#
# THE GEAR HALF IS NOT AN EXTRA, IT IS THE POINT. Swapping jobs alone answers with the old plate still
# on — DEF would preview unchanged and an ability granted by that plate would not show as lost — so
# the two readings the preview exists for are exactly the two a bare swap cannot produce.
#
# Around a PURE READ only: no await, no signal, no mutation in the question. The alternative is a
# parallel spelling of every wear gate, and a preview that can disagree with the change it is
# previewing is worse than a swap. #745 passed explicit arguments instead for the opposite reason —
# a candidate ITEM is not the unit's yet, so there was no state to lend it.
func with_jobs(job_ids: Array[String], question: Callable) -> Variant:
	var held_jobs: Array[String] = unit_instance.jobs
	var held_armor := worn_armor
	var held_weapon := equipped_weapon
	unit_instance.jobs = job_ids.duplicate()
	state.strip_gear(state.gear_failing_gates())
	var answer: Variant = question.call()
	unit_instance.jobs = held_jobs
	worn_armor = held_armor
	equipped_weapon = held_weapon
	return answer

# What the wear gates would take off if this unit held these jobs. The piece stays in inventory either
# way — this is what stops being WORN, which is also what does not come back when the old job is picked
# again, and therefore the one consequence of a pick worth warning about before the click.
#
# A DIFF OF THE SAME FUNCTION UNDER BOTH BODIES, not a second reading of the gates: asking
# gear_failing_gates inside the swap answers "nothing", because with_jobs has already taken those
# pieces off by then. Both sides come from worn_gear, so the two halves cannot drift.
func gear_lost_under_jobs(job_ids: Array[String]) -> Array[EquippableData]:
	var kept: Array[EquippableData] = with_jobs(job_ids, state.worn_gear)
	var lost: Array[EquippableData] = []
	for piece: EquippableData in state.worn_gear():
		if not kept.has(piece):
			lost.append(piece)
	return lost

func previewed_stat_for_jobs(stat: Stats.Stat, job_ids: Array[String]) -> int:
	var value: int = with_jobs(job_ids, func() -> int: return get_effective_stat(stat))
	return value

func previewed_def_for_jobs(job_ids: Array[String]) -> int:
	var value: int = with_jobs(job_ids, get_effective_def)
	return value

# A job can nudge DEX and BLD alike, and the swap already answers both.
func previewed_mov_for_jobs(job_ids: Array[String]) -> int:
	var value: int = with_jobs(job_ids, get_mov)
	return value

func previewed_abilities_for_jobs(job_ids: Array[String]) -> Array[AbilityData]:
	var live: Array[AbilityData] = with_jobs(job_ids, get_live_abilities)
	return live

# --- Guard (#414, docs/design/standing-reactions.md) ---
# The four doors on the armed ward. Everything that reads WHETHER a Guard covers a given hit goes
# through PlanResolver; these only own the state's life.

# How far this unit's Guard may hold its pair apart. One answer, three readers (the menu's candidate
# query, the validator's clause, the resolver's range check) — authored on the granting content
# later, the base constant today.
func get_guard_range() -> int:
	return Abilities.GUARD_BASE_RANGE

# `spent` is not a defaulted convenience: a Guard that absorbed a hit during its OWN pass (your
# splash landing after its queue slot) must arm already-used, and GuardAction.execute is the only
# caller that can know — the resolver told it (GuardAction.resolved_spent). `stamp` is an arm order a
# save restored (#1565); 0 stamps a fresh one.
func arm_guard(warded_unit: Unit, ward_range: int, spent := false, stamp := 0) -> void:
	if warded_unit == null or not is_instance_valid(warded_unit) or warded_unit == self:
		return
	guard = GuardWard.arm(self, warded_unit, ward_range, stamp)
	guard.spent = spent

# Absorbed its one trigger. The ward object stays (spent), rather than clearing: "you already used
# your Guard" and "you never had one" are different facts, and the save round-trip carries both.
func spend_guard() -> void:
	if guard != null:
		guard.spent = true

# The lifetime rule, fired from the owning faction's turn-start tick pass: last turn's Guard is gone
# BEFORE this turn's move phase, which is what makes "no Guard is live during its own faction's move
# phase" structural rather than a special case.
func lapse_guard() -> void:
	guard = null

# The three doors on the armed watch (#413), mirroring the ward's. Whether a watch TRIGGERS on a
# given entry is the resolver's question; these only own the state's life.
#
# `spent` carries the same fact GuardAction.resolved_spent does: a watch its own pass's shove combo
# already fired must arm used, and OverwatchAction.execute is the only caller that can know.
#
# `path_lengths` splits the cells into the paths the shot walks (#1057). Empty is ONE path, which is
# the persisted meaning too, so a caller with a single line need not spell it. `effect_cells` is where
# its tile effect lands (#894, Watch.effect_cells). `stamp` is an arm order a save restored (#1565);
# 0 stamps a fresh one. `formed` and `vial` are the empowered-form choice made at arm (#695 R6,
# Watch.empowered / leans_on_vial).
func arm_watch(origin: Vector2i, aim_cell: Vector2i, watched_cells: Array[Vector2i],
		attack: AttackData, spent := false, cancelled := false, path_lengths: Array[int] = [],
		effect_cells: Array[Vector2i] = [], stamp := 0, formed := false, vial := false) -> void:
	if attack == null or watched_cells.is_empty():
		return
	watch = Watch.arm(self, origin, aim_cell, watched_cells, attack, path_lengths, effect_cells, stamp,
			formed, vial)
	watch.spent = spent
	watch.cancelled = cancelled   # #810: a save taken after a blow broke the watch restores it broken

# Fired its one shot. The watch object stays (spent) for the same reason a spent ward does: "you
# already took your shot" and "you were never watching" are different facts, and both save.
func spend_watch() -> void:
	if watch != null:
		watch.spent = true

# Shot off you (#810). MARKS, never nulls -- and that is the whole reason this is its own door
# rather than a lapse_watch() call: is_standing_watch() reads past both endings, so nulling here
# would hand the reaction back for the rest of the round, in the very pass that broke the watch.
func cancel_watch() -> void:
	if watch != null:
		watch.cancelled = true

# The lifetime rule, from the owning faction's turn-start tick pass beside lapse_guard: a watch that
# nobody walked into is gone before its owner acts again. What drops it EARLY is the anchor rule,
# and that is the resolver's read (Watch.is_anchored) rather than a door here — the watcher can be
# shoved off its cell mid-pass, and a pass mutates copies.
func lapse_watch() -> void:
	watch = null

# A STANDING WATCH IS YOUR REACTION, SPENT (#810, dev 2026-09-09): a unit that took Overwatch does
# not counter. SquadManager.can_counter is the reader.
#
# THE BARE OBJECT, deliberately. Not is_intact() — arm_watch refuses a null attack and an empty
# footprint, so for the owner asking about its OWN watch that clause cannot fail. Not spent, not
# anchored — you took the action; a shot already fired or a watch shoved off its cell still cost it.
#
# THE RULE IS ONE ROUND, NOT ONE LIVE WATCH: the cost stands until lapse_watch nulls it at the
# owner's turn start. Anything that DROPS a watch mid-round must mark it rather than lapse it, or
# the penalty refunds itself in the next squad's pass.
func is_standing_watch() -> bool:
	return watch != null

# The element-state doors, and the paired-StatEffect lockstep they own, are UnitState's (#1480 stage
# 5), so the pass's copy lands a state the way this body does.
func add_element_state(element_state: Elemental.State, turns: int = 0, amount: int = 0) -> void:
	if state.add_element_state(element_state, turns, amount):
		stats_changed.emit()

func remove_element_state(element_state: Elemental.State) -> void:
	if state.remove_element_state(element_state):
		stats_changed.emit()

func get_faction() -> Team.Faction:
	return unit_data.faction

# NB: "has squadMATES" — a solo unit still belongs to a managed squad of one.
func has_squad() -> bool:
	return squad != null and squad.has_squadmates()

func is_leader() -> bool:
	return squad.get_leader() == self


func die():
	# Idempotent on purpose: four call sites reach here (the instance's died signal, two branches
	# of take_damage, the downed countdown, plus the dev kill button), and unit_died drives squad
	# teardown in both game.gd and play_session. Every current path is guarded upstream, so this
	# is belt-and-braces -- but the invariant belongs at the one place that can violate it.
	if lifecycle_state == LifecycleState.DEAD:
		return
	lifecycle_state = LifecycleState.DEAD
	unit_instance.permadead = true   # gone for the rest of a campaign run (#1724); CampaignRun reads it
	unit_died.emit(self)
	queue_free()

func take_damage(damage: int, non_blow := 0):
	# Lifecycle-aware damage entry -- every damage source calls this. LethalityRules names the
	# rung and whether a limb goes (the same calls PlanResolver makes at plan time, so the preview
	# cannot disagree — Law #2); this function is the only thing that CARRIES them out. Raw HP math
	# stays on UnitInstance; which rung to pay is battle-scoped, so paying it lives here on the Unit.
	# `non_blow` is the part of `damage` that is not a blow (#1174): the whole of a tile burn, or of a
	# void removal. Both are judged on the PRE-hit body, before anything below moves it. The water is
	# never damage at all (#1657): go_under is its door.
	# The limb goes AFTER the damage lands (#1455): the hit lands on the body it was struck at, so gear
	# the lost limb strips (and the max HP it carried) holds through that hit, as the preview assumes.
	var rung := LethalityRules.predict(state, damage)
	var takes_limb := LethalityRules.severs(state, damage - non_blow, rung)   # never on KILLED, so never a freed unit
	match rung:
		ResolvedOutcome.Lethality.NONE:
			if lifecycle_state != LifecycleState.DEAD:
				unit_instance.apply_damage(damage, get_max_hp())   # survivable hit — ordinary HP loss
		ResolvedOutcome.Lethality.KILLED:
			if lifecycle_state == LifecycleState.DEAD:
				return                               # already gone (predict answers NONE for the dead, #1350; a guard)
			if lifecycle_state == LifecycleState.DOWNED or in_crisis:
				die()                                # Fork 3 / the Crisis gambit: no safety net left
			else:
				unit_instance.apply_damage(damage, get_max_hp())   # HP -> 0 -> died -> _on_instance_died -> die()
		ResolvedOutcome.Lethality.CRISIS:
			# The armed gambit (#158): stand straight back up, never DOWNED — no went_downed, no
			# ejection queueing, no wound. Exactly what the resolver's hypo threads for this rung,
			# which is what keeps preview and execution one thing with no offer step.
			enter_crisis()
		ResolvedOutcome.Lethality.DOWNED:
			_go_downed()
	if takes_limb:
		state.lose_next_limb()               # a lost limb moves STR/DEX, which can drop the wearer under a gate
		stats_changed.emit()

func heal(amount: int) -> void:
	# take_damage's sibling: same HP door, no lethality check, clamp handles overheal.
	var before := get_current_hp()
	set_current_hp(before + amount)
	# The body is STABILISED, never stood up (#1002): health stops the clock and nothing else.
	# Keyed on the HP actually moving, the way the ladder keys a body's fate on the damage NUMBER
	# (#126) — a heal the cap ate bought nothing. -1 is the field's own "not counting" sentinel.
	# The WATER's countdown runs on (#1779), whoever it is running on: health does not get you out of the
	# lake, so a body healed while down in one still drowns.
	if is_downed() and get_current_hp() > before:
		downed_turns_remaining = -1
		downed_countdown_changed.emit(rescue_turns())

# The downed STATE, and the wound it leaves (#1174). The limb is take_damage's, not this function's:
# a blow decides it, and the dev force_down below is not a blow. A unit downed in the water keeps the
# water's countdown where it was (#1779): the down's starts beside it, so a blow never buys it time.
func _go_downed():
	lifecycle_state = LifecycleState.DOWNED
	wounded = true
	set_current_hp(1)  # clings at 1 HP (stub) — stays >0, so no death emission
	downed_turns_remaining = DOWNED_TURNS
	_show_downed_sprite(true)
	went_downed.emit(self)
	downed_countdown_changed.emit(rescue_turns())

# Dev bypass (#156), the inverse of revive(): straight into DOWNED with none of the ladder's
# consequences — no limb, no Crisis however the unit is armed. It still WOUNDS, being a down.
# take_damage stays the only rule-governed way down. The guard keeps a second press from reseeding
# a downed unit's clock.
func force_down() -> void:
	if lifecycle_state != LifecycleState.ACTIVE:
		return
	_go_downed()

# Into water this body cannot stand in, ALIVE (#1657): the shove's landing and the floor leaving
# (SinkAction) both come here, after any blow has landed. The water takes no health and fires no
# Crisis. A standing body starts DROWNING; a downed one stays down. What changes is LethalityRules' to
# say, on this body as on the plan's copy (#1779), so the preview cannot disagree; this adds only what
# a live body shows and announces.
func go_under() -> void:
	var stood := is_active()
	if not LethalityRules.go_under(state):
		return
	if stood:
		_show_downed_sprite(true)
		went_under.emit(self)
	downed_countdown_changed.emit(rescue_turns())

# Out of the water WITHOUT a rescue (#1779): a shove that lands somewhere this body does not drown
# (ResolvedOutcome.ashore), after any blow has landed. The water's countdown ends; a drowning unit gets
# back up at the health it has, and a downed one stays down on its own countdown. go_under's inverse,
# and split with LethalityRules the same way.
func leave_water() -> void:
	if not LethalityRules.leave_water(state):
		return
	_show_downed_sprite(awaits_rescue())
	downed_countdown_changed.emit(rescue_turns())

# Both countdowns, a turn off each that runs (#1779); the first to run out kills.
func tick_downed_countdown():
	if not awaits_rescue() or rescue_turns() < 0:
		return   # no clock at all: a down on land that a heal stopped (#1002)
	if downed_turns_remaining >= 0:
		downed_turns_remaining -= 1
	if water_turns_remaining >= 0:
		water_turns_remaining -= 1
	downed_countdown_changed.emit(rescue_turns())
	if rescue_turns() <= 0:
		die()

# Turns until this body dies unrescued: the smaller countdown that is running, or -1 for none (a down
# a heal stopped, a unit that needs no rescue). The ONE answer (#1779): every readout and the AI's
# "who is most urgent" ask it, never a raw countdown.
func rescue_turns() -> int:
	return water_turns_remaining if drowns_first() else downed_turns_remaining

# Is the water what kills this body first? A tie says yes: healing cannot help there.
func drowns_first() -> bool:
	return water_turns_remaining >= 0 \
			and (downed_turns_remaining < 0 or water_turns_remaining <= downed_turns_remaining)

func _show_downed_sprite(downed: bool):
	# Default downed art lives on $DownedSprite (per-unit override applied in _ready). Revive
	# flips this back. Visibility swap keeps MapSprite as the single texture for everything else.
	map_sprite.visible = not downed
	downed_sprite.visible = downed

func is_active() -> bool:
	return lifecycle_state == LifecycleState.ACTIVE

func is_downed() -> bool:
	return lifecycle_state == LifecycleState.DOWNED

func is_drowning() -> bool:
	return lifecycle_state == LifecycleState.DROWNING

func awaits_rescue() -> bool:
	return awaits_rescue_in(lifecycle_state)

# Does this unit SHOW as Wounded (#965)? It went down this battle and is standing again: a body on the
# ground, in the water or in the ice shows that instead. The one answer every surface that draws it
# reads (the sprite, the bar row, the unit card, the inspect panel, the Play API). The RULES read
# `wounded` itself, which a down sets and nothing clears.
func wears_wounded() -> bool:
	return wounded and is_active()

# DECLARED three-way split (re-verified #104, guard declared on UnitInstance.permadead):
# THIS is "went down the permanent path this mission" and is the only one anything reads.
# UnitInstance.is_dead() is `current_hp <= 0` (currently zero call sites); permadead is
# "never fields again" (set by die(), read by CampaignRun, #1724). Don't add a fourth, and don't
# rename any of them to `dead`.
func is_dead() -> bool:
	return lifecycle_state == LifecycleState.DEAD

func _apply_faction_visuals():
	match unit_data.faction:
		Team.Faction.PLAYER:
			modulate = Color.WHITE
		Team.Faction.ENEMY:
			modulate = Color(1, 0.6, 0.6)
		Team.Faction.OTHER:
			modulate = Color(0.6, 0.8, 1)
		_:
			modulate = Color.WHITE

func change_faction(new_faction: Team.Faction):
	unit_data.faction = new_faction
	_apply_faction_visuals()

func has_main_action_queued() -> bool:
	for action in squad.action_queue:
		if action.actor == self and action.is_main_action():
			return true
	return false

func has_action_type_queued(actiontype: BaseAction.ActionType) -> bool:
	for action in squad.action_queue:
		if action.actor == self:
			if action.action_type == actiontype:
				if action.action_type == BaseAction.ActionType.MOVE and action.is_hold_position:  #treat hold moves like not having a move queued
					return false
				else:
					return true
	return false

func has_valid_move_queued() -> bool:
	if self.has_action_type_queued(BaseAction.ActionType.MOVE):
		var move = self.get_move_action()
		if move.is_valid:
			return true
	return false
	
func get_move_action() -> MoveAction:
	for action in squad.get_actions():
		if action.actor == self and action.action_type == BaseAction.ActionType.MOVE:
			return action
	return null
	
func has_any_actions() -> bool:
	for action in squad.get_actions():
		if action.actor == self:
			return true
	return false

# A queued blowback's landing cell, so this unit's projected position reflects the shove (#84,
# approach B): counter derivation, attack re-targeting, and the board preview all read one source.
# Set/cleared by SquadManager.resolve_plan each pass; a unit's OWN queued move still wins.
func set_projected_knockback(cell: Vector2i) -> void:
	_projected_knockback_cell = cell
	_has_projected_knockback = true

func clear_projected_knockback() -> void:
	_has_projected_knockback = false

# The same shape one displacement later (#116): a queued rescue HAULS a body it cannot leave where it
# lies out onto the bank, so the board draws it there rather than jumping it on Execute. What is
# published is the cell STAMPED on the order — the one the player picked — never a fresh derivation,
# so the drawing cannot disagree with what executes. Published by the same SquadManager.resolve_plan
# pass and cleared beside the shove above; the clearing is what keeps RulesService.rescue_landings
# from reading its own last answer as the body's position.
func set_projected_rescue(cell: Vector2i) -> void:
	_projected_rescue_cell = cell
	_has_projected_rescue = true

func clear_projected_rescue() -> void:
	_has_projected_rescue = false

# --- Projected position: the ONE derivation (#105) ---
# Every "where will this unit end up?" question resolves through here. Two callers want genuinely
# different things, and the two axes below are the ONLY legitimate differences between them —
# anything else answering this question is a duplicate seam (Design law #4).
#
#   require_valid  An invalid move doesn't move anyone. TRUE everywhere EXCEPT plan validation,
#                  which runs inside the fixed-point loop that COMPUTES is_valid and would
#                  otherwise read its own half-finished output.
#   use_published  Fall back to a displacement a resolve pass PUBLISHED onto this unit — a shove's
#                  landing (#84) or a rescue's haul (#116). TRUE everywhere EXCEPT plan validation:
#                  both come out of a resolve pass that reads validity, so letting validity read
#                  them back would close the loop. It was `use_knockback` until #116 gave the
#                  resolve a second thing to publish; the axis is unchanged, its name was just one
#                  displacement narrower than its reason.
#
# `actions` is passed rather than read off the squad because the hover preview validates a
# HYPOTHETICAL queue (SquadManager.validate_squad_plan_preview).
static func projected_cell(unit: Unit, actions: Array[BaseAction], require_valid: bool, use_published: bool) -> Vector2i:
	# A rescue beats everything, because it runs LAST — the side channel, after every move and shove
	# has played back. "Later wins", the rule the shove below follows too.
	if use_published and unit._has_projected_rescue:
		return unit._projected_rescue_cell
	var shoved: bool = use_published and unit._has_projected_knockback
	for action in actions:
		if action.actor != unit or action.action_type != BaseAction.ActionType.MOVE:
			continue
		if require_valid and not action.is_valid:
			continue
		# A hold-position move means "not going anywhere under my own power" — a shove still moves
		# you, so it wins. So does a shove the pass landed AFTER this walk (#1349): the walk resolves
		# first, so the walker is standing where it was thrown, halted mid-walk (#413) or not. A walk
		# without that stamp was queued after the shove was published, which makes the shove STALE
		# (it was gathered where the unit used to stand) -- the walk wins until the next resolve.
		if shoved and (action.is_hold_position or (action as MoveAction).resolved_displaced):
			return unit._projected_knockback_cell
		return action.get_destination()
	return unit._projected_knockback_cell if shoved else unit.movement.cell

# The INVERSE of projected_cell: which unit ENDS UP on this cell? Derived from the forward answer
# rather than re-implemented — the old version scanned MOVE orders, which meant it could not see a
# knocked-back unit at all and only ever looked at one squad (#105). Takes the unit set explicitly
# for the same reason the forward version takes the action list: callers legitimately have
# different sets, and there is one rule.
static func projected_unit_at(units: Array[Unit], cell: Vector2i) -> Unit:
	for unit in units:
		if is_instance_valid(unit) and unit.get_projected_destination() == cell:
			return unit
	return null

# The live reading: my own squad's real queue, validity honoured, shoves included.
func get_projected_destination() -> Vector2i:
	if squad == null:
		return movement.cell   # spawned but not yet squadded — game.spawn_unit's one-line window
	return projected_cell(self, squad.get_actions(), true, true)
	
func get_equipped_weapon() -> EquippableData:
	return equipped_weapon

func has_equipped_weapon() -> bool:
	return equipped_weapon != null

# THE door into the weapon slot (#157): equip_weapon_from_inventory and add_item's auto-equip
# both route through here, so the equip gate has exactly one home. Scenario load deliberately
# does not — a save is authoritative (ScenarioUnitEntry.apply_unit_state). The gate itself is the
# body's (UnitState.equip), so a resolve pass's copy holding a carried weapon asks the same one.
# It settles when the hand changed, like wear_armor (#1587): a mod in hand pays into the gear stage.
func set_equipped_weapon(weapon: EquippableData) -> bool:
	var held := equipped_weapon
	if not state.equip(weapon):
		return false
	if equipped_weapon != held:
		_settle_stat_change()
	return true

# Verb lock: any missing arm locks two-handed patterns. One-handed kit is unaffected. The reason is
# the rule (#662); can_wield_equipped is derived from it.
func wield_block_reason() -> String:
	var weapon := get_equipped_weapon() as WeaponInstance
	if weapon == null or weapon.template == null or not weapon.template.two_handed:
		return ""
	if not unit_instance.has_missing_arm():
		return ""
	return "%s is missing an arm and cannot wield the two-handed %s." % [get_unit_name(), weapon.shown_name()]

func can_wield_equipped() -> bool:
	return wield_block_reason() == ""

func can_rescue_carry() -> bool:
	return not unit_instance.has_missing_arm()

func equip_weapon_from_inventory(index: int) -> bool:
	if index < 0 or index >= inventory.size():
		return false

	var item := inventory[index]
	if item == null:
		return false

	if not item is EquippableData:
		return false

	return set_equipped_weapon(item)   # armor refusal + the equip gate live at the one door (#157)

func unequip_weapon():
	if equipped_weapon == null:
		return
	equipped_weapon = null
	_settle_stat_change()   # like remove_armor (#1587)

func wear_armor(index: int) -> bool:
	# The ONE chokepoint where armor gets worn, so the wear gate has exactly one place to live.
	if index < 0 or index >= inventory.size():
		return false
	var item := inventory[index]
	if item == null or item.equip_slot() != Item.EquipSlot.ARMOR:
		return false
	var armor := item as ArmorData
	if not armor.can_equip(state):
		return false
	worn_armor = armor
	_settle_stat_change()
	return true

func remove_armor():
	worn_armor = null
	_settle_stat_change()

func revive():
	# Rescue brings a downed unit back up — ACTIVE again, at whatever HP the body has: a heal
	# taken while down is kept (#1002), and an untouched body is still the 1 HP it clung at. It
	# stays in its solo squad; rescue does NOT auto-rejoin the old one (per design). A drowning body
	# comes back the same way, at the health it never lost and unwounded (#1657). Both countdowns end.
	if not awaits_rescue():
		return
	lifecycle_state = LifecycleState.ACTIVE
	downed_turns_remaining = -1
	water_turns_remaining = -1
	_show_downed_sprite(false)
	downed_countdown_changed.emit(rescue_turns())

func enter_crisis():
	# The armed gambit fires (take_damage's CRISIS rung, #158): up at CRISIS_REVIVE_HP, surge primed
	# for next turn, no safety net for the rest of the battle. Called on a unit that never went DOWNED,
	# so the DOWNED reset is usually a no-op — kept because it makes this function total. A DROWNING
	# unit a blow sets this off in stays in the water on its clock (#1657): the gambit stands you up,
	# it does not swim you out.
	in_crisis = true
	if lifecycle_state == LifecycleState.DOWNED:
		lifecycle_state = LifecycleState.ACTIVE
		downed_turns_remaining = -1
		_show_downed_sprite(false)
	set_current_hp(Abilities.CRISIS_REVIVE_HP)
	crisis_surge_pending = true

func advance_crisis_surge():
	# Called at this unit's faction-turn start. Primed on ENTRY and applied on the NEXT turn start,
	# which keeps the Crisis-entry pass to "survives standing" only (will-and-death.md ripple
	# containment) — that timing is unchanged. EXPIRY is no longer this function's business: the
	# surge is a StatEffect with a duration, and tick_stat_effects retires it. The old +5/-5 pair
	# had to be balanced by hand and had already gone permanent once (#112).
	if not crisis_surge_pending:
		return
	crisis_surge_pending = false
	var mods: Dictionary[Stats.Stat, int] = {}
	for stat in Abilities.CRISIS_SURGE_STATS:
		mods[stat] = Abilities.CRISIS_SURGE
	apply_stat_effect(StatEffect.make(Abilities.CRISIS_SURGE_SOURCE, mods, Abilities.CRISIS_SURGE_TURNS))

# Attune to a vial, spending it out of inventory. Returns "" on success, or the refusal — the
# reason is asked first and the act is this same call's second half, so nothing can act on a
# judgement made a frame ago (Loadout.move's shape).
func use_vial(index: int) -> String:
	if index < 0 or index >= inventory.size():
		return "There is nothing in that slot."
	var vial := inventory[index] as VialData
	if vial == null:
		return "That is not a vial."
	var refusal := vial.use_block_reason(state)
	if refusal != "":
		return refusal
	attunement = vial
	inventory[index] = null   # burned: the item is gone, the charge is what remains
	return ""

# --- What this unit fires ---
# Each question is asked of the EQUIPPABLE, which answers for its own kind (EquippableData's
# attack-source surface). Unit used to fork on `as RuneData` / `as WeaponInstance` in every one
# of these; the kind-specific behaviour now lives with the kind, and an empty slot is the only
# case Unit still handles.

# active_attack (the player's live pick) always wins when set — reset at the start of
# MainActionMenu.begin_attack, so it's fresh for the unit's OWN declared aim. #30 B2/#72.
func get_fired_attack() -> AttackData:
	if active_attack != null:
		return active_attack
	if equipped_weapon == null:
		return null
	return equipped_weapon.default_attack(state)

# The full menu of attacks this unit could choose to fire — the pick-menu at attack entry.
func get_selectable_attacks() -> Array[AttackData]:
	if equipped_weapon == null:
		return []
	return equipped_weapon.selectable_attacks(state)

# One attack this unit could aim right now, and the carried equippable it fires from (#929).
class AimOption:
	var source: EquippableData
	var attack: AttackData

	func _init(p_source: EquippableData, p_attack: AttackData) -> void:
		source = p_source
		attack = p_attack

# Every attack this unit could aim right now, across everything it carries (#929, the F cycle): the
# source in hand first, in the ring's own order, then each other carried equippable in inventory order.
# Each is asked WITH IT IN HAND, so the equip door decides which sources count (armour and a rune nobody
# can channel contribute nothing) and the queue's own gate decides which attacks do -- one an empty
# magazine or a sprung spear cannot fire right now is left out. `watch` walks the watch view (#590).
# Handed the BOARD, a carving that would fizzle from where this unit will stand is left out as well
# (CellSubstances, the queue gate's own fizzle question); with none, presence is not asked. `bodies` is
# the gate's too (SquadManager.candidate_bodies, #1529): the neighbours as the queued orders leave them.
func aim_options(watch: bool, board: BoardContext = null, bodies: Dictionary = {}) -> Array[AimOption]:
	var origin := get_projected_destination()
	var options: Array[AimOption] = []
	for source: EquippableData in carried_equippables():
		with_weapon_in_hand(source, func() -> void:
			var attacks: Array[AttackData] = overwatch_attacks() if watch else get_selectable_attacks()
			for attack: AttackData in attacks:
				if AttackAction.fire_block_reason(self, attack) == "" \
						and CellSubstances.fizzle_reason(attack, origin, board, PlanResolver.state_of(self, bodies),
							bodies) == "":
					options.append(AimOption.new(source, attack)))
	return options

# Everything this unit carries that it could hold, each once: the one in hand first (even one equipped
# without an inventory slot, as fixtures do), then every other carried equippable in inventory order.
# Read by aim_options (#929) and the turn-start rev tick (#1357), so "what does it carry" has one answer.
func carried_equippables() -> Array[EquippableData]:
	var sources: Array[EquippableData] = []
	if equipped_weapon != null:
		sources.append(equipped_weapon)
	for item: Item in inventory:
		var carried := item as EquippableData
		if carried != null and carried != equipped_weapon:
			sources.append(carried)
	return sources

# Runs `work` with `source` in the weapon slot and puts the held one back after (#929): how a preview
# asks what another carried weapon would do without the unit ever being seen holding it -- a save or a
# report taken mid-aim records what was equipped, not what was being looked at. The swap goes through
# the body's equip gate (UnitState.equip, #157), NEVER set_equipped_weapon: that door settles, and a
# re-clamped HP is the one thing the restore cannot put back (#1587). Putting the held one back is a
# RESTORE of the exact prior state rather than an equip, so it is a plain write. SYNCHRONOUS only: an
# await inside `work` would leave the swap standing for every frame it spans. A null source, or the
# one already in hand, just runs `work`.
func with_weapon_in_hand(source: EquippableData, work: Callable) -> Variant:
	var held := equipped_weapon
	if source == null or source == held:
		return work.call()
	if not state.equip(source):
		return null
	var result: Variant = work.call()
	equipped_weapon = held
	return result

# The equipped WEAPON's non-main attacks — surfaced under the Weapon Action menu (2026-07-24).
# Empty for a rune or an empty slot. A rune's carvings are the OTHER side of this fork
# (choice_attacks -> the Transmutation category, #88), never Weapon Action and no longer
# a submenu hanging off Attack.
func get_weapon_secondary_attacks() -> Array[AttackData]:
	if equipped_weapon == null:
		return []
	return equipped_weapon.secondary_attacks(state)

# Which of this unit's attacks may be declared as a WATCH (#413) -- normally exactly one, since a
# weapon carries one Overwatch action rather than a menu of them (dev, 2026-08-26). ONE answer, two
# readers -- the kit-slice gate below and the menu's Overwatch rows -- so the slice can never offer
# a watch that picks nothing, or hide one the unit could take.
#
# Reads the equipped source's WATCH view, never the fireable one it used to filter (#590): the two
# are disjoint now, so filtering the fire list here would come back empty every time.
func overwatch_attacks() -> Array[AttackData]:
	if equipped_weapon == null:
		return []
	return equipped_weapon.watch_attacks(state)

# An attack picked by NAME, the way a recorded run and the Play API name one (#615). Each searches
# the view its verb fires from: a watch attack is never in the fire view (#590), so a watch looked
# up there misses. Null when nothing matches.
func fire_attack_named(attack_name: String) -> AttackData:
	return _attack_named(get_selectable_attacks(), attack_name)

func watch_attack_named(attack_name: String) -> AttackData:
	return _attack_named(overwatch_attacks(), attack_name)

static func _attack_named(attacks: Array[AttackData], attack_name: String) -> AttackData:
	if attack_name == "":
		return null
	for attack: AttackData in attacks:
		if attack != null and attack.display_name == attack_name:
			return attack
	return null

# Does the Weapon Action submenu have anything ACTIONABLE right now? A weapon self-ability (rev /
# reload), a fireable secondary attack, OR a watchable attack it could fire right now -- #413 made
# Overwatch a weapon action, so the slice has to open for it. Mere existence isn't enough -- a
# mace's Blowback that can't fire yet (0 charge) must not light up the button. Unfireable picks
# still LIST (disabled) inside the submenu once something else opens it. Runes never qualify (the
# ability queries fail the cast).
func has_weapon_actions() -> bool:
	# has_reload_verb rather than can_reload_weapon (#97): a rearm that is REFUSED still lists,
	# greyed with its reason, and a spitter with an empty tank and no matching vial has no other
	# actionable row — so gating the slice on "can it fire right now" hides the one line that
	# explains why. Rev and Burrow stay hidden-when-unavailable, a declared asymmetry.
	if can_rev_weapon() or has_reload_verb() or can_burrow_weapon():
		return true
	for atk in get_weapon_secondary_attacks():
		if is_attack_fireable(atk):
			return true
	for atk in overwatch_attacks():
		if is_attack_fireable(atk):
			return true
	return false

# --- The Transmutation submenu (#88) ---

func get_transmutation_choices() -> Array[AttackData]:
	if equipped_weapon == null:
		return []
	return equipped_weapon.choice_attacks(state)

# Does the category have anything ACTIONABLE right now? Exactly has_weapon_actions()'s rule and
# exactly its loop: a carving you can't pay for still LISTS (greyed) inside the submenu, but it
# must not light up the row on its own (#166 — get_transmutation_choices became the full
# catalogue). Any ONE channelable carving is enough — deliberately NOT "2 or more": with one
# carving this duplicates what Attack fires, and that's accepted, because the submenu is a READOUT
# as much as a picker. Dev call 2026-07-29.
func has_transmutations() -> bool:
	for atk in get_transmutation_choices():
		if is_attack_fireable(atk):
			return true
	return false

# What a COUNTER fires — deliberately separate from get_fired_attack(), because the two kinds
# diverge on whether the live pick counts: a rune counters with whatever it would currently fire
# (#30 quirk), a weapon ALWAYS counters with main (#72). The rule is the body's
# (UnitState.counter_attack); the live pick is this node's aim state, so it is handed in here.
func get_counter_attack() -> AttackData:
	return state.counter_attack(active_attack)

# This attack's shove and ally-splash as the EQUIPPED SOURCE reports them (#529). The body's rules
# (UnitState), forwarded for the callers that hold a Unit.
func get_attack_knockback(attack: AttackData) -> int:
	return state.attack_knockback(attack)

func attack_hits_allies(attack: AttackData) -> bool:
	return state.attack_hits_allies(attack)

# Whether this attack may be declared as a standing watch (#413).
func attack_can_overwatch(attack: AttackData) -> bool:
	return state.attack_can_overwatch(attack)

# Does this unit's CURRENT attack source permit a counter? Reads get_counter_attack(), never the
# live selection; the rule is UnitState.attack_source_can_counter. A counter that DOES land spends
# whatever its main consumes — AttackAction.execute()'s post-fire hook.
func attack_source_can_counter() -> bool:
	return state.attack_source_can_counter(active_attack)

# Why this unit can't fire this attack right now, in the equipped source's own words — "" when it
# can. The rule (ownership first, #1283, then the source's economy, #166) is UnitState's.
func attack_block_reason(attack: AttackData) -> String:
	return state.attack_block_reason(attack)

# What this attack does for this unit, for hover readouts. Same delegation, different question.
func attack_detail(attack: AttackData) -> String:
	if attack == null or equipped_weapon == null:
		return ""
	return equipped_weapon.attack_detail(state, attack)

# The live count this attack's menu row prints (#1045). Same delegation; null = nothing to print.
func attack_gauge(attack: AttackData) -> WeaponGauge:
	if attack == null or equipped_weapon == null:
		return null
	return equipped_weapon.attack_gauge(state, attack)

# Readiness seam (#73), widened to aura by #166 — DERIVED from the reason above (UnitState), so a
# greyed menu row and a refused order can never disagree about what is fireable. It makes the
# queue-time gate (AttackAction.actor_block_reason) refuse an unchannelable carving too, which is
# the correct reading of strict queueing.
func is_attack_fireable(attack: AttackData) -> bool:
	return state.is_attack_fireable(attack)

# Can this unit fire its ONE default attack right now? No longer the action ring's gate (#1409: the
# ATTACK expander opens on HAVING a main, and an unfireable one lists greyed); no production code
# asks it, only test fixtures and the readiness suites. Deliberately NOT get_fired_attack(): that
# returns a live active_attack, an aiming cursor left over from a previous aim (#102).
# A weapon with NO main attack (the #80 data-rot shape) fires nothing, so this answers false:
# is_attack_fireable(null) answers true (null isn't a WeaponAttackData), which is the right
# answer to "is this gated?" and the wrong one to "is there anything here?".
func can_fire_default_attack() -> bool:
	var atk := get_default_attack()
	return atk != null and is_attack_fireable(atk)

# What this unit swings if it just attacks -- a weapon's authored main, a rune's first channelable
# carving. A thin delegator to whatever is equipped, the same shape as get_weapon_secondary_attacks
# beside it; the action ring lists it by its own NAME since #467, so it needs a public reader.
func get_default_attack() -> AttackData:
	if equipped_weapon == null:
		return null
	return equipped_weapon.default_attack(state)

# --- The equipped thing's self-abilities ---
# Each is asked of the EQUIPPABLE, which answers for its own kind — same pattern as the attack
# surface above. These used to open with `get_equipped_weapon() as WeaponInstance` seven times
# over; the inert defaults now live on EquippableData, so an empty slot is the only case left
# for Unit to handle. Families override the real behaviour (Chainsword revs, Carbine and
# Springspear reload, Drill burrows).

# The reload trio passes SELF since #97 — the Chemical Spitter's rearm takes a vial out of this
# unit's inventory, so the weapon alone cannot answer whether it may happen. reload_block_reason is
# the rule and can_reload_weapon is derived from it, so a greyed verb and a refused order agree.
func reload_block_reason() -> String:
	if equipped_weapon == null:
		return "Nothing is equipped."
	return equipped_weapon.reload_block_reason(state)

func can_reload_weapon() -> bool:
	return equipped_weapon != null and equipped_weapon.can_reload(state)

func reload_weapon() -> void:
	if equipped_weapon != null:
		equipped_weapon.reload(state)

func reload_label() -> String:
	return equipped_weapon.reload_label() if equipped_weapon != null else "Reload"

# Does the equipped gear own a rearm verb at all? What OPENS the Weapon Action slice (#97), as
# against can_reload_weapon, which decides whether the row inside it is live.
func has_reload_verb() -> bool:
	return equipped_weapon != null and equipped_weapon.has_reload_verb()

func can_rev_weapon() -> bool:
	return equipped_weapon != null and equipped_weapon.can_rev()

func rev_weapon() -> void:
	if equipped_weapon != null:
		equipped_weapon.rev()

# Every CARRIED weapon's rev counts down, in hand or not (dev, 2026-10-21, #1357: "Tick every carried
# weapon unless otherwise specified"), so swapping a revved sword out cannot bank its timer.
func tick_carried_revs() -> void:
	for carried: EquippableData in carried_equippables():
		carried.tick_rev()

func can_burrow_weapon() -> bool:
	return equipped_weapon != null and equipped_weapon.can_burrow()

# --- Restoring battle state from a mid-battle save (#87) ---
# Replays the RESULT, never the EVENT: the normal entry points (_go_downed, apply_stat_effect)
# have side effects a restore must not repeat (squad ejection, countdown reseed).

func restore_lifecycle(lifecycle: LifecycleState, turns_remaining: int, water_turns: int) -> void:
	lifecycle_state = lifecycle
	downed_turns_remaining = turns_remaining
	water_turns_remaining = water_turns
	_show_downed_sprite(awaits_rescue_in(lifecycle))

func restore_stat_effects(effects: Array[StatEffect]) -> void:
	stat_effects.clear()
	for effect in effects:
		if effect != null:
			stat_effects.append(effect.duplicate(true))
	_settle_stat_change()
