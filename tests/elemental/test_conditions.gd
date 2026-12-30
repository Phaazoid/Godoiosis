# CONDITIONS (#113): the rules of a state that carries an effect, off the board: its clock, its strength,
# who a helpful cast can land on and what it leaves alone, and what a save keeps. How a pass plans and
# plays one is tests/flow/test_execute_two_hosts.gd's condition cases.
#
# Every number is read off the condition's own file (StateRules), never typed: they are the dev's to tune.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)

const PLAYER := Team.Faction.PLAYER
const ENEMY := Team.Faction.ENEMY
const ARMOR := Elemental.State.STONE_ARMOR
const RING := Elemental.State.AQUA_RING
const WIND := Elemental.State.WIND_WALKER
const ROOTED := Elemental.State.ROOTED
const STAGGERED := Elemental.State.STAGGERED

var _main: Node
var game: Node2D


func before_test() -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	game.mission_controller._close_mission_select()
	game.scenario_manager.clear_board()
	game.game_state = game.GameState.IDLE
	for x in range(10):
		for y in range(5):
			game.grid.paint(Vector2i(x, y), GRASS_SOURCE, GRASS_ATLAS)
	await await_idle_frame()


func after_test() -> void:
	game.scenario_manager.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()


func _spawn(faction: Team.Faction, cell: Vector2i, attack: WeaponAttackData = null) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({Stats.Stat.MHP: 80}, faction), cell)
	unit.set_current_hp(unit.get_max_hp())
	if attack != null:
		var weapon := H.make_weapon()
		weapon.template.main_attack = attack
		unit.equipped_weapon = weapon
	return unit


func _gives(state: Elemental.State, amount := 0) -> WeaponAttackData:
	var attack := WeaponAttackData.new()
	attack.deals_no_damage = true
	attack.hits_allies = true
	attack.applies_state = state
	attack.state_amount = amount
	return attack


func _strike(attacker: Unit, at: Vector2i) -> void:
	game.select_unit(attacker, attacker.movement.cell)
	game.enter_attack_mode(attacker)
	game._click_attack_targeting(at)
	assert_bool(attacker.has_action_type_queued(BaseAction.ActionType.ATTACK)).override_failure_message(
			"the game refused the aim at %s" % at).is_true()
	await game.order_executor.execute_orders(attacker.squad.get_leader())


# --- the files --------------------------------------------------------------------------------------

# A state's file is found by Elemental.carries_effect alone, and gives at most one amount, since an
# attack's own strength stands in for "the" number.
func test_every_state_that_carries_an_effect_has_a_sound_file() -> void:
	for state: Elemental.State in Elemental.State.values():
		var rules := StateRules.for_state(state) if state != Elemental.State.NONE else null
		assert_bool(rules != null).override_failure_message(
				"%s: a StateRules file and Elemental.carries_effect disagree" % Elemental.State.keys()[state]) \
			.is_equal(Elemental.carries_effect(state))
		if rules != null:
			assert_bool(rules.def_bonus != 0 and rules.mov_bonus != 0).override_failure_message(
					"%s gives both Defence and movement, and one strength cannot say both" % Elemental.State.keys()[state]).is_false()


# --- strength and clock -----------------------------------------------------------------------------

func test_the_numbers_a_held_condition_moves() -> void:
	var unit := _spawn(PLAYER, Vector2i(1, 1))
	var def_before: int = RulesService.def_breakdown(unit.state, unit.movement.cell, game._board())["total"]
	var mov_before := unit.get_mov()
	unit.add_element_state(ARMOR, 0, 4)
	unit.add_element_state(WIND, 0, 3)
	assert_int(RulesService.def_breakdown(unit.state, unit.movement.cell, game._board())["total"] - def_before).is_equal(4)
	# Against a kind the armour worn does not cover, too: it is on the body, not the plate.
	assert_int(RulesService.def_against(unit.state, unit.movement.cell, game._board(), AttackData.Kind.SHOCK)["states"]).is_equal(4)
	assert_int(unit.get_mov() - mov_before).is_equal(3)
	unit.remove_element_state(ARMOR)
	unit.remove_element_state(WIND)
	assert_int(unit.get_mov()).is_equal(mov_before)
	assert_int(unit.state.get_state_def()).is_equal(0)


# The queued row and the body both say what is HELD after a recast, never what the weaker cast offered.
func test_a_weaker_recast_starts_the_clock_over_and_keeps_the_stronger_amount() -> void:
	var weak := Elemental.rules_of(ARMOR).own_amount()
	var caster := _spawn(PLAYER, Vector2i(1, 1), _gives(ARMOR, weak))
	var ally := _spawn(PLAYER, Vector2i(2, 1))
	ally.add_element_state(ARMOR, 0, weak + 2)
	ally.tick_stat_effects()
	assert_int(ally.state.effect_of(ARMOR).turns_remaining).is_less(Elemental.default_turns(ARMOR))

	await _strike(caster, Vector2i(2, 1))

	assert_int(ally.state.effect_of(ARMOR).turns_remaining).is_equal(Elemental.default_turns(ARMOR))
	assert_int(ally.state.get_state_def()).is_equal(weak + 2)
	assert_int(ally.stat_effects.size()).override_failure_message("the recast stacked").is_equal(1)


func test_the_clock_runs_out_and_takes_the_condition_with_it() -> void:
	var unit := _spawn(PLAYER, Vector2i(1, 1))
	unit.add_element_state(RING)
	var units: Array[Unit] = [unit]
	for turn in Elemental.default_turns(RING):
		assert_bool(unit.element_states.has(RING)).override_failure_message("gone after %d turns" % turn).is_true()
		TurnBoundary.turn_start_ticks(units, PLAYER, game._board())
	assert_bool(unit.element_states.has(RING)).is_false()
	assert_bool(unit.state.is_immune_to_kind(AttackData.Kind.SLASH)).is_false()


func test_a_turn_that_starts_beside_its_source_does_not_count() -> void:
	game.vein_field.set_kind(Vector2i(1, 0), Vein.Kind.EARTH)
	var unit := _spawn(PLAYER, Vector2i(1, 1))
	unit.add_element_state(ARMOR)
	unit.add_element_state(RING)   # water's, so the earth vein holds nothing still for it
	var units: Array[Unit] = [unit]
	TurnBoundary.turn_start_ticks(units, PLAYER, game._board())
	assert_int(unit.state.effect_of(ARMOR).turns_remaining).is_equal(Elemental.default_turns(ARMOR))
	assert_int(unit.state.effect_of(RING).turns_remaining).is_equal(Elemental.default_turns(RING) - 1)


# THE WIRE: the hand-off itself reaches the board, so a real turn start holds the clock still.
func test_the_real_turn_hand_off_reads_the_ground() -> void:
	game.vein_field.set_kind(Vector2i(1, 0), Vein.Kind.EARTH)
	var beside := _spawn(PLAYER, Vector2i(1, 1))
	var away := _spawn(PLAYER, Vector2i(5, 3))
	for unit: Unit in [beside, away]:
		unit.add_element_state(ARMOR)
	game._on_turn_started(PLAYER)
	await await_idle_frame()
	assert_int(beside.state.effect_of(ARMOR).turns_remaining).is_equal(Elemental.default_turns(ARMOR))
	assert_int(away.state.effect_of(ARMOR).turns_remaining).is_equal(Elemental.default_turns(ARMOR) - 1)


# --- what does not spend the wind --------------------------------------------------------------------

func test_a_cancelled_walk_and_a_hold_keep_the_wind() -> void:
	var unit := _spawn(PLAYER, Vector2i(1, 1), _gives(ARMOR))
	unit.add_element_state(WIND)
	game.select_unit(unit, unit.movement.cell)
	game.enter_move_mode(unit)
	game._click_choosing_move(Vector2i(3, 1))
	assert_bool(unit.has_action_type_queued(BaseAction.ActionType.MOVE)).is_true()
	var plan: ResolvedPlan = game.squad_manager.resolve_plan(unit.squad, game._board())
	assert_bool(PlanResolver.projected_states(unit, plan.hypo).has(WIND)).override_failure_message(
			"the queued walk does not preview spending it").is_false()
	game.squad_manager.cancel_move_for_unit(unit)
	assert_bool(unit.element_states.has(WIND)).is_true()

	# A pass whose only walk is the Hold filler: the unit casts and stays put.
	var ally := _spawn(PLAYER, Vector2i(2, 1))
	await _strike(unit, Vector2i(2, 1))
	assert_bool(ally.element_states.has(ARMOR)).override_failure_message("fixture: the pass did not run").is_true()
	assert_bool(unit.element_states.has(WIND)).override_failure_message("holding still spent it").is_true()


func test_a_shove_keeps_the_wind() -> void:
	var gust := WeaponAttackData.new()
	gust.deals_no_damage = true
	gust.knockback = 2
	var shover := _spawn(PLAYER, Vector2i(1, 1), gust)
	var foe := _spawn(ENEMY, Vector2i(2, 1))
	foe.add_element_state(WIND)
	await _strike(shover, Vector2i(2, 1))
	assert_that(foe.movement.cell).override_failure_message("fixture: nothing was shoved").is_not_equal(Vector2i(2, 1))
	assert_bool(foe.element_states.has(WIND)).is_true()


# --- a helpful cast ----------------------------------------------------------------------------------

func test_a_helpful_cast_leaves_the_watch_standing() -> void:
	var lane := WeaponAttackData.new()
	lane.can_overwatch = true
	var caster := _spawn(PLAYER, Vector2i(1, 1), _gives(ARMOR))
	var watcher := _spawn(PLAYER, Vector2i(2, 1), lane)
	watcher.arm_watch(watcher.movement.cell, Vector2i(3, 1), [Vector2i(3, 1)] as Array[Vector2i], lane)
	assert_bool(watcher.watch.is_armed()).is_true()
	await _strike(caster, Vector2i(2, 1))
	assert_bool(watcher.element_states.has(ARMOR)).is_true()
	assert_bool(watcher.watch.is_armed()).override_failure_message("the cast that helped broke its watch").is_true()


func test_a_helpful_cast_never_takes_an_enemy() -> void:
	var caster := _spawn(PLAYER, Vector2i(1, 1), _gives(ARMOR))
	var foe := _spawn(ENEMY, Vector2i(2, 1))
	var ally := _spawn(PLAYER, Vector2i(1, 2))
	var cast := caster.get_fired_attack()
	assert_bool(RulesService.is_attack_victim(caster.state, foe, cast)).is_false()
	assert_bool(RulesService.is_attack_victim(caster.state, ally, cast)).is_true()
	cast.deals_no_damage = false   # with damage behind it, it is an attack like any other
	assert_bool(RulesService.is_attack_victim(caster.state, foe, cast)).is_true()


# An immunity to a slash is not one to the ground.
func test_a_fall_still_hurts_a_ringed_unit() -> void:
	var shove := WeaponAttackData.new()
	shove.damage_kind = AttackData.Kind.SLASH
	shove.power = 9
	shove.knockback = 1
	for x in [1, 2]:
		game.board_heights.set_cell(Vector2i(x, 1), 2 * Terrain.UNITS_PER_LEVEL)
	var shover := _spawn(PLAYER, Vector2i(1, 1), shove)
	var foe := _spawn(ENEMY, Vector2i(2, 1))
	foe.add_element_state(RING)
	game.select_unit(shover, shover.movement.cell)
	game.enter_attack_mode(shover)
	game._click_attack_targeting(Vector2i(2, 1))
	var plan: ResolvedPlan = game.squad_manager.resolve_plan(shover.squad, game._board())
	var hit := plan.attacks[0].resolved
	assert_bool(hit.kind_immune).is_true()
	assert_int(hit.fall_damage).override_failure_message("fixture: nobody fell").is_greater(0)
	assert_int(hit.damage).is_equal(hit.fall_damage)


# --- can't walk (Rooted) -----------------------------------------------------------------------------

func _ticks(faction: Team.Faction) -> void:
	var units: Array[Unit] = game._all_units()
	TurnBoundary.turn_start_ticks(units, faction, game._board())


func _walks_queued(squad: Squad) -> Array[Unit]:
	var walkers: Array[Unit] = []
	for action in squad.action_queue:
		if action is MoveAction and not (action as MoveAction).is_hold_position:
			walkers.append(action.actor)
	return walkers


func _row(unit: Unit, id: int) -> Dictionary:
	return game.main_action_menu._verb_node(id, game.main_action_menu._verb_block_reason(unit, id))


func test_rooted_is_no_movement_at_all_whatever_else_is_held() -> void:
	var unit := _spawn(PLAYER, Vector2i(3, 2))
	unit.add_element_state(WIND, 0, 5)
	unit.add_element_state(ROOTED)
	assert_int(unit.get_mov()).is_equal(0)
	assert_int(unit.previewed_mov(H.make_weapon(), true)).is_equal(0)
	assert_array(RulesService.compute_move_range(unit, game._board()).reachable.keys()).is_empty()
	unit.remove_element_state(ROOTED)
	assert_int(unit.get_mov()).is_greater(5)


# The order, the ring's row and the reason both give; a Hold is no walk, so the pass can still have one.
func test_a_rooted_unit_is_refused_a_walk_and_keeps_its_attack_and_its_wind() -> void:
	var unit := _spawn(PLAYER, Vector2i(1, 1), _gives(ARMOR))
	var ally := _spawn(PLAYER, Vector2i(2, 1))
	var route := RulesService.route_to(unit, RulesService.compute_move_range(unit, game._board()), Vector2i(1, 2), game._board())
	unit.add_element_state(WIND)
	assert_str(String(_row(unit, MainActionMenu.MOVE).get("tooltip", ""))).not_contains("can't walk")
	unit.add_element_state(ROOTED)
	var walk := MoveAction.new()
	walk.init(unit, route, null)
	assert_str(walk.actor_block_reason()).is_equal(unit.state.walk_block_reason())
	assert_bool(game.squad_manager.queue_action(unit.squad, walk)).is_false()
	var hold := MoveAction.new()
	hold.init_hold_position(unit, null)
	assert_str(hold.actor_block_reason()).is_empty()
	assert_array(game.main_action_menu.populate(unit)).contains([MainActionMenu.MOVE, MainActionMenu.ATTACK])
	assert_bool(_row(unit, MainActionMenu.MOVE).get("disabled", false)).is_true()
	await _strike(unit, Vector2i(2, 1))
	assert_bool(ally.element_states.has(ARMOR)).override_failure_message("a rooted unit could not act").is_true()
	assert_bool(unit.element_states.has(WIND)).override_failure_message("standing still spent its wind").is_true()


# THE PLAYER'S CLOCK: rooted on our turn, an enemy loses exactly its next turn's walk.
func test_an_enemy_rooted_on_our_turn_loses_exactly_its_next_turn() -> void:
	var foe := _spawn(ENEMY, Vector2i(5, 2))
	foe.add_element_state(ROOTED)
	_ticks(ENEMY)
	assert_int(foe.get_mov()).override_failure_message("it walks on the turn it should lose").is_equal(0)
	assert_str(Elemental.effect_text(ROOTED, 0, foe.state.effect_of(ROOTED).turns_remaining)).contains("this turn")
	_ticks(PLAYER)
	assert_bool(foe.element_states.has(ROOTED)).override_failure_message("still rooted after its turn ended").is_false()
	assert_int(foe.stat_effects.size()).is_equal(0)


func test_one_rooted_on_its_own_side_s_turn_loses_the_next_one_too() -> void:
	var ally := _spawn(PLAYER, Vector2i(1, 1))
	ally.add_element_state(ROOTED)
	_ticks(ENEMY)
	_ticks(Team.Faction.ALLY)
	assert_int(ally.get_mov()).is_equal(0)
	_ticks(PLAYER)
	assert_int(ally.get_mov()).is_equal(0)
	_ticks(ENEMY)
	assert_int(ally.get_mov()).is_greater(0)


# THE WIRE: the game's own hand-off ends it.
func test_the_real_hand_off_ends_a_rooting_whose_turn_is_over() -> void:
	_spawn(PLAYER, Vector2i(1, 1))
	var foe := _spawn(ENEMY, Vector2i(8, 3))
	foe.add_element_state(ROOTED)
	foe.tick_stat_effects()
	game._on_turn_started(PLAYER)
	await await_idle_frame()
	assert_bool(foe.element_states.has(ROOTED)).is_false()


# A member who can't walk is left where it stands and the formation still goes; a leader's row greys.
func test_group_move_leaves_a_rooted_member_and_is_refused_a_rooted_leader() -> void:
	var leader := _spawn(PLAYER, Vector2i(3, 2))
	var member := _spawn(PLAYER, Vector2i(3, 3))
	var other := _spawn(PLAYER, Vector2i(2, 2))
	game.squad_manager.join_squad(member, leader.squad)
	game.squad_manager.join_squad(other, leader.squad)
	game.turn_manager.set_active_faction(PLAYER)
	member.add_element_state(ROOTED)
	assert_array(game.main_action_menu.populate(leader)).contains([MainActionMenu.GROUP_MOVE])
	assert_bool(_row(leader, MainActionMenu.GROUP_MOVE).get("disabled", false)).is_false()
	assert_bool(game.squad_manager.queue_group_move(leader.squad, Vector2i(4, 2), game._board())).is_true()
	assert_array(_walks_queued(leader.squad)).contains([leader]).not_contains([member])
	assert_that(member.get_projected_destination()).is_equal(Vector2i(3, 3))
	# It still counts for the leash: nowhere it could not stay in contact with is offered.
	var far: Array[Vector2i] = [Vector2i(9, 0)]
	assert_array(GroupMoveSolver.stranding(leader.squad, game._board(), far)[Vector2i(9, 0)]).contains([member])

	game.squad_manager.cancel_squad_moves(leader.squad)
	member.remove_element_state(ROOTED)
	leader.add_element_state(ROOTED)
	assert_array(game.main_action_menu.populate(leader)).contains([MainActionMenu.GROUP_MOVE])
	assert_bool(_row(leader, MainActionMenu.GROUP_MOVE).get("disabled", false)).is_true()


# The AI goes through the same door: it hits what is beside it and queues no walk at what is not.
func test_a_rooted_enemy_fights_from_where_it_stands_and_never_walks() -> void:
	var blow := WeaponAttackData.new()
	blow.power = 5
	_spawn(PLAYER, Vector2i(6, 2))
	var beside := _spawn(ENEMY, Vector2i(5, 2), blow)
	var away := _spawn(ENEMY, Vector2i(1, 2), blow)
	var free := _spawn(ENEMY, Vector2i(1, 4), blow)
	for foe: Unit in [beside, away]:
		foe.add_element_state(ROOTED)
	for foe: Unit in [beside, away, free]:
		RushdownArchetype.take_squad_turn(foe.squad, game._board(), game.squad_manager)
	assert_array(_walks_queued(free.squad)).override_failure_message("fixture: nobody walks at all").is_equal([free])
	for foe: Unit in [beside, away]:
		assert_array(_walks_queued(foe.squad)).is_empty()
	assert_bool(away.has_action_type_queued(BaseAction.ActionType.ATTACK)).is_false()
	assert_bool(beside.has_action_type_queued(BaseAction.ActionType.ATTACK)).override_failure_message(
			"a rooted enemy did not hit the unit beside it").is_true()


# Bad for its holder, so it is a hit like any other: it takes enemies and it breaks a watch.
func test_a_rooting_cast_breaks_a_watch() -> void:
	var lane := WeaponAttackData.new()
	lane.can_overwatch = true
	var caster := _spawn(PLAYER, Vector2i(1, 1), _gives(ROOTED))
	var watcher := _spawn(ENEMY, Vector2i(2, 1), lane)
	watcher.arm_watch(watcher.movement.cell, Vector2i(3, 1), [Vector2i(3, 1)] as Array[Vector2i], lane)
	assert_bool(watcher.watch.is_armed()).is_true()
	await _strike(caster, Vector2i(2, 1))
	assert_bool(watcher.element_states.has(ROOTED)).is_true()
	assert_bool(watcher.watch == null or not watcher.watch.is_armed()).override_failure_message("the watch still stands").is_true()


# --- can't counter (Staggered) ------------------------------------------------------------------------

# Open through every other side's turn, over as its own starts.
func test_a_staggered_caster_is_open_until_its_own_next_turn() -> void:
	var caster := _spawn(PLAYER, Vector2i(1, 1), WeaponAttackData.new())
	assert_bool(caster.attack_source_can_counter()).override_failure_message("fixture: it never counters").is_true()
	caster.add_element_state(STAGGERED)
	_ticks(ENEMY)
	assert_bool(caster.attack_source_can_counter()).is_false()
	_ticks(PLAYER)
	assert_bool(caster.attack_source_can_counter()).is_true()


# --- the carving's empowered form ------------------------------------------------------------------

# An empowered cast's strength is the form's, at the same door every other delta goes through.
func test_a_form_lays_its_own_strength_over_the_carving() -> void:
	var carving := TransmutationData.new()
	carving.applies_state = ARMOR
	carving.state_amount = 2
	var form := EmpoweredForm.new()
	assert_bool(form.changes_anything()).is_false()
	form.state_amount = 5
	assert_bool(form.changes_anything()).is_true()
	carving.empowered = form
	assert_int(carving.empowered_carving().state_amount).is_equal(5)
	form.state_amount = 0
	carving.empowered = form
	assert_int(carving.empowered_carving().state_amount).is_equal(2)


# --- a save ------------------------------------------------------------------------------------------

func test_a_save_keeps_the_clock_and_the_strength() -> void:
	var unit := _spawn(PLAYER, Vector2i(1, 1))
	unit.add_element_state(ARMOR, 0, 7)
	unit.add_element_state(WIND, 0, 3)
	unit.add_element_state(STAGGERED, 3)
	unit.tick_stat_effects()
	var left := unit.state.effect_of(ARMOR).turns_remaining
	var mov := unit.get_mov()
	var saved: ScenarioData = game.scenario_manager.capture_scenario("conditions")
	await game.scenario_manager.apply_scenario(saved)
	await await_idle_frame()
	var back: Unit = game._all_units()[0]
	assert_object(back).is_not_same(unit)
	assert_bool(back.state.is_counter_stopped()).is_true()
	assert_int(back.state.effect_of(STAGGERED).turns_remaining).is_equal(2)
	assert_int(back.state.get_state_def()).is_equal(7)
	assert_int(back.state.effect_of(ARMOR).turns_remaining).is_equal(left)
	assert_int(back.state.effect_of(WIND).turns_remaining).is_equal(StatEffect.PERMANENT)
	assert_int(back.get_mov()).is_equal(mov)


func test_a_save_keeps_a_rooting_and_when_it_ends() -> void:
	var foe := _spawn(ENEMY, Vector2i(1, 1))
	foe.add_element_state(ROOTED)
	_ticks(ENEMY)
	var saved: ScenarioData = game.scenario_manager.capture_scenario("rooted")
	await game.scenario_manager.apply_scenario(saved)
	await await_idle_frame()
	var back: Unit = game._all_units()[0]
	assert_int(back.get_mov()).is_equal(0)
	_ticks(PLAYER)
	assert_int(back.get_mov()).is_greater(0)
