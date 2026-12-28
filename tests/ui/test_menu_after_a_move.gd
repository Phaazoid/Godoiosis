# The action ring opens by itself once a move is QUEUED (#421, dev 2026-12-27), so the usual next
# order costs one click fewer. The camera is asked to look at where the unit will stand, and the ring
# sits mid-screen. Its Hold slice, for a unit that only wanted to move, is the second half of this file.
#
# Every case drives the real gesture: press Move on the ring, then click a tile. Picking a row fires
# game.clear_selection() on the way INTO the mode (ActionMenuController emits `cancelled` before
# `action_selected`), which is the trap #421 names: a ring opened a step too early comes up over a
# selection that was just dropped, and a case that set game_state directly could not see it.
#
# NOT COVERED: that the mouse press placing the move does not also pick a slice. These cases call the
# click dispatcher, so that press never reaches the ring; the presses that follow it do. Nor that the
# system flags a second press as a double click: these cases set the flag themselves.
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
var _looks: Array[Vector2i] = []   # every cell the camera was asked to look at


func before_test() -> void:
	# Headless windows can be tiny, and a click has to land inside this one.
	get_tree().root.size = Vector2i(1280, 720)
	PlayerSettings.reset_for_test()
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	await await_idle_frame()   # game._ready defers the title screen by a frame
	game.mission_controller._close_mission_select()
	game.scenario_manager.clear_board()
	game.scenario_director.disarm()
	game.game_state = game.GameState.IDLE
	for x in range(8):
		for y in range(3):
			game.grid.set_cell(Vector2i(x, y), GRASS_SOURCE, GRASS_ATLAS)
	_looks.clear()
	game.view_focus_requested.connect(func(cell: Vector2i) -> void: _looks.append(cell))
	# A headless window is never told the mouse entered it (test_objective_rows' line).
	get_tree().root.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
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


# Click the unit, press the row, and leave the tile pick to the case. Pressing the row brings the
# camera back to the unit on its own (#471), so the record starts after it.
func _plan(unit: Unit, label := "Move") -> void:
	game._on_left_click(unit.get_projected_destination())
	await _press(label)
	_looks.clear()


func _mid_screen() -> Vector2:
	return (game.get_viewport().get_visible_rect().size / 2.0).floor()


# A left click through the WINDOW, down to the ring (test_execute_refusal's way in), at a point of the
# game's own 1280x720. Handing it to the game view directly never arrives.
func _mouse_click(at: Vector2, double_click := false) -> void:
	var view: Viewport = game.get_viewport()
	var container := _main.get_node("GameContainer") as Control
	var on_screen := container.get_global_rect().position + view.get_final_transform() * at
	var motion := InputEventMouseMotion.new()
	motion.position = on_screen
	motion.global_position = on_screen
	Input.parse_input_event(motion)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.double_click = double_click and pressed
		event.position = on_screen
		event.global_position = on_screen
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await await_idle_frame()


func _assert_no_ring_and_no_look() -> void:
	assert_object(MenuDrive.controller_of(game)).override_failure_message("a ring opened").is_null()
	assert_array(_looks).override_failure_message("no ring opened, yet the camera was sent to %s" % [_looks]).is_empty()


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


# One place on screen wherever the tile was, over the tile the unit will stand on (dev, 2026-12-28).
func test_the_camera_goes_to_the_move_and_the_ring_sits_mid_screen() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(DEST)
	await await_idle_frame()   # the ring clamps itself onto the screen a frame after it opens

	assert_array(_looks).override_failure_message(
			"the camera was asked to look at %s, not once at the move's tile" % [_looks]).is_equal([DEST])
	assert_vector(MenuDrive.controller_of(game)._centre).is_equal(_mid_screen())


func test_clicking_a_unit_yourself_leaves_the_camera_alone() -> void:
	var unit := _spawn_player(START)
	game._on_left_click(unit.movement.cell)

	assert_object(MenuDrive.controller_of(game)).is_not_null()
	assert_array(_looks).override_failure_message("a click on the unit moved the camera").is_empty()


# The ring is mid-screen and the pointer is still on the tile, so the second press of a double click
# would pick whichever slice lies that way. Every direction, because some slice lies in each.
func test_the_second_half_of_the_opening_double_click_picks_nothing() -> void:
	var unit := _spawn_player(START)
	for way: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		await _plan(unit)
		game._on_left_click(DEST)
		await await_idle_frame()
		var ring := MenuDrive.controller_of(game)
		await _mouse_click(_mid_screen() + way * 300.0, true)

		assert_object(MenuDrive.controller_of(game)).override_failure_message(
				"a press toward %s closed the ring or picked from it" % way).is_same(ring)
		if not is_instance_valid(ring):
			return
		assert_int(ring._levels.size()).override_failure_message(
				"a press toward %s opened a category" % way).is_equal(1)
		assert_vector(unit.get_projected_destination()).override_failure_message(
				"a press toward %s cost the move" % way).is_equal(DEST)
		game.main_action_menu.close_ring()
		await await_idle_frame()
		game._on_queue_cancel_requested(unit.squad.action_queue[0])


# Two quick picks inside the ring arrive flagged as a double click too, and the second still counts.
func test_a_quick_second_click_inside_the_ring_still_picks() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(DEST)
	await await_idle_frame()
	var ring := MenuDrive.controller_of(game)
	var attack := MenuDrive.first_leaf_under(ring.level_nodes(), MenuDrive.kit_category())
	var path := MenuDrive.path_to(ring.level_nodes(), String(attack.get("name", "")))
	assert_array(path).override_failure_message("fixture: the attack is not one ring in").has_size(2)
	await _mouse_click(ring.point_in_slice(path[0]))
	await _mouse_click(ring.point_in_slice(path[1]), true)

	assert_int(game.game_state).override_failure_message("the quick second click was swallowed").is_equal(
			game.GameState.ATTACK_TARGETING)
	assert_vector(unit.get_projected_destination()).is_equal(DEST)


# The point of the whole thing, and where the clear_selection() trap would bite: the pick has to land
# in aiming with the unit still selected and its move still queued.
func test_an_attack_picked_from_that_ring_opens_aiming() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(DEST)

	var ring := MenuDrive.controller_of(game)
	var attack := MenuDrive.first_leaf_under(ring.level_nodes(), MenuDrive.kit_category())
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
	_assert_no_ring_and_no_look()


func test_right_clicking_out_of_the_pick_opens_no_ring() -> void:
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_right_click()

	assert_int(game.game_state).is_equal(game.GameState.IDLE)
	_assert_no_ring_and_no_look()


# A main action already queued: the ring could offer no other, and the queue refuses the move too.
# Entered by the mode's own door, because no row leads here.
func test_with_the_main_action_queued_no_ring_opens() -> void:
	var unit := _spawn_player(START)
	_queue_attack(unit)
	assert_bool(game.main_action_menu.can_take_main_action(unit)).is_false()
	game.select_unit(unit, START)
	game.enter_move_mode(unit)
	game._on_left_click(DEST)

	_assert_no_ring_and_no_look()


# ...and the half of that rule the queue gate would otherwise hide: the door itself refuses.
func test_the_door_itself_asks_whether_a_main_action_is_left() -> void:
	var unit := _spawn_player(START)
	game._open_ring_after_move(unit)
	assert_object(MenuDrive.controller_of(game)).override_failure_message(
			"fixture: the door opens for nobody").is_not_null()
	game.main_action_menu.close_ring()
	await await_idle_frame()

	_queue_attack(unit)
	_looks.clear()
	game._open_ring_after_move(unit)
	_assert_no_ring_and_no_look()


func test_a_group_move_opens_no_ring() -> void:
	var leader := _spawn_player(START)
	var member := _spawn_player(Vector2i(0, 0))
	await await_idle_frame()
	game.squad_manager.join_squad(member, leader.squad)
	await _plan(leader, "Group Move")
	game._on_left_click(DEST)

	assert_vector(leader.get_projected_destination()).override_failure_message(
			"fixture: the formation was not queued").is_equal(DEST)
	_assert_no_ring_and_no_look()


func test_the_setting_turns_it_off() -> void:
	PlayerSettings.set_on(PlayerSettings.Setting.OPEN_MENU_AFTER_MOVE, false)
	var unit := _spawn_player(START)
	await _plan(unit)
	game._on_left_click(DEST)

	assert_vector(unit.get_projected_destination()).is_equal(DEST)
	assert_int(game.game_state).is_equal(game.GameState.IDLE)
	_assert_no_ring_and_no_look()


# --- Hold: this unit does nothing more ------------------------------------------------------------

func _offers(unit: Unit, id: int) -> bool:
	var rows: Array = game.main_action_menu.populate(unit)
	return rows.has(id)


# The top level of the ring that is up, by name.
func _slices() -> Array[String]:
	var names: Array[String] = []
	var ring := MenuDrive.controller_of(game)
	if ring != null:
		for node: Dictionary in ring.level_nodes():
			names.append(String(node.get("name", "")))
	return names


# Everything a pass would read off the squad's queue: which orders, whose, and where they lead.
func _orders(squad: Squad) -> Array[String]:
	var out: Array[String] = []
	for action: BaseAction in squad.action_queue:
		out.append("%d %s %s" % [action.get_instance_id(), action.actor.get_instance_id(),
				action.actor.get_projected_destination()])
	return out


# A leader and one squadmate, the leader's move queued and its ring up.
func _leader_moved() -> Array[Unit]:
	var leader := _spawn_player(START)
	var mate := _spawn_player(Vector2i(0, 0))
	await await_idle_frame()
	game.squad_manager.join_squad(mate, leader.squad)
	assert_object(mate.squad).override_failure_message("fixture: the squad did not form").is_same(leader.squad)
	await _plan(leader)
	game._on_left_click(DEST)
	assert_vector(leader.get_projected_destination()).override_failure_message(
			"fixture: the move was not queued").is_equal(DEST)
	return [leader, mate]


func test_hold_is_one_click_after_a_move_and_never_beside_wait() -> void:
	var unit := _spawn_player(START)
	assert_bool(_offers(unit, MainActionMenu.WAIT)).is_true()
	assert_bool(_offers(unit, MainActionMenu.HOLD)).override_failure_message(
			"Hold is offered before the squad has any orders, where Wait already is").is_false()

	await _plan(unit)
	game._on_left_click(DEST)

	assert_array(_slices()).contains(["Hold"])
	var hold: Dictionary = MenuDrive.controller_of(game).level_nodes()[_slices().find("Hold")]
	assert_array(hold.get("children", [])).override_failure_message(
			"Hold opened a ring of its own instead of being one click").is_empty()
	assert_bool(_offers(unit, MainActionMenu.WAIT)).override_failure_message(
			"Wait stands beside Hold, and it would spend the whole squad").is_false()


func test_a_squadmate_who_never_moved_may_hold_too() -> void:
	var units := await _leader_moved()
	var stranger := _spawn_player(Vector2i(6, 2))
	assert_bool(_offers(units[1], MainActionMenu.HOLD)).is_true()
	assert_bool(_offers(stranger, MainActionMenu.HOLD)).override_failure_message(
			"Hold is offered to a unit whose squad has no orders open").is_false()


func test_a_unit_with_its_main_action_queued_has_nothing_to_hold() -> void:
	var unit := _spawn_player(START)
	_queue_attack(unit)
	assert_object(game.squad_manager.active_squad).override_failure_message(
			"fixture: the squad has no orders open").is_same(unit.squad)
	assert_bool(_offers(unit, MainActionMenu.HOLD)).is_false()


# Through the real ring. Hold is the promise that the queue already says everything, so it may change
# nothing at all: no order, no spent turn, nothing recorded as a play or a squad verb.
func test_picking_hold_changes_nothing_but_the_ring() -> void:
	var units := await _leader_moved()
	var squad := units[0].squad
	var orders := _orders(squad)
	var plays: int = game.scenario_manager.play_version
	var logged: int = game.mission_log._events.size()

	await _press("Hold")

	assert_object(MenuDrive.controller_of(game)).override_failure_message("the ring is still up").is_null()
	assert_int(game.game_state).is_equal(game.GameState.IDLE)
	assert_array(_orders(squad)).override_failure_message("Hold changed the queue").is_equal(orders)
	assert_bool(squad.has_acted).override_failure_message("Hold spent the squad's turn").is_false()
	assert_object(game.squad_manager.active_squad).is_same(squad)
	assert_int(game.scenario_manager.play_version).override_failure_message("Hold counted as a play").is_equal(plays)
	assert_int(game.mission_log._events.size()).override_failure_message("Hold was logged").is_equal(logged)


# Nothing is stored, so changing your mind is a click away, and Execute runs what the queue said.
func test_a_held_unit_can_still_act_and_execute_runs_the_moves() -> void:
	var units := await _leader_moved()
	await _press("Hold")
	game._on_left_click(DEST)
	assert_object(MenuDrive.controller_of(game)).override_failure_message(
			"clicking the held unit opened no ring").is_not_null()
	assert_array(_slices()).contains([MenuDrive.kit_category(), "Hold"])
	await _press("Hold")

	game.squad_action_queue_control.execute_requested.emit()
	for _i in range(600):
		if game.order_executor.executing_plan == null and not game.playback_owns_board():
			break
		await await_idle_frame()

	assert_vector(units[0].movement.cell).override_failure_message("the leader's move never ran").is_equal(DEST)
	assert_vector(units[1].movement.cell).is_equal(Vector2i(0, 0))
	assert_bool(units[0].squad.has_acted).override_failure_message("the pass did not spend the squad").is_true()
