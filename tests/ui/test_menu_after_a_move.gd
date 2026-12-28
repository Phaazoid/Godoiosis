# The action ring opens by itself once a move is QUEUED (#421, dev 2026-12-27), so the usual next
# order costs one click fewer.
#
# Every case drives the real gesture: press Move on the ring, then click a tile. Picking a row fires
# game.clear_selection() on the way INTO the mode (ActionMenuController emits `cancelled` before
# `action_selected`), which is the trap #421 names: a ring opened a step too early comes up over a
# selection that was just dropped, and a case that set game_state directly could not see it.
#
# NOT COVERED: that the mouse press placing the move does not also pick a slice. These cases call the
# click dispatcher, so no real press ever reaches the ring.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const MenuDrive := preload("res://tests/support/menu_drive.gd")
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)

const START := Vector2i(1, 0)
const DEST := Vector2i(2, 0)
const OFF_THE_BOARD := Vector2i(40, 40)

var _main: Node
var game: Node2D


func before_test() -> void:
	PlayerSettings.reset_for_test()
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	game.scenario_manager.clear_board()
	game.game_state = game.GameState.IDLE
	for x in range(8):
		for y in range(3):
			game.grid.set_cell(Vector2i(x, y), GRASS_SOURCE, GRASS_ATLAS)
	await await_idle_frame()


func after_test() -> void:
	PlayerSettings.reset_for_test()
	get_tree().root.remove_child(_main)
	_main.free()


func _spawn_player(cell: Vector2i) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({}, Team.Faction.PLAYER), cell)
	unit.equipped_weapon = H.make_weapon()
	game.turn_manager.set_active_faction(Team.Faction.PLAYER)
	return unit


# An attack on an enemy the unit stands beside: an aim at nobody is refused.
func _queue_attack(unit: Unit) -> void:
	var foe_cell := START + Vector2i(0, 1)
	game.spawn_unit(H.make_unit_data({}, Team.Faction.ENEMY), foe_cell)
	assert_bool(game.squad_manager.queue_action(unit.squad,
			AttackAction.declare(unit, START, foe_cell))).override_failure_message(
			"fixture: the attack was refused").is_true()


func _press(label: String) -> void:
	var ring := MenuDrive.controller_of(game)
	assert_object(ring).override_failure_message("no ring is open to press '%s' on" % label).is_not_null()
	var path := MenuDrive.path_to(ring.level_nodes(), label)
	assert_array(path).override_failure_message("the ring offers no '%s'" % label).is_not_empty()
	for step: int in path:
		ring.aim_at(ring.point_in_slice(step))
		ring.commit()
	await await_idle_frame()


# Click the unit, press the row, and leave the tile pick to the case.
func _plan(unit: Unit, label := "Move") -> void:
	game._on_left_click(unit.get_projected_destination())
	await _press(label)


func test_a_queued_move_opens_the_units_ring() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(DEST)

	assert_vector(unit.get_projected_destination()).is_equal(DEST)
	var ring := MenuDrive.controller_of(game)
	assert_object(ring).override_failure_message("the move was queued and no ring opened").is_not_null()
	assert_object(ring.local_unit).is_same(unit)
	assert_object(game.selected_unit).is_same(unit)
	assert_int(game.game_state).is_equal(game.GameState.TILE_SELECTED)


# The point of the whole thing, and where the clear_selection() trap would bite: the pick has to land
# in aiming with the unit still selected and its move still queued.
func test_an_attack_picked_from_that_ring_opens_aiming() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(DEST)

	var ring := MenuDrive.controller_of(game)
	var attack := MenuDrive.first_leaf_under(ring.level_nodes(), MenuDrive.kit_category(game, unit))
	assert_dict(attack).override_failure_message("the ring offers no attack").is_not_empty()
	await _press(String(attack["name"]))

	assert_int(game.game_state).is_equal(game.GameState.ATTACK_TARGETING)
	assert_object(game.selected_unit).is_same(unit)
	assert_vector(unit.get_projected_destination()).is_equal(DEST)


# Right-click closes it and keeps the move: dismissing a ring costs nothing. The next press, from rest,
# is the ordinary undo and re-opens the move's planning (#417).
func test_dismissing_that_ring_keeps_the_move() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(DEST)
	MenuDrive.controller_of(game).back()
	await await_idle_frame()

	assert_object(MenuDrive.controller_of(game)).is_null()
	assert_int(game.game_state).is_equal(game.GameState.IDLE)
	assert_vector(unit.get_projected_destination()).is_equal(DEST)

	game._on_right_click()
	assert_int(game.game_state).is_equal(game.GameState.CHOOSING_MOVE)


# A click past the whole range leaves the mode with nothing queued, which is not a move to follow.
func test_a_click_that_queues_nothing_opens_no_ring() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(OFF_THE_BOARD)

	assert_int(game.game_state).is_equal(game.GameState.IDLE)
	assert_bool(unit.has_action_type_queued(BaseAction.ActionType.MOVE)).is_false()
	assert_object(MenuDrive.controller_of(game)).is_null()


func test_right_clicking_out_of_the_pick_opens_no_ring() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_right_click()

	assert_int(game.game_state).is_equal(game.GameState.IDLE)
	assert_object(MenuDrive.controller_of(game)).is_null()


# A main action already queued: the ring could offer no other, and the queue refuses the move too.
# Entered by the mode's own door, because no row leads here.
func test_with_the_main_action_queued_no_ring_opens() -> void:
	var unit := _spawn_player(START)
	_queue_attack(unit)
	assert_bool(game.main_action_menu.can_take_main_action(unit)).is_false()
	game.select_unit(unit, START)
	game.enter_move_mode(unit)
	game._on_left_click(DEST)

	assert_object(MenuDrive.controller_of(game)).is_null()


# ...and the half of that rule the queue gate would otherwise hide: the door itself refuses.
func test_the_door_itself_asks_whether_a_main_action_is_left() -> void:
	var unit := _spawn_player(START)
	game._open_ring_after_move(unit)
	assert_object(MenuDrive.controller_of(game)).override_failure_message(
			"fixture: the door opens for nobody").is_not_null()
	game.main_action_menu.close_ring()
	await await_idle_frame()

	_queue_attack(unit)
	game._open_ring_after_move(unit)
	assert_object(MenuDrive.controller_of(game)).is_null()


func test_a_group_move_opens_no_ring() -> void:
	var leader := _spawn_player(START)
	var member := _spawn_player(Vector2i(0, 0))
	await await_idle_frame()
	game.squad_manager.join_squad(member, leader.squad)
	await _plan(leader, "Group Move")
	game._on_left_click(DEST)

	assert_vector(leader.get_projected_destination()).override_failure_message(
			"fixture: the formation was not queued").is_equal(DEST)
	assert_object(MenuDrive.controller_of(game)).is_null()


func test_the_setting_turns_it_off() -> void:
	PlayerSettings.set_on(PlayerSettings.Setting.OPEN_MENU_AFTER_MOVE, false)
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(DEST)

	assert_vector(unit.get_projected_destination()).is_equal(DEST)
	assert_int(game.game_state).is_equal(game.GameState.IDLE)
	assert_object(MenuDrive.controller_of(game)).is_null()
