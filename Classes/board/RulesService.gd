extends Object
class_name RulesService

# Single source of truth for board-legality rules: movement reach, pathing, and
# attack-victim gathering. Extracted from game.gd so the game and the headless
# PlaySession share ONE implementation (protects Law #2 — the queue never lies).
# Pure functions of (unit, BoardContext); no node-tree or input dependencies.

const CANNOT_WALK_TILE := 99
const OUT_OF_MAP_TILE := 999
const UNREACHABLE := 999999   # path_hops' "no route to here"; any real hop count is far below
const NEIGHBOURS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

# May a unit be PLACED here? spawn_unit's gate, and the pre-mission phase's on both hosts (#46):
# on the map, somewhere a unit may stand (unless it is a body, #116), and nobody already there.
static func can_spawn_at(board: BoardContext, cell: Vector2i, is_body := false, body: UnitState = null) -> bool:
	return spawn_block_reason(board, cell, is_body, body) == ""

# WHY can_spawn_at refuses -- "" means it does not. Its own function so BoardLint can say which
# clause a unit fails without re-asking any of them (#1432).
static func spawn_block_reason(board: BoardContext, cell: Vector2i, is_body := false, body: UnitState = null) -> String:
	if board.grid.get_cell_tile_data(cell) == null:
		return "That cell is off the map."
	var stand := stand_block_reason(board, cell, body, is_body)
	if stand != "":
		return stand
	if board.unit_at_cell(cell) != null:
		return "Another unit already stands there."
	return ""

# The gate's TERRAIN clause, alone (#1597): may this body stand on this cell's ground? Handed a body it
# asks can_traverse, so a Water Walker stands on water; with none (a cell judged before any unit
# exists) it asks the cell-only is_walkable. A body (#116) is never asked. Both loaders ask it AFTER a
# unit's saved state lands (ScenarioUnitEntry.stand_block_reason), since a saved job is part of the body.
static func stand_block_reason(board: BoardContext, cell: Vector2i, body: UnitState = null, is_body := false) -> String:
	if is_body:
		return ""
	var stands := board.is_walkable(cell) if body == null else can_traverse(cell, body, board)
	return "" if stands else "Nothing may stand on that cell."

# May a unit be placed here WHILE A PLAN IS QUEUED (#1432)? can_spawn_at, and no queued plan ends a
# unit here either: the cell is taken if someone stands on it now OR will once the plan runs. The dev
# tools place mid-battle, and both halves are real there -- a unit dropped on a queued destination
# breaks that move, and one dropped on the cell its unit plans to leave blocks it. A load or a
# deployment has no plan, so there this is can_spawn_at exactly. The dev cursor and every dev
# placement ask it, so the cursor cannot promise a cell the click refuses.
static func can_place_at(board: BoardContext, cell: Vector2i) -> bool:
	return can_spawn_at(board, cell) and board.projected_unit_at_cell(cell) == null

# WHY this unit may not act at all -- "" means it is standing. Downed, drowning (#1657) and dead units
# can't be commanded (will-and-death.md). Its own question because the order chokepoint asks it without
# the faction half: the AI's preview queues enemy orders on the player's turn (#662).
static func standing_block_reason(unit: Unit) -> String:
	if unit.is_drowning():
		return "%s is drowning." % unit.get_unit_name()
	if not unit.is_active():
		return "%s is down." % unit.get_unit_name()
	return ""

# WHY this unit may not be commanded right now -- "" means it may. game.can_control's board half,
# which the headless Play API's dock verbs ask too (#46): standing, and on the side whose turn it is.
# Says nothing about whether its squad has acted -- the inspect dock works after that.
static func command_block_reason(unit: Unit, active_faction: Team.Faction) -> String:
	var down := standing_block_reason(unit)
	if down != "":
		return down
	if unit.get_faction() != active_faction:
		return "%s is not on the side whose turn it is." % unit.get_unit_name()
	return ""

# May THIS unit traverse this cell's TERRAIN? BoardContext.is_walkable answers the cell-only form
# ("may a unit stand here", #109); this is the per-unit layer on top, and #115 made it the ONE
# home for that layer — movement_cost and path_hops had been deciding separately,
# so Waterwalk worked when a unit moved alone and silently stopped working when it moved with its
# squad.
#
# Deliberately says NOTHING about occupancy. An enemy body blocks a MOVE (movement_cost adds that
# below) but is not a terrain fact and moves every turn — a connectivity field must see through it.
#
# Takes the BODY (#1480), like every rule here that reads one: a pass hands its copy, so a shove after
# a strip asks the kit the body has then. A caller holding a Unit passes `unit.state`.
static func can_traverse(cell: Vector2i, body: UnitState, board: BoardContext) -> bool:
	if board.is_walkable(cell):
		return true
	# Reached only when the cell is ALREADY impassable, so the ability lookup stays off the hot path
	# for ordinary ground (it used to be computed for every cell — see docs/performance.md).
	return _waterwalks(cell, body, board)

# Waterwalk (Movement, docs/design/jobs.md "The ability chassis"): ignores water's impassability for
# the holder — the same shape as is_walkable's FROZEN bypass, just per-unit instead of per-cell.
# can_traverse's clause, and held_by_ice's (#1506), which asks it of the water under the ice.
static func _waterwalks(cell: Vector2i, body: UnitState, board: BoardContext) -> bool:
	return board.terrain_kind_at(cell) == Terrain.Kind.WATER \
		and body.has_live_ability(Abilities.Id.WATERWALK)

# Does this cell DROWN this unit — water it cannot stand on (#116)? One answer for all three sites a
# shove asks it: where the flight stops, whether the landing goes under, and where a tumble ends --
# and for the fourth, since #922: whether the ground a pass's deposits leave has gone out from under
# a unit standing on it (PlanResolver.settle_landing, before and after each landing), and a walker
# stepping onto water a walk shot melted (PlanResolver.resolve_move, #1498).
#
# It REPEALS #115's declared exception ("a shove asks the cell-level is_walkable, never the per-unit
# can_traverse — being thrown is not walking"), which was harmless while water STOPPED a shove:
# bracing a Waterwalker against water braced everyone. Water SWALLOWS now, and the cell-level
# question would drown a unit that walks on water. So the per-unit answer is the right one here, and
# one comparison settles four cases — deep water takes an ordinary unit, a Waterwalker stands on it,
# a FROZEN cell catches the shove (can_traverse already reads tile state, #109), and shallow water
# is walkable, so nothing happens at all.
static func drowns_in(cell: Vector2i, body: UnitState, board: BoardContext) -> bool:
	return board.terrain_kind_at(cell) == Terrain.Kind.WATER \
		and not can_traverse(cell, body, board)

# Does OCCUPYING this cell SOAK this unit? drowns_in's sibling, and a different question: that one
# asks whether the water is over your head, this one only whether you are in it. Shallow and deep
# both wet, because depth is walkability and being wet does not care -- so a wade and a drowning
# deposit the same state and #116's two water tiles need no third answer.
#
# Two exemptions, each honouring a rule that already exists:
#   Waterwalk -- the holder "stands on the surface instead" (Glossary's WATER_TILE entry). Asked of
#                the ABILITY, not through can_traverse, which answers this for deep water and not
#                for shallow -- shallow is walkable to everyone.
#   FROZEN    -- ice is dry ground (dev, 2026-09-10): the cell half, BoardContext.is_open_water
#                (#1444). Read the ground AS IT STANDS WHEN THE UNIT ARRIVES: cell effects apply
#                after the whole attack phase (OrderExecutor), so a lake THIS pass froze is still
#                water when this pass's shove lands in it, and a walk or a shove reads the live
#                store. drowns_in reads live for the same reason. The one caller asking AT the
#                deposits' moment -- a unit the melt sinks (#922) -- is handed the landed board
#                instead, which is the same rule, not an exception to it.
static func wets_in(cell: Vector2i, body: UnitState, board: BoardContext) -> bool:
	return board.is_open_water(cell) and not body.has_live_ability(Abilities.Id.WATERWALK)

# Is the ice all that holds this body up (#1506)? drowns_in asked of the water UNDER a FROZEN cell:
# the tile's own walkability (GridUtils.walkable_of, BoardContext.is_walkable's tile half) and
# can_traverse's Waterwalk clause. A thaw would sink a body here, and a body awaiting rescue is drawn
# frozen into the ice. Asks nothing of the lifecycle: the caller does.
static func held_by_ice(cell: Vector2i, body: UnitState, board: BoardContext) -> bool:
	return board.has_tile_state(cell, Terrain.TileState.FROZEN) \
		and board.terrain_kind_at(cell) == Terrain.Kind.WATER \
		and not GridUtils.walkable_of(board.grid.get_cell_tile_data(cell)) \
		and not _waterwalks(cell, body, board)

# What standing here costs THIS unit at end of turn (#892). Terrain.occupant_damage answers the
# cell-only form; this is the per-unit layer over it, exactly as can_traverse is over is_walkable --
# and for #115's reason rather than by analogy: the burn is derived TWICE (the queue's forecast per
# squad, the end-of-turn pass per faction), so an immunity either of them owned privately is one the
# other lies about. Law #2 -- the number previewed is the number dealt.
#
# Takes the STATES rather than a cell, because the two callers hold different ones: the pass reads
# the live store, the forecast reads its own pass's planned tiles (ResolvedPlan.tiles, #1498).
#
# is_burning is asked FIRST, and not only because the only damaging ground is fire: is_immune_to
# walks jobs, worn armour and every mod on every contributing weapon, and this runs per unit on every
# queue refresh -- can_traverse's hot-path lesson. It is also the FIRST reading in the
# TileState -> Element direction (TerrainReaction bridges the other way), which Terrain.gd's header
# calls out as the two vocabularies staying apart until something explicitly crosses them.
static func occupant_damage_for(body: UnitState, states: Array[Terrain.TileState]) -> int:
	if Terrain.is_burning(states) and body.is_immune_to(Elemental.Element.FIRE):
		return 0
	return Terrain.occupant_damage(states)

# The gas's twin (#1331): what standing in this kind at this level costs this unit at its end of turn --
# the rules file's damage at that level, zero for a unit insulated against its damage_element. The
# forecast, the pass (both through TileHitAction.gas_hits) and the AI's hazard read ask this one rule.
# The authored number (GasRules.scald_at) is read first, so a gas that deals nothing never asks the unit.
static func gas_damage_for(body: UnitState, kind: Gas.Kind, level: int) -> int:
	var damage := GasRules.scald_at(kind, level)
	if damage <= 0 or body.is_immune_to(GasRules.for_kind(kind).damage_element):
		return 0
	return damage

# Every gas on one cell (`packed`, Gas.with_level's form), summed -- what AITactics._is_hazard asks.
static func gas_damage_at(body: UnitState, packed: int) -> int:
	var total := 0
	for kind: Gas.Kind in Gas.kinds_in(packed):
		total += gas_damage_for(body, kind, Gas.level_in(packed, kind))
	return total

# May this unit step FROM one cell TO an orthogonally adjacent one (#257)? The EDGE question, and
# the reason elevation needs one at all: can_traverse above answers "may this unit be on that cell",
# which cannot express "only via a ramp, and only along the ramp's slope".
#
# The rule is platforms-and-ramps, NOT Z arithmetic (dev reframe, docs/design/verticality.md): the
# only height maths here is equality and one LEVEL either way. A cliff of five is a staircase of
# five ramp cells or it is not climbable at all.
#
# A ramp's own elevation is its LOW side, so the climb happens LEAVING it and the descent happens
# ENTERING it -- which is why the two height clauses look at opposite cells.
#
# Takes the BODY, as can_traverse does (#1499): the walk below hands it in, once per walk.
static func can_step(from: Vector2i, to: Vector2i, body: UnitState, board: BoardContext) -> bool:
	if not can_traverse(to, body, board):
		return false
	return height_step_ok(from, to, board)

# The height core of the edge question, extracted (#258) so melee's STEP rule ("same step, or a
# facing half step" -- dev, 2026-08-20) and movement answer it identically.
#
# ASK THE EDGE (#427 slice 3): two cells connect when the edge they share has the same two corner
# heights read from either side. That single comparison replaces a height DELTA measured against a
# ramp's climb, and it is not a widening -- it is the same question asked where it actually lives.
# Everything the old clauses said falls out of it:
#
# - flat to flat at one height: both edges (h, h). Connects.
# - a sheer edge of ANY size, half a level included ("half height still blocks movement and melee
#   range" -- dev, 2026-08-23): (h, h) against (h+n, h+n). Refused, with no clause of its own.
# - a ramp to the platform it climbs to: its high edge is (h+climb, h+climb) and so is the
#   platform's. Connects at whatever the ramp itself climbs, so the 45 and 26.6 degree slopes need
#   no separate arithmetic.
# - NO SIDEWAYS ENTRY, which used to be two guards in can_step: a north-rising ramp's east edge is
#   (high, low) against a flat neighbour's (low, low). Refused by the same comparison, so
#   Terrain.is_on_rise_axis is DELETED rather than relaxed.
#
# And one thing it says that the guards did not, which is a dev ruling rather than a side effect
# ("let's allow it. I'll feel test that afterwards" -- 2026-08-23): two ADJACENT SLOPES whose
# surfaces genuinely meet along the edge between them connect, so a unit may walk ACROSS a
# continuous slope rather than only up and down it. tests/rules/test_can_step.gd pins that
# explicitly, because both older sideways cases put a ramp beside FLAT ground and keep passing here.
static func height_step_ok(from: Vector2i, to: Vector2i, board: BoardContext) -> bool:
	var step := to - from
	return Terrain.edge_of_corners(board.corners_at(from), step) \
		== Terrain.edge_of_corners(board.corners_at(to), -step)

static func movement_cost(from: Vector2i, cell: Vector2i, unit: Unit, board: BoardContext) -> int:
	var data := board.grid.get_cell_tile_data(cell)
	if data == null:
		return OUT_OF_MAP_TILE
	# Takes `from` since #257: legality is an EDGE question. Deliberately REQUIRED rather than an
	# optional defaulting to `cell` -- an optional would give one question two answers depending on
	# who called, which is the exact drift #102 was built to end.
	if not can_step(from, cell, unit.state, board):
		return CANNOT_WALK_TILE
	if not board.grid.get_used_rect().has_point(cell):
		return OUT_OF_MAP_TILE

	if blocks_passage(unit, board.unit_at_cell(cell)):
		return CANNOT_WALK_TILE

	return board.move_cost_at(cell)

# The two occupancy questions, split because they have DIFFERENT answers and both already existed
# inline (#127 pulled them out so AITactics can ask them instead of re-deriving them; each still has
# exactly one definition). Both take the occupant rather than a cell -- the callers have already
# paid for the unit_at_cell scan, which is linear.
#
# May `mover` PASS THROUGH a cell holding `occupant` (null = empty)? Only a still-standing enemy
# stops you: a downed body is stepped over (#122), and any ally is squeezed past.
static func blocks_passage(mover: Unit, occupant: Unit) -> bool:
	if occupant == null:
		return false
	return Team.is_enemy(mover.get_faction(), occupant.get_faction()) and not occupant.awaits_rescue()

# May `mover` STAND on it? Stricter: only a squadmate's cell is shareable, because squads rotate
# through each other on purpose. This is compute_move_range's destination filter.
static func is_standable_for(mover: Unit, occupant: Unit) -> bool:
	return occupant == null or mover.squad.get_members().has(occupant)

# Where compute_move_range centres a unit's cohesion leash when the caller names no cell: its leader's
# PROJECTED destination. A leader walks no leash, so its own cell stands in, unread. One spelling so a
# caller keyed on it (game.move_mode_range_for) cannot drift from what the search reads.
static func leash_centre(unit: Unit) -> Vector2i:
	if unit.is_leader():
		return unit.movement.cell
	return unit.squad.get_leader().get_projected_destination()

static func compute_move_range(unit: Unit, board: BoardContext, leader_cell = null,
		leash: Dictionary = {}) -> Dictionary:
	var start := unit.movement.cell
	var max_cost := unit.get_mov()

	var frontier: Array[Vector2i] = [start]
	var cost_so_far := {}
	var came_from := {}

	cost_so_far[start] = 0
	came_from[start] = start

	# Label-correcting search — no priority ordering needed: a cell that later gets a
	# cheaper cost is re-appended and re-relaxed (the strict `<` check below), so
	# distances converge exactly. The old per-pop frontier sort compared stale
	# enqueue-time costs anyway, and cost O(n log n) per iteration for nothing.
	while frontier.size() > 0:
		var current_cell: Vector2i = frontier.pop_front()

		for dir in NEIGHBOURS:
			var next: Vector2i = current_cell + dir
			var move_cost: int = movement_cost(current_cell, next, unit, board)

			if move_cost > CANNOT_WALK_TILE:
				continue
			if not board.grid.get_used_rect().has_point(next):
				continue

			var new_cost: int = cost_so_far[current_cell] + move_cost
			if new_cost > max_cost:
				continue
			if cost_so_far.has(next) and new_cost >= cost_so_far[next]:
				continue

			cost_so_far[next] = new_cost
			came_from[next] = current_cell
			frontier.append(next)

	var reachable := {}
	var squad_unreachable := {}

	var leader_pos: Vector2i = leader_cell if leader_cell != null else leash_centre(unit)

	# One cohesion field for the whole filter loop (#151) -- bounded at COH, so cheaper than the
	# search above it. Leaders skip it entirely; the filter below is gated on not is_leader. `leash` is
	# that field when the caller already walked it round `leader_cell` for its own use (GroupMoveSolver);
	# a field always holds its center, so empty means not passed.
	var coh_field := leash
	if coh_field.is_empty() and not unit.is_leader():
		coh_field = SquadCohesion.field(unit.squad, leader_pos, unit, board)

	for cell in cost_so_far.keys():
		var other_unit := board.unit_at_cell(cell)

		# Occupancy FIRST: GroupMoveSolver reads squad_unreachable as its catch-up set, so that
		# bucket must not carry cells nobody can stand on. It used to be filled before these two.
		if not is_standable_for(unit, other_unit):
			continue

		if other_unit == unit:
			continue

		if not unit.is_leader() and not coh_field.has(cell):
			squad_unreachable[cell] = cost_so_far[cell]
			continue

		reachable[cell] = cost_so_far[cell]

	return {
		"reachable": reachable,
		"came_from": came_from,
		"squad_unreachable": squad_unreachable
	}

# The one cheapest-route tree's walk back from `goal`. Production asks route_to, which falls back to
# this when no watch is in play; a law keeps every other production caller off it (#920).
static func reconstruct_path(came_from: Dictionary, start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var current := goal

	while current != start:
		path.push_front(current)
		current = came_from[current]

	path.push_front(start)
	return path


# THE ROUTE A MOVE WALKS (#920; ruling 8 on #117): the fewest hostile watches set off, then the
# cheapest, then a fixed order -- over exactly the steps and the MOV budget compute_move_range
# searched, so every cell it reached (`range_info`, its answer) has a route here and the range a unit
# is shown never changes. A watch fires once, so what a route costs is WHICH watches it wakes, a fact
# about the route and not about any step on it: the search runs over (cell, watches spent so far).
# Entering a cell spends the first unspent watch that would fire on the mover there, in arm order --
# PlanResolver.watch_fires_at, the resolve's own predicate -- and the start cell spends nothing. With
# no watch able to fire anywhere in the range, it is the range's own tree, today's route exactly.
#
# Asked of the LIVE watches: a watch a squadmate's earlier walk in the same pass would spend still
# counts here, so the route errs toward the detour. Whatever it picks, the resolve walks the path the
# move stores, so the preview and the walk cannot disagree (Law #2).
static func route_to(unit: Unit, range_info: Dictionary, goal: Vector2i, board: BoardContext,
		safe := true) -> Array[Vector2i]:
	var start := unit.movement.cell
	var came_from: Dictionary = range_info.came_from
	if not safe:   # #1230: an AI unit whose profile does not route around watches walks the shortest way
		return reconstruct_path(came_from, start, goal)
	var fires := _watch_entries(unit, came_from, board)
	if fires.is_empty() or goal == start or not came_from.has(goal):
		return reconstruct_path(came_from, start, goal)

	var mov := unit.get_mov()
	var bounds := board.grid.get_used_rect()
	var origin := Vector3i(start.x, start.y, 0)
	var best := {origin: 0}
	var parent := {}
	var at_goal := {}   # spent mask -> true, for the states that reached the goal
	var frontier: Array[Vector3i] = [origin]
	while not frontier.is_empty():
		var state: Vector3i = frontier.pop_front()
		var cell := Vector2i(state.x, state.y)
		for dir in NEIGHBOURS:
			var next: Vector2i = cell + dir
			var step: int = movement_cost(cell, next, unit, board)
			if step > CANNOT_WALK_TILE or not bounds.has_point(next):
				continue
			var cost: int = best[state] + step
			if cost > mov:
				continue
			var spent: int = state.z
			for bit: int in fires.get(next, []):
				if spent & bit == 0:
					spent |= bit
					break
			var key := Vector3i(next.x, next.y, spent)
			if best.has(key) and cost >= best[key]:
				continue
			best[key] = cost
			parent[key] = state
			frontier.append(key)
			if next == goal:
				at_goal[spent] = true

	var pick := -1
	for spent: int in at_goal:
		if pick < 0 or _route_beats(spent, best[Vector3i(goal.x, goal.y, spent)], pick,
				best[Vector3i(goal.x, goal.y, pick)]):
			pick = spent
	var path: Array[Vector2i] = []
	var at := Vector3i(goal.x, goal.y, pick)
	while at != origin:
		path.push_front(Vector2i(at.x, at.y))
		at = parent[at]
	path.push_front(start)
	return path


# Fewer watches set off > cheaper > the lower mask (Law #1: a fixed order, nothing else).
static func _route_beats(spent: int, cost: int, b_spent: int, b_cost: int) -> bool:
	var count := _bit_count(spent)
	var b_count := _bit_count(b_spent)
	if count != b_count:
		return count < b_count
	if cost != b_cost:
		return cost < b_cost
	return spent < b_spent


static func _bit_count(bits: int) -> int:
	var count := 0
	while bits != 0:
		bits &= bits - 1
		count += 1
	return count


# Cell -> the watches that would fire on `unit` there, as bits in arm order (Watch.standing's order,
# the order a resolve searches them in). Only the watches that can fire somewhere in the range get a
# bit, so a board of watches the mover never meets costs nothing; empty means none can.
static func _watch_entries(unit: Unit, cells: Dictionary, board: BoardContext) -> Dictionary:
	var entries := {}
	var bit := 1
	for watch in Watch.standing(board.units):
		var hit := false
		for cell: Vector2i in cells:
			if PlanResolver.watch_fires_at(watch, unit, cell, {}):
				if not entries.has(cell):
					entries[cell] = []
				(entries[cell] as Array).append(bit)
				hit = true
		if hit:
			bit <<= 1
	return entries

# `occupant_at` is gather_path_victims' parameter, for its reason: empty is the board's projected
# answer, which every aim site wants, and a PAYLOAD (#1058) passes the resolver's threaded one,
# since it goes off mid-pass where only the aims' shoves have been published.
#
# The attacker is its BODY (#1480 stage 4): a resolve hands its copy, so whether allies are victims
# answers to what the pass has left fitted. Identity (who is hostile, who is self) is `.unit`.
static func gather_attack_victims(attacker: UnitState, affected_cells: Array[Vector2i], board: BoardContext, attack: AttackData, occupant_at := Callable()) -> Array[Unit]:
	var victims: Array[Unit] = []
	for cell in affected_cells:
		# One question, one lookup (#105): who ENDS UP here. The old dance (physical occupant ->
		# discard if it's moving away -> else who's moving in) reconciled the forward and reverse
		# answers by hand, and could not see a knocked-back unit at all.
		var unit: Unit = occupant_at.call(cell) if occupant_at.is_valid() else board.projected_unit_at_cell(cell)
		if unit == null or victims.has(unit):
			continue
		if is_attack_victim(attacker, unit, attack):
			victims.append(unit)
	return victims


# One path of a single-target swing, walked against who stands where: the tiles it struck, ending on
# its victim's when it took one, and that victim -- null when it took nobody.
class PathHit extends RefCounted:
	var cells: Array[Vector2i] = []
	var victim: Unit = null


# THE SINGLE-TARGET GATHER (#1054, #1057), gather_attack_victims' sibling: each walked path takes the
# first VALID occupant and stops there. is_attack_victim decides valid, so an ally the attack cannot
# hit is passed through (ruling 8) and a downed enemy is an ordinary target that absorbs the swing
# (ruling 9). No dedup across paths -- two paths reaching one unit are two hits (ruling 7).
#
# Occupancy is a PARAMETER (Unit.projected_cell's axes-as-parameters shape): an aim asks the board's
# projected answer and a watch shot asks the resolver's threaded one, so one rule has two sources of
# who is standing where and each caller states its own.
static func gather_path_victims(attacker: UnitState, paths: Array[Array], attack: AttackData,
		occupant_at: Callable) -> Array[PathHit]:
	var hits: Array[PathHit] = []
	for path in paths:
		var hit := PathHit.new()
		for cell: Vector2i in path:
			hit.cells.append(cell)
			var unit: Unit = occupant_at.call(cell)
			if is_attack_victim(attacker, unit, attack):
				hit.victim = unit
				break
		hits.append(hit)
	return hits

# Would this attack hit that unit if it ended up in the footprint? Split out of the gather so
# SquadPlanValidator asks the identical question with no board. Friendly fire is a property of the
# ATTACK BEING FIRED, not of whatever the attacker last aimed with (#102).
#
# A MAP-ONLY attack hits nobody (#1135), itself included -- asked ahead of hits_self so a map-only
# blast cannot fell its own caster. This is the gather every unit hit goes through, so no damage,
# state, shove or counter follows either. The one thing that still reaches a unit is a SHOCK's
# current, which is Conduction.caught's and deliberately tag-blind (dev, 2026-09-28). A null attack
# is bare fists, which hit units.
static func is_attack_victim(attacker: UnitState, unit: Unit, attack: AttackData) -> bool:
	if unit == null or not is_instance_valid(unit):
		return false
	if attack != null and not attack.hits_units():
		return false
	var who: Unit = attacker.unit if attacker != null else null
	if unit == who:
		return attack != null and attack.hits_self
	if who != null and can_target(who, unit):
		# A cast that only helps passes over an enemy (#113). A heal does not: it keeps its enemy splash (C8).
		return attack == null or not attack.is_helpful_cast()
	if attack == null:
		return false
	# Asked of the ATTACKER, not of the attack: a fitted mod may turn a volley's ally splash off
	# (#529), so whether allies are victims depends on what is fitted to the weapon firing.
	return attacker.attack_hits_allies(attack) if attacker != null else attack.hits_allies

# Hostility gate: never yourself, and only a faction you're at war with. Was
# CombatComponent.can_attack, which took the attacker as a parameter despite being an instance
# method on that very attacker — a static rule wearing a component's clothes.
static func can_target(attacker: Unit, target: Unit) -> bool:
	if attacker == target:
		return false
	return Team.is_enemy(attacker.get_faction(), target.get_faction())
	
# Downed allies orthogonally adjacent to where `unit` will END UP (projected position, so
# "move next to the body, then rescue" works). Faction-based, not squad-based — the downed
# unit was ejected into its own solo squad, but it's still on your team.
#
# BOTH sides are projected (#126). This used to project the rescuer and read the body's LIVE cell,
# which was correct only by accident — a downed unit could not move. A 0-damage shove can now
# reposition one, and half-projecting it gets the answer exactly backwards: the menu offers the body
# on the cell it is about to vacate, and refuses the rescue aimed where it will actually land.
# With a plan (#124), "downed" widens to "downed BY THE TIME THE RESCUE RUNS": an active squadmate
# the pass predicts will drop to a counter is a legal pickup, because rescues execute in the side
# channel after every hit has landed. Plan-less callers (the AI's builder) keep the live rule.
static func adjacent_downed_allies(unit: Unit, board: BoardContext, plan: ResolvedPlan = null) -> Array[Unit]:
	var result: Array[Unit] = []
	var origin := unit.get_projected_destination()
	for cell in GridUtils.cells_within_manhattan_range(origin, 1):
		if cell == origin:
			continue
		var other := board.projected_unit_at_cell(cell)
		if other == null or other == unit or not is_rescueable(other, plan, unit):
			continue
		if Team.is_enemy(unit.get_faction(), other.get_faction()):
			continue
		# Nowhere to drag it to is not a rescue (#116). Ordinary ground always has a landing — the
		# body's own cell — so this only ever refuses a body on footing it cannot hold, i.e. deep
		# water with no reachable bank. Offering it would preview a rescue execution cannot finish.
		if rescue_landings(unit, other, board).is_empty():
			continue
		result.append(other)
	return result

# The LIFECYCLE half of "may this unit be picked up?" -- one seam for the menu's candidate list,
# the queue-time gate and the validator (#124). With a plan the question is asked of the pass's END
# state (the resolver's threaded hypo): a body nothing touches stays DOWNED, a squadmate the plan
# predicts will drop reads DOWNED by then, and a body a later hit finishes reads DEAD and drops out.
# (A predicted MAIM is a down too -- the resolver threads it as the same lifecycle. A Crisis-armed
# ally at the gate predicts CRISIS and so is never a candidate -- it stands back up, #158.)
# Without a plan, the live board answers, exactly as before #124.
#
# And ONE rescue per body (#1567): a body the pass has already given to another rescuer
# (ResolvedPlan.rescued_by) is not this one's, since execution would meet it standing. `rescuer` is who
# asks; null asks the lifecycle alone. "" is a yes; the words are the row's.
static func rescue_block_reason(target: Unit, plan: ResolvedPlan, rescuer: Unit = null) -> String:
	if target == null or not is_instance_valid(target):
		return "Rescue target won't be down"
	if plan == null:
		return "" if target.awaits_rescue() else "Rescue target won't be down"
	if not Unit.awaits_rescue_in(PlanResolver.projected_lifecycle(target, plan.hypo)):
		return "Rescue target won't be down"
	var claimer: Variant = plan.rescued_by.get(target)   # untyped: a typed read of a freed ref throws (#149)
	if rescuer != null and is_instance_valid(claimer) and claimer != rescuer:
		return "%s is already picking them up" % (claimer as Unit).get_unit_name()
	return ""

# Its bool wrapper, for the candidate lists.
static func is_rescueable(target: Unit, plan: ResolvedPlan, rescuer: Unit = null) -> bool:
	return rescue_block_reason(target, plan, rescuer) == ""

# EVERY cell a rescue may put this body on (#116). A rescue puts a body somewhere it can STAND: from
# ordinary ground that is where it already lies, so the list is just that cell and nothing moves —
# every rescue before this ticket, unchanged. From ground it CANNOT stand on — deep water today, a
# thawed ice bridge later — the rescuer drags it clear, and these are the cells it may be dragged to.
# EMPTY means there is nowhere to drag it, which is what makes such a body UN-rescueable rather than
# rescued into a fizzle.
#
# A LIST rather than a pick since the dev's 2026-08-26 ruling: *"I would like all of the valid tiles
# to flash, and the user to select the tile to rescue to."* So the rule stops choosing and the player
# chooses — the AI and the Play API take entry [0], which is exactly the answer this returned when it
# was singular. Order is NEIGHBOURS declaration order, a fixed tie-break rather than a distance sort,
# because Law #1 wants one answer and nothing here asks a second question of a distance.
#
# Keyed on "can the body stand here", never on WATER: what a rescue asks about is the body's FOOTING,
# and a kind check would be a second answer that goes stale the first time anything else makes a cell
# unstandable.
#
# BOTH cells are projected (#126's rule for the whole rescue surface): a rescue runs in the side
# channel after every move and shove has landed, so it meets the body where the pass leaves it, from
# where the rescuer ends up.
#
# IDEMPOTENT once SquadManager has published a haul: `from` then reads the bank, which the body CAN
# stand on, so it short-circuits to that same one-entry list. Which is why the publisher clears last
# pass's projections first.
#
# `hypo` is the resolve's own (#1349): inside the pass both cells, and who stands on a landing, are
# the pass's threaded answer -- a counter may have shoved either of them after the projection was
# published. Empty is the projection itself (PlanResolver.projected_position's untouched-unit answer),
# which is what every caller outside a pass means.
static func rescue_landings(rescuer: Unit, body: Unit, board: BoardContext, hypo: Dictionary = {}) -> Array[Vector2i]:
	var from := PlanResolver.projected_position(body, hypo)
	var carried := PlanResolver.state_of(body, hypo)
	if can_traverse(from, carried, board):
		return [from] as Array[Vector2i]
	var origin := PlanResolver.projected_position(rescuer, hypo)
	var landings: Array[Vector2i] = []
	for dir in NEIGHBOURS:
		var cell: Vector2i = origin + dir
		if not can_traverse(cell, carried, board) or not height_step_ok(origin, cell, board):
			continue
		var occupant := PlanResolver.unit_threaded_at(cell, board, hypo)
		if occupant == null or occupant == body:
			landings.append(cell)
	return landings


# Does this rescue need the player to CHOOSE (#116)? True exactly when the body cannot stand where it
# lies, so a dry-land rescue still queues in one step and only a haul opens the tile pick. Asked of
# the LIST rather than of the water, and deliberately NOT "more than one landing": the dev's call was
# to ask even when there is a single legal bank (2026-08-26), because a step that appears and
# disappears reads as a bug, and a one-wide jetty is exactly where it would vanish.
static func rescue_needs_a_pick(body: Unit, board: BoardContext) -> bool:
	return not can_traverse(body.get_projected_destination(), body.state, board)

# Who `unit` could become the bodyguard of right now (#414) — same shape as adjacent_downed_allies
# above, projected on BOTH sides for the same reason (#126): Guard arms after the move phase, so it meets
# its ward at the cell every queued move and every shove this pass has already moved it to.
#
# Allies, never enemies, and never yourself. A DOWNED ally stays a legal ward on purpose: a body
# waiting on a rescue is exactly what someone might stand over. Range is the guard's own
# (Unit.get_guard_range), not a hardcoded 1, so authored content widening it reaches the menu free.
static func guard_candidates(unit: Unit, board: BoardContext) -> Array[Unit]:
	var result: Array[Unit] = []
	var origin := unit.get_projected_destination()
	for cell in GridUtils.cells_within_manhattan_range(origin, unit.get_guard_range()):
		if cell == origin:
			continue
		var other := board.projected_unit_at_cell(cell)
		if other != null and other != unit and not other.is_dead() \
				and not Team.is_enemy(unit.get_faction(), other.get_faction()):
			result.append(other)
	return result

# Every source of DEF for `unit` standing on `cell`, itemized (#84). ONE composition point: the
# resolver sums it to mitigate damage, the inspect panel shows it — so the readout can never claim
# a different number than the one actually subtracted (Law #2's spirit applied to a stat readout).
# A future DEF source (a Guard ability, a buff) gets added HERE and both sites pick it up free.
static func def_breakdown(body: UnitState, cell: Vector2i, board: BoardContext) -> Dictionary[String, int]:
	var armor := body.get_effective_def()
	var cover := 0
	if board != null:
		cover = board.cover_def_at(cell)
	var held := body.get_state_def()   # Stone Armor (#113)
	var result: Dictionary[String, int] = {"armor": armor, "cover": cover, "states": held,
		"total": armor + cover + held}
	return result

# The breakdown AGAINST ONE HIT (#424): the standing sum above with the armour term zeroed when the
# worn piece does not cover the hit's kind. Layered on def_breakdown rather than beside it, so the
# panel's standing readout and the number the resolver subtracts are still one composition -- the
# kind gate is the only thing this adds, and it lives here so the queue row can explain a subtraction
# without restating it. Cover is kind-blind: a wall stops a fireball as well as a bullet. So is what the
# held states give (#113): it is on the body, not the plate.
static func def_against(body: UnitState, cell: Vector2i, board: BoardContext, kind: AttackData.Kind) -> Dictionary[String, int]:
	var def := def_breakdown(body, cell, board)
	if body.worn_armor != null and not body.worn_armor.covers(kind):
		def["armor"] = 0
		def["total"] = def["cover"] + def["states"]
	return def

# Hop-distance (BFS over cells `body` can traverse) from `source` -> { cell: hops }. Unweighted by
# design: it answers how terrain CONNECTS, not what a move costs. Read it as the counterpart to
# compute_move_range -- that says where you can stand THIS turn, this says how much of the way is
# left. Squad cohesion asks it, and so does every AI approach; it lived on GroupMoveSolver as
# _path_hops until the second caller arrived (Law #4 -- one question, one answer).
#
# Takes the BODY because traversal is per-unit (#115): a Waterwalker's connected region includes
# water. A body, not a Unit, since #1499: SplitForecast walks the body a pass leaves, so a member it
# strips of Waterwalk is judged without it; a caller holding a Unit passes `unit.state`. Asks can_step
# and NOT movement_cost -- occupancy blocks a move but is not terrain and moves every turn. Letting
# an enemy body sever this field would change formations near any enemy,
# and would make a pursuing squad route around the very unit it is chasing.
#
# Still UNWEIGHTED after #257, and deliberately so: a ramp climb costs one hop like any other step.
# This measures how terrain CONNECTS, not what a move costs -- which is also why an unramped cliff
# breaks a squad's cohesion leash for free (dev ruling: a 1-block rise blocks squad range the way
# unwalkable terrain already does). Do not "fix" it by weighting climbs.
#
# `block_on_occupancy` (#127) is the opt-in exception, and the DEFAULT IS LOAD-BEARING: cohesion
# must keep the terrain-only field for the reason directly above (docs/performance.md states this
# as a rule; pinned by test_an_enemy_body_does_not_sever_the_cohesion_field, which calls the
# default form). What the AI's approach picker needs is the opposite: an estimate of the route it
# will actually walk, so a standing enemy really does have to be gone around. Both are the same
# question -- hop distance under a traversal rule -- so the rule is a PARAMETER each caller states,
# not a second BFS. The trap to know: passing true while routing TO enemy cells reads every enemy as
# UNREACHABLE, since an active enemy blocks passage. That is why AI target selection routes to each
# enemy's standable FIRING CELLS instead of its square -- see AITactics._approach_distances.
#
# No caller needs the whole field, so both stopping rules exist: `max_depth` past N hops, `until`
# once every cell in that set has a distance. Both only skip work whose answer was already going to
# be discarded, so results are unchanged. Why that holds: docs/performance.md -> Invariants.
static func path_hops(source: Vector2i, board: BoardContext, body: UnitState, max_depth: int = -1, until: Dictionary = {}, block_on_occupancy: bool = false) -> Dictionary:
	var dist := { source: 0 }

	var pending := 0
	for cell in until:
		if not dist.has(cell):
			pending += 1
	if not until.is_empty() and pending == 0:
		return dist

	var bounds := board.grid.get_used_rect()   # hoisted: this used to be re-fetched per neighbour
	var queue: Array[Vector2i] = [source]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		var d: int = dist[cell] + 1
		if max_depth >= 0 and d > max_depth:
			break   # the queue is in nondecreasing distance order, so nothing after this is nearer
		for dir in NEIGHBOURS:
			var next: Vector2i = cell + dir
			if dist.has(next):
				continue
			if not bounds.has_point(next):
				continue
			if not can_step(cell, next, body, board):
				continue
			if block_on_occupancy and blocks_passage(body.unit, board.unit_at_cell(next)):
				continue
			dist[next] = d
			if not until.is_empty() and until.has(next):
				pending -= 1
				if pending == 0:
					return dist
			queue.append(next)
	return dist
