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
	unit.tick_stat_effects()
	var left := unit.state.effect_of(ARMOR).turns_remaining
	var mov := unit.get_mov()
	var saved: ScenarioData = game.scenario_manager.capture_scenario("conditions")
	await game.scenario_manager.apply_scenario(saved)
	await await_idle_frame()
	var back: Unit = game._all_units()[0]
	assert_object(back).is_not_same(unit)
	assert_int(back.state.get_state_def()).is_equal(7)
	assert_int(back.state.effect_of(ARMOR).turns_remaining).is_equal(left)
	assert_int(back.state.effect_of(WIND).turns_remaining).is_equal(StatEffect.PERMANENT)
	assert_int(back.get_mov()).is_equal(mov)
