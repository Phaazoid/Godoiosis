# The aim's reach brackets (#1319 slice 3; the dev's D4), on the real game scene: while a carving that
# draws on a source is AIMED, the cell the cast is made from and every cell in Materia.REACH of it are
# bracketed in the colour of the element it draws on, and the brackets flash. They say where a source
# counts; the outline (test_source_edges) says where the sources are.
#
# The aim is opened by picking the carving's row on the real ring (test_source_edges' way): a pick runs
# clear_selection BEFORE it opens the aim, and the reach is cleared there, so only the real order shows
# it survives. Every expected cell comes off Materia.reach_cells, never a typed list.
extends GdUnitTestSuite

const MAIN_SCENE := "res://Scenes/Main.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const MD := preload("res://tests/support/menu_drive.gd")
const GRASS_SOURCE := 0
const GRASS_ATLAS := Vector2i(5, 0)
const WIDTH := 16
const HEIGHT := 6

const FIRE := Elemental.Element.FIRE
const WATER := Elemental.Element.WATER
const AIR := Elemental.Element.AIR

const CASTER := Vector2i(3, 2)

var _main: Node
var game: Node2D
var _was_period := 0.0
var _was_low := 0.0


func before_test() -> void:
	_was_period = SourceReach2D.REACH_FLASH_PERIOD
	_was_low = SourceReach2D.REACH_FLASH_LOW
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_main.name = "Main"
	get_tree().root.add_child(_main)
	await await_idle_frame()
	game = _main.get_node("GameContainer/GameView/Game")
	await await_idle_frame()
	game.mission_controller._close_mission_select()
	game.scenario_manager.clear_board()
	game.scenario_director.disarm()
	game.turn_manager.set_active_faction(Team.Faction.PLAYER)
	game.game_state = game.GameState.IDLE
	for x in range(WIDTH):
		for y in range(HEIGHT):
			game.grid.set_cell(Vector2i(x, y), GRASS_SOURCE, GRASS_ATLAS)
	await await_idle_frame()


func after_test() -> void:
	SourceReach2D.REACH_FLASH_PERIOD = _was_period
	SourceReach2D.REACH_FLASH_LOW = _was_low
	await DialogFixtures.end_all_dialog(self)
	game.scenario_manager.clear_board()
	await await_idle_frame()
	get_tree().root.remove_child(_main)
	_main.free()


# --- fixture -------------------------------------------------------------------------------------

# Carvings that make their own material out of the air (test_source_edges'), so neither fizzles on
# grass. Both deal damage, so each has an element a source would empower.
static func _carving(carving_name: String, recipe: String) -> TransmutationData:
	var t := TransmutationData.new()
	t.display_name = carving_name
	t.power = 3
	t.recipe = recipe
	t.targets = EquippableData.TargetMode.UNIT
	return t


func _alchemist(carvings: Array[TransmutationData], cell := CASTER) -> Unit:
	var u: Unit = game.spawn_unit(H.make_unit_data({Stats.Stat.LDR: 10}, Team.Faction.PLAYER), cell)
	assert_object(u).override_failure_message("fixture: nothing would spawn").is_not_null()
	var elements: Array[Elemental.Element] = [FIRE, WATER, AIR]
	u.unit_instance.aura = {FIRE: 4, WATER: 4, AIR: 4}
	u.unit_instance.affinity = elements
	var runes: Array[RuneData] = []
	for carving: TransmutationData in carvings:
		var rune := RuneData.new()
		rune.size = RuneData.Size.LARGE
		assert_bool(rune.inscribe(carving)).override_failure_message("fixture: the carving did not inscribe").is_true()
		assert_bool(u.add_item(rune)).override_failure_message("fixture: the rune did not fit").is_true()
		runes.append(rune)
	assert_bool(u.set_equipped_weapon(runes[0])).override_failure_message("fixture: could not equip").is_true()
	return u


func _aim(unit: Unit, attack: AttackData) -> void:
	game._on_left_click(unit.movement.cell)
	game.main_action_menu.show_main_menu(unit, Vector2i.ZERO)
	var controller := MD.controller_of(game)
	assert_object(controller).override_failure_message("fixture: no action menu opened").is_not_null()
	var leaf := _leaf_named(controller.level_nodes(), attack.display_name)
	assert_bool(leaf.is_empty()).override_failure_message(
			"fixture: the ring offers no %s" % attack.display_name).is_false()
	controller.cancelled.emit(controller)
	controller.action_selected.emit(int(leaf.get("id", 0)), unit)
	assert_int(game.game_state).override_failure_message("fixture: the pick opened no aim") \
		.is_equal(game.GameState.ATTACK_TARGETING)


static func _leaf_named(nodes: Array, label: String) -> Dictionary:
	for node: Dictionary in nodes:
		var children: Array = node.get("children", [])
		if children.is_empty():
			if String(node.get("name", "")) == label:
				return node
			continue
		var found := _leaf_named(children, label)
		if not found.is_empty():
			return found
	return {}


func _press_f() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	key.pressed = true
	game._input(key)


func _queue_move(unit: Unit, destination: Vector2i) -> void:
	var reach := RulesService.compute_move_range(unit, game._board())
	var move := MoveAction.new()
	move.init(unit, RulesService.reconstruct_path(reach.came_from, unit.movement.cell, destination),
		GridUtils.get_terrain_icon_at_cell(game.grid, destination))
	assert_bool(game.squad_manager.queue_action(unit.squad, move)) \
		.override_failure_message("fixture: the move to %s was refused" % destination).is_true()


func _bracketed() -> Array:
	var cells := []
	cells.assign(game.overlay_manager.source_reach)
	cells.sort()
	return cells


# The rule's own cells round `origin`, kept to cells the board has (BoardContext.has_ground).
func _reach_on_the_board(origin: Vector2i) -> Array:
	var board: BoardContext = game._board()
	var cells := []
	for cell: Vector2i in Materia.reach_cells(origin):
		if board.has_ground(cell):
			cells.append(cell)
	cells.sort()
	return cells


# ------------------------------------------------------------------------------
#  The reach
# ------------------------------------------------------------------------------

func test_aiming_a_carving_brackets_the_cast_cell_and_its_reach_in_its_element() -> void:
	var fireball := _carving("Fireball", "Break(F, A) + Push(F2)")
	var unit := _alchemist([fireball])
	assert_array(fireball.empowering_elements()).override_failure_message(
			"fixture: the carving draws on nothing, so it has no reach to show").is_not_empty()

	_aim(unit, fireball)

	var want := _reach_on_the_board(CASTER)
	assert_int(want.size()).override_failure_message("fixture: the rule's reach is one cell").is_greater(1)
	assert_array(_bracketed()).is_equal(want)
	assert_int(game.overlay_manager.source_reach_element).is_equal(
			OverlayManager.reach_element(fireball.empowering_elements()))
	var flat: SourceReach2D = game.overlay_manager.get_node("SourceReach2D")
	assert_int(flat.cells.size()).override_failure_message("the flat view drew no brackets").is_equal(want.size())


# One colour for a carving that draws on two: the first by the aura wheel, the source outline's rule.
func test_the_reach_wears_the_first_asked_element_on_the_wheel() -> void:
	var first: Elemental.Element = AuraRing.WHEEL[0]
	var later: Elemental.Element = AuraRing.WHEEL[AuraRing.WHEEL.size() - 1]
	var asked: Array[Elemental.Element] = [later, first]
	assert_int(OverlayManager.reach_element(asked)).is_equal(first)
	var nothing: Array[Elemental.Element] = []
	assert_int(OverlayManager.reach_element(nothing)).is_equal(Elemental.Element.NONE)


func test_a_cell_off_the_board_gets_no_bracket() -> void:
	var fireball := _carving("Fireball", "Break(F, A) + Push(F2)")
	# A hole in the tiles beside the caster: a cell the board does not have.
	game.grid.erase_cell(CASTER + Vector2i.UP)
	var unit := _alchemist([fireball])
	assert_int(Materia.reach_cells(CASTER).size()).override_failure_message(
			"fixture: every cell of the reach still has ground").is_greater(_reach_on_the_board(CASTER).size())

	_aim(unit, fireball)

	assert_array(_bracketed()).is_equal(_reach_on_the_board(CASTER))


# The cast is made from where the unit WILL stand, so the reach follows a queued move.
func test_a_queued_move_carries_the_reach_to_where_the_unit_will_stand() -> void:
	var fireball := _carving("Fireball", "Break(F, A) + Push(F2)")
	var unit := _alchemist([fireball])
	var destination := CASTER + Vector2i(2, 0)
	_queue_move(unit, destination)
	assert_that(unit.get_projected_destination()).override_failure_message(
			"fixture: the queued move projects nowhere").is_equal(destination)

	_aim(unit, fireball)

	assert_array(_bracketed()).is_equal(_reach_on_the_board(destination))


func test_f_to_another_carving_repaints_the_reach() -> void:
	var fireball := _carving("Fireball", "Break(F, A) + Push(F2)")
	var wave := _carving("Wave", "Break(A, W) + Push(W2)")
	var unit := _alchemist([fireball, wave])
	_aim(unit, fireball)
	var fire: int = game.overlay_manager.source_reach_element

	_press_f()

	assert_object(unit.active_attack).override_failure_message("fixture: F did not step to the wave") \
		.is_same(wave)
	assert_int(game.overlay_manager.source_reach_element).is_equal(
			OverlayManager.reach_element(wave.empowering_elements()))
	assert_int(game.overlay_manager.source_reach_element).override_failure_message(
			"fixture: both carvings draw on one element, so a repaint shows nothing").is_not_equal(fire)
	assert_array(_bracketed()).is_equal(_reach_on_the_board(CASTER))


func test_leaving_the_aim_clears_the_reach_in_the_store_and_the_flat_view() -> void:
	var fireball := _carving("Fireball", "Break(F, A) + Push(F2)")
	var unit := _alchemist([fireball])
	_aim(unit, fireball)
	assert_array(game.overlay_manager.source_reach).override_failure_message(
			"fixture: the aim bracketed nothing, so its clearing proves nothing").is_not_empty()

	game.exit_current_mode()

	assert_array(game.overlay_manager.source_reach).is_empty()
	var flat: SourceReach2D = game.overlay_manager.get_node("SourceReach2D")
	assert_array(flat.cells).is_empty()


# Never while moving, at rest, or for a weapon attack: the reach answers an aim at a carving alone.
func test_moving_resting_and_a_weapon_aim_bracket_nothing() -> void:
	var fireball := _carving("Fireball", "Break(F, A) + Push(F2)")
	var unit := _alchemist([fireball])
	game.select_unit(unit, unit.movement.cell)
	assert_array(game.overlay_manager.source_reach).is_empty()
	game.enter_move_mode(unit)
	assert_array(game.overlay_manager.source_reach).is_empty()
	game.exit_current_mode()

	var slash := WeaponAttackData.new()
	slash.display_name = "Slash"
	slash.power = 3
	var template := WeaponData.new()
	template.display_name = "Sword"
	template.weapon_type = WeaponData.WeaponType.CHAINSWORD
	template.main_attack = slash
	var sword := WeaponInstance.make(template)
	var swordsman: Unit = game.spawn_unit(H.make_unit_data({Stats.Stat.LDR: 10}, Team.Faction.PLAYER), Vector2i(1, 0))
	assert_bool(swordsman.add_item(sword)).is_true()
	assert_bool(swordsman.set_equipped_weapon(sword)).is_true()
	_aim(swordsman, slash)

	assert_array(game.overlay_manager.source_reach).is_empty()


# ------------------------------------------------------------------------------
#  The flash
# ------------------------------------------------------------------------------

# The rule is pure: full brightness at the top of the swing, the knob's low point half a period in.
func test_the_flash_swings_between_full_and_the_low_point() -> void:
	SourceReach2D.REACH_FLASH_PERIOD = 2.0
	SourceReach2D.REACH_FLASH_LOW = 0.25
	assert_float(SourceReach2D.level(0.0)).is_equal_approx(1.0, 0.001)
	assert_float(SourceReach2D.level(1.0)).is_equal_approx(0.25, 0.001)
	assert_float(SourceReach2D.level(2.0)).is_equal_approx(1.0, 0.001)
	var between := SourceReach2D.level(0.5)
	assert_bool(between < 1.0 and between > 0.25).override_failure_message(
			"a quarter of the way in, the flash read %s" % between).is_true()
	SourceReach2D.REACH_FLASH_PERIOD = 0.0
	assert_float(SourceReach2D.level(0.7)).override_failure_message(
			"a zero period must hold the brackets still").is_equal_approx(1.0, 0.001)


# Photosensitivity (#217) holds the brackets still at full brightness, wherever the clock stands.
func test_photosensitivity_holds_the_brackets_still() -> void:
	SourceReach2D.REACH_FLASH_PERIOD = 2.0
	SourceReach2D.REACH_FLASH_LOW = 0.25
	var flat: SourceReach2D = game.overlay_manager.get_node("SourceReach2D")
	flat.clock = 1.0
	var was := PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY)
	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, false)
	var moving := flat.level_now()
	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, true)
	var held := flat.level_now()
	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, was)

	assert_float(moving).override_failure_message("fixture: the clock stands at the top of the swing") \
		.is_equal_approx(0.25, 0.001)
	assert_float(held).is_equal_approx(1.0, 0.001)
