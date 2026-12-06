# The squad's lines in play (#1070): hovering and choosing a move draw the tethers and the grey
# out-of-range tiles through the real doors, a refused click shakes instead of leaving, and Squad Up
# works from a leader and stays open. Hovering an ENEMY draws its squad's lines too (#1109), and so does
# aiming at one (#1256). The geometry itself is test_squad_lines; this is the wire.
#
# The real game scene, because every claim here is about what a hover or a click DOES -- which mode it
# leaves the board in, which cache it reads -- and a case that set game_state directly would be blind to
# exactly that (#114). Fixture shape is test_squad_cohesion's.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const P := preload("res://tests/support/shape_fixtures.gd")
const MD := preload("res://tests/support/menu_drive.gd")
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
# MOV is 4 + Stats.dex_mov_band -- see test_squad_cohesion, whose constants these are.
const DEX_SLOW := 0     # MOV 3
const DEX_FAST := 10    # MOV 6
# The leash these boards are built around, DECLARED so a production default cannot move the geometry
# under the cases (test_squad_cohesion's FIXTURE_COH, for its reason).
const FIXTURE_COH := 3

var _main: Node
var game: Node2D


func before_test() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	game.scenario_manager.clear_board()
	game.game_state = game.GameState.IDLE
	await await_idle_frame()


func after_test() -> void:
	get_tree().root.remove_child(_main)
	_main.free()


func _om() -> OverlayManager:
	return game.overlay_manager


func _open_ground() -> void:
	for x in range(-12, 13):
		for y in range(-12, 13):
			game.grid.set_cell(Vector2i(x, y), GRASS_SOURCE, GRASS_ATLAS)


func _spawn(dex: int, cell: Vector2i, faction := Team.Faction.PLAYER) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({Stats.Stat.DEX: dex}, faction), cell)
	assert_object(unit).is_not_null()
	return unit


# A leader at the origin with one member per entry of `members` ({dex, cell}), and room for them all.
func _squad(leader_dex: int, members: Array) -> Dictionary:
	_open_ground()
	var leader := _spawn(leader_dex, Vector2i.ZERO)
	leader.unit_instance.stats[Stats.Stat.COH] = FIXTURE_COH
	leader.unit_instance.stats[Stats.Stat.LDR] = 8 * Squad.MEMBER_LDR_COST
	await await_idle_frame()
	var joined: Array[Unit] = []
	for entry: Dictionary in members:
		var member := _spawn(entry["dex"], entry["cell"])
		game.squad_manager.join_squad(member, leader.squad)
		joined.append(member)
	await await_idle_frame()
	return {"leader": leader, "members": joined}


func _sorted(cells: Array) -> Array:
	var out := cells.duplicate()
	out.sort()
	return out


func _states() -> Array:
	var out := []
	for entry: Dictionary in _om().squad_tether_chords:
		out.append(entry["state"])
	return out


# Which member a stored tether belongs to, by where its chord starts -- the member's own cell.
func _tether_state_of(member: Unit) -> int:
	for entry: Dictionary in _om().squad_tether_chords:
		var start: Vector3 = (entry["chord"] as PackedVector3Array)[0]
		if Vector2i(floori(start.x), floori(start.z)) == member.get_projected_destination():
			return entry["state"]
	return -1


func _move_for(unit: Unit) -> MoveAction:
	for action in unit.squad.action_queue:
		if action.actor == unit and action.action_type == BaseAction.ActionType.MOVE:
			return action as MoveAction
	return null


# --- One answer for "walkable, but not for the squad" -------------------------------------------

# The dev: "a squad leader, when hovered, shows his full move range. When move is selected, that move
# range is cut if squad mates can't follow. These two floodfills disagreeing is problematic." The
# hover and the Move mode now paint the SAME split, and the ring shows whatever hover drew.
func test_hovering_a_leader_splits_his_range_exactly_as_choosing_his_move_does() -> void:
	var board: Dictionary = await _squad(DEX_FAST, [{"dex": DEX_SLOW, "cell": Vector2i(-3, 0)}])
	var leader: Unit = board.leader
	game.selected_unit = leader
	game.enter_move_mode(leader)
	var move_grey := _sorted(_om().invalidmove_overlay.get_used_cells())
	var move_blue := _sorted(_om().move_overlay.get_used_cells())
	assert_bool(move_grey.is_empty()).override_failure_message(
			"fixture is vacuous: this leader strands nobody anywhere, so the two cannot disagree") \
		.is_false()
	game.exit_current_mode()

	game.hover_presenter.update_hover_visuals(leader.movement.cell)
	assert_that(_sorted(_om().invalidmove_overlay.get_used_cells())).override_failure_message(
			"hovering the leader greys different tiles from choosing his move").is_equal(move_grey)
	assert_that(_sorted(_om().move_overlay.get_used_cells())).override_failure_message(
			"hovering the leader paints different blue from choosing his move").is_equal(move_blue)


# Hovering a squad unit draws the squad's lines: one tether per member, and the stroke round the range.
func test_hovering_a_squad_unit_draws_its_tethers_and_its_range() -> void:
	var board: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)},
		{"dex": 5, "cell": Vector2i(0, 2)}])
	game.hover_presenter.update_hover_visuals(board.leader.movement.cell)
	assert_int(_om().squad_tether_chords.size()).override_failure_message(
			"not one tether per member").is_equal(2)
	assert_array(_states()).override_failure_message(
			"a tether at rest is not SOLID").contains_exactly([SquadLines2D.Strain.SOLID, SquadLines2D.Strain.SOLID])
	assert_bool(_om().squad_outline.is_empty()).override_failure_message(
			"the squad's range has no stroke round it").is_false()


# --- The strained tether, and the refused click -------------------------------------------------

# A member hovering a tile it could walk to but that is past its leader's range: its tether turns red,
# which is WHY the tile is grey, said where the player is already looking.
func test_a_members_tether_turns_red_over_a_tile_past_its_leaders_range() -> void:
	var board: Dictionary = await _squad(5, [{"dex": DEX_FAST, "cell": Vector2i(-1, 0)}])
	var member: Unit = board.members[0]
	var reach: Dictionary = game.compute_move_range(member)
	assert_bool(reach.squad_unreachable.is_empty()).override_failure_message(
			"fixture is vacuous: this member can reach nothing past its leader's range").is_false()
	var past: Vector2i = reach.squad_unreachable.keys()[0]
	var inside := GridUtils.NO_CELL
	for cell: Vector2i in reach.reachable.keys():
		if cell != member.movement.cell:
			inside = cell
			break

	game.selected_unit = member
	game.enter_move_mode(member)
	game.hover_presenter.update_hover_visuals(inside)
	assert_array(_states()).override_failure_message(
			"a tile inside the range strained the tether").contains_exactly([SquadLines2D.Strain.SOLID])
	game.hover_presenter.update_hover_visuals(past)
	assert_array(_states()).override_failure_message(
			"the tether did not turn red over a tile past the leader's range") \
		.contains_exactly([SquadLines2D.Strain.STRAIN])


# ...and CLICKING that tile answers back (dev: "if they try clicking, the tether gives a shake"): the
# strained tether is plucked and the pick STAYS OPEN, where it used to leave Move silently.
func test_clicking_a_tile_past_the_leaders_range_shakes_and_keeps_choosing() -> void:
	var board: Dictionary = await _squad(5, [{"dex": DEX_FAST, "cell": Vector2i(-1, 0)}])
	var member: Unit = board.members[0]
	var reach: Dictionary = game.compute_move_range(member)
	assert_bool(reach.squad_unreachable.is_empty()).override_failure_message(
			"fixture is vacuous: this member can reach nothing past its leader's range").is_false()
	var past: Vector2i = reach.squad_unreachable.keys()[0]
	game.selected_unit = member
	game.enter_move_mode(member)
	game.hover_presenter.update_hover_visuals(past)
	assert_int(_om().tether_shake_msec).override_failure_message(
			"fixture: a shake was already stamped before the click").is_equal(-1)

	game._click_choosing_move(past)

	assert_int(game.game_state).override_failure_message(
			"the refused click left Move -- the pick should stay open").is_equal(game.GameState.CHOOSING_MOVE)
	assert_object(_move_for(member)).override_failure_message(
			"a move past the leader's range was queued").is_null()
	assert_int(_om().tether_shake_msec).override_failure_message(
			"the refused click did not pluck the tether").is_not_equal(-1)


# A LEADER hovering a tile that would strand somebody: exactly the stranded members go red, and a
# member who could follow him there stays orange -- the red names WHO, not merely that.
func test_a_leaders_stranding_tile_strains_exactly_the_members_it_strands() -> void:
	var board: Dictionary = await _squad(DEX_FAST, [{"dex": DEX_SLOW, "cell": Vector2i(-3, 0)},
		{"dex": DEX_FAST, "cell": Vector2i(1, 0)}])
	var leader: Unit = board.leader
	var slow: Unit = board.members[0]
	var fast: Unit = board.members[1]
	game.selected_unit = leader
	game.enter_move_mode(leader)
	var target := GridUtils.NO_CELL
	for cell: Vector2i in game.leader_stranding:
		var stranded: Array = game.leader_stranding[cell]
		if stranded.size() == 1 and stranded[0] == slow:
			target = cell
			break
	assert_that(target).override_failure_message(
			"fixture is vacuous: no tile strands the slow member alone").is_not_equal(GridUtils.NO_CELL)

	game.hover_presenter.update_hover_visuals(target)
	assert_int(_tether_state_of(slow)).override_failure_message(
			"the member the leader would strand is not red").is_equal(SquadLines2D.Strain.STRAIN)
	assert_int(_tether_state_of(fast)).override_failure_message(
			"a member who could follow him there went red too").is_equal(SquadLines2D.Strain.SOLID)


# --- The round's smoke turns a tether red (#1430) ------------------------------------------------
# Smoke the round spills onto a leader shortens its leash, and the next turn start ejects whoever it
# no longer reaches: that member's tether is red wherever the squad's lines stand, through the real
# doors. SplitForecast.round_leavers is the forecast (test_split_forecast); this is the wire.

const SMOKE_SOURCE := Vector2i(0, -1)   # beside the leader at the origin: thick here spills onto it


# A leader whose leash the smoke docks, a member at the leash's far edge and one inside what is left.
func _smoky_squad() -> Dictionary:
	var rules := GasRules.for_kind(Gas.Kind.SMOKE)
	assert_bool(rules != null and rules.while_standing and Gas.Level.THICK - 1 >= rules.state_from) \
		.override_failure_message("fixture: a thick cloud's spill no longer blinds a leader").is_true()
	var shortened := FIXTURE_COH + int(Elemental.paired_stat_mods(rules.state).get(Stats.Stat.COH, 0))
	assert_int(shortened).override_failure_message("fixture: the smoke no longer shortens, or leaves no leash") \
		.is_between(1, FIXTURE_COH - 1)
	var board: Dictionary = await _squad(DEX_FAST, [{"dex": DEX_FAST, "cell": Vector2i(0, FIXTURE_COH)},
		{"dex": DEX_FAST, "cell": Vector2i(shortened, 0)}])
	return {"leader": board.leader, "far": board.members[0], "near": board.members[1]}


func test_the_member_the_rounds_smoke_will_split_off_has_a_red_tether() -> void:
	var s: Dictionary = await _smoky_squad()
	game.hover_presenter.update_hover_visuals(Vector2i.ZERO)
	assert_int(_tether_state_of(s.far)).override_failure_message(
			"fixture: a tether went red with no smoke on the board").is_equal(SquadLines2D.Strain.SOLID)

	game.gas_field.set_level(SMOKE_SOURCE, Gas.Kind.SMOKE, Gas.Level.THICK)
	game.hover_presenter.update_hover_visuals(Vector2i.ZERO)
	assert_int(_tether_state_of(s.far)).override_failure_message(
			"the member next round's smoke splits off is not red").is_equal(SquadLines2D.Strain.STRAIN)
	assert_int(_tether_state_of(s.near)).override_failure_message(
			"a member the shortened leash still reaches went red").is_equal(SquadLines2D.Strain.SOLID)

	# The leader's move a tile out of the spill keeps the squad together, and the hovered ghost says so.
	var leader: Unit = s.leader
	game.selected_unit = leader
	game.enter_move_mode(leader)
	var clear := Vector2i(0, 1)
	assert_bool(game.leader_followable.has(clear)).override_failure_message(
			"fixture: the squad cannot follow its leader to %s" % [clear]).is_true()
	game.hover_presenter.update_hover_visuals(clear)
	assert_int(_tether_state_of(s.far)).override_failure_message(
			"a leader hovered out of the smoke's way still loses the member").is_equal(SquadLines2D.Strain.SOLID)


# The previewed plan's own deposits count (game.next_round_board): a queued swing that lays smoke BESIDE
# the leader turns the tether red on the queue action itself -- the repaint draws after the resolve.
# ORDERING: the leader queues a harmless swing FIRST, so the smoke is not the queue's first order -- the
# first also fires actions_became_active, whose redraw comes after the resolve and would hide a
# _repaint_squad_plan that drew before it.
func test_a_queued_smoke_swing_beside_the_leader_turns_the_tether_red_at_once() -> void:
	var s: Dictionary = await _smoky_squad()
	var near: Unit = s.near
	var leader: Unit = s.leader
	for unit: Unit in [near, leader]:
		unit.equipped_weapon = H.make_weapon(1)   # this fixture's units spawn unarmed
		var swing := unit.get_fired_attack()
		swing.targets = EquippableData.TargetMode.MAP
		swing.max_range = 3
		swing.deals_no_damage = true
	near.get_fired_attack().gases = {Gas.Kind.SMOKE: Gas.Level.THICK}
	game.squad_manager.active_squad = near.squad
	var first := AttackAction.declare(leader, leader.movement.cell, Vector2i(-2, 0))
	assert_bool(game.squad_manager.queue_action(leader.squad, first)).override_failure_message(
			"fixture: the leader's swing never queued (%s)" % [", ".join(first.validation_errors)]).is_true()
	assert_int(_tether_state_of(s.far)).override_failure_message(
			"fixture: the queue's first order drew no tether, or a red one").is_equal(SquadLines2D.Strain.SOLID)

	var aim := AttackAction.declare(near, near.movement.cell, SMOKE_SOURCE)
	assert_bool(game.squad_manager.queue_action(near.squad, aim)).override_failure_message(
			"fixture: the smoke swing never queued (%s)" % [", ".join(aim.validation_errors)]).is_true()
	assert_int(_tether_state_of(s.far)).override_failure_message(
			"queueing smoke the round spills onto the leader did not turn the far tether red").is_equal(
			SquadLines2D.Strain.STRAIN)

	# ...and cancelling it takes the red away at once, though the cancel is a MEMBER's and the leader's
	# swing stays queued (dev, 2026-10-23: any cancel in the commanded squad redraws its lines).
	game.squad_manager.remove_action(near.squad, aim)
	assert_bool(near.squad.action_queue.has(first)).override_failure_message(
			"fixture: the cancel emptied the queue, whose own clear would hide a missing redraw").is_true()
	assert_int(_tether_state_of(s.far)).override_failure_message(
			"the red outlived the cancelled swing that caused it").is_equal(SquadLines2D.Strain.SOLID)


# --- A grey tile says only why it is grey --------------------------------------------------------

# An enemy placed so its field covers tiles a squad's move can reach, and blocks none of them: the
# reach LINES are drawn only where an enemy's field covers the hovered tile, so without one the
# "no reach lines" half of the cases below could not fail.
# ARMED, because a unit with nothing to fire reaches nothing (#1215): these cases need an enemy whose
# reach covers a tile, and a unit of yours whose red can be seen. The pattern-less fixture weapon is
# adjacency, the same geometry the bare fist used to stand in for, and weighs nothing, so no MOV moves.
func _enemy_at(cell: Vector2i) -> Unit:
	var enemy: Unit = game.spawn_unit(H.make_unit_data({}, Team.Faction.ENEMY), cell)
	assert_object(enemy).is_not_null()
	enemy.equipped_weapon = H.make_weapon()
	game.drop_threat_field()
	return enemy


func _arm(unit: Unit) -> void:
	unit.equipped_weapon = H.make_weapon()
	game.drop_threat_field()


func _red() -> Array:
	return _sorted(_om().reach_overlay.get_used_cells())


# The dev (2026-09-22): hovering a tile the unit could walk to but the squad forbids "should not get
# most readouts... Having those appear sort of read the movement as valid, while it isn't." What stays
# is the ghost and the red tether -- the reason. The red reach, the enemies' reach lines and the path
# arrow all go, including the red the previous LEGAL tile drew, which is why the case hovers one first.
func test_a_tile_past_the_leaders_range_draws_the_ghost_and_the_tether_and_nothing_else() -> void:
	var board: Dictionary = await _squad(5, [{"dex": DEX_FAST, "cell": Vector2i(-1, 0)}])
	var member: Unit = board.members[0]
	_arm(member)
	_enemy_at(Vector2i(-9, 0))
	await await_idle_frame()
	var reach: Dictionary = game.compute_move_range(member)
	var past := GridUtils.NO_CELL
	for cell: Vector2i in reach.squad_unreachable.keys():
		if not game.threat_field().attackers_of(cell).is_empty():
			past = cell
			break
	assert_that(past).override_failure_message("fixture is vacuous: no enemy reaches a tile past "
			+ "the leader's range, so missing reach lines could not be seen").is_not_equal(GridUtils.NO_CELL)
	var inside := GridUtils.NO_CELL
	for cell: Vector2i in reach.reachable.keys():
		if cell != member.movement.cell:
			inside = cell
			break

	game.selected_unit = member
	game.enter_move_mode(member)
	game.hover_presenter.update_hover_visuals(inside)
	assert_bool(_red().is_empty()).override_failure_message(
			"fixture: a legal tile drew no red, so its clearing could not be seen").is_false()

	game.hover_presenter.update_hover_visuals(past)
	assert_array(_red()).override_failure_message(
			"a grey tile still shows the unit's attack range").is_empty()
	assert_int(_om().reach_line_marks.size()).override_failure_message(
			"a grey tile still shows who could hit you there").is_equal(0)
	assert_object(_om().hover_move_preview).override_failure_message(
			"a grey tile still draws a path arrow").is_null()
	assert_int(_om().hover_ghost_sprites.size()).override_failure_message(
			"the ghost the red tether runs to is missing").is_equal(1)
	assert_array(_states()).override_failure_message(
			"the tether saying WHY the tile is grey is not red").contains_exactly([SquadLines2D.Strain.STRAIN])


# ...and the same for a LEADER on a tile that would strand somebody, which drew its reach on purpose
# until the dev's ruling reversed it.
func test_a_leaders_stranding_tile_draws_no_reach_and_no_reach_lines() -> void:
	var board: Dictionary = await _squad(DEX_FAST, [{"dex": DEX_SLOW, "cell": Vector2i(-3, 0)}])
	var leader: Unit = board.leader
	_arm(leader)
	_enemy_at(Vector2i(10, 0))
	await await_idle_frame()
	game.selected_unit = leader
	game.enter_move_mode(leader)
	var target := GridUtils.NO_CELL
	for cell: Vector2i in game.leader_stranding:
		# The cache names EVERY destination, a followable one with nobody stranded.
		if not (game.leader_stranding[cell] as Array).is_empty() 				and not game.threat_field().attackers_of(cell).is_empty():
			target = cell
			break
	assert_that(target).override_failure_message("fixture is vacuous: no enemy reaches a tile "
			+ "that strands somebody").is_not_equal(GridUtils.NO_CELL)
	var followable := GridUtils.NO_CELL
	for cell: Vector2i in game.leader_followable:
		if cell != leader.movement.cell:
			followable = cell
			break
	game.hover_presenter.update_hover_visuals(followable)
	assert_bool(_red().is_empty()).override_failure_message(
			"fixture: a legal tile drew no red, so its clearing could not be seen").is_false()

	game.hover_presenter.update_hover_visuals(target)
	assert_array(_red()).override_failure_message(
			"a stranding tile still shows the leader's attack range").is_empty()
	assert_int(_om().reach_line_marks.size()).override_failure_message(
			"a stranding tile still shows who could hit him there").is_equal(0)


# Group Move's stranding tile never drew a reach of its own -- but it left the one the last legal tile
# drew standing, which reads the same.
func test_a_group_moves_stranding_tile_clears_the_red_the_last_tile_drew() -> void:
	var board: Dictionary = await _squad(DEX_FAST, [{"dex": DEX_SLOW, "cell": Vector2i(-3, 0)}])
	var leader: Unit = board.leader
	_arm(leader)
	game.selected_unit = leader
	game.enter_group_move_mode(leader)
	var followable := GridUtils.NO_CELL
	for cell: Vector2i in game.leader_followable:
		if cell != leader.movement.cell:
			followable = cell
			break
	game.hover_presenter.update_hover_visuals(followable)
	assert_bool(_red().is_empty()).override_failure_message(
			"fixture: a followable tile drew no red, so its clearing could not be seen").is_false()

	var stranding := GridUtils.NO_CELL
	for cell: Vector2i in game.leader_stranding:
		# The cache names EVERY destination, a followable one with nobody stranded.
		if not (game.leader_stranding[cell] as Array).is_empty():
			stranding = cell
			break
	assert_that(stranding).override_failure_message(
			"fixture is vacuous: no tile strands anybody").is_not_equal(GridUtils.NO_CELL)
	game.hover_presenter.update_hover_visuals(stranding)
	assert_array(_red()).override_failure_message(
			"a stranding tile left the last tile's attack range standing").is_empty()


# Group Move's hover hands the solver and the lines what it already holds (docs/performance.md,
# 2026-10-23): the leader's range from the mode's entry, and each member's bubble walked once round the
# hovered tile. Handed or walked, the board must show what plan() and cohesion_bubble find unaided.
func test_a_group_move_hover_draws_what_the_solver_and_the_bubble_find_unaided() -> void:
	var board: Dictionary = await _squad(DEX_FAST, [{"dex": DEX_FAST, "cell": Vector2i(-1, 0)},
		{"dex": DEX_SLOW, "cell": Vector2i(0, 2)}])
	var leader: Unit = board.leader
	game.selected_unit = leader
	game.enter_group_move_mode(leader)
	var cell := GridUtils.NO_CELL
	var unaided: Array[MoveAction] = []
	for candidate: Vector2i in game.leader_followable:
		var moves := GroupMoveSolver.plan(leader.squad, candidate, game._board())
		if moves.size() > 1:   # the leader and at least one member
			cell = candidate
			unaided = moves
			break
	assert_that(cell).override_failure_message(
			"fixture is vacuous: no followable tile moves a member, so no bubble reaches the solver") \
		.is_not_equal(GridUtils.NO_CELL)

	game.hover_presenter.update_hover_visuals(cell)
	assert_array(_placements(_om().hover_move_previews)).override_failure_message(
			"the hover drew a different formation from the one plan() finds unaided") \
		.is_equal(_placements(unaided))
	var walked := OverlayManager.outline_segments(game.cohesion_bubble(leader.squad, cell), game._board())
	assert_array(_strokes(_om().squad_outline)).override_failure_message(
			"the stroke round the leader's ghost is not the bubble walked round that tile") \
		.is_equal(_strokes(walked))


# A formation as values, so two solves compare by what they place rather than by object identity.
func _placements(moves: Array[MoveAction]) -> Array:
	var out := []
	for move in moves:
		out.append([move.actor, move.path, move.is_trailing])
	return out


# An outline as sorted text, so two strokes round the same cells compare equal in any order.
func _strokes(segments: Array[PackedVector3Array]) -> Array:
	var out := []
	for segment in segments:
		out.append(str(segment))
	out.sort()
	return out


# Move's hover keeps the range enter_move_mode searched (docs/performance.md, 2026-10-24), and searches
# again when the member's leash centre, its leader's PROJECTED cell, moves. No player gesture moves it
# while Move is up (#1487), so the case moves it through the queue to pin that the kept range follows.
func test_a_move_hover_follows_the_leaders_projected_cell_when_it_moves() -> void:
	var board: Dictionary = await _squad(DEX_FAST, [{"dex": DEX_FAST, "cell": Vector2i(1, 1)}])
	var leader: Unit = board.leader
	var member: Unit = board.members[0]
	var walk := MoveAction.new()
	var path: Array[Vector2i] = game.route_to(leader, game.compute_move_range(leader), Vector2i(3, 0))
	walk.init(leader, path, null)
	assert_bool(game.squad_manager.queue_action(leader.squad, walk)).override_failure_message(
			"fixture: the leader's move east never queued (%s)" % [", ".join(walk.validation_errors)]).is_true()

	game.select_unit(member, member.movement.cell)
	game.begin_move_planning(member)
	var opened: Dictionary = game.compute_move_range(member)
	game.squad_manager.cancel_move_for_unit(leader)   # his projected cell goes home, mid-mode
	var now: Dictionary = game.compute_move_range(member)
	var cell := GridUtils.NO_CELL
	for candidate: Vector2i in now.reachable:
		if not opened.reachable.has(candidate):
			cell = candidate
			break
	assert_that(cell).override_failure_message("fixture is vacuous: no tile is takeable round the leader's "
			+ "home and not round his queued cell, so a stale range could not be told apart") \
		.is_not_equal(GridUtils.NO_CELL)

	game.hover_presenter.update_hover_visuals(cell)
	var drawn: MoveAction = _om().hover_move_preview
	assert_object(drawn).override_failure_message(
			"the hover drew no arrow onto a tile a fresh search says the member may take").is_not_null()
	assert_array(drawn.path).override_failure_message(
			"the hover's arrow is not the route a fresh search walks").is_equal(game.route_to(member, now, cell))
	assert_array(_states()).override_failure_message(
			"the hover strained the tether over a tile inside the leader's range") \
		.contains_exactly([SquadLines2D.Strain.SOLID])


# Off the whole range the red goes back to the unit's own tile -- what Move painted when it opened --
# where it used to stay wherever the last legal tile had put it.
func test_hovering_off_the_range_puts_the_red_back_where_move_opened_it() -> void:
	var board: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	var member: Unit = board.members[0]
	_arm(member)
	game.selected_unit = member
	game.enter_move_mode(member)
	var opened := _red()
	var reach: Dictionary = game.compute_move_range(member)
	var inside := GridUtils.NO_CELL
	for cell: Vector2i in reach.reachable.keys():
		if cell != member.movement.cell:
			game.hover_presenter.update_hover_visuals(cell)
			if _red() != opened:
				inside = cell
				break
	assert_that(inside).override_failure_message("fixture is vacuous: every legal tile draws the "
			+ "red Move opened with, so a stale one could not be told apart").is_not_equal(GridUtils.NO_CELL)
	var outside := Vector2i(12, 12)
	assert_bool(reach.reachable.has(outside) or reach.squad_unreachable.has(outside)) \
		.override_failure_message("fixture: the 'outside' tile is inside the range").is_false()

	game.hover_presenter.update_hover_visuals(outside)
	assert_array(_red()).override_failure_message(
			"off the range, the red still stands where the last legal tile put it").is_equal(opened)


# --- Squad Up from the leader, and a pick that stays open ---------------------------------------

# #1043: a friend tried to grow his squad from the leader and could not -- the verb vanished the moment
# the squad existed. It is offered to a leader now, draws a GHOST tether from every candidate, and the
# pick stays open until nobody is left (dev), so a squad is built in one gesture.
func test_a_leader_squads_up_and_the_pick_stays_open_until_nobody_is_left() -> void:
	var board: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	var leader: Unit = board.leader
	var first := _spawn(5, Vector2i(1, 0))
	var second := _spawn(5, Vector2i(0, 1))
	await await_idle_frame()
	assert_bool(game.squad_manager.can_create_any_squad(leader)).override_failure_message(
			"Squad Up is not offered to a leader").is_true()

	game.create_squad(leader)
	assert_int(game.game_state).is_equal(game.GameState.PICKING_TARGET)
	var ghosts := _states().filter(func(s: int) -> bool: return s == SquadLines2D.Strain.GHOST)
	assert_int(ghosts.size()).override_failure_message(
			"not one ghost tether per candidate").is_equal(2)

	game._click_picking_target(first.movement.cell)
	assert_bool(leader.squad.get_members().has(first)).override_failure_message(
			"the first pick did not join").is_true()
	assert_int(game.game_state).override_failure_message(
			"the pick closed with a candidate still left").is_equal(game.GameState.PICKING_TARGET)

	game._click_picking_target(second.movement.cell)
	assert_bool(leader.squad.get_members().has(second)).is_true()
	assert_int(game.game_state).override_failure_message(
			"the pick stayed open with nobody left to recruit").is_not_equal(game.GameState.PICKING_TARGET)


# --- The count beside the crown (#1070) ----------------------------------------------------------

# The dev: "as we start picking, there's no real way to know how many we can pick... we should have a
# 0/3 -> 1/3 etc over the squad leader's head, as we pick, only while picking like that." Then, on
# playing it: "how many people can be in the squad, total. So we'd always start with a 1/X, because of
# the leader." The squad's size over its capacity, and it moves one per pick.
func test_squad_up_counts_the_squad_against_its_capacity() -> void:
	var board: Dictionary = await _squad(5, [])
	var leader: Unit = board.leader
	var first := _spawn(5, Vector2i(1, 0))
	_spawn(5, Vector2i(0, 1))
	await await_idle_frame()
	var room: int = leader.squad.max_size()
	assert_int(room).override_failure_message("fixture: no room for the leader, both candidates and one more, so "
			+ "the pick would close on the first join").is_greater(3)

	game.create_squad(leader)
	assert_object(_om().squad_count_leader()).override_failure_message(
			"opening Squad Up put no count on the leader").is_same(leader)
	assert_str(_om().squad_count_text()).override_failure_message(
			"a solo leader's count does not start at 1 -- the leader is part of the squad").is_equal("1/%d" % room)

	game._click_picking_target(first.movement.cell)
	assert_str(_om().squad_count_text()).override_failure_message(
			"the count did not follow the pick").is_equal("2/%d" % room)
	assert_float(_om().squad_count_alpha).is_equal(1.0)


# A cancel changed nothing, so the count just goes -- no hold, no fade.
func test_a_cancelled_squad_up_takes_its_count_away_at_once() -> void:
	var board: Dictionary = await _squad(5, [])
	var leader: Unit = board.leader
	_spawn(5, Vector2i(1, 0))
	await await_idle_frame()
	game.create_squad(leader)
	assert_object(_om().squad_count_leader()).is_same(leader)

	var off := Vector2i(9, 9)
	assert_bool(game.target_pick_cells.has(off)).override_failure_message(
			"fixture: the 'off the set' cell is a candidate").is_false()
	game._click_picking_target(off)
	assert_int(game.game_state).override_failure_message(
			"fixture: clicking off the set did not cancel the pick").is_not_equal(game.GameState.PICKING_TARGET)
	assert_object(_om().squad_count_leader()).override_failure_message(
			"a cancelled Squad Up left its count standing").is_null()


# The dev: "It should hold a brief 3/3, then fade." The join that fills the squad closes the pick, and
# leaving the mode must not take the last number with it.
func test_the_join_that_fills_the_squad_holds_its_count_then_fades_it() -> void:
	var board: Dictionary = await _squad(5, [])
	var leader: Unit = board.leader
	leader.unit_instance.stats[Stats.Stat.LDR] = 2 * Squad.MEMBER_LDR_COST   # room for exactly two
	var first := _spawn(5, Vector2i(1, 0))
	var second := _spawn(5, Vector2i(0, 1))
	await await_idle_frame()
	assert_int(leader.squad.max_size() - 1).override_failure_message(
			"fixture: the squad is not sized for exactly two recruits").is_equal(2)
	var hold := OverlayManager.SQUAD_COUNT_HOLD
	var fade := OverlayManager.SQUAD_COUNT_FADE
	OverlayManager.SQUAD_COUNT_HOLD = 0.05
	OverlayManager.SQUAD_COUNT_FADE = 0.05

	game.create_squad(leader)
	game._click_picking_target(first.movement.cell)
	game._click_picking_target(second.movement.cell)
	assert_int(game.game_state).override_failure_message(
			"fixture: the pick stayed open on a full squad").is_not_equal(game.GameState.PICKING_TARGET)
	assert_object(_om().squad_count_leader()).override_failure_message(
			"closing the pick took the full count with it").is_same(leader)
	assert_str(_om().squad_count_text()).is_equal("3/3")
	assert_float(_om().squad_count_alpha).is_equal(1.0)

	await await_millis(400)
	assert_object(_om().squad_count_leader()).override_failure_message(
			"the full count never faded out").is_null()
	OverlayManager.SQUAD_COUNT_HOLD = hold
	OverlayManager.SQUAD_COUNT_FADE = fade


# --- Membership moments (#367) -------------------------------------------------------------------
# What a join or a leave DOES on the real board: the presenter hears the real SquadManager, the store
# plays the moment, and a draw-in holds its pair's standing tether back. This fixture clears the board
# rather than landing a mission, so each case arms the presenter itself -- except the one that pins
# the landing doing it.

# A Squad Up pick draws the recruit's tether IN, and the squad's redraw one line later -- which puts
# the recruit's tether up whole -- must find it already held back. Asked the moment the click returns,
# which is the frame the player would see it in.
func test_a_squad_up_pick_draws_the_recruit_in_and_holds_its_standing_tether_back() -> void:
	var saved := [SquadLines2D.DRAW_IN_SECONDS, SquadLines2D.POP_SECONDS]
	SquadLines2D.DRAW_IN_SECONDS = 30.0
	var board: Dictionary = await _squad(5, [])
	var leader: Unit = board.leader
	var first := _spawn(5, Vector2i(1, 0))
	_spawn(5, Vector2i(0, 1))
	await await_idle_frame()
	game.squad_tether_presenter.arm()

	game.create_squad(leader)
	game._click_picking_target(first.movement.cell)
	var moments: Array[Dictionary] = _om().squad_tether_moments.duplicate()
	var drawn := _om().drawn_squad_tethers.size()
	var standing := _om().squad_tethers.size()
	var recruit_standing := _tether_state_of(first)

	SquadLines2D.DRAW_IN_SECONDS = 0.0
	SquadLines2D.POP_SECONDS = 0.0
	await await_idle_frame()
	await await_idle_frame()
	var after_moments := _om().squad_tether_moments.size()
	var after_drawn := _om().drawn_squad_tethers.size()
	SquadLines2D.DRAW_IN_SECONDS = saved[0]
	SquadLines2D.POP_SECONDS = saved[1]

	assert_int(moments.size()).override_failure_message(
			"the pick played %d moments the moment it returned" % moments.size()).is_equal(1)
	assert_int(int(moments[0]["moment"])).is_equal(SquadLines2D.Moment.DRAW_IN)
	assert_that(moments[0]["from"]).override_failure_message("the draw-in is not the recruit's") \
		.is_equal(first.get_projected_destination())
	assert_that(moments[0]["to"]).is_equal(leader.get_projected_destination())
	assert_int(recruit_standing).override_failure_message(
			"fixture: the reopened pick did not put the recruit's tether up").is_equal(SquadLines2D.Strain.SOLID)
	assert_int(drawn).override_failure_message(
			"the recruit's whole tether drew under its own draw-in").is_equal(standing - 1)
	assert_int(after_moments).override_failure_message("the draw-in never finished").is_equal(0)
	assert_int(after_drawn).override_failure_message(
			"the recruit's tether was not handed back after its draw-in").is_equal(_om().squad_tethers.size())


# The menu's Leave Squad reels the member's tether into its leader -- the cause is the verb's, so a
# forced-exit door answering here would reel nothing.
func test_leave_squad_from_the_menu_reels_the_tether_in() -> void:
	var board: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(1, 0)}])
	var leader: Unit = board.leader
	var member: Unit = board.members[0]
	var from := member.get_projected_destination()
	var to := leader.get_projected_destination()
	game.squad_tether_presenter.arm()

	game.main_action_menu.on_pressed(MainActionMenu.LEAVESQUAD, member)
	await await_idle_frame()   # a leave settles at the end of the frame, after any cascade

	var reels: Array[Dictionary] = []
	for entry: Dictionary in _om().squad_tether_moments:
		if entry["moment"] == SquadLines2D.Moment.REEL_IN:
			reels.append(entry)
	assert_bool(member.squad == leader.squad).override_failure_message("fixture: the member did not leave") \
		.is_false()
	assert_int(reels.size()).override_failure_message("Leave Squad reeled in %d tethers" % reels.size()) \
		.is_equal(1)
	assert_that(reels[0]["from"]).is_equal(from)
	assert_that(reels[0]["to"]).is_equal(to)


# LOADING IS INERT, and the landing is what says so: the squads a board arrives with are the baseline,
# and only what changes after the battle begins plays. Driven through the real landing door.
func test_the_battle_landing_arms_the_moments_and_the_board_it_lands_on_plays_nothing() -> void:
	var board: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(1, 0)}])
	var leader: Unit = board.leader
	assert_bool(game.squad_tether_presenter.is_live()).override_failure_message(
			"fixture: a cleared board is already armed").is_false()

	game.mission_controller._begin_turn(false)
	await await_idle_frame()
	var on_landing := _om().squad_tether_moments.size()
	var late := _spawn(5, Vector2i(0, 1))
	game.squad_manager.join_squad(late, leader.squad)

	assert_int(on_landing).override_failure_message(
			"the squads the board landed with played as moments").is_equal(0)
	assert_int(_om().squad_tether_moments.size()).override_failure_message(
			"a join after the battle began played nothing -- the landing never armed the moments") \
		.is_equal(1)


# --- An enemy squad's lines, on enemy hover (#1109) ---------------------------------------------

# An enemy squad whose first member stands on `member_cell` -- beside the player fixture's leader,
# so one of ours can reach it -- with its leader two cells on and a second member off to the side.
# `faction` makes it another side's squad of the same shape.
func _enemy_squad(member_cell: Vector2i, faction := Team.Faction.ENEMY) -> Dictionary:
	var leader := _spawn(5, member_cell + Vector2i(2, 0), faction)
	leader.unit_instance.stats[Stats.Stat.COH] = FIXTURE_COH
	leader.unit_instance.stats[Stats.Stat.LDR] = 8 * Squad.MEMBER_LDR_COST
	await await_idle_frame()
	var members: Array[Unit] = []
	for cell: Vector2i in [member_cell, member_cell + Vector2i(2, 2)]:
		var member := _spawn(5, cell, faction)
		game.squad_manager.join_squad(member, leader.squad)
		members.append(member)
	await await_idle_frame()
	return {"leader": leader, "members": members}


# Queues a bare-handed swing from `hero` at `target` through the real door -- which is also what makes
# the hero's squad the ACTIVE one, the mid-plan state these cases need.
func _queue_swing(hero: Unit, target: Unit) -> void:
	var action := AttackAction.declare(hero, hero.movement.cell, target.movement.cell)
	assert_bool(game.squad_manager.queue_action(hero.squad, action)).override_failure_message(
			"fixture: the swing never queued (%s)" % ", ".join(action.validation_errors)).is_true()


# The dev: "there's no good way to see the enemy's COH range at all." Hovering a MEMBER draws its
# whole squad's lines round the leader, in the enemy colour; your own squad after it is yours again,
# and bare ground takes them down.
func test_hovering_an_enemy_member_draws_its_squads_lines_in_the_enemy_colour() -> void:
	var mine: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	var theirs: Dictionary = await _enemy_squad(Vector2i(1, 0))
	var member: Unit = theirs.members[1]

	game.hover_presenter.update_hover_visuals(member.movement.cell)
	assert_int(_om().squad_tether_chords.size()).override_failure_message(
			"hovering an enemy member did not draw one tether per member of its squad").is_equal(2)
	assert_bool(_om().squad_outline.is_empty()).override_failure_message(
			"hovering an enemy member drew no range stroke").is_false()
	assert_bool(_om().squad_lines_hostile).override_failure_message(
			"an enemy squad's lines were stored as the player's").is_true()
	var flat := _om().get_node("SquadLines2D") as SquadLines2D
	assert_bool(flat.hostile).override_failure_message(
			"the flat view was never told the lines are an enemy's").is_true()

	game.hover_presenter.update_hover_visuals(mine.leader.movement.cell)
	assert_bool(_om().squad_lines_hostile).override_failure_message(
			"your own squad, hovered next, kept the enemy colour").is_false()

	game.hover_presenter.update_hover_visuals(Vector2i(-6, -6))
	assert_bool(_om().squad_tether_chords.is_empty() and _om().squad_outline.is_empty()) \
		.override_failure_message("hovering bare ground left a squad's lines up").is_true()


# Mid-plan is when a shove to split them gets planned, so the lines draw while your squad is active
# (dev, 2026-09-27) -- only the rings keep that gate.
func test_an_enemy_squads_lines_draw_while_your_squad_is_mid_plan() -> void:
	var mine: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	var theirs: Dictionary = await _enemy_squad(Vector2i(1, 0))
	var target: Unit = theirs.members[0]
	_queue_swing(mine.leader, target)
	assert_object(game.squad_manager.active_squad).override_failure_message(
			"fixture: queueing did not make the squad active, so this is not mid-plan") \
		.is_same(mine.leader.squad)

	game.hover_presenter.update_hover_visuals(target.movement.cell)
	assert_int(_om().squad_tether_chords.size()).override_failure_message(
			"an enemy's squad lines were withheld while your squad is mid-plan").is_equal(2)
	assert_bool(_om().squad_lines_hostile).is_true()


# A lone enemy has no squadmates and so no lines -- and hovering it takes down what was up.
func test_hovering_a_lone_enemy_draws_no_squad_lines() -> void:
	var mine: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	var loner := _spawn(5, Vector2i(4, 4), Team.Faction.ENEMY)
	game.hover_presenter.update_hover_visuals(mine.leader.movement.cell)
	assert_bool(_om().squad_tether_chords.is_empty()).override_failure_message(
			"fixture: your squad's lines were not up to be taken down").is_false()

	game.hover_presenter.update_hover_visuals(loner.movement.cell)
	assert_bool(_om().squad_tether_chords.is_empty() and _om().squad_outline.is_empty()) \
		.override_failure_message("a lone enemy drew squad lines").is_true()


# A pass takes the hover's lines down before it plays: the pointer stops polling once the board locks,
# so a tether left up would stand intact beside its own break at the blow. Read AT the blow, through
# the pass's own mid-pass signal -- after the pass, other doors clear the lines anyway.
#
# The pointer is the 3D picker's shape, a SOURCE that holds its cell: battle3d stops picking while the
# board is locked. Hovering through the flat scene's own mouse instead is blind to the fault -- the
# pass pans the camera, the mouse lands on another cell, and the hover's own repaint clears the lines
# by accident (measured: the mutant without the clear passed that way).
func test_a_pass_takes_the_hover_lines_down_before_its_first_blow() -> void:
	var mine: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	var theirs: Dictionary = await _enemy_squad(Vector2i(1, 0))
	var hero: Unit = mine.leader
	var target: Unit = theirs.members[0]
	_queue_swing(hero, target)
	var pointed := target.movement.cell
	game.hover_presenter.pointer_source = func() -> Vector2i: return pointed
	await await_idle_frame()   # the real poll lands the hover
	assert_bool(_om().squad_tether_chords.is_empty()).override_failure_message(
			"fixture: the enemy's lines were not up when the pass began").is_false()

	var at_the_blow: Array[int] = []
	var record := func(_attack: AttackAction) -> void:
		at_the_blow.append(_om().squad_tether_chords.size())
	game.order_executor.volley_struck.connect(record)
	await game.order_executor.execute_orders(hero)
	game.order_executor.volley_struck.disconnect(record)

	assert_bool(at_the_blow.is_empty()).override_failure_message(
			"fixture: no blow landed, so nothing was read at one").is_false()
	assert_int(at_the_blow[0]).override_failure_message(
			"the hover's squad lines were still up at the blow").is_equal(0)


# --- An enemy squad's lines while aiming (#1256) ------------------------------------------------

var _pointed := Vector2i(-99, -99)


# The 3D picker's shape: a source holding a cell, read live off the member so a case can move it.
func _hold_pointer() -> void:
	game.hover_presenter.pointer_source = func() -> Vector2i: return _pointed


func _point_at(cell: Vector2i) -> void:
	_pointed = cell
	await await_idle_frame()   # the real poll lands the hover


# Click the hero and pick the ring's first attack the way a player does: `cancelled` BEFORE
# `action_selected`, which is what runs the idle repaint the aim has to take over from.
func _open_aim(hero: Unit) -> void:
	game._on_left_click(hero.movement.cell)
	var controller := MD.controller_of(game)
	assert_object(controller).override_failure_message("fixture: clicking the hero opened no ring") \
		.is_not_null()
	var leaf := MD.first_leaf_under(controller.level_nodes(), MD.kit_category(game, hero))
	assert_bool(leaf.is_empty()).override_failure_message("fixture: the ring offered no attack").is_false()
	controller.cancelled.emit(controller)
	controller.action_selected.emit(int(leaf.get("id", 0)), hero)
	assert_int(game.game_state).override_failure_message("fixture: the pick did not open an aim") \
		.is_equal(game.GameState.ATTACK_TARGETING)


func _arm_with(unit: Unit, shape: Callable) -> void:
	var weapon := H.make_weapon()
	shape.call(weapon.template.main_attack)
	unit.equipped_weapon = weapon
	game.drop_threat_field()


# The dev: "when targeting enemy units that are in a squad, you don't have an easy way to see that
# squad's COH range." Pointing the aim at a member shows its squad -- out of reach too, since aiming is
# also where the next shove gets planned -- and bare ground takes it down again.
func test_aiming_at_an_enemy_member_draws_its_squad_and_bare_ground_takes_it_down() -> void:
	var mine: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	var theirs: Dictionary = await _enemy_squad(Vector2i(4, 0))
	var hero: Unit = mine.leader
	_arm(hero)
	_hold_pointer()
	await _point_at(Vector2i(-5, -5))
	_open_aim(hero)

	await _point_at(theirs.members[0].movement.cell)
	assert_bool(Reach.can_aim_at(hero.movement.cell, theirs.members[0].movement.cell,
			hero.get_fired_attack(), game._board())).override_failure_message(
			"fixture: the member is in reach, so this case cannot tell the pointer from the hit").is_false()
	assert_int(_om().squad_tether_chords.size()).override_failure_message(
			"aiming at an enemy member did not draw one tether per member of its squad").is_equal(2)
	assert_bool(_om().squad_outline.is_empty()).override_failure_message(
			"aiming at an enemy member drew no range stroke").is_false()
	assert_bool(_om().squad_lines_hostile).override_failure_message(
			"an enemy squad's lines were stored as the player's").is_true()

	await _point_at(Vector2i(-5, -5))
	assert_bool(_om().squad_tether_chords.is_empty() and _om().squad_outline.is_empty()) \
		.override_failure_message("aiming at bare ground left the enemy squad's lines up").is_true()


# A directional aim points with an EMPTY cell and hits whoever its stamp covers: the squad it would hit
# is the one it is on, wherever the pointer sits.
func test_an_aim_shows_the_squad_it_would_hit_when_the_pointer_is_on_an_empty_cell() -> void:
	var mine: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	await _enemy_squad(Vector2i(2, 0))
	var hero: Unit = mine.leader
	_arm_with(hero, func(attack: AttackData) -> void: P.line(attack, 3))
	_hold_pointer()
	await _point_at(Vector2i(-5, -5))
	_open_aim(hero)

	await _point_at(Vector2i(1, 0))
	assert_object(game.unit_at_pointer(Vector2i(1, 0))).override_failure_message(
			"fixture: the pointed cell holds a unit").is_null()
	assert_int(_om().squad_tether_chords.size()).override_failure_message(
			"an aim whose line hits an enemy member did not draw that member's squad").is_equal(2)
	assert_bool(_om().squad_lines_hostile).is_true()


# The menu's own repaint runs while the board is still idle, so the squad under the slice gets its
# lines drawn -- here, your own. The aim takes them over at once rather than on the first cell moved.
func test_lines_the_menu_pick_drew_do_not_stand_into_the_aim() -> void:
	var mine: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	await _enemy_squad(Vector2i(4, 0))
	var hero: Unit = mine.leader
	_arm(hero)
	_hold_pointer()
	await _point_at(mine.members[0].movement.cell)
	_open_aim(hero)

	assert_bool(_om().squad_tether_chords.is_empty() and _om().squad_outline.is_empty()) \
		.override_failure_message("the idle hover's squad lines stood into the aim").is_true()


# An aim can catch more than one squad; every one it is on draws, in one draw.
func test_an_aim_across_two_enemy_squads_draws_both() -> void:
	var mine: Dictionary = await _squad(5, [{"dex": 5, "cell": Vector2i(-1, 0)}])
	await _enemy_squad(Vector2i(1, -2))
	await _enemy_squad(Vector2i(1, 2))
	var hero: Unit = mine.leader
	_arm_with(hero, func(attack: AttackData) -> void: P.wide(attack, 1, 5))
	_hold_pointer()
	await _point_at(Vector2i(-5, -5))
	_open_aim(hero)

	await _point_at(Vector2i(1, 0))
	assert_int(_om().squad_tether_chords.size()).override_failure_message(
			"an aim across two enemy squads did not draw both squads' tethers").is_equal(4)


# OTHER fights every side (#1710), so one aim can catch a PLAYER squad and an ENEMY squad at once: each
# is drawn in its own side's colour, in the store and in the flat view. The aim is a real one -- the
# ring pick and the polled pointer -- but the turn is OTHER's by set_active_faction.
func test_an_aim_across_a_player_squad_and_a_hostile_squad_draws_each_in_its_own_colour() -> void:
	_open_ground()
	var hero := _spawn(5, Vector2i.ZERO, Team.Faction.OTHER)
	var ours: Dictionary = await _enemy_squad(Vector2i(1, -2), Team.Faction.PLAYER)
	var theirs: Dictionary = await _enemy_squad(Vector2i(1, 2))
	game.turn_manager.set_active_faction(Team.Faction.OTHER)
	_arm_with(hero, func(attack: AttackData) -> void: P.wide(attack, 1, 5))
	_hold_pointer()
	await _point_at(Vector2i(-5, -5))
	_open_aim(hero)

	await _point_at(Vector2i(1, 0))
	assert_int(_om().squad_tether_chords.size()).override_failure_message(
			"fixture: the aim did not catch both squads").is_equal(4)
	var to_ours: Vector2i = ours.leader.movement.cell
	var to_theirs: Vector2i = theirs.leader.movement.cell
	for chord: Dictionary in _om().squad_tether_chords:
		var leader_cell: Vector2i = chord["to"]
		assert_bool(leader_cell == to_ours or leader_cell == to_theirs).is_true()
		assert_bool(chord["hostile"]).override_failure_message(
				"a tether to %s wore the wrong side's colour" % leader_cell).is_equal(leader_cell == to_theirs)
	var sides := _om().squad_outline_hostile
	assert_int(sides.size()).override_failure_message(
			"the range strokes carry no side each").is_equal(_om().squad_outline.size())
	assert_bool(sides.has(true) and sides.has(false)).override_failure_message(
			"the two squads' ranges were stored as one side: %s" % [sides]).is_true()
	var flat := _om().get_node("SquadLines2D") as SquadLines2D
	assert_array(flat.outline_hostile).override_failure_message(
			"the flat view was not handed each range stroke's side").is_equal(sides)
	for tether: Dictionary in flat.tethers:
		assert_bool(tether.has("hostile")).override_failure_message(
				"the flat view's tether carries no side").is_true()
