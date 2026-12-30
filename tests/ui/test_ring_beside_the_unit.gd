# Where the ring opens when the CAMERA goes to its unit, and how wide its readout may get (#421, dev
# 2026-12-29: mid-screen it sat "directly over the character you're trying to look at"). Three doors
# glide there -- a queued move, F, and a queue-row click -- and all three open it on one spot beside
# mid-screen. A click on a unit yourself still opens it at the pointer.
#
# The readout cases walk REAL menu rows: every committed weapon and rune, in a unit that can use it and
# in one that cannot, against the real queue panel. Nothing here pins what any of them says.
#
# NOT COVERED: that the spot clears the unit and its health blocks, which is the 3D camera's to say.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const MenuDrive := preload("res://tests/support/menu_drive.gd")
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const GEAR_DIRS: Array[String] = ["res://Resources/Weapons/MainVarieties/", "res://Resources/Weapons/Prototypes/",
	"res://Resources/Weapons/WeaponVariants/", "res://Resources/RuneVariants/"]

var _main: Node
var game: Node2D
var _looks: Array[Vector2i] = []   # every cell the camera was asked to look at


func before_test() -> void:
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
	get_tree().root.notification(Node.NOTIFICATION_VP_MOUSE_ENTER)
	await await_idle_frame()


func after_test() -> void:
	PlayerSettings.reset_for_test()
	get_tree().root.remove_child(_main)
	_main.free()


func _spawn(cell: Vector2i, faction := Team.Faction.PLAYER) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({Stats.Stat.LDR: 10}, faction), cell)
	unit.equipped_weapon = H.make_weapon()
	game.turn_manager.set_active_faction(Team.Faction.PLAYER)
	return unit


func _beside() -> Vector2:
	return (game.get_viewport().get_visible_rect().size / 2.0
			+ Vector2(ActionMenuController.BESIDE_UNIT_OFFSET, 0.0)).floor()


# The ring now up belongs to `unit`, stands on the one spot, and the camera was sent to that unit.
func _assert_ring_beside(unit: Unit, door: String) -> void:
	await await_idle_frame()   # the ring clamps itself onto the screen a frame after it opens
	var ring := MenuDrive.controller_of(game)
	assert_object(ring).override_failure_message("%s: no ring opened" % door).is_not_null()
	assert_object(ring.local_unit).is_same(unit)
	assert_vector(ring.centre()).override_failure_message(
			"%s: the ring is at %s, not beside mid-screen" % [door, ring.centre()]).is_equal(_beside())
	assert_array(_looks).override_failure_message("%s: the camera was not sent to the unit" % door) \
			.contains([unit.get_projected_destination()])


# --- the spot --------------------------------------------------------------------------------------

func test_a_queued_move_opens_the_ring_beside_the_unit() -> void:
	var unit := _spawn(Vector2i(1, 0))
	game.enter_move_mode(unit)
	game.selected_unit = unit
	game._on_left_click(Vector2i(2, 0))
	await _assert_ring_beside(unit, "a queued move")


func test_f_opens_the_ring_beside_the_unit() -> void:
	var leader := _spawn(Vector2i(1, 0))
	var mate := _spawn(Vector2i(2, 0))
	game.squad_manager.join_squad(mate, leader.squad)
	game.open_unit_ring(leader, leader.movement.cell, Vector2i(300, 300))
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	game._input(key)
	await _assert_ring_beside(mate, "F")


func test_a_queue_row_click_opens_the_ring_beside_the_unit() -> void:
	var unit := _spawn(Vector2i(1, 0))
	var foe := _spawn(Vector2i(1, 1), Team.Faction.ENEMY)
	game.squad_manager.active_squad = unit.squad
	assert_bool(game.squad_manager.queue_action(unit.squad, H.stamped_attack(unit, foe))) \
			.override_failure_message("fixture: the attack was refused").is_true()
	game._on_queue_row_clicked(unit.squad.action_queue[0])
	await _assert_ring_beside(unit, "a queue-row click")


# A Hold's row re-plans the move, except for a unit that can't walk, which has none to plan (#113).
func test_a_rooted_unit_s_hold_row_opens_its_ring_and_no_move_mode() -> void:
	var unit := _spawn(Vector2i(1, 0))
	var foe := _spawn(Vector2i(1, 1), Team.Faction.ENEMY)
	unit.add_element_state(Elemental.State.ROOTED)
	game.squad_manager.active_squad = unit.squad
	assert_bool(game.squad_manager.queue_action(unit.squad, H.stamped_attack(unit, foe))).is_true()
	var hold := MoveAction.new()
	hold.init_hold_position(unit, null)
	game._on_queue_row_clicked(hold)
	assert_int(game.game_state).is_not_equal(game.GameState.CHOOSING_MOVE)
	await _assert_ring_beside(unit, "a rooted unit's Hold row")


func test_clicking_a_unit_yourself_still_opens_the_ring_at_the_pointer() -> void:
	var unit := _spawn(Vector2i(1, 0))
	var pointer := Vector2(500, 300)
	var container := _main.get_node("GameContainer") as Control
	var motion := InputEventMouseMotion.new()
	motion.position = container.get_global_rect().position + game.get_viewport().get_final_transform() * pointer
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await await_idle_frame()
	assert_vector(game.get_viewport().get_mouse_position()).override_failure_message(
			"fixture: the pointer never arrived").is_equal_approx(pointer, Vector2.ONE)

	game._on_left_click(unit.movement.cell)
	await await_idle_frame()
	assert_vector(MenuDrive.controller_of(game).centre()).is_equal_approx(pointer, Vector2.ONE)
	assert_array(_looks).override_failure_message("a click on the unit moved the camera").is_empty()


# --- the readout -----------------------------------------------------------------------------------

func _committed_gear() -> Array[EquippableData]:
	var gear: Array[EquippableData] = []
	for dir in GEAR_DIRS:
		for file in ResourceDir.files_with_extension(dir, "tres"):
			var loaded: Resource = load(dir + file)
			if loaded is WeaponData:
				gear.append(WeaponInstance.make(loaded as WeaponData))
			elif loaded is EquippableData:
				gear.append((loaded as EquippableData).duplicate(true) as EquippableData)
	return gear


# Every row a player could point at, as the ring that holds it: [{gear, node, rings}].
func _real_rows() -> Array[Dictionary]:
	var able := _spawn(Vector2i(1, 0))
	for element: Elemental.Element in Elemental.Element.values():
		able.unit_instance.aura[element] = 9
	var unable := _spawn(Vector2i(4, 0))
	var rows: Array[Dictionary] = []
	for gear in _committed_gear():
		for unit: Unit in [able, unable]:
			unit.equipped_weapon = gear
			for node: Dictionary in game.main_action_menu.build_tree(unit):
				rows.append({"gear": gear.display_name, "node": node, "rings": 1})
				for child: Dictionary in node.get("children", []):
					rows.append({"gear": gear.display_name, "node": child, "rings": 2})
	return rows


# A ring on the beside spot with `rings` levels open, for asking where a readout lands.
func _ring_at_the_spot() -> ActionMenuController:
	var ring := auto_free(ActionMenuController.new()) as ActionMenuController
	ring._centre = _beside()
	return ring


func _queue_panel() -> Control:
	return game.squad_action_queue_control.get_node("BackgroundPanel") as Control


func test_no_readout_reaches_the_queue_panel_or_leaves_the_screen() -> void:
	var ring := _ring_at_the_spot()
	var rows := _real_rows()
	var panel := _queue_panel().get_global_rect()
	assert_float(panel.position.x).override_failure_message(
			"fixture: the queue panel is not laid out to the right of the ring").is_greater(_beside().x)
	var refused := 0
	var wrapped := 0
	for row in rows:
		var node: Dictionary = row["node"]
		var levels: Array[Dictionary] = []
		levels.resize(int(row["rings"]))
		ring._levels = levels
		var box := ring.readout_box(node)
		var label := "%s / %s" % [row["gear"], node["name"]]
		refused += int(node.has("refused_from"))
		wrapped += int(String(node.get("tooltip", "")).contains("\n"))
		assert_float(box.end.x).override_failure_message(
				"%s: its readout ends at x %.0f and the queue panel starts at %.0f" % [label, box.end.x, panel.position.x]
				).is_less(panel.position.x)
		# With a third ring's room kept, should a menu ever go that deep.
		var spare := float(ActionMenuController.MAX_RING_DEPTH - int(row["rings"])) \
				* (ActionMenuController.RING_THICKNESS + ActionMenuController.RING_GAP)
		assert_float(box.end.y + spare).override_failure_message(
				"%s: its readout runs off the bottom of the screen, to y %.0f:\n%s" % [label, box.end.y + spare, node.get("tooltip", "")]
				).is_less_equal(game.get_viewport().get_visible_rect().size.y)
	assert_int(refused).override_failure_message("no greyed row was walked, so the caution mark's room is untested").is_greater(0)
	assert_int(wrapped).override_failure_message("nothing wrapped, so the cap is untested").is_greater(0)


# The ring itself, third ring included, stays short of the panel at the shipped offset.
func test_the_ring_beside_the_unit_stays_short_of_the_queue_panel() -> void:
	var ring := _ring_at_the_spot()
	assert_float(_beside().x + ring._ring_radii(ActionMenuController.MAX_RING_DEPTH - 1).y) \
			.is_less(_queue_panel().get_global_rect().position.x)


# The width is measured in the font a ring really draws with, or the cap promises nothing.
func test_the_readout_is_measured_in_the_font_it_is_drawn_in() -> void:
	var unit := _spawn(Vector2i(1, 0))
	game.open_unit_ring(unit, unit.movement.cell, Vector2i(400, 300))
	var ring := MenuDrive.controller_of(game)
	assert_object(ActionMenuController.readout_font()).is_same(ring._root.get_theme_default_font())
	assert_int(ActionMenuController.readout_font_size()).is_equal(ring._root.get_theme_default_font_size())
