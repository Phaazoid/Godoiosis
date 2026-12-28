# The pale outline every unit wears (#1758): on yours, the enemy's, the downed and the planning
# stand-ins alike, breathing slowly and together, and sharing one overlay slot with the Crisis veins
# (#1094). Driven through the real Battle3D scene, so a forgotten push reds here.
#
# What NO case here can see is the line itself: the dummy renderer draws nothing. Where it falls, how it
# looks on the board, and whether the Crisis flash really wins the texels they share need a window.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const PLAYER := Team.Faction.PLAYER
const ENEMY := Team.Faction.ENEMY

var _board := SharedBoard.new(SCENE_PATH)
var game: Node2D
var _unit_mirror: UnitMirror


func before() -> void:
	await _board.open(self, _clear_the_board)


func _clear_the_board() -> void:
	_board.game.scenario_manager.clear_board()
	_board.game.game_state = _board.game.GameState.IDLE


func before_test() -> void:
	await _board.reset(self)
	StatusLook.status_fade_time = 0.0
	game = _board.game
	_unit_mirror = _board.scene.get_node("UnitMirror") as UnitMirror


func after_test() -> void:
	await _board.check(self)


func after() -> void:
	_board.close()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


func _spawn(cell: Vector2i, faction := PLAYER) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({}, faction), cell)
	assert_object(unit).is_not_null()   # fixture setup, not the claim under test
	return unit


# How strong the line on this sprite is, read off the overlay it really wears; -1 = it wears none.
func _strength(sprite: UnitSprite3D) -> float:
	var worn := sprite.outline_material()
	return float(worn.get_shader_parameter("outline_strength")) if worn != null else -1.0


func test_every_unit_wears_it_whoever_it_is() -> void:
	var units: Array[Unit] = [_spawn(Vector2i(2, 2)), _spawn(Vector2i(4, 2), ENEMY), _spawn(Vector2i(6, 2))]
	units[2].force_down()
	await _settle()
	assert_bool(_unit_mirror.sprite_for(units[2]).is_downed()).override_failure_message(
			"fixture: the third unit is not drawn downed").is_true()
	var seen: Array[float] = []
	for unit in units:
		seen.append(_strength(_unit_mirror.sprite_for(unit)))
	assert_float(seen[0]).override_failure_message("your own unit has no outline").is_greater(0.0)
	assert_float(seen[1]).override_failure_message("an enemy reads %s beside yours" % seen[1]).is_equal(seen[0])
	assert_float(seen[2]).override_failure_message("a downed unit reads %s beside yours" % seen[2]).is_equal(seen[0])


func test_the_planning_stand_ins_wear_it_too() -> void:
	var unit := _spawn(Vector2i(2, 2))
	await _settle()
	game.enter_move_mode(unit)
	game.selected_unit = unit
	game.hover_presenter.update_hover_visuals(Vector2i(4, 2))
	await _settle()
	_assert_ghosts_wear_it(0)
	game._on_left_click(Vector2i(3, 2))
	await _settle()
	_assert_ghosts_wear_it(unit.get_instance_id())


func _assert_ghosts_wear_it(stands_for: int) -> void:
	var shown := 0
	for ghost in _unit_mirror.ghosts():
		if ghost.visible and _unit_mirror.ghost_unit_id(ghost) == stands_for:
			shown += 1
			assert_float(_strength(ghost)).override_failure_message(
					"a stand-in for %d has no outline" % stands_for).is_greater(0.0)
	assert_int(shown).override_failure_message(
			"no stand-in for %d is on the board, so nothing was asked" % stands_for).is_greater(0)


func test_it_breathes_smoothly_and_never_goes_out() -> void:
	var one := _unit_mirror.sprite_for(await _met(Vector2i(2, 2)))
	var other := _unit_mirror.sprite_for(await _met(Vector2i(4, 2)))
	const STEPS := 60
	var low := INF
	var high := -INF
	var last := -1.0
	var span := StatusLook.outline_strongest - StatusLook.outline_faintest
	assert_float(span).override_failure_message("the authored pulse is flat, so this case is vacuous").is_greater(0.0)
	for i in STEPS + 1:
		_unit_mirror._status_clock = StatusLook.outline_breath * i / STEPS
		_unit_mirror.reconcile(0.0)
		var now := _strength(one)
		assert_float(_strength(other)).override_failure_message("two units breathe apart").is_equal(now)
		if last >= 0.0:
			assert_float(absf(now - last)).override_failure_message(
					"the line jumped from %s to %s in a sixtieth of a breath" % [last, now]).is_less(span * 0.1)
		low = minf(low, now)
		high = maxf(high, now)
		last = now
	assert_float(low).override_failure_message("at its faintest the line reads %s" % low) \
			.is_equal_approx(StatusLook.outline_faintest, 0.001)
	assert_float(low).is_greater(0.0)
	assert_float(high).is_equal_approx(StatusLook.outline_strongest, 0.001)


func _met(cell: Vector2i) -> Unit:
	var unit := _spawn(cell)
	await _settle()
	return unit


# The pulse runs on the mirror's own clock, which a real frame moves.
func test_real_frames_move_the_pulse() -> void:
	var sprite := _unit_mirror.sprite_for(await _met(Vector2i(2, 2)))
	StatusLook.outline_breath = 0.5
	var seen: Dictionary[float, bool] = {}
	for i in 6:
		await await_idle_frame()
		seen[_strength(sprite)] = true
	assert_int(seen.size()).override_failure_message("six frames, one strength: nothing drives the pulse").is_greater(1)


func test_reduced_flashing_holds_it_at_its_strongest() -> void:
	var sprite := _unit_mirror.sprite_for(await _met(Vector2i(2, 2)))
	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, true)
	for i in 12:
		_unit_mirror._status_clock += StatusLook.outline_breath / 7.0
		_unit_mirror.reconcile(0.0)
		assert_float(_strength(sprite)).is_equal(StatusLook.outline_strongest)


# --- One slot, two tenants -------------------------------------------------------------------

func test_a_unit_in_crisis_wears_both_with_the_flash_on_top() -> void:
	var unit := await _met(Vector2i(2, 2))
	var sprite := _unit_mirror.sprite_for(unit)
	assert_object(sprite.crisis_material()).is_null()
	unit.enter_crisis()
	_unit_mirror.reconcile(0.1)
	assert_object(sprite.crisis_material()).override_failure_message("the outline pushed the veins out").is_not_null()
	assert_float(_strength(sprite)).override_failure_message("the veins pushed the outline out").is_greater(0.0)
	assert_object(sprite.outline_material().next_pass).override_failure_message(
			"the veins are not drawn after the outline").is_same(sprite.crisis_material())
	assert_int(sprite.crisis_material().render_priority).override_failure_message(
			"nothing says which of the two is drawn last").is_greater(sprite.outline_material().render_priority)
	unit.in_crisis = false   # nothing in play ends one early yet, so there is no door to drive
	_unit_mirror.reconcile(0.1)
	assert_object(sprite.crisis_material()).override_failure_message("the veins outlived the Crisis").is_null()
	assert_float(_strength(sprite)).override_failure_message("the outline left with the Crisis").is_greater(0.0)


# --- What the line is drawn from -------------------------------------------------------------

# Frames sit side by side on a sheet, so the shader is told which part of it is on show.
func test_an_animation_frame_tells_the_line_where_its_own_edges_are() -> void:
	var sheet := ImageTexture.create_from_image(Image.create(32, 8, false, Image.FORMAT_RGBA8))
	var sprite: UnitSprite3D = auto_free(UnitSprite3D.new())
	for at: Rect2 in [Rect2(8, 0, 8, 8), Rect2(16, 0, 12, 8)]:
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = at
		sprite.show_still(frame)
		sprite.show_outline(0.7)
		var worn := sprite.outline_material()
		assert_object(worn.get_shader_parameter("texture_albedo")).is_same(sheet)
		assert_that(worn.get_shader_parameter("frame_origin")).is_equal(at.position)
		assert_that(worn.get_shader_parameter("frame_size")).is_equal(at.size)


func test_the_line_hears_of_the_snow_on_the_head() -> void:
	var sprite := _unit_mirror.sprite_for(await _met(Vector2i(2, 2)))
	assert_float(sprite.outline_material().get_shader_parameter("snow_cap")).is_equal(0.0)
	sprite.show_cap(0.6, Color.WHITE)
	assert_float(sprite.outline_material().get_shader_parameter("snow_cap")).is_equal_approx(0.6, 0.0001)
