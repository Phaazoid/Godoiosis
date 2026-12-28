# The tick over a unit whose squad has finished its turn (#1776): on after Execute, after Wait and
# after a load; off when the turn passes, for the enemy's units, for a body, and on a cleared board.
#
# Driven through the doors a player uses (the queue's Execute, the ring's Wait, a real pass, a real
# capture and load) and never by calling the refresh, because what can break here is a WIRE: a moment
# that marks a squad finished and tells nobody. Read off BOTH stores, the 2D icons and the 3D markers.
#
# Fixture is test_standing_squad_rings': Battle3D with the boot board cleared.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")

const PLAYER := Team.Faction.PLAYER
const ENEMY := Team.Faction.ENEMY
const FINISHED := OverlayIcon.IconType.FINISHED
const CROWN := OverlayIcon.IconType.CROWN

var _board := SharedBoard.new(SCENE_PATH)
var _scene: Node3D
var game: Node2D
var _overlays: BoardOverlays


func before() -> void:
	await _board.open(self, _clear_the_board)


func _clear_the_board() -> void:
	_board.game.scenario_manager.clear_board()
	_board.game.game_state = _board.game.GameState.IDLE


func before_test() -> void:
	await _board.reset(self)
	_scene = _board.scene
	game = _board.scene.game
	_overlays = _scene.get_node("BoardOverlays") as BoardOverlays
	game.turn_manager.set_active_faction(PLAYER)


func after_test() -> void:
	await _board.check(self)


func after() -> void:
	_board.close()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


func _spawn(cell: Vector2i, faction := PLAYER, stats := {}) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data(stats, faction), cell)
	assert_object(unit).is_not_null()   # fixture setup, not the claim under test
	return unit


func _pair(at: Vector2i) -> Array[Unit]:
	var leader := _spawn(at)
	var member := _spawn(at + Vector2i(1, 0))
	game.squad_manager.join_squad(member, leader.squad)
	return [leader, member]


func _wait(unit: Unit) -> void:
	game.main_action_menu.on_pressed(MainActionMenu.WAIT, unit)


func _queue_a_rev(unit: Unit) -> void:
	unit.equipped_weapon = H.make_weapon()
	var rev := RevAction.new()
	rev.init(unit)
	assert_bool(game.squad_manager.queue_action(unit.squad, rev)).override_failure_message(
			"fixture: the rev was refused, so there is nothing to execute").is_true()


# Who wears a tick, off the 2D store.
func _ticked() -> Array[Unit]:
	var ticked: Array[Unit] = []
	var icons: Dictionary = game.overlay_manager.icons_by_unit
	for unit: Unit in icons:
		if icons[unit].has(FINISHED):
			ticked.append(unit)
	return ticked


# The ticks the 3D view was handed.
func _tick_markers() -> Array[Dictionary]:
	var ticks: Array[Dictionary] = []
	for marker: Dictionary in _overlays.markers_of(BoardOverlays.Layer.ICONS):
		if marker["texture"] == OverlayManager.ICON_TEXTURES[FINISHED]:
			ticks.append(marker)
	return ticks


# By id: gdUnit compares two objects by walking everything they reach, a freed squad included.
func _ids(units: Array[Unit]) -> Array[int]:
	var ids: Array[int] = []
	for unit in units:
		ids.append(unit.get_instance_id())
	return ids


func _assert_ticked(expected: Array[Unit], why: String) -> void:
	assert_array(_ids(_ticked())).override_failure_message(why).contains_exactly_in_any_order(_ids(expected))
	await _settle()
	assert_int(_tick_markers().size()).override_failure_message(why + " (in the 3D view)") \
			.is_equal(expected.size())


# --- On ------------------------------------------------------------------------------------------

func test_execute_ticks_every_member_and_nobody_else() -> void:
	var pair := _pair(Vector2i(2, 2))
	_spawn(Vector2i(6, 2))
	_queue_a_rev(pair[0])
	assert_array(_ticked()).override_failure_message("ticked while the plan is still open").is_empty()

	game._on_queue_execute_requested()
	await _settle()

	assert_bool(pair[0].squad.has_acted).override_failure_message(
			"fixture: the pass never ran").is_true()
	await _assert_ticked(pair, "the squad's pass finished and its units wear no tick")


func test_wait_ticks_the_whole_squad() -> void:
	var pair := _pair(Vector2i(2, 2))
	_spawn(Vector2i(6, 2))
	_wait(pair[1])
	await _assert_ticked(pair, "the squad waited and its units wear no tick")


func test_a_loaded_board_ticks_a_finished_squad() -> void:
	var pair := _pair(Vector2i(2, 2))
	_spawn(Vector2i(6, 2))
	_wait(pair[0])
	var saved: ScenarioData = game.scenario_manager.capture_scenario("ticks", false)

	game.scenario_manager.apply_scenario(saved)
	await _settle()

	var finished: Array[Unit] = []
	for unit: Unit in game._all_units():
		if unit.squad.has_acted:
			finished.append(unit)
	assert_int(finished.size()).override_failure_message(
			"fixture: the load did not bring the finished squad back").is_equal(2)
	await _assert_ticked(finished, "a loaded board shows nobody as finished")


# RescueAction and SquadManager.settle_downed mark a unit from ANOTHER squad finished, straight on the
# field. Neither redraws anything: the end of the same pass does.
func test_a_rescued_unit_is_ticked_with_its_rescuer() -> void:
	var rescuer := _spawn(Vector2i(2, 2))
	var body := _spawn(Vector2i(3, 2))
	body.force_down()
	game.queue_rescue(rescuer, body, body.movement.cell)

	game._on_queue_execute_requested()
	await _settle()

	assert_bool(body.is_active()).override_failure_message("fixture: nobody was picked up").is_true()
	var both: Array[Unit] = [rescuer, body]
	await _assert_ticked(both, "a unit is spent the turn it is rescued, and must say so")


# A finished unit shoved out of its leader's reach is ejected at the next settle and stays finished.
func test_an_ejected_member_of_a_finished_squad_keeps_its_tick() -> void:
	var pair := _pair(Vector2i(1, 1))
	var other := _spawn(Vector2i(1, 4))
	_wait(pair[0])
	pair[1].movement.set_cell(Vector2i(14, 8))
	_queue_a_rev(other)

	game._on_queue_execute_requested()
	await _settle()

	assert_bool(pair[1].squad != pair[0].squad).override_failure_message(
			"fixture: the member was never ejected").is_true()
	var everyone: Array[Unit] = [pair[0], pair[1], other]
	await _assert_ticked(everyone, "the ejected member lost its tick")


# --- Down for the pass, and back after it --------------------------------------------------------

func test_the_ticks_stand_down_while_a_pass_plays() -> void:
	var waited := _spawn(Vector2i(1, 1))
	var attacker := _spawn(Vector2i(4, 4))
	attacker.equipped_weapon = H.make_weapon()
	var foe := _spawn(Vector2i(5, 4), ENEMY)
	_wait(waited)
	assert_int(_ticked().size()).is_equal(1)
	assert_bool(game.squad_manager.queue_action(attacker.squad,
			AttackAction.declare(attacker, attacker.movement.cell, foe.movement.cell))) \
			.override_failure_message("fixture: the attack was refused").is_true()
	var mid_pass: Array[int] = []
	var sample := func(_attack: AttackAction) -> void: mid_pass.append(_ticked().size())
	game.order_executor.volley_struck.connect(sample)

	await game.order_executor.execute_orders(attacker)
	game.order_executor.volley_struck.disconnect(sample)

	assert_array(mid_pass).override_failure_message("fixture: no blow landed").is_not_empty()
	assert_int(mid_pass[0]).override_failure_message(
			"a tick was up over the fight; the crown is down for the whole pass").is_equal(0)
	var both: Array[Unit] = [waited, attacker]
	await _assert_ticked(both, "the ticks never came back after the pass")


# The pass can cost the acting squad its last unit; the ticks that stood down for it still come back.
func test_the_ticks_come_back_after_a_pass_that_wiped_its_own_squad() -> void:
	var waited := _spawn(Vector2i(1, 1))
	var attacker := _spawn(Vector2i(4, 4))
	attacker.equipped_weapon = H.make_weapon()
	var foe := _spawn(Vector2i(5, 4), ENEMY)
	_wait(waited)
	assert_bool(game.squad_manager.queue_action(attacker.squad,
			AttackAction.declare(attacker, attacker.movement.cell, foe.movement.cell))).is_true()
	var acting: Squad = attacker.squad
	var fell := func(_attack: AttackAction) -> void: attacker.die()
	game.order_executor.volley_struck.connect(fell)

	await game.order_executor.execute_orders(attacker)
	game.order_executor.volley_struck.disconnect(fell)

	assert_bool(game.squad_manager.squads.has(acting)).override_failure_message(
			"fixture: the acting squad survived").is_false()
	var standing: Array[Unit] = [waited]
	await _assert_ticked(standing, "a wiped squad's pass took everybody's ticks with it")


# --- Off -----------------------------------------------------------------------------------------

func test_the_ticks_go_when_the_turn_passes() -> void:
	var nobody: Array[Unit] = []
	var unit := _spawn(Vector2i(2, 2))
	_spawn(Vector2i(6, 2), ENEMY)
	var no_ai: Array[Team.Faction] = []
	game.ai_controller.set_ai_factions(no_ai)   # the hand-off alone, with no AI turn after it
	_wait(unit)
	assert_int(_ticked().size()).is_equal(1)

	await game.end_turn()

	assert_int(game.turn_manager.active_faction()).override_failure_message(
			"fixture: the turn never passed").is_equal(ENEMY)
	assert_bool(unit.squad.has_acted).override_failure_message(
			"fixture: the mark was reset, so this asks nothing about whose turn it is").is_true()
	await _assert_ticked(nobody, "your ticks are still up on somebody else's turn")


# A turn start that ends the mission stops before the hand-off's own refresh, and the board stays up
# for a look round afterwards.
func test_the_ticks_go_when_the_next_turn_ends_the_mission() -> void:
	var nobody: Array[Unit] = []
	_wait(_spawn(Vector2i(2, 2)))
	_spawn(Vector2i(6, 2), ENEMY)
	assert_int(_ticked().size()).is_equal(1)
	game.mission_controller.mission.outcome = MissionRules.Outcome.VICTORY

	game.turn_manager.end_turn(game._board().present_factions())

	assert_int(game.turn_manager.active_faction()).is_equal(ENEMY)
	await _assert_ticked(nobody, "your ticks are still up after the enemy's turn ended the mission")


func test_an_ai_factions_squads_are_never_ticked() -> void:
	var nobody: Array[Unit] = []
	var foe := _spawn(Vector2i(2, 2), ENEMY)
	var ai: Array[Team.Faction] = [ENEMY]
	game.ai_controller.set_ai_factions(ai)
	game.turn_manager.set_active_faction(ENEMY)
	game.order_executor._end_squad_turn(foe.squad)
	assert_bool(foe.squad.has_acted).is_true()
	await _assert_ticked(nobody, "an enemy squad wears your tick")


func test_a_unit_that_goes_down_loses_its_tick_at_once() -> void:
	var pair := _pair(Vector2i(2, 2))
	_wait(pair[0])
	pair[1].force_down()
	var standing: Array[Unit] = [pair[0]]
	await _assert_ticked(standing, "a body wears the finished tick")


func test_a_cleared_board_keeps_no_tick() -> void:
	var nobody: Array[Unit] = []
	_wait(_spawn(Vector2i(2, 2)))
	assert_int(_ticked().size()).is_equal(1)
	game.scenario_manager.clear_board()
	await _assert_ticked(nobody, "a tick outlived its board")


# --- Everything that must NOT touch it -----------------------------------------------------------

func test_hovering_and_selecting_another_squad_leaves_the_ticks_up() -> void:
	var pair := _pair(Vector2i(2, 2))
	var other := _spawn(Vector2i(6, 2))
	_wait(pair[0])
	for cell: Vector2i in [other.movement.cell, pair[1].movement.cell, Vector2i(9, 6)]:
		_scene._pointer_cell = BoardSpace.of_cell(cell,
				BoardSpace.top_row_of(game.board_heights.elevation_at(cell)))
		await _settle()
		await _assert_ticked(pair, "hovering %s took the ticks down" % str(cell))
	game.select_unit(other, other.movement.cell)
	game.clear_selection()
	await _assert_ticked(pair, "a selection opened and closed, and took the ticks with it")


# --- Where it stands -----------------------------------------------------------------------------

# The crown and the tick share one 3D layer, so nothing but height keeps them apart.
func test_a_leaders_tick_stands_clear_above_the_crown() -> void:
	var pair := _pair(Vector2i(2, 2))
	_wait(pair[0])
	await _settle()
	var bare := {}
	for marker in _tick_markers():
		bare[Vector2(marker["pos"].x, marker["pos"].z)] = marker["pos"].y

	game.overlay_manager.redraw_squad_unit_icons(pair[0].squad)
	await _settle()

	var crowns := _overlays.markers_of(BoardOverlays.Layer.ICONS).filter(
			func(marker: Dictionary) -> bool:
				return marker["texture"] == OverlayManager.ICON_TEXTURES[CROWN])
	assert_int(crowns.size()).override_failure_message("fixture: no crown is up").is_equal(1)
	var crown: Vector3 = crowns[0]["pos"]
	for marker in _tick_markers():
		var at: Vector3 = marker["pos"]
		if is_equal_approx(at.x, crown.x) and is_equal_approx(at.z, crown.z):
			assert_float(at.y - crown.y).override_failure_message("the tick runs through the crown") \
					.is_greater(_ink_half(FINISHED, true) + _ink_half(CROWN, false))
		else:
			assert_float(at.y).override_failure_message("a squadmate's tick moved for its leader's crown") \
					.is_equal_approx(bare[Vector2(at.x, at.z)], 0.001)


# How far an icon's ink reaches below (or above) its own centre, in world units.
func _ink_half(type: OverlayIcon.IconType, below: bool) -> float:
	var art: Texture2D = OverlayManager.ICON_TEXTURES[type]
	var image := art.get_image()
	if image.is_compressed():
		image.decompress()
	var ink := BoardMirror.opaque_bounds(image, Rect2i(Vector2i.ZERO, image.get_size()))
	var middle := art.get_height() * 0.5
	var reach := float(ink.end.y) - middle if below else middle - float(ink.position.y)
	return reach * _overlays.billboard_pixel_size


# The flat view has no head heights, so there the tick is simply drawn clear of where a crown goes.
func test_the_flat_views_tick_is_drawn_clear_of_the_crown() -> void:
	var unit := _spawn(Vector2i(2, 2))
	_wait(unit)
	var tick: OverlayIcon = game.overlay_manager.icons_by_unit[unit][FINISHED]
	var reach := (_ink_half(FINISHED, true) + _ink_half(CROWN, false)) / _overlays.billboard_pixel_size
	assert_float(-tick.sprite.position.y).override_failure_message(
			"the flat view draws the tick through the crown").is_greater_equal(reach)
