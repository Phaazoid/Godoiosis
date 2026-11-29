# SentryArchetype (#29): the zone-bound guard's stateless branches — engage (zone-clamped),
# pursue an intruder, walk home when clear, hold the post. Its zone limits where it WALKS, never
# what it hits (#1377, dev 2026-10-21): an enemy outside the zone that it can reach from inside is
# fought, and no queued destination may leave zone∪post. Real managers + TestTiles via board_builder.
extends GdUnitTestSuite

const P := preload("res://tests/support/shape_fixtures.gd")

const H := preload("res://tests/support/squad_fixtures.gd")
const BB := preload("res://play/board_builder.gd")

const ZONE := "post"


func before_test() -> void:
	AIProfiles.use_fixtures({"": AIProfile.new()})   # #1230: this suite owns its AI profile


func after_test() -> void:
	AIProfiles.clear_fixtures()


func _build_board() -> Dictionary:
	var board: Dictionary = BB.build(self)
	auto_free(board.root)
	BB.paint_rect(board.grid, Rect2i(0, 0, 8, 3))
	return board


func _spawn(board: Dictionary, faction: Team.Faction, cell: Vector2i) -> Unit:
	var unit: Unit = BB.spawn(board, H.make_unit_data({}, faction), cell)
	unit.equipped_weapon = H.make_weapon()
	return unit


# Zone = the 4x3 room x:0..3 / y:0..2 (inside the painted 8x3 board).
func _make_zone_manager() -> ZoneManager:
	var zones: ZoneManager = auto_free(ZoneManager.new())
	for x in range(0, 4):
		for y in range(0, 3):
			zones.paint_cell(ZONE, ZoneManager.Kind.PATROL, Vector2i(x, y))
	return zones


func _context(board: Dictionary, zones: ZoneManager) -> BoardContext:
	var units: Array[Unit] = []
	for child in board.units_root.get_children():
		units.append(child as Unit)
	return BoardContext.new(board.grid, units, board.squad_manager, null, zones)


func _bind_sentry(unit: Unit, home: Vector2i) -> Squad:
	var squad: Squad = unit.squad
	squad.archetype = AIArchetype.Type.SENTRY
	squad.zone_name = ZONE
	squad.home_cell = home
	return squad


func _move_destinations(squad: Squad) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for action in H.given_orders(squad):   # a hold filler (#46) goes nowhere
		if action is MoveAction:
			result.append((action as MoveAction).destination)
	return result


func _attack_aims(squad: Squad) -> Array[AttackAction]:
	var result: Array[AttackAction] = []
	for action in squad.action_queue:
		if action is AttackAction:
			result.append(action as AttackAction)
	return result


func test_idle_at_post_takes_a_fallback_action_but_never_moves_or_attacks() -> void:
	# At the post with nobody in the zone (#726, dev 2026-09-03: "at the post only"): the fallback
	# walk runs -- a chainsword revs (H.make_weapon's family) -- but nothing moves and nothing
	# swings. This case pinned "queues nothing" until then.
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(1, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(1, 1))
	var _intruder: Unit = _spawn(board, Team.Faction.PLAYER, Vector2i(7, 1))   # far outside the zone

	SentryArchetype.take_squad_turn(squad, _context(board, zones), board.squad_manager)

	assert_array(_move_destinations(squad)).is_empty()
	assert_array(_attack_aims(squad)).is_empty()
	assert_int(H.given_orders(squad).size()).is_equal(1)
	assert_int(H.given_orders(squad)[0].action_type).is_equal(BaseAction.ActionType.REV)


# #1377 retired the lure test that stood here: an enemy in reach but outside the zone was "bait"
# and pointedly ignored. The zone now limits the FOOTING alone, so the same board is a fight.
func test_attacks_an_enemy_in_reach_outside_its_zone_without_stepping_out() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(3, 1))       # zone edge, at its post
	var squad: Squad = _bind_sentry(guard, Vector2i(3, 1))
	var outsider: Unit = _spawn(board, Team.Faction.PLAYER, Vector2i(4, 1))   # adjacent = in weapon reach, NOT in zone

	SentryArchetype.take_squad_turn(squad, _context(board, zones), board.squad_manager)

	var aims: Array[AttackAction] = _attack_aims(squad)
	assert_int(aims.size()).override_failure_message(
			"the sentry let an enemy it could hit from its post stand there unanswered").is_equal(1)
	assert_that(aims[0].target_cell).is_equal(outsider.movement.cell)
	for cell in _move_destinations(squad):
		assert_bool(zones.contains(ZONE, cell) or cell == squad.home_cell).override_failure_message(
				"the sentry stepped out of its zone to %s" % cell).is_true()


# ...and the footing half still holds: an enemy it could only hit by standing outside is left alone.
# Mutant: drop `allowed` from the engagement and it steps out to (4, 1) and swings.
func test_never_steps_out_of_its_zone_to_reach_an_enemy() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(3, 1))       # zone edge, at its post
	var squad: Squad = _bind_sentry(guard, Vector2i(3, 1))
	var _outsider: Unit = _spawn(board, Team.Faction.PLAYER, Vector2i(5, 1))  # two out: only hittable from (4, 1)

	SentryArchetype.take_squad_turn(squad, _context(board, zones), board.squad_manager)

	assert_array(_move_destinations(squad)).is_empty()
	assert_array(_attack_aims(squad)).is_empty()
	assert_int(H.given_orders(squad).size()).is_equal(1)
	assert_int(H.given_orders(squad)[0].action_type).is_equal(BaseAction.ActionType.REV)


# AT THE POST it attacks whatever it can hit from where it stands -- here with an extra that outranges
# the melee main the engagement fork reads, so only the post branch can fire it. It took the fallback
# verbs alone until #1377, so this queued a REV and nothing else.
func test_at_its_post_it_fires_a_longer_attack_at_an_enemy_outside_its_zone() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(3, 1))       # zone edge, at its post
	guard.equipped_weapon = _melee_with_a_long_extra()
	var lob: AttackData = guard.get_selectable_attacks()[1]
	var squad: Squad = _bind_sentry(guard, Vector2i(3, 1))
	var outsider: Unit = _spawn(board, Team.Faction.PLAYER, Vector2i(6, 1))   # three out: the melee cannot reach it from the zone

	SentryArchetype.take_squad_turn(squad, _context(board, zones), board.squad_manager)

	assert_array(_move_destinations(squad)).is_empty()
	var aims: Array[AttackAction] = _attack_aims(squad)
	assert_int(aims.size()).override_failure_message(
			"the sentry held its long shot at an enemy it could hit from its post").is_equal(1)
	assert_that(aims[0].target_cell).is_equal(outsider.movement.cell)
	assert_object(aims[0].fired_attack).is_same(lob)


# A melee main (Manhattan 1, the counter) plus an extra that fires at range 1 to 3.
func _melee_with_a_long_extra() -> WeaponInstance:
	var template := WeaponData.new()
	template.weapon_type = WeaponData.WeaponType.CHAINSWORD
	template.main_attack = WeaponAttackData.new()
	template.main_attack.power = 3
	var lob := WeaponAttackData.new()
	lob.display_name = "Lob"
	lob.power = 3
	P.point(lob, 3)
	var extras: Array[WeaponAttackData] = [lob]
	template.extra_attacks = extras
	return WeaponInstance.make(template)


func test_intruder_triggers_zone_clamped_engage() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(0, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(0, 1))
	var intruder: Unit = _spawn(board, Team.Faction.PLAYER, Vector2i(3, 1))   # standing in the zone

	SentryArchetype.take_squad_turn(squad, _context(board, zones), board.squad_manager)

	# Moved into attack position -- but never onto a cell outside zone∪post.
	var moves: Array[Vector2i] = _move_destinations(squad)
	assert_int(moves.size()).is_equal(1)
	assert_bool(zones.contains(ZONE, moves[0])).is_true()
	assert_bool(Reach.get_all_attack_cells_from(moves[0], guard.get_fired_attack()).has(intruder.movement.cell)).is_true()

	var aims: Array[AttackAction] = _attack_aims(squad)
	assert_int(aims.size()).is_equal(1)
	assert_that(aims[0].target_cell).is_equal(intruder.movement.cell)


func test_returns_to_post_when_zone_clears() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(3, 1))       # displaced from its post
	var squad: Squad = _bind_sentry(guard, Vector2i(0, 1))

	SentryArchetype.take_squad_turn(squad, _context(board, zones), board.squad_manager)

	# No intruder, no attacking -- one move, straight back to the post (3 cells, within MOV 4).
	assert_array(_attack_aims(squad)).is_empty()
	assert_array(_move_destinations(squad)).contains_exactly([Vector2i(0, 1)])


func test_first_turn_fixes_home_for_mid_play_squads() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(2, 1))
	var squad: Squad = guard.squad
	squad.archetype = AIArchetype.Type.SENTRY
	squad.zone_name = ZONE
	assert_that(squad.home_cell).is_equal(Squad.NO_HOME)   # never set: not from a scenario load

	SentryArchetype.take_squad_turn(squad, _context(board, zones), board.squad_manager)

	assert_that(squad.home_cell).is_equal(Vector2i(2, 1))
	assert_array(_move_destinations(squad)).is_empty()     # already standing on its (new) post
	assert_array(_attack_aims(squad)).is_empty()


func test_missing_zone_falls_back_to_hold() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = auto_free(ZoneManager.new())  # empty: assigned zone was never painted
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(2, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(2, 1))
	var intruder: Unit = _spawn(board, Team.Faction.PLAYER, Vector2i(2, 2))   # adjacent

	SentryArchetype.take_squad_turn(squad, _context(board, zones), board.squad_manager)

	# Hold semantics: attack what's in reach, never move.
	assert_array(_move_destinations(squad)).is_empty()
	var aims: Array[AttackAction] = _attack_aims(squad)
	assert_int(aims.size()).is_equal(1)
	assert_that(aims[0].target_cell).is_equal(intruder.movement.cell)


# --- #1656: a posted Sentry steps off ground that hurts it ------------------------------------------
#
# With nobody to engage, a squad with a member on burning or scalding ground walks to the safe cell
# nearest its post, inside its zone, and that is its whole turn. Hold never does (dev, 2026-11-29).

# The board's own context (terrain states and gas included), under this suite's zones.
func _live(board: Dictionary, zones: ZoneManager) -> BoardContext:
	var context: BoardContext = board.squad_manager.board_source.call()
	context.zones = zones
	return context


func _burn(board: Dictionary, cell: Vector2i) -> void:
	var fire := ResolvedCellEffect.new()
	fire.cell = cell
	fire.states_added.assign([Terrain.TileState.BURNING])
	(board.terrain_states as TerrainStateManager).apply(fire)


func _burns(board: Dictionary, unit: Unit, cell: Vector2i) -> bool:
	return RulesService.occupant_damage_for(unit.state, (board.terrain_states as TerrainStateManager).states_at(cell)) > 0


func _assert_safe_in_zone(board: Dictionary, zones: ZoneManager, unit: Unit, cell: Vector2i) -> void:
	assert_bool(zones.cells_in(ZONE).has(cell)).override_failure_message(
			"%s stepped out of its zone, to %s" % [unit.name, cell]).is_true()
	assert_bool(_burns(board, unit, cell)).override_failure_message(
			"%s stepped onto another burning cell, %s" % [unit.name, cell]).is_false()


func test_on_a_burning_post_it_steps_to_safe_ground_in_its_zone() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(1, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(1, 1))
	_burn(board, Vector2i(1, 1))
	assert_bool(_burns(board, guard, Vector2i(1, 1))).override_failure_message(
			"fixture: the burning post hurts nobody, so there is nothing to step off").is_true()

	SentryArchetype.take_squad_turn(squad, _live(board, zones), board.squad_manager)

	var moves := _move_destinations(squad)
	assert_int(moves.size()).override_failure_message("the sentry stood in the fire").is_equal(1)
	_assert_safe_in_zone(board, zones, guard, moves[0])
	assert_int(H.given_orders(squad).size()).override_failure_message(
			"stepping off is the whole turn, and something else was queued").is_equal(1)


# The gas twin (#1331): steam that scalds is the same end-of-turn damage.
func test_in_scalding_steam_it_steps_clear() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(1, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(1, 1))
	(board.gas_field as GasField).set_level(Vector2i(1, 1), Gas.Kind.STEAM, Gas.MAX_LEVEL)
	assert_int(RulesService.gas_damage_for(guard.state, Gas.Kind.STEAM, Gas.MAX_LEVEL)).override_failure_message(
			"fixture: thick steam scalds nobody, so there is nothing to step out of").is_greater(0)

	SentryArchetype.take_squad_turn(squad, _live(board, zones), board.squad_manager)

	var moves := _move_destinations(squad)
	assert_int(moves.size()).override_failure_message("the sentry stood in the steam").is_equal(1)
	assert_that(moves[0]).is_not_equal(Vector2i(1, 1))
	assert_bool(zones.cells_in(ZONE).has(moves[0])).is_true()


func test_a_member_in_the_fire_steps_while_its_leader_stays() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var leader: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(0, 1))
	var member: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(2, 1))
	board.squad_manager.join_squad(member, leader.squad)
	var squad: Squad = _bind_sentry(leader, Vector2i(0, 1))
	_burn(board, Vector2i(2, 1))
	assert_bool(_burns(board, member, Vector2i(2, 1))).override_failure_message(
			"fixture: the fire hurts nobody").is_true()

	SentryArchetype.take_squad_turn(squad, _live(board, zones), board.squad_manager)

	assert_that(leader.get_projected_destination()).override_failure_message(
			"the leader left a post that was safe").is_equal(Vector2i(0, 1))
	var at := member.get_projected_destination()
	assert_that(at).override_failure_message("the member stood in the fire").is_not_equal(Vector2i(2, 1))
	_assert_safe_in_zone(board, zones, member, at)


# The only safe ground is outside the zone: it never leaves, and takes its turn at the post as before.
func test_with_its_whole_zone_burning_it_stays_and_takes_its_turn() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(1, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(1, 1))
	for cell: Vector2i in zones.cells_in(ZONE):
		_burn(board, cell)
	assert_bool(_burns(board, guard, Vector2i(4, 1))).override_failure_message(
			"fixture: the ground outside the zone must be safe, or leaving was never an option").is_false()

	SentryArchetype.take_squad_turn(squad, _live(board, zones), board.squad_manager)

	assert_array(_move_destinations(squad)).override_failure_message(
			"the sentry moved with nowhere safe inside its zone").is_empty()
	assert_int(H.given_orders(squad).size()).override_failure_message(
			"a sentry with nowhere to step took no turn at its post").is_greater(0)


func test_a_profile_that_ignores_hazards_stays_on_its_burning_post() -> void:
	var heedless := AIProfile.new()
	heedless.avoids_hazards = false
	AIProfiles.use_fixtures({"": heedless})
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(1, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(1, 1))
	_burn(board, Vector2i(1, 1))

	SentryArchetype.take_squad_turn(squad, _live(board, zones), board.squad_manager)

	assert_array(_move_destinations(squad)).is_empty()


# Beside a post that still burns, on the safe cell nearest it: nothing nearer is safe, so it waits.
func test_it_waits_beside_a_post_that_still_burns() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(2, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(1, 1))
	_burn(board, Vector2i(1, 1))

	SentryArchetype.take_squad_turn(squad, _live(board, zones), board.squad_manager)

	assert_array(_move_destinations(squad)).override_failure_message(
			"the sentry walked back onto a burning post, or wandered").is_empty()


# The walk home steers members too: the cell the formation would give this one burns. Two cells from
# the post, so the smoke it gives off next round does not reach the leader's own cell (#1514).
func test_walking_home_no_member_is_placed_on_a_burning_cell() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = _make_zone_manager()
	var leader: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(3, 1))
	var member: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(5, 1))
	board.squad_manager.join_squad(member, leader.squad)
	var squad: Squad = _bind_sentry(leader, Vector2i(0, 1))
	var unsteered := Vector2i(-1, -1)
	for move in GroupMoveSolver.plan(squad, Vector2i(0, 1), _live(board, zones), SentryArchetype._zone_set(squad, _live(board, zones))):
		if move.actor == member:
			unsteered = move.destination
	assert_that(unsteered).override_failure_message(
			"fixture: the formation gives the member no cell to burn").is_not_equal(Vector2i(-1, -1))
	_burn(board, unsteered)

	SentryArchetype.take_squad_turn(squad, _live(board, zones), board.squad_manager)

	assert_that(leader.get_projected_destination()).is_equal(Vector2i(0, 1))
	assert_that(member.get_projected_destination()).override_failure_message(
			"the walk home placed the member on the burning cell").is_not_equal(unsteered)


# Hold never moves (ruling 17, kept 2026-11-29): Hold is a sentry whose area is its own tile.
func test_a_hold_squad_stays_on_burning_ground() -> void:
	var board: Dictionary = _build_board()
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(1, 1))
	guard.squad.archetype = AIArchetype.Type.HOLD
	_burn(board, Vector2i(1, 1))
	assert_bool(_burns(board, guard, Vector2i(1, 1))).is_true()

	AIController.plan_squad(guard.squad, board.squad_manager.board_source.call(), board.squad_manager)

	assert_array(_move_destinations(guard.squad)).is_empty()


func test_a_sentry_with_no_zone_stays_on_burning_ground() -> void:
	var board: Dictionary = _build_board()
	var zones: ZoneManager = auto_free(ZoneManager.new())
	var guard: Unit = _spawn(board, Team.Faction.ENEMY, Vector2i(1, 1))
	var squad: Squad = _bind_sentry(guard, Vector2i(1, 1))
	_burn(board, Vector2i(1, 1))

	SentryArchetype.take_squad_turn(squad, _live(board, zones), board.squad_manager)

	assert_array(_move_destinations(squad)).is_empty()
