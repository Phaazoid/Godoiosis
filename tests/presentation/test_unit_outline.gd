# The pale outline every unit wears (#1758): on yours, the enemy's, the downed and the planning
# stand-ins alike, a dark band climbing them all together, and sharing one overlay slot with the Crisis
# veins (#1094). Driven through the real Battle3D scene, so a forgotten push reds here.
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
var _authored_climb := StatusLook.outline_climb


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
	StatusLook.outline_climb = _authored_climb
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
	_wind_to(StatusLook.outline_climb * 0.5)
	var shown := 0
	for ghost in _unit_mirror.ghosts():
		if ghost.visible and _unit_mirror.ghost_unit_id(ghost) == stands_for:
			shown += 1
			assert_float(_strength(ghost)).override_failure_message(
					"a stand-in for %d has no outline" % stands_for).is_greater(0.0)
			assert_float(_band(ghost)).override_failure_message(
					"a stand-in for %d has no band half way up the climb" % stands_for).is_equal_approx(0.5, 0.001)
	assert_int(shown).override_failure_message(
			"no stand-in for %d is on the board, so nothing was asked" % stands_for).is_greater(0)


# Feet to head, a rest, and round again, every unit's band at one height.
func test_the_band_climbs_every_unit_together_then_rests_and_repeats() -> void:
	var one := _unit_mirror.sprite_for(await _met(Vector2i(2, 2)))
	var other := _unit_mirror.sprite_for(await _met(Vector2i(4, 2)))
	assert_float(StatusLook.outline_climb).override_failure_message("the authored climb is off, so this case is vacuous").is_greater(0.0)
	assert_float(StatusLook.outline_rest).override_failure_message("the authored rest is none, so this case is vacuous").is_greater(0.0)
	const STEPS := 60
	var clear := StatusLook.outline_band_height * 0.5
	var step := (1.0 + clear * 2.0) / STEPS
	var starts: Array[float] = []
	for turn in 2:
		var began := turn * (StatusLook.outline_climb + StatusLook.outline_rest)
		var last := -INF
		for i in STEPS:
			_wind_to(began + StatusLook.outline_climb * (i + 0.5) / STEPS)
			var now := _band(one)
			assert_float(_band(other)).override_failure_message("two units' bands climb apart").is_equal(now)
			assert_float(_strength(one)).override_failure_message("the line fades under the band") \
					.is_equal(StatusLook.outline_strength)
			if i == 0:
				starts.append(now)
			else:
				assert_float(now - last).override_failure_message(
						"the band went from %s to %s in a sixtieth of a climb" % [last, now]).is_between(step * 0.5, step * 1.5)
			last = now
		assert_float(starts[turn]).override_failure_message("the band pops in at %s" % starts[turn]).is_less(-clear + step)
		assert_float(last).override_failure_message("the band pops out at %s" % last).is_greater(1.0 + clear - step)
		for i in 5:
			_wind_to(began + StatusLook.outline_climb + StatusLook.outline_rest * (i + 0.5) / 5)
			assert_float(_band(one)).override_failure_message("a band shows during the rest").is_equal(StatusLook.NO_BAND)
	assert_float(starts[1]).is_equal_approx(starts[0], 0.001)


func _wind_to(clock: float) -> void:
	_unit_mirror._status_clock = clock
	_unit_mirror.reconcile(0.0)


# Where the band on this sprite's line is, off the overlay it really wears.
func _band(sprite: UnitSprite3D) -> float:
	return float(sprite.outline_material().get_shader_parameter("band_at"))


func _met(cell: Vector2i) -> Unit:
	var unit := _spawn(cell)
	await _settle()
	return unit


# The band runs on the mirror's own clock, which a real frame moves.
func test_real_frames_move_the_band() -> void:
	var sprite := _unit_mirror.sprite_for(await _met(Vector2i(2, 2)))
	StatusLook.outline_climb = 100.0   # long enough that no frame of this case lands in the rest
	_wind_to(10.0)
	var last := _band(sprite)
	for i in 6:
		await await_idle_frame()
		assert_float(_band(sprite)).override_failure_message(
				"a frame passed and the band did not climb: nothing drives it").is_greater(last)
		last = _band(sprite)


func test_reduced_flashing_holds_a_plain_line_at_full_strength() -> void:
	var sprite := _unit_mirror.sprite_for(await _met(Vector2i(2, 2)))
	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, true)
	for i in 12:
		_wind_to(StatusLook.outline_climb * i / 6.0)
		assert_float(_strength(sprite)).is_equal(StatusLook.outline_strength)
		assert_float(_band(sprite)).override_failure_message("a band climbs under reduced flashing").is_equal(StatusLook.NO_BAND)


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
		sprite.show_outline(0.7, StatusLook.NO_BAND)
		var worn := sprite.outline_material()
		assert_object(worn.get_shader_parameter("texture_albedo")).is_same(sheet)
		assert_that(worn.get_shader_parameter("frame_origin")).is_equal(at.position)
		assert_that(worn.get_shader_parameter("frame_size")).is_equal(at.size)


# The art fills only part of its canvas, by a different amount for every unit, so the band is told which
# rows are body.
func test_the_band_climbs_the_drawn_body_and_not_the_canvas() -> void:
	var image := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(18, 6, 5, 9), Color.WHITE)
	var frame := AtlasTexture.new()
	frame.atlas = ImageTexture.create_from_image(image)
	frame.region = Rect2(16, 4, 16, 12)
	var sprite: UnitSprite3D = auto_free(UnitSprite3D.new())
	sprite.show_still(frame)
	sprite.show_outline(0.7, 0.5)
	assert_that(sprite.outline_material().get_shader_parameter("body_rows")).is_equal(Vector2(6, 9))


func test_the_line_hears_of_the_snow_on_the_head() -> void:
	var sprite := _unit_mirror.sprite_for(await _met(Vector2i(2, 2)))
	assert_float(sprite.outline_material().get_shader_parameter("snow_cap")).is_equal(0.0)
	sprite.show_cap(0.6, Color.WHITE)
	assert_float(sprite.outline_material().get_shader_parameter("snow_cap")).is_equal_approx(0.6, 0.0001)
