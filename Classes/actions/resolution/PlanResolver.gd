extends Object
class_name PlanResolver

const INSULATED_POPUP := "Insulated!"
const KIND_IMMUNE_POPUP := "Immune!"   # the blow's KIND, not its element (#113)
# The other three world-event words, promoted off inline literals (#685 follow-up) so the queue row's
# BADGE can carry the same event without a second spelling of its wording. These stay the dramatic
# form: they are what floats over the unit and what a bug report prints, where there is room.
const FELL_POPUP := "Fell %d!"
const DROWNING_POPUP := "Drowning!"
const ASHORE_POPUP := "Ashore!"   # shoved out of the water it was in (#1779)
const VOID_POPUP := "Into the void!"
const HELD_POPUP := "Held %d!"   # #120: tiles of a shove the target's weight absorbed
const FIZZLED_POPUP := "Fizzled!"   # a carving whose argument was not present (CellSubstances)
const WHIFFED_POPUP := "Whiffed!"   # a swing at a target this pass already killed (#1350)

# The one place consequences are derived (docs/design/resolution-pipeline.md, R1-R8).
# ONE pure pass over the ordered plan — attacks, then counters (R7) — threading each unit's
# position and a copy of its whole body forward (R4, _Hypo). Per hit: base damage -> elemental ->
# the rung and the limb -> the states. Writes one ResolvedOutcome per action (R8). Reads a
# snapshot, mutates no live state, contains no RNG (R2).

static func resolve(plan: ResolvedPlan, reactions: Array[ElementalReaction] = ReactionCatalog.get_all(), board: BoardContext = null, terrain_reactions: Array[TerrainReaction] = []) -> void:
	# plan.hypo (Unit -> _Hypo) is shared across both phases so counter liveness sees the attacks,
	# and lives on the plan so end-of-pass state stays readable after the pass (#124). The board wears the
	# plan's own tiles for the pass, as SquadManager's pass does (#1498).
	var worn := plan.lend_tiles(board)
	resolve_attacks(plan, plan.hypo, reactions, board, terrain_reactions)
	resolve_counters(plan, plan.hypo, reactions, board, terrain_reactions)
	plan.return_tiles(board, worn)

# Phase 1: the ordered attacks. Split out so SquadManager.resolve_plan can reflect knockback shoves
# into projected positions BEFORE deriving counters (#84 approach B) — a counter is judged from
# where a shoved unit LANDS, not where it stood.
static func resolve_attacks(plan: ResolvedPlan, hypo: Dictionary, reactions: Array[ElementalReaction], board: BoardContext, terrain_reactions: Array[TerrainReaction]) -> void:
	resolve_attack_group(plan.attacks, plan, hypo, reactions, board, terrain_reactions)

# One volley (or a lone cell attack), resolved against the SHARED hypo and appending its cell
# effects to the plan. Split out of resolve_attacks 2026-07-28 (#105) so SquadManager can interleave
# resolution with volley EXPANSION: a shove only becomes a projected position once its own attack
# has resolved, so expanding every volley up front put all victim-gathering strictly before all
# shoves — and no aim could ever see one.
static func resolve_attack_group(group: Array[AttackAction], plan: ResolvedPlan, hypo: Dictionary, reactions: Array[ElementalReaction], board: BoardContext, terrain_reactions: Array[TerrainReaction]) -> void:
	# R7 liveness (#1005): a felled actor's volley is EXPANDED and then marked skipped -- never
	# left underived. The whiff clause (SquadPlanValidator._plan_found_a_target) looks for a
	# derived attack carrying a target, so an unexpanded aim reddens the plan; a human would be
	# left with a row they can only delete, and an AI squad hits execute_orders' concede branch
	# and gives up its WHOLE turn over one member the pass knocked down mid-walk.
	#
	# ABOVE _apply_guards, or a bodyguard spends its one ward absorbing a blow that never lands --
	# and above the cell-effect append below, or a skipped fireball still sets the ground alight.
	# One volley shares one actor, so this is asked once for the group.
	#
	# NOT ASKED OF A PAYLOAD (#1058): it is already in flight, so a thrower the same pass fells after
	# the throw still has it go off -- scaled off them as they stood, like any hit already landing.
	if not group.is_empty() and group[0].dropped_by == null and not actor_is_live(group[0].actor, hypo):
		for atk in group:
			var no_op := ResolvedOutcome.new()
			no_op.skipped = true
			atk.resolved = no_op
		return
	# A carving that FIZZLES where the caster stands in the pass is the same no-op, expanded and then
	# marked for the same two reasons (the whiff clause, the concede branch) -- and asked here, above the
	# guards and the deposits, for the same reasons too. Below liveness: a felled caster is down, not
	# fizzled. Not asked of a payload, which is already in flight.
	var fizzle := "" if group.is_empty() or group[0].dropped_by != null else _fizzle_reason(group[0], board, hypo)
	if fizzle != "":
		for atk in group:
			atk.resolved = _fizzled_outcome(fizzle)
		return
	_apply_guards(group, plan, hypo)
	for atk in group:
		_resolve_member(atk, plan, reactions, hypo, board, terrain_reactions)
		settle_landing(atk, plan, hypo, board)   # the volley's tiles, once its last member has resolved

# One member of a volley, an attack's or a counter's: its hit, then the volley's cell effects at its
# lead, then the gas the hit released. The release goes AFTER the lead's air half (#1622): a dispersal
# takes the gas STANDING on a struck tile, never what the volley's own hits give off -- the order one
# cell effect already folds its own clear and its own gas in.
static func _resolve_member(action: AttackAction, plan: ResolvedPlan, reactions: Array[ElementalReaction],
		hypo: Dictionary, board: BoardContext, terrain_reactions: Array[TerrainReaction]) -> void:
	var released := _resolve_one(action, plan, reactions, hypo, board)
	if board != null and not action.is_secondary_hit:
		for cell_effect in _resolve_cell_effects(action, board, terrain_reactions, hypo):
			plan.deposit(cell_effect)
	for effect in released:
		plan.deposit(effect)

# Phase 2: counters, threaded off the SAME hypo so a counter-er downed by an attack this pass can't counter (R7).
#
# Each counter volley's PAYLOADS (#1058) resolve right behind it and join this list right behind it:
# here rather than in `attacks`, so a counter's payload draws no counter of its own (ruling 32's C4
# ledger reads `attacks`), and in place, so playback and the queue follow with no list of their own.
# The list is REBUILT from the derived counters alone, which keeps a second resolve of one plan from
# dropping every payload twice.
static func resolve_counters(plan: ResolvedPlan, hypo: Dictionary, reactions: Array[ElementalReaction], board: BoardContext, terrain_reactions: Array[TerrainReaction]) -> void:
	var derived: Array[CounterAttackAction] = []
	for ctr in plan.counters:
		if ctr.dropped_by == null:
			derived.append(ctr)
	var ordered: Array[CounterAttackAction] = []
	# A counter volley is judged ONCE, at its lead, as resolve_attack_group judges an attack's (#1569,
	# #1622): one blast is one moment, so a member's own hit -- the counter-er felled by its own blast,
	# the neighbour lending its water shoved off -- cannot stop the rest. plan.counters is FLAT, lead
	# first, and a hand-built member is its own lead.
	var down := false
	var fizzle := ""
	for i in derived.size():
		var ctr := derived[i]
		if not ctr.is_secondary_hit:
			down = not _counter_actor_live(ctr, hypo)
			fizzle = "" if down else _fizzle_reason(ctr, board, hypo)
		if down:
			var no_op := ResolvedOutcome.new()
			no_op.skipped = true
			ctr.resolved = no_op                    # counter-er is down/dead this pass -> no counter
		elif fizzle != "":
			ctr.resolved = _fizzled_outcome(fizzle)   # its carving has nothing to work with there
		else:
			# A counter is an attack with a volley like any other, so it gets the same one-blast-one-
			# moment read. plan.counters is FLAT (create_counter_volley's members are appended in
			# order), so the volley's lead member is where its snapshot is taken. BELOW liveness and
			# the fizzle, as in resolve_attack_group (#1570): a counter that never lands spends no ward.
			if not ctr.is_secondary_hit:
				_apply_guards(_volley_of(ctr), plan, hypo)
			_resolve_member(ctr, plan, reactions, hypo, board, terrain_reactions)
		settle_landing(ctr, plan, hypo, board)
		ordered.append(ctr)
		if ctr.closes_volley():
			for dropped in drop_payloads(_volley_of(ctr), plan, hypo, reactions, board, terrain_reactions):
				ordered.append(dropped as CounterAttackAction)
	plan.counters = ordered


# The whole volley a member belongs to. A hand-built member (test fixtures) has none, and is its own.
static func _volley_of(member: AttackAction) -> Array[AttackAction]:
	var volley: Array[AttackAction] = []
	if member.volley.is_empty():
		volley.append(member)
	else:
		volley.assign(member.volley)
	return volley

# --- The END OF TURN forecast (#419) --------------------------------------------------------
#
# What the tile each unit ENDS the pass on will do to it when the faction's turn ends. Runs LAST,
# after attacks, counters, cell effects and the side-channel tail, because that is when the burn
# happens — so it reads what the whole pass leaves behind.
#
# Who it speaks for is _end_of_turn_subjects, below: the acting faction alone, since the end-of-turn
# pass burns nobody else — an enemy shoved into fire correctly grows no row here, that happens at the
# end of THEIR turn. The cell is the THREADED one (#1349): the halt, every shove (a counter's and a
# watch shot's included, which the projection never publishes) and the rescue haul all land in it. The
# states are the pass's planned tiles (#1498), so this pass's own deposits count — your own fireball
# igniting a squadmate's cell is a burn the queue has to show. The gas the same way (#508): dousing a
# squadmate's fire steams them, and the soak reads the states the pass leaves them holding.
# What one unit's rows are, and their order, is TileHitAction.end_of_turn, which TurnBoundary.tile_hits
# calls too: a scald before the burn, and the burn predicted on the HP the scald leaves (#1331).
static func resolve_tile_hits(plan: ResolvedPlan, squad: Squad, hypo: Dictionary, board: BoardContext) -> void:
	if board == null or squad == null:
		return
	plan.end_of_turn_subjects = _end_of_turn_subjects(plan, squad, hypo, board)
	var landed := plan.ground(board)
	for unit in plan.end_of_turn_subjects:
		var body := state_of(unit, hypo)
		if plan.rescued_by.has(unit):
			# The rescue that claimed it (ResolvedPlan.rescued_by, #1567) stands it ACTIVE, and the tail
			# runs after everything the hypo threads — without this the forecast reads a DOWNED unit
			# and predicts KILLED. The HP is
			# whatever the body holds: the hypo already threads the cling (LethalityRules.hp_after),
			# so the floor this used to carry was a third spelling of it (#1002). Stood up on a
			# scratch copy, so the forecast cannot write the pass.
			body = body.copy()
			body.lifecycle_state = Unit.LifecycleState.ACTIVE
		if body.lifecycle_state == Unit.LifecycleState.DEAD:
			continue
		var destination := projected_position(unit, hypo)
		plan.tile_hits.append_array(TileHitAction.end_of_turn(body, landed.gas_at(destination), board.weather,
				landed.tile_states_at(destination)))


# Who the END OF TURN forecast speaks for (#1353, dev 2026-10-21): the squad's members, then every other
# unit of its faction THIS plan reaches -- one the pass touches (hits, shoves, soaks or hauls: anyone it
# threads) or one standing where it deposits. The burn takes the whole faction (TurnBoundary.tile_hits),
# so another squad's unit, acted or not, or a downed ally lying in its own solo squad would otherwise
# burn for this plan with no row anywhere. One already standing in old fire is not this plan's doing
# and gets no row from it. Members first, in member order; the rest in board order. A body this plan
# RESCUES is reached too (#1428): an ordinary rescue threads nothing, so without it the body read as
# untouched and the board's health bar asked the live board, where it is still down and dies.
static func _end_of_turn_subjects(plan: ResolvedPlan, squad: Squad, hypo: Dictionary,
		board: BoardContext) -> Array[Unit]:
	var subjects: Array[Unit] = []
	for member in squad.get_members():
		if member != null and is_instance_valid(member):
			subjects.append(member)
	if subjects.is_empty():
		return subjects
	var faction := subjects[0].get_faction()   # a squad is one faction (formation_block_reason)
	var deposited: Dictionary[Vector2i, bool] = {}
	for effect in plan.cell_effects:
		deposited[effect.cell] = true
	for unit: Unit in board.units:
		if not is_instance_valid(unit) or unit.get_faction() != faction or subjects.has(unit):
			continue
		if hypo.has(unit) or plan.rescued_by.has(unit) or deposited.has(projected_position(unit, hypo)):
			subjects.append(unit)
	return subjects


# --- Guard substitution (#414, docs/design/standing-reactions.md) ---------------------------
#
# ONE BLAST, ONE MOMENT: this runs once per volley, BEFORE any member resolves, so standing-reaction
# liveness (spent + lifecycle + range) is read at the volley's start and the outcome can never hinge
# on gather order — the order the player neither authors nor sees. Between volleys the answer moves
# freely: a shove earlier in the pass has already threaded new positions into the hypo.
#
# The substitution itself is a VICTIM REWRITE on the DERIVED action (resolve_plan expands every
# stored aim fresh each pass, #15), which is what makes "the entire payload, from the blocker's own
# cell" fall out with no second copy of anything: mitigation, elemental immunity, Iron Will, the
# knockback direction and landing, the elevation stamp, the lethality rung, execution's playback and
# the queue row all just run with a different victim. The player's stored aim is untouched.
static func _apply_guards(group: Array[AttackAction], plan: ResolvedPlan, hypo: Dictionary) -> void:
	if plan.guards.is_empty():
		return
	for action in group:
		# A substituted hit is never Guard-bait — no chains (ON HOLD, not buried: the doc leaves
		# the door open for a wanted tank conga). Walking the group once already guarantees it;
		# this says so out loud.
		if action.blocked_for != null:
			continue
		var guard := _guard_for(action, plan, hypo)
		if guard == null:
			continue
		action.blocked_for = action.target
		action.target = guard.blocker
		guard.spent = true              # a COPY (ResolvedPlan.guards); the live ward is spent by execution

# The Guard that catches this hit, or null. Order is arm order, so stacked Guards absorb
# earliest-first with no precedence rule of its own.
static func _guard_for(action: AttackAction, plan: ResolvedPlan, hypo: Dictionary) -> GuardWard:
	var victim := action.target
	if victim == null or not is_instance_valid(victim):
		return null                     # a cell-targeted attack (#47) has nobody to guard
	if projected_lifecycle(victim, hypo) == Unit.LifecycleState.DEAD:
		return null                     # nor a body this pass already killed: the blow whiffs (#1350)
	var attack := action.fired_attack
	if attack != null and (attack.heals or attack.deals_no_damage or attack.pierces_guard):
		return null                     # heals and pure utility pass through; pierce is the authored counter
	for guard in plan.guards:
		if guard.spent or not guard.is_intact() or guard.ward != victim:
			continue
		# A Guard cannot shield someone from its OWN swing. Only reachable through an AoE counter
		# (a unit gets one main action, so it can never both Guard and attack in one turn), and
		# absorbing your own attack for someone is incoherent rather than funny.
		if guard.blocker == action.actor:
			continue
		if projected_lifecycle(guard.blocker, hypo) != Unit.LifecycleState.ACTIVE:
			continue
		if not guard.pair_in_range(projected_position(guard.blocker, hypo), projected_position(victim, hypo)):
			continue
		return guard
	return null

# --- Overwatch (#413, docs/design/standing-reactions.md) ------------------------------------
#
# WATCHES LISTEN TO ENTRIES. Everything below is one rule applied twice: a unit is now standing on a
# cell it was not standing on a moment ago, and the first live watch covering that cell fires. The
# two moments an entry happens are a step of a queued walk (resolve_move, below) and the landing of
# a shove (SquadManager.resolve_plan, after each volley) — which is what makes the shove combo and
# the watch-to-watch chain the SAME mechanism rather than two features.
#
# The shot is a DERIVED AttackAction resolved through resolve_attack_group, #414's lesson applied
# again: DEF mitigation, elemental immunity, Iron Will, the knockback landing, the elevation stamp,
# the lethality rung, the queue row and execution's playback all inherit with no second copy of
# anything. It lives in plan.watch_shots rather than plan.attacks so "a derived attack is never
# counter-bait" holds structurally — calculate_reactions_for_squad reads plan.attacks.

# A mover has not moved YET (#412). _hypo_for seeds a unit at its projected DESTINATION, which is
# the right answer everywhere except inside the move phase itself: until a walk is resolved, the unit
# is standing where it started, and everything that reads a threaded position during the walk has to
# see that. Called for every queued mover before ANY of them walks, so the ordering is real rather
# than an artifact of which mover happened to be looked at first.
static func seed_at_origin(mover: Unit, hypo: Dictionary) -> void:
	_hypo_for(mover, hypo).position = mover.movement.cell


# A rescue's haul (#116), threaded (#1349): the side channel drags the body onto the bank, so whatever
# the pass resolves after it -- the END OF TURN forecast above all -- meets the body
# there, as execution does (RESCUE plays before OVERWATCH). SquadManager publishes the same cell for the
# board, and only for a haul it has judged legal.
static func thread_haul(body: Unit, cell: Vector2i, hypo: Dictionary) -> void:
	_hypo_for(body, hypo).position = cell


# One queued MOVE, walked in the order it sits in the queue (#412). The walk is this pass's clock
# for anything that happens DURING movement; a watch trigger is its first customer.
#
# The mover's threaded position IS the walk: it is written cell by cell, so a shot fired mid-path
# gathers its victims with the crosser at the crossing cell and every LATER mover still at its
# origin. That ordering is the whole point of the ticket — which of your units crosses first is a
# row you dragged.
static func resolve_move(action: MoveAction, plan: ResolvedPlan, hypo: Dictionary,
		reactions: Array[ElementalReaction], board: BoardContext, terrain_reactions: Array[TerrainReaction]) -> void:
	var mover := action.actor
	if mover == null or not is_instance_valid(mover):
		return
	action.resolved_stop_index = -1   # a re-resolve must not inherit last pass's halt
	action.resolved = null            # ...nor last pass's soaking, if the walk has left the water
	action.resolved_soak_step = -1    # ...nor where it happened
	action.states_at_end = []         # ...nor what its end refreshed or spent
	action.resolved_displaced = false # ...nor that a shove followed it (stamped again after the attacks, #1349)
	var walk := action.path
	# A hold crosses nothing and a one-cell path never leaves its origin: no entry either way.
	if action.is_hold_position or walk.size() < 2:
		_hypo_for(mover, hypo).position = mover.movement.cell
		return

	# R7 liveness (#1005): a body does not walk. Without this the loop below takes its first step
	# before the post-step lifecycle check halts it, so a unit felled earlier in the move phase --
	# by a squadmate's crossing setting off a watch that splashes it -- slid one cell. Stamped as a
	# halt at index 0 rather than returned bare: walked_path() slices to the index, so 0 is "stays
	# on path[0]", and get_destination()/Unit.projected_cell then read the halt the way they read
	# any other, with no new concept for the preview or for either execution twin to learn.
	if not actor_is_live(mover, hypo):
		action.resolved_stop_index = 0
		_hypo_for(mover, hypo).position = mover.movement.cell
		return

	# path[0] is where the mover already stands. A watch never fires on a unit ALREADY in its
	# footprint -- the trigger is ENTRY and only entry (#1654, which repealed #1003's arm-time
	# trigger) -- so the walk starts at the first cell it actually enters.
	# The threaded position is left wherever the loop leaves it: the mover's own step when nothing
	# fired, and the shot's landing cell when one shoved them.
	var passed: Array[Elemental.State] = []   # the held states whose source this walk went by (#113)
	for i in range(1, walk.size()):
		_hypo_for(mover, hypo).position = walk[i]
		for held in Materia.states_kept_at(state_of(mover, hypo), walk[i], board):
			if not passed.has(held):
				passed.append(held)
		# Wading soaks you (#884), and it happens BEFORE the step's watch shots fire: you are in the
		# river by the time anything can shoot you standing in it, so a shock shot that catches a
		# crosser mid-ford electrocutes them. The walk is already this pass's clock, which is what
		# makes ONE cell-by-cell loop answer both.
		if board != null and RulesService.wets_in(walk[i], state_of(mover, hypo), board):
			_soak(mover, hypo, action, i)
		# Water the pass melted catches the walker (#1498 ruling 5): a valid path holds no cell that
		# drowns its walker on the live ground, so this is ice a walk shot melted. It goes under here,
		# after the soaking (so the sinking adds no second WET) and before the step's shots, and walks
		# no further, Crisis or not.
		var drowned := board != null and not _still_under(mover, plan, hypo) \
				and RulesService.drowns_in(walk[i], state_of(mover, hypo), board)
		if drowned:
			_go_under(SinkAction.make(state_of(mover, hypo), walk[i], action, false), plan, hypo)
		# ...and THIS step is the moment the shot plays back at (#567): the walk halts here, the
		# shot fires, the walk resumes. The moment is stamped where the shots are made because
		# nothing downstream can recover it — a crosser who walks on leaves no trace of the step.
		fire_watch_entries([mover], plan, hypo, reactions, board, terrain_reactions, action, i)
		# A crosser the shot DOWNS stops where it was hit — lifecycle, not a new rule. So does one
		# the shot THREW: you cannot resume a path you were knocked off (the doc's "involuntary
		# displacement ends a move").
		if drowned or projected_lifecycle(mover, hypo) != Unit.LifecycleState.ACTIVE \
				or projected_position(mover, hypo) != walk[i]:
			# Stamped even when the halt lands on the last cell: it is what tells the projection
			# that this mover did NOT walk out from under a shove (Unit.projected_cell).
			action.resolved_stop_index = i
			break
	_end_walk(mover, hypo, action, passed)


# What a real walk's END does to the states its mover holds (#113), however far it got: one it passed a
# source of goes back to a full clock, and one a walk spends is gone. Judged on the body as the walk left
# it, so armour a shot broke on the way is not brought back. Stamped as _soak stamps, and named in
# states_at_end, because playback lands these as the walk ends and a soaking where it happened.
static func _end_walk(mover: Unit, hypo: Dictionary, action: MoveAction, passed: Array[Elemental.State]) -> void:
	var body := _hypo_for(mover, hypo).state
	if body.lifecycle_state == Unit.LifecycleState.DEAD:
		return
	for s in body.states_spent_by_a_walk():
		body.remove_element_state(s)
		_walk_outcome(action).states_removed.append(s)
		action.states_at_end.append(s)
	for s in passed:
		var effect := body.effect_of(s)
		if effect == null or effect.turns_remaining >= Elemental.default_turns(s):
			continue   # gone, or nothing to put back: the row says what CHANGED
		var outcome := _walk_outcome(action)
		if not outcome.states_added.has(s):
			outcome.states_added.append(s)
		if effect.amount != 0:
			outcome.state_amounts[s] = effect.amount
		body.add_element_state(s, 0, effect.amount)
		action.states_at_end.append(s)


# The walk's own outcome, made on the first thing the walk does to its mover.
static func _walk_outcome(action: MoveAction) -> ResolvedOutcome:
	if action.resolved == null:
		action.resolved = ResolvedOutcome.new()
		action.resolved.reads_hp = false   # a walk hits nobody; the row must not print an HP arrow
	return action.resolved


# Soak the mover: threaded so a SHOCK hit later in this same pass sees it (E4, the whole of the
# water-then-shock combo), and STAMPED on the order so execution applies it and the queue row shows
# the chip. Both halves are required -- the hypo alone never reaches the board, the stamp alone never
# reaches the preview. The step is stamped too, so playback can soak the mover where this did (#46).
#
# Idempotent, and that is the row's rule rather than an optimisation: a four-cell ford is one
# soaking, and a mover who was ALREADY wet grows no chip at all, because the row says what CHANGED.
# A Chilled mover is never soaked (#1092).
static func _soak(mover: Unit, hypo: Dictionary, action: MoveAction, step: int) -> void:
	var held := state_of(mover, hypo).element_states
	if held.has(Elemental.State.WET) or Elemental.is_blocked(held, Elemental.State.WET):
		return
	_hypo_for(mover, hypo).state.add_element_state(Elemental.State.WET)
	_walk_outcome(action).states_added.append(Elemental.State.WET)
	action.resolved_soak_step = step


# Every watch these entrants trigger, plus every watch the resulting shots' shoves trigger in turn.
# Watch-to-watch pinball is legal and deterministic (the doc): a shot's knockback throwing someone
# into a second watch is an entry like any other. Bounded — each watch absorbs exactly one trigger,
# so the cascade cannot outlive the list.
#
# `during`/`at_step` are the PLAYBACK moment (#567), required rather than defaulted so a third
# entry point has to answer "when does this play" instead of inheriting somebody else's answer.
# The whole cascade wears the moment the FIRST entry happened at: a shove that throws a bystander
# into a second watch is one beat with the shot that threw them, not a beat of its own.
static func fire_watch_entries(entrants: Array, plan: ResolvedPlan, hypo: Dictionary,
		reactions: Array[ElementalReaction], board: BoardContext, terrain_reactions: Array[TerrainReaction],
		during: BaseAction, at_step: int) -> void:
	if plan.watches.is_empty() or board == null:
		return
	var pending: Array = entrants.duplicate()
	while not pending.is_empty():
		var entrant: Unit = pending.pop_front()
		if entrant == null or not is_instance_valid(entrant):
			continue
		var watch := _watch_triggered_by(entrant, plan, hypo)
		if watch == null:
			continue
		pending.append_array(_fire_one_watch(watch, entrant, plan, hypo, reactions, board,
				terrain_reactions, during, at_step))


# One watch firing on one entrant: spend it, derive the volley, stamp the playback moment, resolve.
# Returns whoever the shot MOVED — they have entered wherever they landed, including the crosser —
# which is the cascade's own input and the only thing the caller needs back.
static func _fire_one_watch(watch: Watch, entrant: Unit, plan: ResolvedPlan, hypo: Dictionary,
		reactions: Array[ElementalReaction], board: BoardContext, terrain_reactions: Array[TerrainReaction],
		during: BaseAction, at_step: int) -> Array[Unit]:
	watch.spent = true
	var before := _positions_snapshot(board, hypo)
	var group := _derive_watch_shot(watch, entrant, board, hypo)
	for shot in group:
		shot.triggered_during = during
		shot.triggered_at_step = at_step
	plan.watch_shots.append_array(group)
	resolve_attack_group(group, plan, hypo, reactions, board, terrain_reactions)
	# ...and what the shot DROPS (#1058), right behind it in the same list and at the same moment --
	# drop_payloads carries the moment over -- so it plays behind the shot and draws no counter. Before
	# `moved` is read, so a payload's shove is an entry like the shot's own.
	plan.watch_shots.append_array(drop_payloads(group, plan, hypo, reactions, board, terrain_reactions))
	var moved: Array[Unit] = []
	for unit: Unit in board.units:
		if not is_instance_valid(unit):
			continue
		if before.get(unit, projected_position(unit, hypo)) != projected_position(unit, hypo):
			moved.append(unit)
	return moved


# The watch that fires on this entrant, or null. Arm order, so an older watch shoots first — the
# same precedence rule stacked Guards use, and for the same reason.
static func _watch_triggered_by(entrant: Unit, plan: ResolvedPlan, hypo: Dictionary) -> Watch:
	for watch in plan.watches:
		if _watch_fires_on(watch, entrant, hypo):
			return watch
	return null


# THE trigger predicate, and the one spelling of it: would THIS watch fire on THIS unit, against
# this pass's threaded positions? Split out of _watch_triggered_by by #1003 (whose arm-time door, the
# second caller, #1654 removed) -- the five clauses asked of one NAMED watch, Watch.is_armed()'s
# shape, one question up.
static func _watch_fires_on(watch: Watch, entrant: Unit, hypo: Dictionary) -> bool:
	if entrant == null or not is_instance_valid(entrant):
		return false
	return watch_fires_at(watch, entrant, projected_position(entrant, hypo), hypo)


# The same five clauses, asked of a CELL the entrant would stand in rather than the one the pass has
# it in. Public because two readers ask it ahead of any resolve (#1220): the safe route, which must
# avoid exactly the watches a walk would spend, and the AI's hazard destinations. One predicate, so
# the arrow and the resolver cannot disagree about which cells a watch makes dangerous.
static func watch_fires_at(watch: Watch, entrant: Unit, cell: Vector2i, hypo: Dictionary) -> bool:
	if watch == null or entrant == null or not is_instance_valid(entrant):
		return false
	# A downed body does not trip a watch (the doc's accepted cut: you cannot spend a watch by
	# throwing a corpse through it), and neither does the watcher's own side.
	if projected_lifecycle(entrant, hypo) != Unit.LifecycleState.ACTIVE:
		return false
	if not watch.armed_for(state_of(watch.watcher, hypo)) or not watch.covers(cell):
		return false
	if not Team.is_enemy(watch.watcher.get_faction(), entrant.get_faction()):
		return false
	if projected_lifecycle(watch.watcher, hypo) != Unit.LifecycleState.ACTIVE:
		return false
	# The ANCHOR rule: the footprint is geometry aimed from one cell, so a watcher shoved off it
	# mid-pass has no watch left. Threaded, not live — the shove may be this very pass's.
	return watch.is_anchored(projected_position(watch.watcher, hypo))



# The watcher was hit, so the watch is off (#810). Marks the PASS'S COPY and stamps the outcome so
# execution can mark the live one -- the charge_spent shape, one economy over.
#
# FIRST FLIP ONLY. A second blow on the same watcher in one pass finds the copy already cancelled
# and stamps nothing, so no two rows report an ending that happened once. That is why the stamp
# reads the flip rather than the state.
static func _break_watch_on(target: Unit, plan: ResolvedPlan, outcome: ResolvedOutcome, hypo: Dictionary) -> void:
	if target == null or plan == null:
		return
	for watch in plan.watches:
		if watch.watcher != target or not watch.armed_for(state_of(target, hypo)):
			continue
		watch.cancelled = true
		if outcome != null:
			outcome.cancels_watch = true
		return


# The shot itself, as an ordinary volley fired from the anchor cell. EVERY WATCH SHOT IS SINGLE-TARGET
# (#1040, dev 2026-09-18: "only hit the first enemy they encounter, ever"): the watch's FROZEN paths
# are walked through Conduction.sweep_paths against THREADED positions, so a bystander who has not
# moved yet is where they started, each path stops at its first valid target, and the current is
# seeded only from what the shot struck. RulesService.is_attack_victim is asked the identical
# question an aim's gather asks -- this is that gather with a different answer to who stands where.
#
# The sweep works on copies, so the armed watch is left alone -- re-arming it over the current would
# let the arc grow the watched cells with every trigger. Its tile effect lands where the watch froze it
# (#894), never re-placed, since the sweep walks paths and an effect shape is not one.
#
# IT PASSES OVER A DOWNED BODY (#1654, dev 2026-12-27), either side's: _standing_unit_at tells the walk
# nobody is there. The skip belongs to STOPPING AT THE FIRST HIT, not to Overwatch: what the shot drops
# (drop_payloads) and the current it starts (Conduction.caught) gather for themselves and still catch
# bodies, and a watch that ever hit a true area would have to catch them too (dev, 2026-12-28). An
# ordinary aim never asks this, so a body still stops an ordinary single-target attack.
#
# It fires the form the watch chose when it ARMED (#695 R6, Watch.fires), whatever the ground is now.
static func _derive_watch_shot(watch: Watch, entrant: Unit, board: BoardContext, hypo: Dictionary) -> Array[AttackAction]:
	var paths := watch.paths()
	var firing := watch.fires()
	var arrival := Reach.travel_facings(watch.anchor_cell, watch.aim_cell, firing, Conduction._tiles_of(paths))
	var reach := Conduction.sweep_paths(watch.watcher, firing, paths, board, hypo,
			PlanResolver._standing_unit_at.bind(board, hypo), arrival)
	if firing.lays_effect_apart():
		reach.effect = watch.effect_cells.duplicate()
	var group: Array[AttackAction] = []
	if reach.victims.is_empty():
		# #47's rule: a shot with nobody left standing in the footprint still resolves as a cell attack.
		# Only reachable through a chain that shoved the crosser out before this watch fired.
		var cell_shot := AttackAction.create(watch.watcher, watch.anchor_cell, null, watch.aim_cell)
		cell_shot.fired_attack = firing
		cell_shot.footprint = reach.cells
		cell_shot.arc_links = reach.links
		group.append(cell_shot)
	else:
		group = AttackAction.create_volley(watch.watcher, watch.anchor_cell, watch.aim_cell, reach.victims, firing, reach.cells, reach.links)
	AttackAction.stamp_sweep(group, reach)
	for shot in group:
		shot.is_watch_shot = true
		shot.triggered_by = entrant
		shot.leans_on_vial = watch.leans_on_vial
	return group


# Who stands on `cell` against THIS pass's threaded positions -- THE occupancy read inside a pass: the
# one a watch shot's gather is handed (Conduction.sweep_paths, #1057), and the body a shove's flight and
# tumble stop short of (#1500). First unit wins, like every other cell-first lookup. An
# empty hypo reads the projection (Unit.projected_unit_at's answer), so a caller ahead of any resolve
# asks the same question.
static func unit_threaded_at(cell: Vector2i, board: BoardContext, hypo: Dictionary) -> Unit:
	for unit: Unit in board.units:
		if is_instance_valid(unit) and projected_position(unit, hypo) == cell:
			return unit
	return null


# unit_threaded_at for a watch shot's own walk: whoever still STANDS on `cell` this far into the pass,
# never a body (projected_lifecycle, so one felled earlier in the same pass counts). See _derive_watch_shot.
static func _standing_unit_at(cell: Vector2i, board: BoardContext, hypo: Dictionary) -> Unit:
	for unit: Unit in board.units:
		if is_instance_valid(unit) and projected_position(unit, hypo) == cell \
				and projected_lifecycle(unit, hypo) == Unit.LifecycleState.ACTIVE:
			return unit
	return null


# --- Payloads (#1058, docs/design/weapons.md -> Payloads) -----------------------------------------
#
# THE ONE DERIVATION of what a resolved volley DROPS: another authored attack, fired from where each
# hit landed, resolved in full with the thrower still the actor. Called at the three sites that fire
# an attack -- aims, counters, watch shots -- each of which puts the result in its parent's OWN list,
# so which list a payload is in answers counter-bait, playback order and the queue with no new list.
#
# LEVEL BY LEVEL down the fired attack's payload_chain(), breadth-first: every level-1 payload the
# volley dropped, in the order it struck them, then every level-2 payload those dropped, and so on.
# Each one is resolved before the next is derived, since a payload goes off where its victim LANDED
# and a payload is what might have thrown them there. Returns every dropped action, resolved, in
# that order.
static func drop_payloads(group: Array, plan: ResolvedPlan, hypo: Dictionary,
		reactions: Array[ElementalReaction], board: BoardContext,
		terrain_reactions: Array[TerrainReaction]) -> Array[AttackAction]:
	var dropped: Array[AttackAction] = []
	if group.is_empty():
		return dropped
	var root: AttackAction = group[0]
	if root.fired_attack == null:
		return dropped
	var carriers: Array[Array] = [group]
	for payload in root.fired_attack.payload_chain():
		var next_level: Array[Array] = []
		for carrier in carriers:
			for drop in _drops_of(carrier, hypo):
				var volley := _payload_volley(drop, payload, board, hypo)
				resolve_attack_group(volley, plan, hypo, reactions, board, terrain_reactions)
				dropped.append_array(volley)
				next_level.append(volley)
		carriers = next_level
	return dropped


# WHERE one resolved volley's payloads go off and which way each faces: {cell, facing, parent}.
#
# A TILE attack (hits_map, so unit/tile too) drops one per tile it STRUCK, anyone there or not, and a
# victim's tile never gets a second (ruling 31). A UNIT attack drops one per unit it hit ITSELF -- a
# miss drops nothing and the current's catch drops nothing (ruling 45) -- at the tile they LANDED on,
# after this pass's shoves (ruling 43): the threaded position, read after the volley resolved. Two
# paths reaching one unit are two hits and drop two (ruling 7).
#
# A volley that never happened (its thrower felled first, R7) drops nothing either.
static func _drops_of(group: Array, hypo: Dictionary) -> Array[Dictionary]:
	var drops: Array[Dictionary] = []
	var lead: AttackAction = group[0]
	if lead.resolved != null and lead.resolved.skipped:
		return drops
	var carrier := lead.fired_attack
	if carrier.hits_map():
		for cell in lead.struck_cells:
			var onward: Vector2i = lead.struck_facings.get(cell, Vector2i.ZERO)
			drops.append({"cell": cell, "facing": _drop_facing(carrier, onward), "parent": lead})
		return drops
	for member: AttackAction in group:
		if member.target == null or not is_instance_valid(member.target) or not member.direct:
			continue
		if member.resolved != null and (member.resolved.skipped or member.resolved.whiffed):
			continue   # ...and a whiff hit nobody, so it is the miss that drops nothing (#1350)
		drops.append({"cell": projected_position(member.target, hypo),
				"facing": _drop_facing(carrier, member.hit_facing), "parent": member})
	return drops


# Which way a payload faces (rulings 35-38): ONWARD, the way the attack that dropped it was going --
# unless that attack has no shape of its own and is authored not to turn its payloads, when it lands
# as drawn. A shaped carrier always turns them; payload_turns is not asked of it.
static func _drop_facing(carrier: AttackData, onward: Vector2i) -> Vector2i:
	if onward == Vector2i.ZERO:
		onward = AttackShape.FORWARD
	if carrier.attack_shape == null and not carrier.payload_turns:
		return AttackShape.FORWARD
	return onward


# One drop's volley: `payload` fired by the parent's thrower from the drop cell, aimed at that cell.
# Built by the factory its PARENT's list is built by -- a counter's payload is a CounterAttackAction,
# so plan.counters keeps one type -- and #47's rule holds: with nobody in reach it still goes off, as
# a cell attack, since its element still lands on the ground. It carries its parent's playback
# moment, which is what keeps a watch shot's payload inside that shot's own partition.
static func _payload_volley(drop: Dictionary, payload: AttackData, board: BoardContext,
		hypo: Dictionary) -> Array[AttackAction]:
	var parent: AttackAction = drop["parent"]
	var cell: Vector2i = drop["cell"]
	var facing: Vector2i = drop["facing"]
	var thrower := parent.actor
	var reach := Conduction.sweep_payload(thrower, cell, payload, board, hypo, facing)
	var volley: Array[AttackAction] = []
	if parent is CounterAttackAction:
		var source := (parent as CounterAttackAction).source_attack
		var hit: Array[Unit] = reach.victims.duplicate()
		if hit.is_empty():
			hit.append(null)   # a payload always goes off
		for member in CounterAttackAction.create_counter_volley(thrower, payload, cell, hit, source,
				reach.cells, reach.links):
			volley.append(member)
	elif reach.victims.is_empty():
		var cell_attack := AttackAction.create(thrower, cell, null, cell)
		cell_attack.fired_attack = payload
		cell_attack.footprint = reach.cells
		cell_attack.arc_links = reach.links
		volley.append(cell_attack)
	else:
		volley = AttackAction.create_volley(thrower, cell, cell, reach.victims, payload, reach.cells, reach.links)
	AttackAction.stamp_sweep(volley, reach)
	for member in volley:
		member.dropped_by = parent
		member.payload_depth = parent.payload_depth + 1
		member.source_aim = parent.source_aim
		member.triggered_during = parent.triggered_during
		member.triggered_at_step = parent.triggered_at_step
		member.triggered_by = parent.triggered_by
	return volley


static func _positions_snapshot(board: BoardContext, hypo: Dictionary) -> Dictionary:
	var snapshot: Dictionary = {}
	for unit: Unit in board.units:
		if is_instance_valid(unit):
			snapshot[unit] = projected_position(unit, hypo)
	return snapshot


# One hit, onto the pass's copy of its target. Hands back the gas the hit releases (_release_reaction_gas)
# for _resolve_member to deposit, rather than depositing it here, ahead of the volley's air half (#1622).
static func _resolve_one(action: AttackAction, plan: ResolvedPlan, reactions: Array[ElementalReaction], hypo: Dictionary, board: BoardContext = null) -> Array[ResolvedCellEffect]:
	var released: Array[ResolvedCellEffect] = []
	var outcome := ResolvedOutcome.new()
	var attacker := action.actor
	var target := action.target
	if attacker == null or target == null or not is_instance_valid(attacker) or not is_instance_valid(target):
		outcome.reads_hp = false   # a cell with nobody on it (#47): no HP to show, or the row reads 0->0 (#1568)
		action.resolved = outcome
		return released

	# THE WHIFF (#1350, dev 2026-10-21: "It should whiff and still spend"). An earlier hit this pass
	# already took the target off the board, so this one lands on nobody -- but it was FIRED, so the
	# spend stamps are taken by the same call that takes them for a hit, and nothing is threaded into
	# the target. DEAD only: a downed body is still an ordinary target, there to be finished (ruling 9).
	if projected_lifecycle(target, hypo) == Unit.LifecycleState.DEAD:
		outcome.whiffed = true
		outcome.reads_hp = false
		outcome.popups.append(WHIFFED_POPUP)
		_source_base_damage(action, board, hypo, outcome)
		action.resolved = outcome
		return released

	# Elevation stamp (#258): frozen origin (Law #2, same as fired_attack) against the THREADED
	# position — a shove earlier in the pass moves the target's level, and the delta must describe
	# the hit as previewed. Hoisted above the heal branch so heals carry it too; _hypo_for is
	# idempotent, so the heal branch re-fetching the same object costs nothing.
	var target_hypo: _Hypo = _hypo_for(target, hypo)
	# The body this hit lands on: the pass's copy (#1480), so a strip an earlier hit made is the body
	# every read below sees, as execution's will be.
	var body := target_hypo.state
	if board != null:
		outcome.elevation_delta = board.elevation_at(target_hypo.position) - board.elevation_at(action.origin_cell)

	# --- base damage stage (E1: the calc that used to live in AttackAction.create) ---
	var base := _source_base_damage(action, board, hypo, outcome)
	outcome.base_damage = base

	# A heal short-circuits here: reinterprets `base` as HP restored, skips every hurt-only stage below.
	if action.fired_attack != null and action.fired_attack.heals:
		var heal_amount := maxi(0, base)
		outcome.hp_before = body.get_current_hp()   # BEFORE the clamp below eats the overheal
		body.set_current_hp(body.get_current_hp() + heal_amount)   # clamped at the max the body has NOW
		outcome.heal_amount = heal_amount
		outcome.target_hp_after = body.get_current_hp()
		action.resolved = outcome
		return released

	# What the body wears as the blow arrives, so the gear it loses can be read off the gate (#1659).
	var worn_before := body.worn_gear()

	# THE WATCH BREAKS ON CONTACT (#810, dev 2026-09-09). Deliberately BELOW the heal return above:
	# a heal is the one landed hit that does not break a watch, and can_target is the WRONG gate for
	# saying so -- a player-aimed heal keeps its enemy splash (C8), so an enemy watcher caught in one
	# would have its watch healed off. Position is the rule; there is no hostility clause. A cast that only
	# helps is the other exception (#113), by what it does rather than by whose it is.
	#
	# No hostility clause the other way either: your own friendly-fire AoE breaks your own
	# squadmate's watch. Overwatch's cost is what this ticket is FOR, and a rule that spares the
	# player's own blast is a rule with an exception nobody can see coming.
	#
	# On the pass's COPY, so a watch broken by an earlier order cannot fire at a later crosser --
	# Law #2, and the whole reason this lives in the resolve rather than in execute(). The live watch
	# is marked by execution off the stamp below.
	if action.fired_attack == null or not action.fired_attack.is_helpful_cast():
		_break_watch_on(target, plan, outcome, hypo)
	# --- elemental stage: collect EVERY reaction matching the PRE-HIT snapshot (E8) ---
	outcome.hp_before = body.get_current_hp()   # threaded pre-hit HP (R4), not the live board value
	var incoming := source_elements(action, hypo)
	var elements := _surviving_elements(incoming, body)
	outcome.elements = elements.duplicate()   # what REACHED the target — the queue row's element rail
	if elements.size() < incoming.size():
		outcome.insulated = true
		outcome.popups.append(INSULATED_POPUP)
	var mult := 1.0
	var bonus := 0
	var adds: Array[Elemental.State] = []
	var removes: Array[Elemental.State] = []
	var add_turns: Dictionary[Elemental.State, int] = {}
	# The condition the attack itself gives (#113) joins what its element's reactions add, so one fold
	# judges, stamps and threads them all.
	var gives := action.fired_attack.applies_state if action.fired_attack != null else Elemental.State.NONE
	if gives != Elemental.State.NONE:
		adds.append(gives)
	for reaction in reactions:
		if not reaction.fires_for(elements):
			continue
		if reaction.required_state != Elemental.State.NONE and not body.element_states.has(reaction.required_state):
			continue
		mult *= reaction.damage_mult
		bonus += reaction.damage_bonus
		for s in reaction.add_states:
			if not adds.has(s):
				adds.append(s)
			# Longest authored clock wins across fired reactions (max is commutative -> E8-safe).
			if reaction.add_state_turns.get(s, 0) > add_turns.get(s, 0):
				add_turns[s] = reaction.add_state_turns[s]
		for s in reaction.remove_states:
			if not removes.has(s):
				removes.append(s)
		if reaction.popup != "":
			outcome.popups.append(reaction.popup)
		outcome.fired_reactions.append(reaction)   # whole, art or not (#685)
	# Asked HERE, before the displacement stage threads a shove into the hypo: the gas rises where the
	# target was hit, not where the hit throws it.
	released = _release_reaction_gas(action, outcome.fired_reactions, target_hypo.position, board)

	# remove-wins on conflict -> net-disjoint delta sets
	var net_added: Array[Elemental.State] = []
	for s in adds:
		if not removes.has(s):
			net_added.append(s)
	# Exclusive states (#1092), judged on what the hit LEAVES so the fold stays order-free (E8): an
	# add the result would block is dropped, and an admitted add strips what it overrides.
	var leaves := _states_after(body.element_states, removes, net_added)
	var admitted: Array[Elemental.State] = []
	for s in net_added:
		if Elemental.is_blocked(leaves, s):
			continue
		admitted.append(s)
		for beaten in Elemental.overridden_by(s):
			if body.element_states.has(beaten) and not removes.has(beaten):
				removes.append(beaten)
	outcome.states_added = admitted
	outcome.states_removed = removes
	for s in admitted:
		if add_turns.get(s, 0) > 0:
			outcome.state_turns[s] = add_turns[s]
	if admitted.has(gives) and action.fired_attack.state_amount != 0:
		outcome.state_amounts[gives] = action.fired_attack.state_amount

	# final damage (E8): round(base * mult + bonus), then flat DEF mitigation (#84), never negative.
	# DEF subtracts AFTER elemental scaling and BEFORE the 0-floor; a revved Chainsword attacker
	# pierces it entirely. Iron Will (below) stays the last clamp — an absolute cap on damage taken.
	outcome.kind = _source_kind(action, hypo)
	var mitigation := _mitigation_for(action, body, target_hypo, board, outcome, hypo)
	outcome.mitigation = mitigation
	outcome.damage = max(0, int(round(base * mult + bonus)) - mitigation)
	# An immunity to the KIND (#113) is not Defence, so what ignores Defence does not get past it. Above
	# the fall below, which is not the blow.
	if body.is_immune_to_kind(outcome.kind):
		outcome.kind_immune = true
		outcome.mitigation = 0
		outcome.damage = 0
		outcome.popups.append(KIND_IMMUNE_POPUP)
	# ...and what this blow breaks goes now, after it met the body still holding it: a hit whose kind deals
	# damage, however little of it got through. `removes` IS outcome.states_removed.
	for s in body.states_broken_by(outcome.kind):
		if not removes.has(s):
			removes.append(s)

	# Insulation (a granted PASSIVE ability, #90) strips the ELEMENT and nothing else since #424 (dev,
	# 2026-09-05): the effect never fires, and the damage lands as an ordinary hit of its KIND for DEF to
	# answer. The old branch here turned a fully-insulated carving aside entirely -- a hit that never
	# arrived -- and that outcome is REPEALED: "immune to shock damage" is spelled as DEF covering SHOCK.

	# Falls (#259): the landing must be known BEFORE the rung is named, because fall damage can
	# change it -- so the landing computes here, off a PROVISIONAL rung (a hit that alone kills
	# leaves nothing to shove, the pre-#259 rule preserved), and only the FINAL predict below
	# names the rung. predict is pure; the second call is the one that counts.
	var landing: _Landing = null
	if LethalityRules.predict(body, outcome.damage) != ResolvedOutcome.Lethality.KILLED:
		outcome.knockback_held = _shove_against(action, body, target_hypo, board, hypo).y
		outcome.knockback_wind = _shove_wind(action, target_hypo.position, board, hypo)
		# Where the shove found its target: the launch cell when it lands, and the cell a fully held
		# shove leaves it on (#1186 marks it there).
		outcome.knockback_from = target_hypo.position
		if outcome.knockback_held > 0:
			outcome.popups.append(HELD_POPUP % outcome.knockback_held)
		landing = _knockback_landing(action, body, target_hypo, board, hypo)
	if landing != null:
		# The landing measures in height UNITS; the outcome reports LEVELS, since that is what the
		# readout and the popup have always meant (#427). A half-level drop reports zero and costs
		# nothing -- dev, 2026-08-23.
		outcome.fall_levels = Terrain.level_of(landing.fall_units)
		if outcome.fall_levels > 0:
			# Falls bypass DEF (dev, 2026-08-20: armor does not stop gravity) -- added after
			# mitigation, before the Iron Will clamp so the cap stays absolute.
			outcome.fall_damage = FallRules.damage_for(landing.fall_units, body)
			outcome.damage += outcome.fall_damage
			outcome.popups.append(FELL_POPUP % outcome.fall_levels)

	# Iron Will (Passive, docs/design/jobs.md "The ability chassis"): a deterministic per-hit
	# damage cap on the holder. Composes with the floor above as an ordinary clamp — order is
	# a non-issue since cap >= 0 makes max(0,min(cap,x)) == min(cap,max(0,x)) always.
	if body.has_live_ability(Abilities.Id.IRON_WILL):
		# Recorded BEFORE the clamp, because afterwards nothing can tell a capped hit from one that
		# happened to land on the cap (#524).
		outcome.iron_will_held = outcome.damage > Abilities.IRON_WILL_DAMAGE_CAP
		outcome.damage = mini(outcome.damage, Abilities.IRON_WILL_DAMAGE_CAP)

	# Drowning (#116, redesigned by #1657). The water is NOT damage and names no rung: the ladder below
	# reads the blow alone, so going under can never set the Crisis gambit off. It is a lifecycle door
	# of its own (LethalityRules.go_under, after the rung lands): a standing body goes DROWNING with its
	# health, a downed one stays down, and either way the water's own countdown starts (#1779). Not the
	# void's outright removal either: it is a clock a rescuer can answer (RescueAction hauls the body out).
	if landing != null and landing.drowned:
		outcome.drowned = true
		outcome.popups.append(DROWNING_POPUP)

	# A shove that ENDS in water soaks its victim (#884). Appended AFTER the remove-wins fold above
	# rather than composed into it, because these are sequential facts and not competing ones: a FIRE
	# hit dries you, and then the lake you were thrown into soaks you again. Only the LANDING asks --
	# the flight is airborne and passes over water the way it passes over a void.
	#
	# Deep water included, so a drowning body comes up wet and goes on conducting for whatever shock
	# touches the lake it went under in. That is the intended reading, not an oversight. A body the
	# hit leaves Chilled stays dry (#1092).
	if landing != null and board != null and RulesService.wets_in(landing.cell, body, board) \
			and not outcome.states_added.has(Elemental.State.WET) \
			and not Elemental.is_blocked(_states_after(body.element_states, outcome.states_removed,
				outcome.states_added), Elemental.State.WET):
		outcome.states_added.append(Elemental.State.WET)

	# Lethality stage (R7): pick the rung from the now-final damage (fall included) so the queue
	# previews it (Law #2). Reads pre-hit HP and lifecycle, so it runs BEFORE the subtraction below.
	# Same call Unit.take_damage makes at execution time — one ladder, two callers.
	outcome.lethality = LethalityRules.predict(body, outcome.damage)
	if landing != null and landing.removed:
		# A void removal (#259) outranks the ladder: gone regardless of HP. KILLED so
		# every reader threads DEAD; the flag is execution's own die() door.
		outcome.lethality = ResolvedOutcome.Lethality.KILLED
		outcome.removed = true
		outcome.popups.append(VOID_POPUP)
	# The limb (#1174), judged on the pre-hit body like the rung, and on the BLOW. Taken AFTER the
	# damage lands, Unit.take_damage's order (#1455): the copy loses the limb and settles what it
	# strips, so a later hit this pass meets that body and takes the NEXT limb.
	var takes_limb := LethalityRules.severs(body, outcome.damage - outcome.non_blow(), outcome.lethality)
	LethalityRules.land_rung(body, outcome.lethality, outcome.damage)
	outcome.target_hp_after = LethalityRules.hp_after(outcome.lethality, outcome.hp_before, outcome.damage)
	# OUT of the water (#1779): a body in its grip that the shove landed somewhere it does not drown. A
	# killing blow or a void leaves nobody to come ashore, and both read KILLED by here.
	if landing != null and not landing.drowned and body.water_turns_remaining >= 0 \
			and outcome.lethality != ResolvedOutcome.Lethality.KILLED:
		outcome.ashore = true
		outcome.popups.append(ASHORE_POPUP)
	if takes_limb:
		outcome.severed_limb = body.lose_next_limb()
		outcome.target_hp_after = body.get_current_hp()   # the strip's re-clamp, where one bites
	# ...and then the water, in or out, on whatever the blow left (AttackAction.land's order, #1657).
	if outcome.drowned:
		LethalityRules.go_under(body)
	if outcome.ashore:
		LethalityRules.leave_water(body)

	# --- thread the hit's states forward (R4) ---
	# Through the live body's own doors and in AttackAction.land's order, after the blow: the removes,
	# then the adds on their clocks. So a paired state lands with its StatEffect (#1480 stage 5), and a
	# gate it fails strips here as it will in playback, re-clamping the HP the row shows.
	var moved := false
	for s in outcome.states_removed:
		moved = body.remove_element_state(s) or moved
	for s in outcome.states_added:
		moved = body.add_element_state(s, outcome.state_turns.get(s, 0), outcome.state_amounts.get(s, 0)) or moved
		# What it HOLDS now, which a weaker recast does not lower: the row says that number, and playback adds it.
		var effect := body.effect_of(s)
		if effect != null and effect.amount != 0:
			outcome.state_amounts[s] = effect.amount
	if moved and outcome.lethality != ResolvedOutcome.Lethality.KILLED:   # a kill keeps the ladder's number
		outcome.target_hp_after = body.get_current_hp()
	_stamp_gear_lost(outcome, worn_before, body)

	# Displacement stage (#84/#259): apply the landing computed above -- position threaded into
	# the hypo so a later hit this pass sees the moved cell (R4). The path is the trail's one
	# source (a landing tumble can bend it); from/to stay the endpoints execute reads.
	if landing != null and landing.path.size() > 1:
		outcome.knockback_applied = true
		outcome.knockback_to = landing.cell
		outcome.knockback_path = landing.path
		outcome.knockback_landing_index = landing.landing_index
		target_hypo.position = landing.cell

	action.resolved = outcome
	return released

# The worn gear a hit took off its target (#1659): what the body wore before the blow and no longer
# wears, each with the gate's own sentence against the body the hit left. The strip itself is the wear
# gate's (UnitState.settle); this only records it. A kill strips nothing anyone needs telling about.
static func _stamp_gear_lost(outcome: ResolvedOutcome, worn_before: Array[EquippableData], body: UnitState) -> void:
	if outcome.lethality == ResolvedOutcome.Lethality.KILLED:
		return
	var worn_after := body.worn_gear()
	for piece in worn_before:
		if worn_after.has(piece):
			continue
		outcome.gear_lost.append(piece)
		outcome.gear_lost_reasons.append(piece.can_equip_reason(body))

# The gas a hit's fired reactions release (#1329): fire drying a wet unit boils its water off as steam,
# on the cell the target was hit on. Once per VICTIM, secondary hits included, since each victim's
# water is its own -- where an attack's own gas lands once per volley. Bound for the one cell-effect
# channel (_resolve_member deposits it, after the volley's air half, #1622), so the board ghosts it and
# both executors play it, and laid where every release lies (GasSpread.released_onto, #1537), so the
# preview never promises gas the board would not hold (Law #2).
static func _release_reaction_gas(action: AttackAction, fired: Array[ElementalReaction], cell: Vector2i,
		board: BoardContext) -> Array[ResolvedCellEffect]:
	var released: Array[ResolvedCellEffect] = []
	if board == null:
		return released
	for onto in GasSpread.released_onto(cell, board):
		var effect := ResolvedCellEffect.new()
		effect.cell = onto
		for reaction in fired:
			effect.add_gases(reaction.gases)
		if effect.gas_added.is_empty():
			return released
		effect.cause = action
		released.append(effect)
	return released

# The states a unit would hold once a hit's removes and then its adds have landed: #1092's judge of
# what an add is blocked by. The landing itself goes through the body's doors (_resolve_one).
static func _states_after(held: Array[Elemental.State], removed: Array[Elemental.State],
		added: Array[Elemental.State]) -> Array[Elemental.State]:
	var after: Array[Elemental.State] = []
	for s in held:
		if not removed.has(s):
			after.append(s)
	for s in added:
		if not after.has(s):
			after.append(s)
	return after


# --- The floor leaving (#922) ---------------------------------------------------------------
#
# The resolve's twin of ResolvedPlan.play_landing (#1498): once `played` has resolved, its landing goes
# onto the pass's tiles, and everyone it leaves standing on water they cannot stand on goes under right
# there (ruling 4) -- ice melted beneath them. Asked per cell the landing touches, before and after it:
# "the landed ground drowns you and the ground before it did not". So a Waterwalker and shallow water
# never drown, a unit shoved INTO water already drowned on the way in, and a refreeze later in the pass
# closes over a body that has already gone under. A unit sinks once, unless a shove brought it ashore
# in between (_still_under).
#
# Called after every action the resolve resolves, as both hosts land after every action they play: a
# member that does not close its volley lands nothing.
static func settle_landing(played: BaseAction, plan: ResolvedPlan, hypo: Dictionary, board: BoardContext) -> void:
	if board == null:
		return
	var landing := plan.landing_after(played)
	if landing.is_empty():
		return
	var ground := plan.ground(board)
	var standing: Array[Unit] = []
	if ground.terrain_states != null:
		var touched := {}
		for effect in landing:
			touched[effect.cell] = true
		for unit in ground.units:
			if not is_instance_valid(unit) or _still_under(unit, plan, hypo):
				continue
			if projected_lifecycle(unit, hypo) == Unit.LifecycleState.DEAD:
				continue
			var cell := projected_position(unit, hypo)
			if touched.has(cell) and not RulesService.drowns_in(cell, state_of(unit, hypo), ground):
				standing.append(unit)
	plan.land(played, ground)
	for unit in standing:
		var cell := projected_position(unit, hypo)
		var body := state_of(unit, hypo)
		if not RulesService.drowns_in(cell, body, ground):
			continue
		var wets := RulesService.wets_in(cell, body, ground) \
				and not Elemental.is_blocked(body.element_states, Elemental.State.WET)
		_go_under(SinkAction.make(body, cell, played, wets), plan, hypo)


# Did this pass already sink the unit, and is it in the water yet? Not one a shove has since brought
# ashore (#1779): the floor can leave that one again.
static func _still_under(unit: Unit, plan: ResolvedPlan, hypo: Dictionary) -> bool:
	return plan.has_sunk(unit) and state_of(unit, hypo).water_turns_remaining >= 0


# A sinking lands on the pass's copy of the body through SinkAction.execute's doors, and joins the plan.
static func _go_under(sink: SinkAction, plan: ResolvedPlan, hypo: Dictionary) -> void:
	var sinker := _hypo_for(sink.actor, hypo).state
	LethalityRules.go_under(sinker)
	for s in sink.resolved.states_added:
		sinker.add_element_state(s, sink.resolved.state_turns.get(s, 0), sink.resolved.state_amounts.get(s, 0))
	plan.sinks.append(sink)


# Elements that survive the target's gear, as the pass has left it. A blocked element is erased from the hit entirely, so
# no reaction keyed on it can fire -- canon calls this shape "immune to SHOCK reactions"
# (elemental-interactions.md's GROUNDED state, the designed shock counter).
static func _surviving_elements(elements: Array[Elemental.Element], body: UnitState) -> Array[Elemental.Element]:
	var kept: Array[Elemental.Element] = []
	for e in elements:
		if not body.is_immune_to(e):
			kept.append(e)
	return kept

# DEF mitigation (#84): the flat reduction the target brings to THIS hit, from gear, terrain and held states,
# read from RulesService's shared breakdown so the inspect panel's DEF readout is the same number.
# There is no base DEF (stats.md), so "ignore DEF bonuses" means ignore all of it: a revved Chainsword
# attacker (WeaponInstance.ignores_def()) returns 0, armor, cover AND a held state's (#113).
# Since #424 the armour term also answers to the hit's KIND (RulesService.def_against): a piece that
# does not cover the kind contributes nothing, cover still does. Reads the kind already stamped on
# the outcome rather than re-deriving it, so the number and its explanation cannot disagree.
static func _mitigation_for(action: AttackAction, body: UnitState, target_hypo: _Hypo, board: BoardContext,
		outcome: ResolvedOutcome, hypo: Dictionary) -> int:
	outcome.worn_armor = body.worn_armor   # above the pierce: the row names a piece DEF never reached too
	var actor_body := body_of(action.actor, hypo)
	var weapon := actor_body.equipped_weapon as WeaponInstance if actor_body != null else null
	if weapon != null and weapon.ignores_def():
		return 0   # brace_bonus stays 0: a Chainsword pierces it with the rest of DEF
	var def := RulesService.def_against(body, target_hypo.position, board, outcome.kind)
	# The brace bonus (#414): extra DEF the blocker brings to a hit it ABSORBED, on top of its own
	# armour and cover, and only ever on a substituted instance -- which is why it is added here and
	# not inside def_breakdown, whose sum is also the inspect panel's standing DEF readout. Stamped
	# on the outcome in the same breath it is applied, so a readout of it can never name a different
	# number than the one subtracted (only AttackAction.get_outcome_summary reads it, uncalled).
	if action.blocked_for != null:
		outcome.brace_bonus = body.get_brace_bonus()
	return def["total"] + outcome.brace_bonus

# The attack's source surface: the order's stamped fired_attack — a carving OR a specific weapon
# attack. A NULL stamp means this unit fired NO attack at all (bare fists, an aura-dry rune, a
# weapon with no authored main), and every question below answers accordingly.
#
# These used to fall back to the equipped weapon's MAIN when the stamp was null, which left `null`
# meaning "no attack" to the geometry layer (Reach) and "main" here — one value, two meanings, i.e.
# design law #4 one level down from #102 itself. Only hand-built actions ever hit it, because
# declare() and create_counter_volley always stamp, but several test suites were doing exactly that.
# Resolved 2026-07-28 (dev): null means no attack; a caller wanting main says so. Bare fists is
# now the same answer on both sides — STR damage here, adjacency-1 in Reach.
# A rune fails the WeaponAttackData check -> contributes nothing in melee (its attack rides on
# fired_attack instead). #30/#72.
#
# Every number comes off the actor's body AS THIS PASS HAS LEFT IT (#1480 stage 4), the weapon and
# the state from the same body, so a unit maimed earlier in its own pass swings with what it has left.
static func _source_base_damage(action: AttackAction, board: BoardContext = null, hypo: Dictionary = {},
		outcome: ResolvedOutcome = null) -> int:
	var attacker := action.actor
	var body := state_of(attacker, hypo)
	if action.fired_attack is TransmutationData:
		var carving := action.fired_attack as TransmutationData
		# Materia empowerment (#694) is read at the caster's THREADED position, not the frozen
		# origin_cell the geometry uses: a shove earlier in this pass moves the BODY, and a body
		# knocked off the bank casts unempowered. The aim it declared is what stays frozen.
		var cast_from := projected_position(attacker, hypo)
		var terrain := Materia.empowered_at(cast_from, board)
		# The air (#1324): one step per substance the recipe draws from it, read where the caster
		# stands -- the board's reading moved by any gas there (BoardContext.air_at). A payload reads
		# the thrower's cell, as empowerment does. Stamped for the readouts, and passed to every
		# base_damage below so the vial's differential compares like with like.
		var air_steps := carving.air_steps(board.air_at(cast_from) if board != null else {})
		var air := Atmosphere.bonus_of(air_steps)
		if outcome != null and not carving.deals_no_damage:
			outcome.air_steps = air_steps
			outcome.empowered_by = carving.plus_one_elements(terrain)
		# A FORMED carving (#695): the form was chosen where the volley was built, and it replaces the
		# +1, so base_damage reads no empowerment here. The vial burns iff the choice leaned on it (R4),
		# stamped at that choice -- this step never re-decides which form fires. No payload burns one.
		if carving.empowered != null or carving.form_of != null:
			if outcome != null and action.leans_on_vial and action.dropped_by == null:
				outcome.burned_vial = body.attunement
			return carving.base_damage(body, terrain, air)
		var charge := body.attunement_elements()
		# A PAYLOAD burns no vial (#1058): it was never fired, so it spends nothing. Terrain still
		# empowers it, being where the thrower stands rather than something they would spend.
		if charge.is_empty() or action.dropped_by != null:
			return carving.base_damage(body, terrain, air)

		# A burned vial (#697) is NOT positional, so it unions in HERE rather than inside Materia,
		# beside the terrain answer -- the spot Materia.sources_at's header reserved for it.
		var empowered := terrain.duplicate()
		for element: Elemental.Element in charge:
			if not empowered.has(element):
				empowered.append(element)

		# THE BURN IS DIFFERENTIAL: the charge is spent only when it CHANGED the answer. That one
		# rule covers every case at once -- terrain already granting the element, no sigil matching
		# it, a deals_no_damage carving whose base is 0 either way -- and it stays the right question
		# when #695 turns empowerment into an authored form rather than a +1.
		#
		# Recorded on the outcome rather than re-derived downstream (brace_bonus's precedent): the
		# queue row names the vial from here and AttackAction.execute spends it from here, so the
		# preview and the spend cannot disagree (Law #2).
		var with_charge := carving.base_damage(body, empowered, air)
		if outcome != null and with_charge != carving.base_damage(body, terrain, air):
			outcome.burned_vial = body.attunement
		return with_charge
	if action.fired_attack is WeaponAttackData:
		var weapon := body.equipped_weapon as WeaponInstance
		if weapon != null:
			# The supercharge spend (#97). The FORM was chosen at declare time and is frozen on the
			# stamp; what is decided here is only whether this pass still has a charge to pay for
			# it -- drawn from the pass's COPY of the tank (#1480 stage 4), because counters and watch
			# shots all resolve before anything executes and a live read would let two of them claim
			# one charge. One copy per unit per pass, so they share it.
			#
			# Lead volley member only, mirroring the readiness and vial gates: one order spends
			# once however many victims it reaches.
			var base := weapon.base_main(body)
			var charged: bool = base != null and base.empowered_form == action.fired_attack
			# ...and no payload spends a charge either (#1058).
			if charged and not action.is_secondary_hit and action.dropped_by == null:
				var tank := _hypo_for(attacker, hypo).state.equipped_weapon as WeaponInstance
				if tank != null and tank.tank_charges() > 0:
					tank.spend_charge()
					if outcome != null:
						outcome.charge_spent = true
			return weapon.base_damage(body, action.fired_attack as WeaponAttackData)
		# A payload thrown with no weapon in hand is still a real hit, scaled as if they fired it
		# (ruling 42). Only a payload: an ordinary order stamped with a weapon attack nobody holds keeps
		# the bare-fists reading below.
		if action.dropped_by != null:
			return WeaponInstance.unwielded_damage(body, action.fired_attack as WeaponAttackData)
	return body.get_effective_stat(Stats.Stat.STR)

# The kind the hit DELIVERS (#424), source_elements' shape: a carving answers its own authored field,
# a weapon attack answers the wielding weapon (a fitted mod may have replaced it), and a null stamp
# is bare fists -- BLUNT, the one kind with no resource to author it on.
static func _source_kind(action: AttackAction, hypo: Dictionary) -> AttackData.Kind:
	if action.fired_attack is TransmutationData:
		return action.fired_attack.delivered_kind()
	if action.fired_attack is WeaponAttackData:
		var body := body_of(action.actor, hypo)
		var weapon := body.equipped_weapon as WeaponInstance if body != null else null
		if weapon != null:
			return weapon.effective_kind(body, action.fired_attack)
		return action.fired_attack.delivered_kind()
	return AttackData.Kind.BLUNT

# What elements does this ACTION carry: elements_of with `thrown` read off the action itself. PUBLIC
# because anything holding an action asks it here, never elements_of off its parts -- ArcLightning
# did, without `thrown`, and drew nothing for a shock payload the flood had arced through (#1434).
static func source_elements(action: AttackAction, hypo: Dictionary = {}) -> Array[Elemental.Element]:
	return elements_of(body_of(action.actor, hypo), action.fired_attack, action.dropped_by != null)

# What elements would this (actor, attack) pair carry? PUBLIC because the conduction arc asks it at
# sites holding no AttackAction -- a counter derives from (actor, counter_attack), the hover preview
# and the AI from (attacker, live pick) -- and a second copy of the Transmutation-vs-weapon branch is
# exactly the duplicate Law #4 refuses. source_elements above is its reading of an action.
#
# TWO LAYERS SINCE #900, and the fork on kind moved DOWN into the attacks: what an attack AUTHORS is
# `AttackData.authored_elements`, which the Attack Editor also asks (it has a file and no wielder),
# and what a WIELDER adds is the fitted mods on top. This function used to branch on the subclass
# itself, i.e. a second answer to a question the resources are better placed to answer -- and the
# editor would have had to write a third.
#
# `thrown` is a PAYLOAD (#1058), the one exception to the bare-fists reading: a payload is a real hit
# with or without a weapon in hand (ruling 42), so with none it delivers its OWN authored element --
# a fire payload thrown by a rune-wielder still sets the ground alight.
static func elements_of(body: UnitState, attack: AttackData, thrown := false) -> Array[Elemental.Element]:
	var none: Array[Elemental.Element] = []
	if attack == null:
		return none
	if attack is WeaponAttackData:
		# A weapon attack's elements are the WEAPON's answer -- the authored one composed with
		# whatever fitted mods add. With no weapon in hand nothing is being delivered, which is the
		# bare-fists reading this has always taken and is deliberately NOT the authored element.
		if body == null:
			return attack.authored_elements() if thrown else none
		var weapon := body.equipped_weapon as WeaponInstance
		if weapon == null:
			return attack.authored_elements() if thrown else none
		return weapon.get_elements(body, attack as WeaponAttackData)
	return attack.authored_elements()

# hits_map() lives on the shared AttackData base, so both kinds answer it directly — and with the
# fallback gone, WeaponInstance.hits_map()'s only remaining job was that fallback, so it's deleted.
static func _source_hits_map(action: AttackAction) -> bool:
	return action.fired_attack != null and action.fired_attack.hits_map()

static func _source_knockback(action: AttackAction, hypo: Dictionary) -> int:
	if action.fired_attack == null:
		return 0   # no attack stamped: bare fists, which shove nobody (a counter is stamped, #102)
	# Asked of the ACTOR's body, not of the attack: a fitted mod may add tiles to the shove (#529), so
	# the authored number on the shared AttackData base is only the starting point.
	var body := body_of(action.actor, hypo)
	if body == null:
		return action.fired_attack.knockback
	return body.attack_knockback(action.fired_attack)

# How far this hit shoves whatever is on `cell`, before any weight (#1660): the attack's knockback,
# mods included, and the wind's say along the shove (WindRules.shove_along: more with it, less against
# it), floored at 0. The ONE length a body and the gas it stands in both fly. 0 for a hit that shoves
# nobody, or nothing on the origin's own cell, which the wind leaves as it is.
static func _shove_length(action: AttackAction, cell: Vector2i, board: BoardContext, hypo: Dictionary) -> int:
	var authored := _source_knockback(action, hypo)
	var dir := _shove_direction(action, cell)
	if authored <= 0 or dir == Vector2i.ZERO:
		return 0
	return maxi(0, authored + WindRules.shove_along(board, dir)) if board != null else authored

# The tiles the wind added to this hit's shove on `cell` (negative: took), 0 where nothing is shoved.
static func _shove_wind(action: AttackAction, cell: Vector2i, board: BoardContext, hypo: Dictionary) -> int:
	var authored := _source_knockback(action, hypo)
	if authored <= 0 or _shove_direction(action, cell) == Vector2i.ZERO:
		return 0
	return _shove_length(action, cell, board, hypo) - authored

# The shove this hit delivers to THIS target (#120), as [tiles delivered, tiles its weight held]:
# its _shove_length, wind included, less the target's weight band, floored at 0. The ONE place weight
# meets a shove -- the landing walks the first number and the outcome reports the second. Read off the
# TARGET's body as the pass has left it (#1480), so a Guard's substitution has the blocker's weight
# answer, and a strip earlier in the pass sheds what it took.
static func _shove_against(action: AttackAction, body: UnitState, target_hypo: _Hypo, board: BoardContext,
		hypo: Dictionary) -> Vector2i:
	if body == null:
		return Vector2i.ZERO
	# 0 also for a payload stuck to its victim: it shoves nobody, so nothing is held either.
	var length := _shove_length(action, target_hypo.position, board, hypo)
	if length <= 0:
		return Vector2i.ZERO
	var held := mini(length, Stats.weight_band(body.get_weight()))
	return Vector2i(length - held, held)

# Which way this hit shoves whatever is on `cell`: away from where it was fired from, GridUtils'
# tie-break settling a diagonal. ZERO on the origin's own cell. A body and the gas it stands in (#1332)
# both ask here, so they fly the same way.
static func _shove_direction(action: AttackAction, cell: Vector2i) -> Vector2i:
	return GridUtils.cardinal_direction_i_between(action.origin_cell, cell)

# One shove's full result (#259): where it ends, every cell it crosses, and what the landing does.
class _Landing:
	var cell: Vector2i
	var path: Array[Vector2i] = []   # start + every cell entered, flight then tumble
	var landing_index := 0           # path index where flight ends -- the drop cell; tumble follows
	var fall_units := 0              # in height units (#427); the outcome converts to whole levels
	var removed := false
	var drowned := false             # ended in water this unit cannot stand on (#116)


# The AIRBORNE shove (#259, dev: "the drop occurs where the shove would move the unit to" -- so
# you can blow an ally over a hole to safety). The unit flies its knockback distance at its
# STARTING elevation; the landing resolves wherever the horizontal travel ends, whether the
# distance ran out or a blocker halted it early. Pure -- reads the hypo position, mutates nothing;
# _resolve_one applies the result after the rung is named.
static func _knockback_landing(action: AttackAction, body: UnitState, target_hypo: _Hypo, board: BoardContext,
		hypo: Dictionary) -> _Landing:
	var distance := _shove_against(action, body, target_hypo, board, hypo).x
	if distance <= 0 or board == null:
		return null
	var dir := _shove_direction(action, target_hypo.position)
	if dir == Vector2i.ZERO:
		return null

	var start := target_hypo.position
	var flight_height := board.elevation_at(start)
	var pos := start
	var path: Array[Vector2i] = [start]
	for _i in range(distance):
		var next: Vector2i = pos + dir
		# THE HOLE IS ASKED FIRST, ahead of the uphill brace (#875). A `hole` tile is FLAT, so
		# GridUtils.is_ground_shape lets the brush slope it and give it a height -- and a hole
		# painted ABOVE the flight level used to read as high ground and brace the shove, i.e.
		# ground you can fall through stopping you dead. Nothing stands on a hole at any
		# elevation, so how high it sits is not a fact about whether it catches you. Reachable
		# today: verticality.tres and Terraces.tres both carry painted VOID on a multi-level board.
		if board.is_void_at(next):
			pos = next
			path.append(pos)
			continue   # airborne: a hole cannot catch you mid-flight
		if board.elevation_at(next) > flight_height:
			break   # you cannot be pushed uphill -- high ground braces you (#259)
		if unit_threaded_at(next, board, hypo) != null:
			break   # a body in the way, where the pass has it (#1500), halts the flight short of it, water or not
		# WATER CATCHES rather than braces (#116) — the whole of the water half. The flight enters
		# the first cell this unit cannot stand on and stops IN it, where it used to stop dry on the
		# bank; "water stops the shove" is still true, one cell later. Deliberately NOT the void's
		# fly-over: a hole cannot catch you and a lake can, and stopping at the water's EDGE is what
		# leaves the body inside a rescuer's reach, which is the drown clock's whole point.
		#
		# Asked per UNIT (RulesService.drowns_in), which repeals #115's cell-level exception — see
		# the reasoning there. A Waterwalker is unaffected and simply flies on.
		if RulesService.drowns_in(next, body, board):
			pos = next
			path.append(pos)
			break
		if not RulesService.can_traverse(next, body, board):
			break   # wall / off-board — the same per-unit question drowns_in asks, so a Waterwalker
					# is shoved ONTO water and stands there rather than being braced by ground it
					# walks on every turn. That is the rest of #115's repeal: the exception existed
					# to keep water a wall for everyone, and water is not a wall any more.
		pos = next
		path.append(pos)
	if pos == start:
		return null

	var landing := _Landing.new()
	landing.path = path
	landing.cell = pos
	landing.landing_index = path.size() - 1   # flight ends here; _tumble appends beyond it
	if board.is_void_at(pos):
		landing.removed = true   # halted over (or blown exactly onto) the hole -- gone
		return landing

	var corners := board.corners_at(pos)
	var drop := flight_height - board.elevation_at(pos)
	# The doc's original tumble entry: a connected descending slope -- the edge the flight ARRIVES
	# over meets the flight level, so sliding on is not a fall ("slopes never deal fall damage").
	#
	# ONE edge comparison since #427 slice 3, where it was three clauses (a rise, its climb, and the
	# direction it faced). The entry edge sitting level with the flight is exactly what those three
	# said together for a cardinal ramp, and it keeps meaning the same thing for a form they could
	# not describe. A corner slope whose arrival edge is level catches the flight; one that arrives
	# at a sloped edge does not, which is the honest answer rather than a special case.
	if Terrain.edge_of_corners(corners, -dir) == Vector2i(flight_height, flight_height):
		drop = 0
	landing.fall_units = drop
	# It ends in the water (#116). The fall above still counts — shoved off a cliff INTO a lake pays
	# both, and the drown takes whatever is left. No tumble: a body in water slides nowhere.
	if RulesService.drowns_in(pos, body, board):
		landing.drowned = true
		return landing
	# "When a unit lands, if they land on a slope, they tumble down that too" (dev, 2026-08-20).
	if Terrain.climb_of_corners(corners) > 0:
		_tumble(landing, body, board, dir, hypo)
	return landing


# The tumble (#259): from a slope, slide its downhill -- continuing down slopes that keep descending
# the same way -- until the first walkable, unoccupied cell level with the current one catches it.
# A wall, a rise or an occupied cell stops it where it stands: no launch, no fall damage on those.
# WATER no longer does (#116) — it is entered and drowns, the flight's own rule. Nor does a HOLE
# (#969) — it is entered and REMOVES, the flight's own rule again, and it was the last of #259's
# conservative stops still standing. A sheer DROP
# below the slope's base (the deferred tumble-then-plummet) does NOT
# stop it any more: the unit falls the remaining height -- fall damage, folded into fall_units --
# and keeps whatever descent waits below (another slope tumbles again, a flat cell catches it).
# Terminates by construction -- every continuation strictly descends.
#
# WHICH WAY IS DOWNHILL is a cardinal question and a corner form's answer is diagonal, which the step
# vocabulary cannot express. The dev's ruling (2026-08-23): "For now, keep the tumble in the
# direction the unit was shoved. We can eyeball it from there." So a cardinal ramp keeps sliding down
# its OWN slope exactly as before, and a form that has no cardinal downhill carries on the way the
# shove was already going -- provisional, and the one thing in this slice meant to be judged by eye.
static func _tumble(landing: _Landing, body: UnitState, board: BoardContext, shove_dir: Vector2i,
		hypo: Dictionary) -> void:
	var cell := landing.cell
	while true:
		var rise := board.ramp_rise_at(cell)
		var down := shove_dir if rise == Terrain.RampRise.NONE else -Terrain.rise_direction(rise)
		var next: Vector2i = cell + down
		if unit_threaded_at(next, board, hypo) != null:
			break   # the flight's own occupancy question (#1500)
		# A slope that runs out over a hole DROPS INTO IT (#969) -- the flight's own rule applied to
		# the slide, so the two halves of one shove cannot disagree about what a hole does. It was
		# the last member of #259's conservative package still unreversed: the lip went with
		# tumble-then-plummet in that same arc, water went with #116, and the dev-ruled text never
		# named the hole at all. "A void is a drop with no floor" (verticality.md), and below a hole
		# there is no floor to stop on.
		#
		# NOT compared against a height, because #875 already ruled that how high a hole sits is not
		# a fact about whether it catches you -- the board this was reported on paints the hole a
		# unit ABOVE the ramp that ends in it.
		#
		# The fall already accumulated is DISCARDED: a void is one drop with no bottom, and the
		# flight says so by returning before it computes a drop at all. Charging the levels fallen
		# on the way and THEN removing would make the tumble the one path that reports both.
		if board.is_void_at(next):
			landing.removed = true
			landing.fall_units = 0
			cell = next
			landing.path.append(cell)
			break
		# A slope that bottoms out in a lake puts the body IN the lake (#116) — the flight's own
		# rule, applied to the slide, so the two cannot disagree about where a shoreline is.
		if RulesService.drowns_in(next, body, board):
			landing.drowned = true
			cell = next
			landing.path.append(cell)
			break
		if not RulesService.can_traverse(next, body, board):
			break
		var here_elev := board.elevation_at(cell)
		var next_elev := board.elevation_at(next)
		# Another CARDINAL ramp continuing down the same slope: continuity is its HIGH edge meeting
		# this cell's base (#427 slice 2), so a chain of gentle slopes flows exactly like a chain of
		# steep ones and a mixed chain still only joins where the surfaces actually touch.
		#
		# `rise != NONE` is what keeps this branch from swallowing the others (#427 slice 3), and it
		# is load-bearing rather than tidy: a corner form reads NONE, and without the guard a FLAT
		# next cell at the same height would satisfy "same rise, climbs match" and chain forever
		# instead of catching. The loop terminates because every continuation strictly descends, and
		# that is only true while a continuation requires a climb.
		if rise != Terrain.RampRise.NONE and board.ramp_rise_at(next) == rise \
				and next_elev + board.ramp_climb_at(next) == here_elev:
			cell = next
			landing.path.append(cell)
			continue
		if next_elev == here_elev:
			cell = next
			landing.path.append(cell)
			break   # the first flat or level cell it can legally enter -- the landing catches it
		if next_elev < here_elev:
			# Tumble-then-plummet: the slope bottoms out at a sheer drop, so the unit falls the
			# remaining levels and keeps whatever descent waits below.
			landing.fall_units += here_elev - next_elev
			cell = next
			landing.path.append(cell)
			# ANY slope tumbles again, corner forms included -- "if they land on a slope, they tumble
			# down that too" is about the ground being sloped, not about it having a cardinal name.
			if Terrain.climb_of_corners(board.corners_at(next)) > 0:
				continue
			break   # lands on a flat cell at the lower level -- the landing catches it
		break   # a rise: stop where it stands
	landing.cell = cell

# R7 liveness, generalised past counters (#1005): a unit the pass has already felled is not an
# AGENT in it. One spelling for every order — the authored attacks, the walk, the arming verbs and
# the side-channel tail — because "may this unit still act" is one question.
#
# Read through projected_lifecycle rather than reaching into `hypo` directly, which is what the
# counter-only version did. Two consequences, both wanted: a unit the pass has not touched falls
# back to its LIVE lifecycle instead of being assumed live (a counter-er is always derived from a
# standing unit a moment earlier, but an authored order can outlive its actor's down — reachable
# through the Play API and a scenario-loaded plan, neither of which passes the queue_action gate),
# and there is no second reader of the threaded dictionary to keep in step with R4.
#
# LIFECYCLE ALONE, where the counter version also asked hp > 0. The two agree in every reachable
# state: predict() only returns NONE while damage < hp, so hp <= 0 always carries a rung, and every
# rung but CRISIS leaves a non-ACTIVE lifecycle (CRISIS stands back up at CRISIS_REVIVE_HP). The
# hp term existed for the VOID removal, where the drop deals no HP — and that threads KILLED, so
# the lifecycle term was always the one doing the work.
static func actor_is_live(actor: Unit, hypo: Dictionary) -> bool:
	return actor != null and is_instance_valid(actor) \
		and projected_lifecycle(actor, hypo) == Unit.LifecycleState.ACTIVE

static func _counter_actor_live(action: AttackAction, hypo: Dictionary) -> bool:
	return actor_is_live(action.actor, hypo)

# Does this order's carving fizzle where the PASS has its caster (Deep Alchemy Phase 2)? The threaded
# position, the way _source_base_damage reads empowerment: a caster shoved off the riverbank casts dry.
# Its neighbours are read as the pass has left them too (#1480 stage 4), and so is the GROUND: the
# pass's own ground, every volley landed so far (#1498).
#
# The answer is the SENTENCE, "" when it holds (#1319 slice 4): the ring's own words, stamped on the
# outcome so every later reader says them.
static func _fizzle_reason(action: AttackAction, board: BoardContext, hypo: Dictionary) -> String:
	return CellSubstances.fizzle_reason(action.fired_attack, projected_position(action.actor, hypo),
			board, state_of(action.actor, hypo), hypo)

# The fizzle's no-op: R7's `skipped` (so every "will not happen" reader -- counters, execution, the
# beat sheet, the AI's score -- already ignores it), plus why. It read no HP, so the queue prints none.
static func _fizzled_outcome(reason: String) -> ResolvedOutcome:
	var no_op := ResolvedOutcome.new()
	no_op.skipped = true
	no_op.fizzle_reason = reason
	no_op.reads_hp = false
	no_op.popups.append(FIZZLED_POPUP)
	return no_op

# --- Reading the threaded hypothetical from outside the pass (R4) ---
# A derivation that runs MID-pass -- SquadManager's reaction targeting, after the attacks have
# resolved -- must judge a unit by what this pass has already done to it, not by the live board:
# damage lives only in the hypo until execution. So must a readout drawn AFTER the pass, off the
# plan's hypo (the health bar's max HP, #1480 stage 5). A unit nothing has touched yet has no hypo
# entry at all, and its live value IS its projected one. Read-only on purpose: unlike _hypo_for,
# these never seed an entry, so asking a question cannot alter the pass.
static func projected_hp(unit: Unit, hypo: Dictionary) -> int:
	if unit == null or not is_instance_valid(unit):
		return 0
	return state_of(unit, hypo).get_current_hp()

static func projected_lifecycle(unit: Unit, hypo: Dictionary) -> Unit.LifecycleState:
	if unit == null or not is_instance_valid(unit):
		return Unit.LifecycleState.DEAD
	return state_of(unit, hypo).lifecycle_state

# The lifecycle the unit came INTO the pass with -- plan_fells' baseline, for a reader that must fold
# an outcome onto it (ResolvedOutcome.lifecycle_after: a downed body that sinks stays DOWNED, #1657).
# Same read-only contract: no entry means the pass never touched it.
static func lifecycle_at_start(unit: Unit, hypo: Dictionary) -> Unit.LifecycleState:
	if unit == null or not is_instance_valid(unit):
		return Unit.LifecycleState.DEAD
	if hypo.has(unit):
		return (hypo[unit] as _Hypo).start_lifecycle
	return state_of(unit, hypo).lifecycle_state

# Where the pass has put the unit so far — a shove earlier in this plan has already threaded its
# landing here (#414's range check reads it, so a mid-pass displacement really does move who is
# still covered). Same read-only contract as the two above: a unit the pass has not touched has no
# entry, and its live projection IS its answer.
#
# THE position for anything that runs inside a pass (#1349). get_projected_destination is the
# PUBLISHED projection -- the attack prefix the board draws and a newly queued order lands after -- and
# never sees a counter's shove or a tail shot's, nor any shove at the moment it lands mid-pass.
static func projected_position(unit: Unit, hypo: Dictionary) -> Vector2i:
	if unit == null or not is_instance_valid(unit):
		return Vector2i.ZERO
	if not hypo.has(unit):
		return unit.get_projected_destination()
	return (hypo[unit] as _Hypo).position

# What states the pass has left on the unit — projected_position's twin, and the read the conduction
# arc needs: a unit a WATER hit soaked earlier in this plan conducts for the SHOCK hit that follows,
# which is the whole of E4 pointed at the board instead of at one target. Same read-only contract:
# no hypo entry means nothing has touched it, and its live states ARE its projected ones.
static func projected_states(unit: Unit, hypo: Dictionary) -> Array[Elemental.State]:
	if unit == null or not is_instance_valid(unit):
		var none: Array[Elemental.State] = []
		return none
	# A COPY: this hands back a container rather than a value, and a caller that appended to it would
	# be writing into the pass -- or, worse, straight into the live unit's own states.
	return state_of(unit, hypo).element_states.duplicate()

# Does this pass make the unit's rung WORSE -- the alarm's question (#313), re-asked against the hypo's own
# baseline rather than the live unit (#354). DOWNED moves the lifecycle, KILLED moves it further, and CRISIS moves neither (it is never DOWNED, #158), which is why crisis is asked
# separately. A unit already down, or already in Crisis, stays put and does not alarm; nor does one a
# shove brings ashore (#1779), whose lifecycle moves the other way (Unit.fell_rank). A hypo with no copy is a unit the pass only moved, so its rung is where it started.
static func plan_fells(unit: Unit, hypo: Dictionary) -> bool:
	if unit == null or not is_instance_valid(unit) or not hypo.has(unit):
		return false
	var h := hypo[unit] as _Hypo
	if not h.has_copy():
		return false
	return Unit.fell_rank(h.state.lifecycle_state) > Unit.fell_rank(h.start_lifecycle) or (h.state.in_crisis and not h.start_in_crisis)

# Does this pass change the unit at all -- WHO the readout is for (#354). Wholly internal to the
# hypo, so the answer is settled when the plan is and cannot go false as execution applies the very
# damage it predicted. That is the whole bug: asked against live HP, each bar switched off at the
# instant its own hit landed.
#
# Asking the RAW threaded number rather than the displayed one also fixes the boundary the display
# clamp hides: a unit at 1 HP felled by this pass threads to zero-or-below and shows as 1, so the
# two displayed numbers collide and "differs from current" reported no change at all. Same shape at
# CRISIS_REVIVE_HP, where the hypo's hp lands back on the number it started from and only the crisis
# flag moves -- which is what plan_fells is doing in this expression.
static func plan_changes(unit: Unit, hypo: Dictionary) -> bool:
	if unit == null or not is_instance_valid(unit) or not hypo.has(unit):
		return false
	var h := hypo[unit] as _Hypo
	if not h.has_copy():
		return false
	return h.state.get_current_hp() != h.start_hp or plan_fells(unit, hypo)

# THE WRITE DOOR (#1480): the hypo a pass threads a unit through, seeded on first touch. Its `.state`
# is the pass's copy of the body, made on first touch of THAT, so a unit the pass only moves is never
# copied. Every write to a body inside a pass goes through `_hypo_for(unit, hypo).state`.
static func _hypo_for(unit: Unit, hypo: Dictionary) -> _Hypo:
	if not hypo.has(unit):
		var h := _Hypo.new()
		h.unit = unit
		h.position = unit.get_projected_destination()
		var live := _live_state(unit)
		h.start_hp = live.get_current_hp()
		h.start_lifecycle = live.lifecycle_state
		h.start_in_crisis = live.in_crisis
		hypo[unit] = h
	return hypo[unit]

# THE READ DOOR (#1480): the body as this pass leaves it -- the copy where the pass has written one,
# the live body where it has not (nothing in a resolve writes live, R2, so the two agree until a
# write). Read-only: it never seeds an entry or makes a copy, so asking cannot alter the pass.
static func state_of(unit: Unit, hypo: Dictionary) -> UnitState:
	var h := hypo.get(unit) as _Hypo
	if h != null and h.has_copy():
		return h.state
	return _live_state(unit)

# state_of for a unit that may be absent or freed: null then. What a reader holding a maybe-gone actor
# asks (a counter's, a payload's thrower, Conduction's).
static func body_of(unit: Unit, hypo: Dictionary) -> UnitState:
	if unit == null or not is_instance_valid(unit):
		return null
	return state_of(unit, hypo)

# The hypo as it stands NOW, for a reader that needs this moment of the pass rather than its end
# (ResolvedPlan.prefix_hypo, #1529): each unit where the pass has put it, and its OWN copy of the body
# where the pass has made one, so the rest of the pass cannot write into it. Read through the doors above.
static func snapshot_hypo(hypo: Dictionary) -> Dictionary:
	var out := {}
	for unit: Unit in hypo:
		var h := hypo[unit] as _Hypo
		var s := _Hypo.new()
		s.unit = h.unit
		s.position = h.position
		s.start_hp = h.start_hp
		s.start_lifecycle = h.start_lifecycle
		s.start_in_crisis = h.start_in_crisis
		if h.has_copy():
			s._copy = h.state.copy()
		out[unit] = s
	return out

# The one place a pass reaches a LIVE body: the doors above come through here. It reads `_state`, past
# Unit.state's seal (#1480 stage 4), which is what makes every other live read inside a pass loud.
static func _live_state(unit: Unit) -> UnitState:
	return unit._state

# `source`, a weapon `unit` carries, in its hand for this pass (#929's carried-weapon preview): its
# copy holds its own twin of it, found by inventory index (UnitState.copy keeps the order), through
# the one equip gate. The live hand never moves. False when the gate refuses.
static func hold_in_hand(unit: Unit, source: EquippableData, hypo: Dictionary) -> bool:
	var live := _live_state(unit)
	if source == null or source == live.equipped_weapon:
		return true
	var at := live.inventory.find(source)
	if at == -1:
		return false
	var body := _hypo_for(unit, hypo).state
	var twin := body.inventory[at] as EquippableData
	return twin != null and body.equip(twin)

# Per-unit threaded hypothetical (R4). THE BODY IS THE COPY (#1480): `state` is a copy of the unit's
# whole UnitState, written only through the doors the live body uses (the rung, the limb and its strip,
# the element states with their paired effects, a carried weapon's tank), so every read later in the pass
# -- DEF, max HP, a stat's blend, the kit, weight, the ladder -- meets the body execution will have.
# Target and actor alike (stage 4): a unit maimed or chilled earlier in its own pass acts with what it
# has left. Every number is computed once and frozen onto the ResolvedOutcome; playback is pure (R3).
#
# What is NOT body stays beside it: where the pass has put the unit (`position`, the attack prefix
# plus every shove), and the baselines a readout compares the copy against (`start_*`). Tiles are not
# here at all: they are the plan's other half, ResolvedPlan.tiles (#1498).
#
# The copy outlives the pass on ResolvedPlan.hypo, so a readout drawn after it reads the planned body
# through state_of. An effect a QUEUED order applies (a buffing carving, a tonic) would land on the
# copy like any other; the order that applies one is #113's payload.
class _Hypo:
	var unit: Unit
	var position: Vector2i
	# Where the unit stood when this hypo was seeded (#354). The copy below is written as the pass
	# resolves, so without these the question "did this pass MOVE the unit" can only be asked against
	# the live board — which drifts the moment execution starts applying what the plan predicted.
	var start_hp := 0
	var start_lifecycle: Unit.LifecycleState = Unit.LifecycleState.ACTIVE
	var start_in_crisis := false
	var _copy: UnitState = null
	# The pass's copy of the body, made on first touch.
	var state: UnitState:
		get:
			if _copy == null:
				_copy = PlanResolver._live_state(unit).copy()
			return _copy

	func has_copy() -> bool:
		return _copy != null

# Cell-effect stage (#50 / the #47 cell-effect channel). A map-hitting attack deposits its
# element(s) across EVERY cell of its blast footprint — AoE parity with damage, which already
# hits every affected cell. Terrain reactions turn each into tile-state changes (FIRE on a tree ->
# BURNING), and may release gas; an attack that authors gas leaves it on every struck cell too (#508),
# and one that authors a tile effect lays it on its own effect tiles (#894, _lay_tile_effect).
# A reaction on a UNIT releases its gas from _resolve_one instead (_release_reaction_gas, #1329).
# Pure like the rest of the pass — reads the board snapshot, returns one ResolvedCellEffect per cell
# that changes. Empty when nothing does: no gas, and a unit-only attack, no element, or no reaction.
#
# THE TILES ARE READ AS THE PASS LEAVES THEM (#1332, #1498): `board` is the pass's own ground, every
# volley landed so far and none of this one's (ruling 3) -- exactly what playback will have landed
# before this volley lands (ResolvedPlan.play_landing). So a Gust blows the steam a douse queued ahead
# of it, a second Gust moves what the first blew in, and fire on water an earlier volley froze melts it.
# The ATTACKER is read as the pass has left it (#1480 stage 4): its elements and its shove come off its copy.
static func _resolve_cell_effects(action: AttackAction, board: BoardContext, terrain_reactions: Array[TerrainReaction],
		hypo: Dictionary = {}) -> Array[ResolvedCellEffect]:
	var effects: Array[ResolvedCellEffect] = []
	var attacker := action.actor
	if attacker == null or not is_instance_valid(attacker):
		return effects
	# Three halves with different gates. The ELEMENT reacts with the GROUND only on a map-hitting
	# attack, and with the AIR over every struck cell whatever Targets says (TerrainReaction.in_the_air,
	# #1335); the attack's own GAS (#508) lands whatever Targets says too (AttackData.gases' note).
	var elements := source_elements(action, hypo)
	var ground: Array[Elemental.Element] = []
	if _source_hits_map(action):
		ground = elements
	var fired := action.fired_attack
	var leaves_gas := fired != null and not Gas.released(fired.gases).is_empty()
	# ...and its TILE EFFECT (#894), on tiles of its own (AttackAction.effect_cells), whatever Targets says.
	var lays := fired != null and fired.tile_effect_state() != Terrain.TileState.NONE
	# ...and its TIME MARKS (#1311): a Still or Quicken marks every tile it struck, whatever Targets says.
	var marks := _time_marks_of(fired)
	if elements.is_empty() and not leaves_gas and not lays and marks.is_empty():
		return effects
	# What each struck tile's dispersal carries off, by where it lands (#1332). Every tile is read
	# before anything moves, and landed only after the loop, so a cloud across a struck line shifts
	# intact rather than eating itself.
	var blown: Array[Dictionary] = []   # {"to": Vector2i, "gas": int}
	# Gas released on a tile that cannot hold it, by where it spills (#1537), landed with the pushes.
	var spilled: Array[Dictionary] = []   # {"from": Vector2i, "gas": Dictionary[Gas.Kind, int]}
	var at: Dictionary[Vector2i, ResolvedCellEffect] = {}
	# The deposit lands on the tiles the attack STRUCK -- every one, occupied or not -- as stamped by
	# whoever built the volley (#1057). Not re-derived from Reach: a single-target swing stops at its
	# victim, and who that was is this pass's answer, gone by the time anything could re-ask; and a
	# watch shot's geometry was frozen when it armed. Once per tile, however often a path revisits it.
	# The AIR half reaches further: every cell a shock's current ran through as well (#1335, ozone), off
	# the volley's stamped tree, never re-derived. The ground and the attack's own gas stay on what it struck.
	var struck := {}
	for cell in action.struck_cells:
		struck[cell] = true
	var cells: Array[Vector2i] = action.struck_cells.duplicate()
	for cell in _current_cells(action):
		if not struck.has(cell):
			cells.append(cell)
	var laid := {}
	if lays:
		for cell in action.effect_cells:
			laid[cell] = true
			if not cells.has(cell):
				cells.append(cell)
	for cell in cells:
		var effect: ResolvedCellEffect = null
		var gas_here := board.gas_at(cell)
		if struck.has(cell) and not ground.is_empty():
			effect = _resolve_cell_effect_at(cell, ground, board, terrain_reactions)
		if not elements.is_empty():
			effect = _resolve_air_at(cell, elements, board, terrain_reactions, effect, gas_here)
		if effect != null and effect.gas_cleared and gas_here != 0:
			var landing := _gas_landing(action, cell, board, hypo)
			if landing != cell:
				blown.append({"to": landing, "gas": gas_here})
		if leaves_gas and struck.has(cell):
			if effect == null:
				effect = ResolvedCellEffect.new()
				effect.cell = cell
			effect.add_gases(fired.gases)
		# Gas lies only where it could travel (GasSpread.holds_gas), whoever released it -- so the
		# preview never promises gas the board would not hold (Law #2). Released on a tile that cannot
		# hold it, it spills to the tile's open sides (GasSpread.released_onto, #1537), landed below.
		if effect != null and not effect.gas_added.is_empty() and not GasSpread.holds_gas(cell, board):
			spilled.append({"from": cell, "gas": effect.gas_added.duplicate()})
			effect.gas_added.clear()
			if effect.states_added.is_empty() and effect.states_removed.is_empty() and not effect.gas_cleared:
				effect = null
		if laid.has(cell):
			effect = _lay_tile_effect(cell, fired, board, effect)
		if not marks.is_empty() and struck.has(cell):
			effect = _mark_time(cell, marks, effect)
		if effect != null:
			effect.cause = action
			effects.append(effect)
			at[cell] = effect
	# A push is the clear above plus an ordinary deposit where the gas lands, so every reader of the
	# channel already folds it. A tile it lands on that this hit struck takes it in that tile's own
	# effect, after its own gas has gone (ResolvedCellEffect folds the clear first). A spill lands the
	# same way, its full levels on every open side (#1537).
	for push: Dictionary in blown:
		var packed: int = push["gas"]
		var landing := _arrival(push["to"], action, at, effects)
		for kind: Gas.Kind in Gas.kinds_in(packed):
			landing.add_gas(kind, Gas.level_in(packed, kind))
	for spill: Dictionary in spilled:
		var gas: Dictionary = spill["gas"]
		for to in GasSpread.released_onto(spill["from"], board):
			var landing := _arrival(to, action, at, effects)
			for kind: Gas.Kind in gas:
				landing.add_gas(kind, gas[kind])
	return effects

# The effect gas arriving on `to` lands in (#1332, #1537): that tile's own effect when this hit made
# one, else a new one caused by the hit, recorded in both lists.
static func _arrival(to: Vector2i, action: AttackAction, at: Dictionary[Vector2i, ResolvedCellEffect],
		effects: Array[ResolvedCellEffect]) -> ResolvedCellEffect:
	var effect: ResolvedCellEffect = at.get(to, null)
	if effect == null:
		effect = ResolvedCellEffect.new()
		effect.cell = to
		effect.cause = action
		effects.append(effect)
		at[to] = effect
	return effect

# Where the gas a hit clears from `cell` comes to rest (#1332): as far as the hit SHOVES (_shove_length,
# the wind's say included, #1660), along the shove's own direction, so a body and the gas it stands in
# fly together. Gas weighs nothing, so no
# weight band holds it. It walks tile by tile through GasSpread.can_cross -- the round's spread rule,
# so a wall, a tree, a sheer ledge or a hole stops it -- and rests on the last tile it reached. Past the
# board's edge is open sky (#1638): a step off the board carries it away. `cell` itself when it comes to
# rest nowhere: a hit that shoves nobody, the origin's own tile, gas pinned against a wall, or gas
# blown off the board. That gas disperses.
static func _gas_landing(action: AttackAction, cell: Vector2i, board: BoardContext, hypo: Dictionary) -> Vector2i:
	var dir := _shove_direction(action, cell)
	if dir == Vector2i.ZERO:
		return cell
	var pos := cell
	for _i in range(_shove_length(action, cell, board, hypo)):
		var next := pos + dir
		if GasSpread.off_board(next, board):
			return cell   # no tile and not a hole: past the edge (is_void_at's rect)
		if not GasSpread.can_cross(pos, next, board):
			break
		pos = next
	return pos

# An attack's TILE EFFECT on one of its effect tiles (#894), folded into `effect` (created if there was
# none): the state it lays, with the attack's life for ground that gives none -- the store decides
# which clock runs (TerrainStateManager.apply). Refused on OPEN WATER as this cell's own reactions
# leave it, so fire laid where the same hit melts the ice fizzles with the rest (dev, 2026-10-30).
# A hole never gets here: the effect tiles are trimmed to what has a surface (Reach.surfaced).
static func _lay_tile_effect(cell: Vector2i, attack: AttackData, board: BoardContext,
		effect: ResolvedCellEffect) -> ResolvedCellEffect:
	var held := board.tile_states_at(cell)
	if effect != null:
		held = TerrainStateManager.fold(held, effect)
	if Terrain.open_water_of(board.terrain_kind_at(cell), held):
		return effect
	var state := attack.tile_effect_state()
	if effect == null:
		effect = ResolvedCellEffect.new()
		effect.cell = cell
	if not effect.states_added.has(state):
		effect.states_added.append(state)
	effect.state_turns[state] = attack.tile_effect_turns
	return effect

# The marks a Still or Quicken lays (#1311): a carving's, none for anything else.
static func _time_marks_of(attack: AttackData) -> Dictionary[String, Vector2i]:
	var carving := attack as TransmutationData
	if carving == null:
		var none: Dictionary[String, Vector2i] = {}
		return none
	return carving.time_marks()

# The time marks on one struck tile (#1311), folded into `effect` (created if there was none). The store
# keeps them only where there is ground, as it keeps a state (TerrainStateManager.apply).
static func _mark_time(cell: Vector2i, marks: Dictionary[String, Vector2i],
		effect: ResolvedCellEffect) -> ResolvedCellEffect:
	if effect == null:
		effect = ResolvedCellEffect.new()
		effect.cell = cell
	effect.time_marks.merge(marks, true)
	return effect

# The cells a shock's CURRENT ran through (#1335): both ends of every link the volley stamped
# (AttackAction.arc_links), each once, in link order. Empty on anything that carries no shock.
static func _current_cells(action: AttackAction) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for link: Conduction.Link in action.arc_links:
		if not out.has(link.from):
			out.append(link.from)
		if not out.has(link.to):
			out.append(link.to)
	return out

# One cell's terrain reaction: match the incoming elements against the tile's kind and return the
# resolved deposit, or null when no reaction fires there. The GROUND half: a reaction in the air is
# _resolve_air_at's.
static func _resolve_cell_effect_at(cell: Vector2i, elements: Array[Elemental.Element], board: BoardContext, terrain_reactions: Array[TerrainReaction]) -> ResolvedCellEffect:
	var kind := board.terrain_kind_at(cell)
	var held := board.tile_states_at(cell)
	var made_of := board.made_of_at(cell)
	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	var fired := false
	for reaction in terrain_reactions:
		if reaction.in_the_air or not reaction.fires_for(elements):
			continue
		# The kind/state gate is the reaction's own predicate — shared with the tile hover card's
		# interaction list (#135), so the card can never promise a deposit this filter refuses.
		if not reaction.applies_to_tile(kind, held, made_of):
			continue
		_fire_into(effect, reaction)
		fired = true
	return effect if fired else null

# The AIR half (#1335): the reactions that happen over the cell, folded into `effect` (created when a
# reaction fires and there was none). Same gates as the ground's, plus a dispersal's own: only where
# the cell holds gas, `gas_here` being that gas as the pass leaves it (#1332).
static func _resolve_air_at(cell: Vector2i, elements: Array[Elemental.Element], board: BoardContext,
		terrain_reactions: Array[TerrainReaction], effect: ResolvedCellEffect, gas_here: int) -> ResolvedCellEffect:
	var kind := board.terrain_kind_at(cell)
	var held := board.tile_states_at(cell)
	var made_of := board.made_of_at(cell)
	for reaction in terrain_reactions:
		if not reaction.in_the_air or not reaction.fires_for(elements) \
				or not reaction.applies_to_tile(kind, held, made_of):
			continue
		if reaction.disperses_gas and gas_here == 0:
			continue
		if effect == null:
			effect = ResolvedCellEffect.new()
			effect.cell = cell
		_fire_into(effect, reaction)
	return effect

# What one fired terrain reaction leaves in a cell's effect, ground or air. An added state's authored
# turns are its own life (#1635), the longer winning (ElementalReaction's rule); a fuel ground's clock
# still outranks it at apply (TerrainStateManager._start_timer).
static func _fire_into(effect: ResolvedCellEffect, reaction: TerrainReaction) -> void:
	for s in reaction.add_tile_states:
		if not effect.states_added.has(s):
			effect.states_added.append(s)
		if reaction.add_state_turns.has(s) and reaction.add_state_turns[s] > effect.state_turns.get(s, -1):
			effect.state_turns[s] = reaction.add_state_turns[s]
	for s in reaction.remove_tile_states:
		if not effect.states_removed.has(s):
			effect.states_removed.append(s)
	if reaction.disperses_gas:
		effect.gas_cleared = true
	effect.add_gases(reaction.gases)
	if reaction.popup != "":
		effect.popups.append(reaction.popup)
	if reaction.icon != null:
		effect.icons.append(reaction.icon)
