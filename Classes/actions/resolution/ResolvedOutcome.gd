extends RefCounted
class_name ResolvedOutcome

# One action's resolved consequences — the single source of truth for its damage (R8).
# Every stage annotates this same object: base damage -> elemental -> the lethality rung and limb.

var base_damage: int = 0
var damage: int = 0                              # final, post-elemental
var heal_amount: int = 0                          # the heal's whole size, UNCAPPED (0 for a damage attack); hp_restored() is what landed
var states_added: Array[Elemental.State] = []
var states_removed: Array[Elemental.State] = []
# Authored duration overrides for states_added entries (max across fired reactions). Absent = the
# state's default clock (Elemental.default_turns); only meaningful for paired states.
var state_turns: Dictionary[Elemental.State, int] = {}
# How strong each state in states_added is, for one with a number of its own (#113): what the body holds
# once it lands, so a weaker recast over a stronger one says the stronger. Absent = the state's own.
# It travels wherever state_turns does.
var state_amounts: Dictionary[Elemental.State, int] = {}
var popups: Array[String] = []
# The reactions that FIRED this hit, whole (#685 — was `reaction_icons: Array[Texture2D]`). The queue
# row wants two facts per reaction — its authored word and the element that triggered it — and the
# reaction already holds both, so recording the icon alone made them unrecoverable. The chip is text;
# nothing reads the icon (#1443). Producer no longer skips an icon-less reaction: half the authored
# catalog has a popup and no art, and under that guard those said nothing at all.
var fired_reactions: Array[ElementalReaction] = []
# The elements that actually REACHED the target — post-insulation, so an absorbed hit records none
# (#685). Recorded rather than derived: `PlanResolver.source_elements` answers the
# pre-insulation question, so the queue row's element rail would otherwise claim a fire hit that the
# target shrugged off. Empty on a heal, which short-circuits above the elemental stage.
var elements: Array[Elemental.Element] = []
var target_hp_after: int = 0                     # threaded hypothetical HP after this hit (R4)
var knockback_applied: bool = false               # #84: this hit shoved the target (Kinetic Mace Blowback)
var knockback_from: Vector2i = Vector2i.ZERO       # the cell it stood on when this hit's shove was judged
var knockback_to: Vector2i = Vector2i.ZERO         # the cell it lands in — previewed and applied verbatim (Law #2)
# Every cell of the shove, start included — the flight plus any landing tumble (#259). The TRAIL's
# one source: a tumble down a sideways ramp bends the path once, so the endpoints above cannot
# describe it (from/to stay authoritative for the projection and execute's set_cell).
var knockback_path: Array[Vector2i] = []
# Where horizontal FLIGHT ends, as an index into knockback_path: the cell any vertical drop (or
# void removal) happens on; cells after it are the landing tumble. The resolver's own split — the
# shove animation and the 3D trail read it here rather than re-deriving (Law #2).
var knockback_landing_index: int = 0
# Tiles of this hit's shove the target's weight band absorbed (#120). Non-zero whether the shove was
# shortened or stopped outright; a fully held one draws no trail, and held_in_place() marks it instead.
var knockback_held: int = 0
# Tiles the board's wind added to this hit's shove, negative when it took them (#1660): with the wind or
# against it. Set even when the wind cut the shove to nothing, so the row can say why it never moved.
var knockback_wind: int = 0
# The brace bonus actually subtracted from this hit (#414) — non-zero only when a Guard substituted
# and the attack did not pierce DEF. Already folded into the mitigation; recorded so a readout can
# name it without re-deriving (Law #2's spirit applied to a readout). Its one reader is
# AttackAction.get_outcome_summary, which no live surface calls.
# The vial this hit BURNED (#697), or null. Set by the resolver only when the caster's attunement
# actually changed the damage -- standing on a matching source pays instead, and then nothing is
# spent. Recorded rather than re-derived so the queue row can name it and execute() can spend it
# from the same answer (brace_bonus's reason, one stage over).
var burned_vial: VialData = null
# What the board's air added to this carving's base (#1324): substance id -> steps, non-zero only.
# Already in base_damage; recorded so a readout can name it (Atmosphere.steps_for).
var air_steps: Dictionary[String, int] = {}
# The elements a SOURCE ON THE GROUND gave this hit its +1 for (#1319 slice 5), at the cell the pass
# cast from: TransmutationData.plus_one_elements of Materia.empowered_at. Already in base_damage;
# recorded so the damage hover can name it. An element only a burned vial supplied is not here -- the
# vial is burned_vial's to name.
var empowered_by: Array[Elemental.Element] = []
# This hit SPENT a supercharge out of the weapon's tank (#97). burned_vial's twin one economy over:
# the resolver stamps it when the empowered form is what actually fired, and both execution twins
# and the queue row read THIS rather than re-asking the live tank -- which is what stops a counter
# and a watch shot in one pass from each claiming the same charge.
var charge_spent: bool = false
# This hit broke the target's standing watch (#810). Stamped by the resolver on the FIRST hit that
# actually flips an armed watch, the charge_spent shape -- a second blow on the same watcher in one
# pass leaves it false, so nothing downstream double-reports an ending that happened once.
var cancels_watch: bool = false
var brace_bonus: int = 0
# The kind this hit DELIVERED and the DEF subtracted from it (#424), stamped in the same breath as
# the mitigation so the queue row can say "DEF 6 vs slash" or "plate does not cover fire" without a
# second derivation. `kind` is the composed answer (mods included); NONE for a heal or utility hit.
var kind: AttackData.Kind = AttackData.Kind.NONE
var mitigation: int = 0
# The piece the target wore when this hit's DEF was judged (#1480 stage 5): the pass's copy's, so a
# piece an earlier hit stripped is not named. Null for a heal, or a target wearing nothing.
var worn_armor: ArmorData = null
var fall_damage: int = 0    # the drop's own component (#259), already folded into `damage` above
var fall_levels: int = 0    # how far the unit actually FELL (#259 follow-up): the flight drop plus
							# any tumble-then-plummet. The distance fall_damage is derived from and
							# the "Fell N!" popup names -- a rules fact, not a render one. The 3D
							# drop pointer deliberately does NOT read it (#431): it measures the
							# trail's own surfaces, which is the only form that can see the SECOND
							# drop a plummet adds.
# The target SHRUGGED OFF at least one element this hit (#685 follow-up). The last of the four
# world-consequence facts to be recorded rather than left as a string: fall_levels, drowned and
# `removed` were already here, so the queue row could read three of them and had to parse the fourth
# back out of `popups`. This file's own rule -- record it when nothing downstream can tell afterwards
# -- applies exactly: `elements` holds what SURVIVED, so an insulated hit and a non-elemental swing
# both arrive with it empty and only this tells them apart.
var insulated: bool = false
# The target takes no damage of this hit's KIND (#113, Aqua Ring against a slash), so the blow dealt none
# and DEF was never asked. `mitigation` alone reads 0 either way.
var kind_immune: bool = false
# Into water this unit cannot stand in (#116): this hit's shove landed there, or (a SinkAction's
# outcome) the floor left it. Since #1657 the water is not damage and not a rung -- it puts a standing
# body into DROWNING and starts the water's countdown on any body (LethalityRules.go_under), after
# whatever the blow did. Recorded because nothing else can tell afterwards: the rung reads only the
# blow. Never set beside `removed` — a VOID landing returns before the water is asked.
var drowned: bool = false
# OUT of the water without a rescue (#1779): a body in the water's grip that this hit's shove landed
# somewhere it does not drown. Its countdown ends, a drowning unit gets back up and a downed one stays
# down (LethalityRules.leave_water), after whatever the blow did. Decided once, in the resolver;
# execution and the readouts read it. Never beside `drowned`, `removed` or a KILLED rung.
var ashore: bool = false
# Shoved into a VOID (#259) — gone outright, the #116 kill doctrine. lethality reads KILLED so
# every reader (AI removal tiers, the KILL icon, lifecycle_for → DEAD) lights up; this flag exists
# because execution needs its own door — a 0-damage take_damage cannot kill an ACTIVE unit, so
# both executors call Unit.die() on it. Preview-side it also suppresses the landing ghost and the
# projected-knockback publish (nothing stands in a hole, and nothing there may be pickable).
var removed: bool = false
# The units that leave a squad of two or more BECAUSE of this blow (#367): the victim going down, a
# successor unable to hold someone, a shove out of range. Stamped after the pass resolves, by
# SplitForecast in SquadManager.resolve_plan; a death is never counted -- it is not a split, and its
# tether plays a look of its own (#1104). The queue's "Split" chip reads it, and the pass-end settle
# must agree with it (Law #2).
var splits: Array[Unit] = []
# ...and the member -> leader LINKS this blow ends or begins (#367 part 2B), stamped beside `splits`
# by the same walk: a leader's leaving ends every member's link and begins the survivors' links to
# its successor. What the tether presenter plays at the blow, and where the zoom lifts the far end.
var relinks: Array[Relink] = []
# Both ends are recorded because a unit can be shoved MORE THAN ONCE in a plan (#105): the second
# hit starts where the first one left it, not at its live board cell. The preview used to
# reconstruct the start from `target.movement.cell`, which is a second answer to a question this
# outcome already holds — and which produced a two-tile "direction" the arrow atlas can't name.

# Predicted lifecycle result for this hit's TARGET (R8's "lifecycle result"). Mirrors
# Unit.take_damage + _go_downed so the queue previews down/kill/Crisis (Law #2). Not persisted --
# telemetry writes the NAME -- so a retired rung is deleted, never tombstoned (MAIMED, #1174).
enum Lethality { NONE, DOWNED, KILLED, CRISIS }
var lethality: Lethality = Lethality.NONE

# The limb slot this hit TAKES (#1174), or -1. Beside the rung rather than a rung of its own, because
# a standing hit can take one too: LethalityRules.severs decides it, the resolver takes the slot off
# its copy of the body (UnitState.lose_next_limb), and execution takes the same slot by the same rotation.
var severed_limb: int = -1

# The worn gear this hit takes OFF its target (#1659), each with the gate's own refusal: a lost limb's
# aura tax drying a rune, its STR or DEX dropping the body under armour's gate, a paired state's shift.
# Read off the resolver's copy of the body before and after the hit (UnitState.worn_gear), so it is the
# wear gate's judgement, never a second rule; execution strips the same pieces by the same doors.
# Parallel arrays, one entry per piece. A twinned WeaponInstance here is the pass's copy: read its name.
var gear_lost: Array[EquippableData] = []
var gear_lost_reasons: Array[String] = []

# The i-th lost piece in words, the gate's refusal after it: the one spelling the matchup pill, the row's
# hover and the Play API's lines all print.
func gear_lost_line(i: int) -> String:
	var name := gear_lost[i].shown_name()
	var reason := gear_lost_reasons[i]
	return "%s comes off" % name if reason == "" else "%s comes off: %s" % [name, reason]

# How much of `damage` is NOT a blow (#1174), so can never take a limb: all of it when the void took
# the unit (a removal is a kill, and a kill takes nothing). One answer for the resolver and both
# execution twins -- execution re-asks the ladder, which cannot see a removal. The water deals nothing
# since #1657, so it has no share here.
func non_blow() -> int:
	return damage if removed else 0

# Which lifecycle this hit or sinking LEAVES its target in, from `current`: the rung's, then the
# water's, in (#1657) or out (#1779). The one answer for a reader holding only the outcome --
# lifecycle_for reads the rung alone and cannot see the water, which names no rung.
func lifecycle_after(current := Unit.LifecycleState.ACTIVE) -> Unit.LifecycleState:
	var after := LethalityRules.lifecycle_for(lethality, current)
	if drowned and after == Unit.LifecycleState.ACTIVE:
		return Unit.LifecycleState.DROWNING
	if ashore and after == Unit.LifecycleState.DROWNING:
		return Unit.LifecycleState.ACTIVE
	return after

# The HP a heal actually gave back (#46): heal_amount is the heal's whole size, and the max-HP cap ate
# the rest, so a readout of what happened reads this. The field stays uncapped for its other readers.
func hp_restored() -> int:
	return maxi(0, target_hp_after - hp_before)

# What a preview SHOWS this hit leaving its target at: the threaded number through the one display
# clamp. ONE spelling for every surface that prints it -- the queue row's arrow, the AI's intent and the
# board's health bar under an END OF TURN row (#1428) -- so no two of them can disagree about a row.
func displayed_hp_after() -> int:
	return LethalityRules.displayed_hp(target_hp_after, LethalityRules.lifecycle_for(lethality))

# The target's weight held this hit's whole shove, so it stays on knockback_from (#1186). The board
# marks that cell; a shove held only in part already draws its shorter trail.
func held_in_place() -> bool:
	return knockback_held > 0 and not knockback_applied

# R7: the pass felled this action's actor before its turn to act came round. A no-op at execution
# on both twins, and dropped from the BeatSheet so the camera never frames it. What it does to the
# QUEUE is the SECTION's call, not this flag's (#1005): a derived counter row is dropped outright,
# while an AUTHORED attack keeps its row and dims it, because the player gave that order and a row
# vanishing mid-plan is worse than a row saying it will not land.
var skipped: bool = false

# The carving FIZZLED: a verb's argument was not present where the caster stood in the pass
# (CellSubstances, Deep Alchemy Phase 2). Always beside `skipped`, which is what every reader of
# "will not happen" already reads -- this only says WHY, for the queue's badge, the Play API and the
# validator's red ("Fizzles where they'll be standing"). Nothing lands: no damage, no reaction, no deposit, no payload.
#
# THE REASON IS THE STORE (#1319 slice 4): the sentence CellSubstances.fizzle_reason gave the resolver,
# kept so the queue's chip, the validator's red and the Play API say what the ring said. `fizzled` is a
# read of it, so there is never a fizzle with no reason or a reason on a cast that landed.
var fizzle_reason := ""
var fizzled: bool:
	get:
		return fizzle_reason != ""

# The swing WHIFFED (#1350, dev 2026-10-21: "It should whiff and still spend"): an earlier hit in the
# same pass already took the target off the board, so this one lands on nobody. NOT `skipped`, which
# says the order does not happen and spends nothing -- a whiff was fired, so the lunge plays and what
# firing costs is paid, off the burned_vial and charge_spent stamps beside it. Nothing else is set:
# no damage, state, shove or rung, and it reads no HP. Execution reads this rather than asking the
# live board whether the target is still there.
var whiffed: bool = false

# The Iron Will cap actually BIT on this hit (#524): incoming damage exceeded the cap and was
# clamped, so the target is standing because of the ability rather than in spite of the hit. A
# RECORDED decision like lethality, not a derivation — by the time anything plays back, `damage`
# is already the clamped number and the fact is unrecoverable. #410's held-breath beat reads it.
var iron_will_held: bool = false

var hp_before: int = 0   # target's HP going into this hit; recorded by the resolver, not derived

# Does this outcome carry an HP READING at all? True for everything that evaluates a subject's health
# -- an attack, a heal, a tile's end-of-turn burn -- INCLUDING when the number does not move, since a
# fully mitigated hit reading 20->20 is the queue saying it did nothing.
#
# False only for an order that changed a STATE and never touched HP (#884: a walk through water
# soaks the mover). Defaults TRUE because every outcome that existed before that one did read HP, so
# the new kind opts out rather than every old kind opting in.
var reads_hp: bool = true

# Target height minus attacker height at resolve time (#258) — the wire a future height-damage rule
# attaches to; nothing reads it in v1 beyond get_outcome_summary's uphill/downhill token, which no
# live surface calls. FROZEN like
# fired_attack: stamped from origin_cell + the threaded hypo position, never re-derived later, since
# a shove earlier in the pass can change the target's level (Law #2). 0 with no board.
var elevation_delta: int = 0


# One link a blow changes (#367 part 2B). `cause` is the SquadManager.LeaveCause that ended it -- the
# member's own if the member left, else its leader's -- and -1 on a link that begins. The cells are
# where the two stand at that blow.
class Relink:
	var member: Unit
	var leader: Unit
	var ends: bool
	var cause: int = -1
	var member_cell: Vector2i
	var leader_cell: Vector2i
