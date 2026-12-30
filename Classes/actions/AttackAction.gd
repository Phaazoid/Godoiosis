extends BaseAction
class_name AttackAction

# A queued (or resolved) attack order — one instance per victim in an AoE volley (see
# create_volley), all sharing a `volley` array so a re-aim or a downed victim is derived, never
# stored twice. Carries the aim (origin/target_cell) and the chosen attack to fire (`fired_attack`
# — a carving or a specific WeaponAttackData, #72); PlanResolver fills in `resolved` each pass
# (R8) as the sole source of damage truth (Law #2 — the queue previews exactly what plays back).
# CounterAttackAction extends this for the reactive case.

var target: Unit
var resolved: ResolvedOutcome      # set by PlanResolver each pass (R8) — source of truth for damage
var attack_range: Array[Vector2i] = []
var origin_cell: Vector2i
var target_cell: Vector2i
# The cells the blast fired over, occupied or not -- stamped when the resolve builds the volley
# (create_volley), empty on an authored AIM. The tear-out stages exactly this (#754): every member
# shares ONE aim cell, so reading target_cell alone left a line's far victims and the ground under
# the beam on the board while the camera sat on the diorama.
var footprint: Array[Vector2i] = []
# The path the CURRENT took through that footprint (#887) -- one hop per conducting cell the arc
# reached, in the order the flood reached them. Empty on every attack that carries no SHOCK.
#
# STAMPED BESIDE THE FOOTPRINT, at the same three sites and for the same reason: the conductor set
# depends on the PASS's own wetness (a soak queued three orders earlier), which lives in the
# resolver's hypo and is gone by the time anything plays back. Re-deriving it at execution would
# read the live board and quietly disagree with the volley it is drawing (R3).
var arc_links: Array[Conduction.Link] = []
# The tiles the attack ITSELF struck, each once (Conduction.Sweep.struck): the footprint without the
# current, and for a single-target swing each path only as far as its victim. What its element lands
# on -- PlanResolver._resolve_cell_effects reads this and never re-asks Reach (#1057), since the
# victims that cut the paths are the pass's own answer and gone by the time anything re-asks.
# Stamped beside the footprint by every site that builds a volley; empty deposits nothing.
var struck_cells: Array[Vector2i] = []
# Where the attack's TILE EFFECT lands (#894, Conduction's Sweep.effect): the struck tiles, or its own
# effect shape's. Stamped with them and read the same way, never re-derived.
var effect_cells: Array[Vector2i] = []
var target_texture: Texture2D
var target_name := "Target"
var is_secondary_hit := false
# The stored aim this was derived from (resolve_plan); null on the aim itself and on counters.
# Read by the whiff clause and the queue row's tint.
var source_aim: AttackAction = null
var volley: Array[AttackAction] = []
# The attack chosen to fire — a carving or a WeaponAttackData. Null means NO attack (bare fists),
# not the weapon's main: since #102 that fallback is gone (#30, #72).
var fired_attack: AttackData = null
# The empowered form this hit fires was reached only through the caster's vial (#695 R4), stamped
# where the form was chosen (Materia.form_choice), so the damage step burns the vial without
# re-deciding which form fires.
var leans_on_vial := false
# Who this hit was AIMED at, when a Guard substituted its victim (#414). Null on every ordinary hit.
# `target` is always the unit that actually takes the payload — the resolver rewrote it — so this is
# an annotation for the readouts and the block lunge, never a second answer to "who is hit".
var blocked_for: Unit = null
# This hit is a triggered OVERWATCH shot (#413), not an authored attack. Annotation only — the shot
# resolves as an ordinary derived attack in every respect; what reads this is presentation (the
# queue hangs it on the crossing move's row) and the readouts.
var is_watch_shot := false
# Who ENTERED the watched cell to set this shot off (#413) — the crosser, not necessarily the
# victim: a triggered shot is the attack, full stop, so its splash reaches bystanders too. Read by
# the queue panel, which hangs every line of one shot on the crossing move's own row.
var triggered_by: Unit = null
# WHEN this shot fired, where triggered_by says WHO set it off (#567). The order that was playing at
# the moment of the entry — the walk being stepped, or the volley whose shove threw somebody — and
# how far into it. A walk's step is an index into its `path`; -1 means "after that order finishes",
# which is what a shove landing is. Stamped over the WHOLE cascade one entry sets off, so a pinball
# chain plays at the moment that started it rather than at three moments of its own.
#
# Playback's only question, and the one thing the resolve did not already record:
# MoveAction.resolved_stop_index answers where a walk STOPPED and exists only when the shot halted
# it, so a shot the crosser walks away from has its moment nowhere else.
var triggered_during: BaseAction = null
var triggered_at_step := -1

# THE PAYLOAD LINK (#1058): the hit that DROPPED this one, or null on every attack a unit fired. A
# payload keeps its thrower as its actor, so this is the only thing that tells the two apart -- and
# what it changes is what FIRING costs: no lunge, no readiness, no vial, no tank, and no liveness
# check, since a payload is already in flight. Its own blow lands and publishes its impact as any
# other does.
var dropped_by: AttackAction = null
# How many drops deep: 1 for a payload a fired attack dropped, 2 for that payload's own, and so on;
# 0 on anything that is not a payload. The queue indents by it and telemetry records it.
var payload_depth := 0
# PER HIT, off the sweep that built this volley (stamp_sweep): whether the attack itself struck this
# victim -- false for whoever only the current caught, who drops nothing (ruling 45) -- and which way
# it was going when it did, which a payload dropped on them turns to.
var direct := true
var hit_facing := Vector2i.ZERO
# ...and per TILE, the same direction at each of struck_cells, for a tile attack's payloads.
var struck_facings: Dictionary[Vector2i, Vector2i] = {}

# THE MOMENT THE BLOW LANDS (#887) -- the first per-attack event this game has ever published.
#
# Everything a presentation layer knew about a hit until now came from watching the CONSEQUENCE:
# UnitMirror polls HP and reports that a number fell, which is enough for a shake and blind to
# everything else -- what fired, which element, where it was aimed, whom else it caught. An effect
# that draws the attack itself needs the attack, and a cell-targeted shot into empty water has no
# HP anywhere to poll.
#
# EMITTED FROM THE PAYLOAD MOMENT, the lunge's PEAK (#480) rather than the top of execute(): the bolt
# has to arrive when the blow does, and a lunge is a wind-up. Lead volley member only -- one blast is
# one moment however many it hits, the same gate the readiness, vial and watch spends below use.
#
# OrderExecutor is the only subscriber (it re-publishes as volley_struck); nothing here knows what
# is drawn, and an unlistened emit is free.
signal impact(attack: AttackAction)

# ...and the blow sending its victim OVER THE EDGE (#1104): a removal, emitted before the slide so the
# victim's tethers break while the body is still on screen. Per VICTIM, where impact is per volley.
# OrderExecutor answers it, and sets tether_held when a tether broke.
signal going_over(attack: AttackAction)
# A tether that removal broke is holding the body up (#1104): it hangs over the hole for
# Pacing.VOID_HANG once it arrives, wile e coyote style, the tether snaps, and it falls
# Pacing.VOID_SNAP_HOLD later (#1171).
var tether_held := false
# When that tether snapped (Time.get_ticks_msec), stamped as the hang ENDS so a pause mid-hang holds
# the tether too. 0 until then. The held break reads it every frame.
var tether_snap_msec := 0

const ATTACK_ICON := preload("res://Art/Icons/ActionIcons/FightActionIcon.png")
const DOWN_ICON := preload("res://Art/Icons/StateIcons/Down.png")
const KILL_ICON := preload("res://Art/Icons/StateIcons/DedIcon.png")
const MAIM_ICON := preload("res://Art/Icons/StateIcons/DownMaim.png")
const SEVERED_ARM_ICON := preload("res://Art/Icons/StateIcons/SeveredArm.png")
const SEVERED_LEG_ICON := preload("res://Art/Icons/StateIcons/SeveredLeg.png")
const CRISIS_ICON := preload("res://Art/Icons/ActionIcons/CrisisIcon.png")

func init(attacker: Unit, origin: Vector2i, target_unit: Unit, target_location: Vector2i):
	actor = attacker
	target = target_unit
	target_cell = target_location
	origin_cell = origin
	action_type = BaseAction.ActionType.ATTACK

	if target_unit != null and is_instance_valid(target_unit):
		target_texture = target_unit.get_map_sprite_texture()
		target_name = target_unit.get_unit_name()
	else:
		target_name = "Tile %s" % target_location   # cell-targeted attack (#47)

# The game's playback. What it does to the BOARD is the six state steps below, which the headless Play
# API calls back to back (play_session._apply_attack, #46); what stays here is this host's alone -- the
# lunges, the impact, going_over, the slide and the hang and plummet, each between the steps exactly
# where it falls.
func execute():
	begin_execution()
	if not open_playback():
		finish_execution()
		return

	# A payload's thrower does not lunge at it (#1058): the throw was the lunge of the hit that
	# dropped it, and this one may be going off across the board. The lunge returns at its PEAK
	# (#480), so the blow below lands mid-swing while the return leg plays on. Its actor read stays in
	# this branch: a later member may play after its actor fell (#1569).
	if not is_secondary_hit and dropped_by == null:
		var direction = GridUtils.cardinal_direction_between(actor.get_projected_destination(), target_cell)
		await actor.visuals.play_attack_lunge(direction)

	# The block moment (#414), slice one: the bodyguard lunges toward the unit it is covering, the
	# same lunge an attack plays. The loud jump-in-front the design wants is ANIMATION and waits on
	# the battle zoom (#603, on #629's SpriteAnimator) -- no bespoke machinery ahead of it. Secondary volley members
	# skip it for the reason they skip the attacker's lunge: one gesture per blast. The payload lands at
	# THIS lunge's peak when there is one (#480).
	if blocked_for != null and not is_secondary_hit and is_instance_valid(blocked_for):
		var block_dir = GridUtils.cardinal_direction_between(target.get_projected_destination(), blocked_for.get_projected_destination())
		await target.visuals.play_attack_lunge(block_dir)

	# The blow lands HERE (#887), whatever it lands on. Above the target block rather than inside it,
	# because a CELL attack (target null, #47) is the case that makes the difference: an attack that
	# touches the MAP may legally be aimed at open ground -- every shock rune is one -- so a shock
	# into an empty river hits nobody, lights the whole river, and would publish nothing at all from
	# inside a clause guarded on having a victim.
	if not is_secondary_hit:
		impact.emit(self)

	# Pure playback of the resolved outcome (R3) — no recomputation. A cell attack (target
	# null) has no unit consequence; it still plays out and (later, #50) deposits terrain effects.
	if land():
		# Knockback (#84, animated by the #259 rework): the target SLIDES the resolver's own trail
		# to its landing, holding its facing (the mirror gates on movement.sliding). Awaited, so a
		# sequential later attack finds the body where the plan already said it lands.
		if resolved.removed:
			going_over.emit(self)
		if resolved.knockback_applied and is_instance_valid(target):
			target.movement.slide_along_path(resolved.knockback_path, resolved.knockback_landing_index)
			if target.movement.sliding:
				await target.movement.movement_finished
		# The removal (remove(), #259) lands after the fall, not during it. The plummet is pure
		# spectacle and this host's alone: the sprite falls a long way past the lip before it goes
		# (#431, dev: it used to vanish in mid-air). A body a tether is holding first HANGS over the
		# hole from its arrival and the tether snaps as the hang ends (#1104), then it stays up while
		# the snap plays (#1171): the plummet is what the camera rides, so falling on the snap took the
		# camera down before the break could be seen. Both beats are play-checks -- Pacing.beat spends
		# nothing headless, so no suite can see either length.
		if resolved.removed and is_instance_valid(target):
			if tether_held:
				await Pacing.beat(target, Pacing.VOID_HANG)
				tether_snap_msec = Time.get_ticks_msec()
				if is_instance_valid(target):
					await Pacing.beat(target, Pacing.VOID_SNAP_HOLD)
			if is_instance_valid(target):   # each await spans frames; the board can go in them
				await target.movement.plummet()
				remove()

	settle()
	finish_execution()

# --- The state steps (#46) ------------------------------------------------------------------------
#
# Everything an attack's playback does to the board, as synchronous methods both hosts call in this
# order: open_playback, land, remove, settle. execute() takes them between its awaits;
# play_session._apply_attack back to back, with a teleport to the landing where execute() slides --
# the one declared per-host difference.

# Is there anything to play? False, and nothing more to do, when there is not. Its three clauses are
# one method because their ORDER is the rule: the watch is spent between the two refusals.
func open_playback() -> bool:
	# The swinger must still be on the board to swing: asked of the LEAD alone, as the resolver asks
	# liveness (#1569). A later member or a payload reads its `skipped` stamp below. (target may be
	# null = a cell-targeted attack, #47.)
	var lead := not is_secondary_hit and dropped_by == null
	if lead and (actor == null or not is_instance_valid(actor) or actor.is_queued_for_deletion()):
		return false
	# The watch absorbs exactly one trigger, and THIS was it (#413). The ACTOR is the watcher, and
	# only the LIVE watch is touched here — the resolver spent its own per-pass copy (R2). Taken
	# above the refusal below and outside the target block, because a triggered shot that whiffs
	# or lands on an empty cell has still been taken; lead volley member only.
	if is_watch_shot and not is_secondary_hit:
		actor.spend_watch()
	# Not a skipped one, a swinger or counter-er the pass felled first (R7) or a fizzle: no lunge, no
	# damage, and nothing spent. A target this pass already KILLED is not a refusal (#1350): the resolve
	# stamped the swing `whiffed`, so it plays on -- the lunge, the impact and the spend -- and land()
	# keeps its hands off the body. The stamp decides, never whether the target is still on the board.
	return resolved == null or not resolved.skipped

# The blow lands on the target: false, and nothing done, for a cell attack (target null, #47), an
# unresolved one, or a whiff (#1350), none of which has a unit consequence. The freed-node test is a
# guard and decides nothing: a target gone without a whiff stamp is a resolve that missed a death,
# and settle() still spends what the preview said it would.
func land() -> bool:
	if target == null or resolved == null or resolved.whiffed:
		return false
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		return false
	# The Guard absorbs exactly one trigger, and THIS was it (#414). Spent before the payload
	# lands, so a shove into the void that frees the node below cannot skip it. Only the LIVE
	# ward is touched here — the resolver spent its own per-pass copy.
	if blocked_for != null:
		target.spend_guard()
	if fired_attack != null and fired_attack.heals:
		target.heal(resolved.heal_amount)
	else:
		target.take_damage(resolved.damage, resolved.non_blow())
	if resolved.drowned:
		target.go_under()   # the water, after the blow (#1657); a no-op on a body the blow killed
	if resolved.ashore:
		target.leave_water()   # ...or out of it, which the resolver decided (#1779)
		# Back up like a rescue: the turn is SPENT (RescueAction's rule). A drowner stands in a solo
		# squad. One that still has squadmates went under in this same pass, so the mark waits for
		# SquadManager.settle_downed, which ejects it first and never spends the squad it leaves.
		if target.is_active() and target.squad != null and not target.has_squad():
			target.squad.has_acted = true
	for s in resolved.states_removed:
		target.remove_element_state(s)
	for s in resolved.states_added:
		target.add_element_state(s, resolved.state_turns.get(s, 0), resolved.state_amounts.get(s, 0))
	return true

# A void shove (#259): the hit's own damage may be 0, so take_damage cannot carry the death --
# removal is its own door. die() frees the node and tears the squad down.
func remove() -> void:
	if resolved != null and resolved.removed and is_instance_valid(target):
		target.die()

# What the blow leaves once it has played out, hit or whiff: the watch it broke, then what firing cost.
func settle() -> void:
	# The watch broken by this blow (#810), the charge spend's shape: the resolver already decided
	# WHETHER this hit ended a standing watch -- here there is only the marking. MARKS, never lapses
	# (Unit.cancel_watch says why), and outside the is_secondary_hit gate the economies above use:
	# a volley that reaches two watchers breaks both, because each of them was hit.
	if resolved != null and resolved.cancels_watch and is_instance_valid(target):
		target.cancel_watch()
	# Readiness spend (#73): the ACT of firing consumes it, hit or whiff — lead volley member
	# only (mirrors the is_secondary_hit gate PlanResolver uses for cell-effect deposits).
	# Counters run through here too: they stamp main (#72), so a family whose MAIN spends — a
	# Carbine's magazine (#84) — pays for reactive fire, while Stab/Smash mains (consumes_readiness
	# false) stay no-ops. The matching "can I even counter on empty" gate is on
	# Unit.attack_source_can_counter().
	#
	# NO PAYLOAD SPENDS ANYTHING (#1058) -- not readiness here, nor the vial or the tank below. It was
	# never fired; the hit that dropped it was, and that hit already paid.
	if not is_secondary_hit and dropped_by == null and fired_attack is WeaponAttackData:
		var weapon := actor.get_equipped_weapon() as WeaponInstance
		if weapon != null:
			weapon.consume_readiness_for(fired_attack as WeaponAttackData)

	# Vial burn (#697), on readiness's own terms: same gate, same moment, hit or whiff. The
	# resolver already decided WHETHER this cast drew on the charge (it only records one when the
	# attunement changed the damage), so there is nothing to judge here -- only to spend.
	#
	# EXECUTION IS THE ONLY PLACE ANYTHING IS SPENT, which is the whole of why cancelling costs
	# nothing: re-aiming, displacing, undoing and clearing all leave the charge untouched, because
	# the plan never had it. Readiness needed no reservation for exactly this reason.
	if not is_secondary_hit and dropped_by == null and resolved != null and resolved.burned_vial != null:
		actor.attunement = null

	# Tank spend (#97), the same shape one economy over: the resolver already decided whether the
	# empowered form is what fired, threading the count across the pass so a counter and a watch
	# shot cannot both claim the last charge. Here there is only the spending.
	if not is_secondary_hit and dropped_by == null and resolved != null and resolved.charge_spent:
		var tank := actor.get_equipped_weapon() as WeaponInstance
		if tank != null:
			tank.spend_charge()

func get_action_icon() -> Texture2D:
	var lethal := lethality_icon(resolved)
	return lethal if lethal != null else ATTACK_ICON

# The icon a ROW of hits wears (#1247): a folded volley has many outcomes, so it shows the plain
# swords; a lone hit shows its own. The queue's volley header and the board's badge both ask this.
static func group_icon(lead: AttackAction, count: int) -> Texture2D:
	return ATTACK_ICON if count > 1 else lead.get_action_icon()

# Whether `other` belongs to the same queue row as `first` -- one VOLLEY (create_volley's shared
# array); a lone attack's volley is its own. Asked by the queue panel's fold and the board's marks.
static func same_volley(first: AttackAction, other: AttackAction) -> bool:
	if other == first:
		return true
	return not first.volley.is_empty() and is_same(other.volley, first.volley)

# Is this its volley's LAST member, after which the blast is over (#1498 ruling 3)? Every builder
# appends members in volley order and every list plays them in it, so the array's last is the last to
# play; a lone attack closes its own.
func closes_volley() -> bool:
	return volley.is_empty() or volley[-1] == self

func resolved_outcome() -> ResolvedOutcome:
	return resolved

# A derived row shows its AIM's validity: the panel's ATTACK rows are the resolver's copies, whose
# own is_valid is always the default true, so a refused aim could never render red. Overridden on the
# PREDICATE since #685, so the row's border and its icon tint read one answer rather than two.
func is_refused() -> bool:
	if source_aim != null:
		return source_aim.is_refused()
	return super()

# An attack says "will not happen" through its OUTCOME, where a tail verb says it through the stamp
# (#1005): `skipped` is where R7 has always written this, and the volley members carry it
# individually because resolve_attack_group marks the whole group.
func is_inert() -> bool:
	return (resolved != null and resolved.skipped) or super()

# Static since #419: a derived row that is NOT an attack shows the same rung triple, and two
# spellings would let the queue disagree with itself about what a down looks like. The limb (#1174)
# rides the same slot: a down that takes one wears the maim, a standing hit that takes one wears the
# severed limb, and a Crisis entry keeps the Crisis icon -- the limb it also takes goes unshown, a
# declared residual (one slot, and a second badge is a look decision).
static func lethality_icon(outcome: ResolvedOutcome) -> Texture2D:
	if outcome != null:
		var severs := outcome.severed_limb != -1
		match outcome.lethality:
			ResolvedOutcome.Lethality.NONE:
				if severs:
					return _severed_icon(outcome.severed_limb)
			ResolvedOutcome.Lethality.DOWNED:
				return MAIM_ICON if severs else DOWN_ICON
			ResolvedOutcome.Lethality.KILLED:
				return KILL_ICON
			ResolvedOutcome.Lethality.CRISIS:
				return CRISIS_ICON
	return null

static func _severed_icon(slot: int) -> Texture2D:
	var kind := UnitInstance.limb_kind_for_slot(slot as UnitInstance.LimbSlot)
	return SEVERED_LEG_ICON if kind == WeaponData.LimbKind.LEG else SEVERED_ARM_ICON

func get_target_texture() -> Texture2D:
	if target != null and is_instance_valid(target) and not target.is_queued_for_deletion():
		return target.get_map_sprite_texture()

	return target_texture  #OR UNIT SPRITE IF ATTACKING SOMEONE I GUESS

# A watch shot is DERIVED (#592): the resolver makes it from a standing watch, nobody queued it, and
# it is not in action_queue at all -- so it cannot be sequenced. BaseAction answers yes by default,
# and an ordinary derived attack row IS draggable (it maps back to the aim the player authored,
# via source_aim); a watch shot has no such aim, which is what makes this its own answer.
func is_reorderable() -> bool:
	return not is_watch_shot

func actor_block_reason() -> String:
	return AttackAction.fire_block_reason(actor, fired_attack)

# Verb lock (will-and-death.md limb model) + the source's own gate: ownership first (#1283), then
# readiness (#73) — an unfireable pick (a sprung Spring, or Stab too if the family locks the whole
# weapon) can't be queued even bypassing the menu (Law #3; the menu merely hides/disables what this
# refuses). Shared with OverwatchAction, and re-asked of every stored one by SquadPlanValidator.
static func fire_block_reason(shooter: Unit, attack: AttackData) -> String:
	var locked := shooter.wield_block_reason()
	if locked != "":
		return locked
	return shooter.attack_block_reason(attack)

func get_description() -> String:
	# A blocked hit names BOTH ends: the row would otherwise read as an attack on a unit that was
	# never aimed at, and the whole point of Guard is that the player can see it coming (#414).
	if blocked_for != null and is_instance_valid(blocked_for):
		return "%s -> %s (guarding %s)" % [actor.get_unit_name(), get_target_name(), blocked_for.get_unit_name()]
	return "%s -> %s" % [actor.get_unit_name(), get_target_name()]

# The victim. Null for a #47 cell attack, and the base's actor fallback is what covers that:
# a swing at open ground is framed on the swinger.
func aimed_at() -> Unit:
	return target

func get_target_name() -> String:
	if target != null and is_instance_valid(target) and not target.is_queued_for_deletion():
		return target.get_unit_name()

	return target_name

static func create(attacker: Unit, origin: Vector2i, target: Unit, target_cell: Vector2i) -> AttackAction:
	var action := AttackAction.new()
	action.init(attacker, origin, target, target_cell)
	return action

# Declare-time factory (Law #2): stamps the actor's current pick so player and AI declare
# sites can't diverge -- the rune-fists bug (#78) was exactly a forgotten stamp. Bare create()
# stays for derived actions, where the resolver COPIES the stored aim's stamp instead.
static func declare(attacker: Unit, origin: Vector2i, aim_cell: Vector2i) -> AttackAction:
	var action := AttackAction.create(attacker, origin, null, aim_cell)
	action.fired_attack = attacker.get_fired_attack()
	return action

static func create_volley(attacker: Unit, origin: Vector2i, aim_cell: Vector2i, victims: Array[Unit], fired_attack: AttackData, footprint: Array[Vector2i], arc_links: Array[Conduction.Link] = []) -> Array[AttackAction]:
	var volley_actions: Array[AttackAction] = []

	for victim in victims:
		var attack := AttackAction.create(attacker, origin, victim, aim_cell)
		attack.fired_attack = fired_attack
		attack.footprint = footprint
		# The current's own tree rides with the ground it crossed -- every member, exactly as the
		# footprint does. Only the lead publishes an impact, so only the lead's copy is ever drawn;
		# stamping all of them keeps one rule about what a volley member carries instead of two.
		attack.arc_links = arc_links
		attack.is_secondary_hit = not volley_actions.is_empty()
		volley_actions.append(attack)

	for attack in volley_actions:
		attack.volley = volley_actions

	return volley_actions

# What the sweep that built this volley answered about its tiles and its hits (#1058): the tiles the
# attack struck and which way it was going at each, then per member whether the attack struck that
# victim itself and from which side. Members line up with the sweep's victims one for one, since
# create_volley and create_counter_volley make them from that list in order; a victimless cell
# attack takes the tile half alone. Every site that builds a volley calls this, so a new site cannot
# stamp the tiles and forget the hits.
static func stamp_sweep(group: Array, reach: Conduction.Sweep) -> void:
	for i in group.size():
		var member: AttackAction = group[i]
		member.struck_cells = reach.struck
		member.effect_cells = reach.effect
		member.struck_facings = reach.struck_facings
		if member.target != null and i < reach.victims.size() and reach.victims[i] == member.target:
			member.direct = reach.direct[i]
			member.hit_facing = reach.hit_facings[i]

# The hit a payload chain began with (#1058): dropped_by walked back to depth 0, or this hit itself
# when it is not a payload. Two payloads came from the same fired attack when their roots share one
# volley -- dropped_by alone is too fine, since two paths onto one unit drop two sibling payloads
# whose immediate parents differ.
func payload_root() -> AttackAction:
	var root: AttackAction = self
	while root.dropped_by != null:
		root = root.dropped_by
	return root

func get_outcome_summary() -> String:
	if resolved == null or target == null:   # cell attack (#47) — no unit outcome to summarize
		return ""

	# A fizzle (Deep Alchemy Phase 2) is skipped too, and says why in the resolver's own word.
	if resolved.fizzled:
		return PlanResolver.FIZZLED_POPUP
	# R7 liveness (#1005): the actor was felled before this swing. Said rather than shown as a
	# damage number the pass will never deal — the row stays, so it has to stop claiming an outcome.
	# PLACEHOLDER WORDING, for the dev to replace: player-facing prose is his.
	if resolved.skipped:
		return "(down)"

	var parts: Array[String] = []

	# A heal reports its own shape and stops -- lethality/popups/states are damage-only.
	if fired_attack != null and fired_attack.heals:
		parts.append("+%d" % resolved.heal_amount)
		parts.append("(%d->%d)" % [resolved.hp_before, resolved.target_hp_after])
		if resolved.elevation_delta != 0:
			parts.append(_slope_token())
		return "   ".join(parts)

	parts.append("-%d" % resolved.damage)
	# HP context: "before -> after". A CRISIS row breaks the subtraction arithmetic (the
	# target stands back up at revive HP), so it gets its own honest form.
	if resolved.lethality == ResolvedOutcome.Lethality.CRISIS:
		parts.append("(CRISIS -> up at %d, surged)" % resolved.target_hp_after)
	else:
		parts.append("(%d->%d)" % [resolved.hp_before, resolved.target_hp_after])

	match resolved.lethality:
		ResolvedOutcome.Lethality.DOWNED:
			parts.append("DOWNS")
		ResolvedOutcome.Lethality.KILLED:
			parts.append("KILLS")
	if resolved.severed_limb != -1:
		parts.append("MAIMS")
	if resolved.brace_bonus > 0:
		parts.append("+%d brace" % resolved.brace_bonus)
	for p in resolved.popups:
		parts.append(p)
	for s in resolved.states_added:
		parts.append("+%s" % Elemental.State.keys()[s])
	for s in resolved.states_removed:
		parts.append("-%s" % Elemental.State.keys()[s])
	if resolved.elevation_delta != 0:
		parts.append(_slope_token())
	return "   ".join(parts)

# get_outcome_summary's readout of ResolvedOutcome.elevation_delta (#258): the target sat above or
# below the attacker when this hit was previewed. Wording only -- no rule reads the delta yet.
func _slope_token() -> String:
	return "uphill" if resolved.elevation_delta > 0 else "downhill"
