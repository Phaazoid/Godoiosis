# The veins a unit in Crisis wears (#1094). Two halves, like test_unit_status.gd beside it:
#
# - CrisisVeins is PURE: a picture and a roll in, veins out. Asked here of hand-drawn art, never of an
#   authored sprite (the content razor).
# - The WIRE runs through the real Battle3D scene: a unit that goes into Crisis through the real door
#   wears them on the sprite that stands for it, in its own colour, and loses them on every way out.
#
# What NO case here can see is whether any of it LOOKS right, or how it sorts against gas, snow and the
# health bars: the dummy renderer draws nothing. That half is the dev's to play.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const H := preload("res://tests/support/squad_fixtures.gd")
const PLAYER := Team.Faction.PLAYER

var _board := SharedBoard.new(SCENE_PATH)
var game: Node2D
var _unit_mirror: UnitMirror


func before() -> void:
	await _board.open(self, _clear_the_board)


func _clear_the_board() -> void:
	_board.game.scenario_manager.clear_board()
	_board.game.game_state = _board.game.GameState.IDLE


func before_test() -> void:
	await _board.reset(self)   # puts every knob and setting back, so nothing here restores its own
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


func _spawn(cell: Vector2i) -> Unit:
	var unit: Unit = game.spawn_unit(H.make_unit_data({}, PLAYER), cell)
	assert_object(unit).is_not_null()   # fixture setup, not the claim under test
	return unit


# In Crisis through the real door: a Berserker takes the hit that would have put it down.
func _in_crisis(cell: Vector2i) -> Unit:
	var unit := _spawn(cell)
	unit.unit_instance.jobs.append("berserker")
	unit.take_damage(unit.get_current_hp())
	assert_bool(unit.in_crisis).override_failure_message(
			"fixture: a Berserker's lethal hit did not start a Crisis").is_true()
	_unit_mirror.reconcile(0.1)
	return unit


func _worn(unit: Unit) -> ShaderMaterial:
	return _unit_mirror.sprite_for(unit).material_overlay as ShaderMaterial


func _hue(unit: Unit) -> Color:
	var hue: Color = _worn(unit).get_shader_parameter("vein_hue")
	return hue


func _make_element(unit: Unit, elements: Array[Elemental.Element]) -> void:
	unit.unit_instance.affinity = elements
	_unit_mirror.reconcile(0.0)


# --- Where they start and how they run -------------------------------------------------------

# A body with a big solid axe head held out on a thin handle: nearly the body's own size, so veins would
# spread almost as well from the middle of it.
func _axeman() -> ImageTexture:
	return _art([
		"..........................",
		".##########...............",
		".##########....#########..",
		".##########....#########..",
		".##########....#########..",
		".##########....#########..",
		".#######################..",
		".##########....#########..",
		".##########....#########..",
		".##########....#########..",
		".##########....#########..",
		".##########....#########..",
		".##########...............",
		".##########...............",
		"..........................",
	])


# Each body texel gets a shade of its own, counted from the top of the body: where a body went in another
# picture is read off its colours, so flat art would match itself anywhere.
func _art(rows: Array[String]) -> ImageTexture:
	var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	var top := 0
	while not rows[top].contains("#"):
		top += 1
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				image.set_pixel(x, y, Color(0.1 * ((y - top) % 10), 0.09 * (x % 10), 0.3, 1.0))
	return ImageTexture.create_from_image(image)


func test_no_crisis_starts_in_a_held_weapon() -> void:
	var art := _axeman()
	var body := CrisisVeins.body_of(art)
	assert_int(CrisisVeins._deep_texels(body, CrisisVeins.DEEP).filter(
			func(at: Vector2i) -> bool: return at.x > 11).size()).override_failure_message(
			"the drawn axe head has no inside, so nothing here could have started in it").is_greater(0)
	var seen: Dictionary[Vector2i, bool] = {}
	for roll in 40:
		var start := CrisisVeins.new(art, roll).start
		seen[start] = true
		assert_int(start.x).override_failure_message(
				"roll %d starts at %s, in the axe" % [roll, start]).is_less(11)
	assert_int(seen.size()).override_failure_message(
			"forty rolls all start in one spot").is_greater(1)


func test_veins_never_leave_the_body() -> void:
	var art := _axeman()
	var body := CrisisVeins.body_of(art)
	for roll in 10:
		var veins := CrisisVeins.new(art, roll)
		var shown := veins.picture(art).get_image()
		var lit := 0
		for y in shown.get_height():
			for x in shown.get_width():
				if shown.get_pixel(x, y).r > 0.0:
					lit += 1
					assert_bool(body.inside(x, y)).override_failure_message(
							"roll %d draws a vein on open air at (%d, %d)" % [roll, x, y]).is_true()
		assert_int(lit).override_failure_message("roll %d draws no veins" % roll).is_greater(0)


# The walk art is the same body one texel lower: its veins move with it.
func test_the_veins_move_with_the_body_into_another_picture() -> void:
	var rows: Array[String] = ["............", ".########...", ".########...", ".########...",
			".######.....", ".########...", ".########...", ".#####......", "............", "............"]
	var lower: Array[String] = ["............"]
	lower.append_array(rows.slice(0, rows.size() - 1))
	var standing := _art(rows)
	var walking := _art(lower)
	var veins := CrisisVeins.new(standing, 7)
	var before := veins.picture(standing).get_image()
	var after := veins.picture(walking).get_image()
	var left_behind := 0
	for y in rows.size() - 1:
		for x in rows[0].length():
			left_behind += int(after.get_pixel(x, y + 1).r != before.get_pixel(x, y).r)
	assert_int(_vein_texels(veins.picture(standing))).is_greater(0)
	assert_int(left_behind).override_failure_message(
			"%d texels of vein did not move down with the body" % left_behind).is_equal(0)


# --- The wire --------------------------------------------------------------------------------

func test_a_unit_that_enters_crisis_wears_veins_and_only_then() -> void:
	var unit := _spawn(Vector2i(2, 2))
	await _settle()
	assert_object(_worn(unit)).override_failure_message("a unit not in Crisis wears veins").is_null()
	var other := _in_crisis(Vector2i(4, 2))
	assert_object(_worn(other)).override_failure_message("a unit in Crisis wears no veins").is_not_null()
	assert_object(_worn(unit)).is_null()


func test_one_crisis_keeps_its_veins_and_the_next_deals_new_ones() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	var first := _unit_mirror.veins_of(unit)
	assert_object(first).is_not_null()
	for i in 5:
		_unit_mirror.reconcile(1.0)
	unit.force_down()
	_unit_mirror.reconcile(1.0)
	unit.revive()
	_unit_mirror.reconcile(1.0)
	assert_object(_unit_mirror.veins_of(unit)).override_failure_message(
			"the veins changed while the same Crisis went on").is_same(first)
	unit.in_crisis = false   # nothing in play ends one early yet, so there is no door to drive
	_unit_mirror.reconcile(1.0)
	unit.enter_crisis()
	_unit_mirror.reconcile(1.0)
	assert_int(_unit_mirror.veins_of(unit).roll).override_failure_message(
			"a second Crisis wears the first one's veins").is_not_equal(first.roll)


# The looks have their own generator. Drawing on the global one would shift whatever draws next.
func test_dealing_veins_never_draws_on_the_global_generator() -> void:
	seed(1094)
	var untouched := randi()
	var unit := _spawn(Vector2i(2, 2))
	await _settle()
	unit.enter_crisis()
	seed(1094)
	_unit_mirror.reconcile(0.1)
	var drawn := randi()
	assert_object(_unit_mirror.veins_of(unit)).override_failure_message(
			"no veins were dealt, so this proved nothing").is_not_null()
	assert_int(drawn).override_failure_message(
			"dealing a Crisis its veins moved the global generator").is_equal(untouched)


func test_the_colour_is_the_main_elements_and_follows_a_live_edit() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	var by_element := {
		Elemental.Element.WATER: StatusLook.crisis_blue, Elemental.Element.AIR: StatusLook.crisis_blue,
		Elemental.Element.FIRE: StatusLook.crisis_crimson, Elemental.Element.EARTH: StatusLook.crisis_crimson,
		Elemental.Element.AETHER: StatusLook.crisis_violet,
	}
	for main: Elemental.Element in by_element:
		for second: Elemental.Element in by_element:
			if second != main:
				_make_element(unit, [main, second])
				assert_that(_hue(unit)).override_failure_message("%s first, %s second"
						% [Elemental.Element.keys()[main], Elemental.Element.keys()[second]]).is_equal(by_element[main])


# None at all, and the two no character can have as its own.
func test_an_element_with_no_colour_of_its_own_falls_back_to_violet() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	_make_element(unit, [Elemental.Element.FIRE])
	assert_that(_hue(unit)).is_not_equal(StatusLook.crisis_violet)
	var without: Array[Array] = [[], [Elemental.Element.SHOCK], [Elemental.Element.CORROSION]]
	for elements: Array in without:
		var typed: Array[Elemental.Element] = []
		typed.assign(elements)
		_make_element(unit, typed)
		assert_that(_hue(unit)).override_failure_message(
				"affinity %s is not violet" % [elements]).is_equal(StatusLook.crisis_violet)


# --- Every way out ---------------------------------------------------------------------------

func test_a_body_awaiting_rescue_shows_no_veins() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	for lifecycle: Unit.LifecycleState in [Unit.LifecycleState.DOWNED, Unit.LifecycleState.DROWNING]:
		assert_object(_worn(unit)).override_failure_message(
				"the standing unit wears none, so nothing below is asked").is_not_null()
		unit.restore_lifecycle(lifecycle, 3)
		_unit_mirror.reconcile(0.1)
		assert_object(_worn(unit)).override_failure_message(
				"a %s body still wears them" % Unit.LifecycleState.keys()[lifecycle]).is_null()
		unit.revive()
		_unit_mirror.reconcile(0.1)


func test_the_veins_go_when_the_crisis_ends() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	unit.in_crisis = false
	_unit_mirror.reconcile(0.1)
	assert_object(_worn(unit)).is_null()
	assert_object(_unit_mirror.veins_of(unit)).is_null()


func test_the_veins_go_with_the_unit_that_dies() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	assert_int(_unit_mirror._veins.size()).is_equal(1)
	unit.take_damage(unit.get_current_hp())   # no safety net from here on
	await _settle()
	assert_int(_unit_mirror._veins.size()).override_failure_message(
			"a dead unit's veins are still held").is_equal(0)


# A rewind and an undo restore a whole snapshot, so both are this: the board built again from a save.
func test_a_board_put_back_wears_only_what_it_was_saved_with() -> void:
	var calm := _spawn(Vector2i(2, 2))
	var before: ScenarioData = game.scenario_manager.capture_scenario("crisis")
	calm.enter_crisis()
	_unit_mirror.reconcile(0.1)
	assert_object(_worn(calm)).is_not_null()
	var during: ScenarioData = game.scenario_manager.capture_scenario("crisis")
	for saved: Array in [[before, false], [during, true]]:
		game.scenario_manager.apply_scenario(saved[0])
		await _settle()
		var units: Array[Node] = game.units_root.get_children().filter(func(n: Node) -> bool:
			return n is Unit and not n.is_queued_for_deletion())
		assert_int(units.size()).is_equal(1)
		assert_bool(_worn(units[0]) != null).override_failure_message(
				"put back %s its Crisis, the unit reads the other way" % ["with" if saved[1] else "without"]).is_equal(saved[1])


# --- Ghosts, sliders and the no-flashing setting ----------------------------------------------

func test_a_queued_moves_ghost_wears_its_units_own_veins() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	await _settle()
	game.enter_move_mode(unit)
	game.selected_unit = unit
	game._on_left_click(Vector2i(3, 2))
	await _settle()
	var found: UnitSprite3D = null
	for ghost in _unit_mirror.ghosts():
		if ghost.visible and _unit_mirror.ghost_unit_id(ghost) == unit.get_instance_id():
			found = ghost
	assert_object(found).override_failure_message(
			"no ghost stands for the moving unit, so this case is vacuous").is_not_null()
	assert_object(found.material_overlay).override_failure_message(
			"the ghost standing in for a unit in Crisis wears no veins").is_not_null()
	assert_object(found._veins).is_same(_unit_mirror.veins_of(unit))


# The shape values are traced rather than pushed, so nothing but this carries a slider to a Crisis
# already on the board.
func test_a_shape_slider_redraws_a_crisis_already_under_way() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	var start := _unit_mirror.veins_of(unit).start
	var was: Texture2D = _worn(unit).get_shader_parameter("vein_picture")
	StatusLook.crisis_reach = 2
	_unit_mirror.reconcile(0.1)
	var now: Texture2D = _worn(unit).get_shader_parameter("vein_picture")
	assert_object(now).override_failure_message("the slider never reached the unit").is_not_same(was)
	assert_int(_vein_texels(now)).is_less(_vein_texels(was))
	assert_that(_unit_mirror.veins_of(unit).start).override_failure_message(
			"moving a slider moved where the veins start").is_equal(start)


func _vein_texels(picture: Texture2D) -> int:
	var image := picture.get_image()
	var lit := 0
	for y in image.get_height():
		for x in image.get_width():
			lit += int(image.get_pixel(x, y).r > 0.0)
	return lit


func test_reduced_flashing_holds_the_beat_still() -> void:
	var unit := _in_crisis(Vector2i(2, 2))
	for still: bool in [false, true]:
		PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, still)
		var seen: Dictionary[Vector2, bool] = {}
		for i in 12:
			_unit_mirror._status_clock += 0.09
			_unit_mirror.reconcile(0.0)
			seen[Vector2(_worn(unit).get_shader_parameter("beat_at"), _worn(unit).get_shader_parameter("beat"))] = true
		assert_bool(seen.size() == 1).override_failure_message(
				"reduced flashing %s: %d different moments of the beat in a second" % [still, seen.size()]).is_equal(still)


# The slow part, done when a unit is first met so that a Crisis never waits for it.
func test_a_units_art_is_read_before_any_crisis() -> void:
	var read := CrisisVeins._bodies.duplicate()
	CrisisVeins._bodies.clear()
	var unit := _spawn(Vector2i(2, 2))
	await _settle()
	var body: CrisisVeins.Body = CrisisVeins._bodies.get(_unit_mirror.sprite_for(unit).standing_art().resource_path)
	assert_object(body).override_failure_message("a unit's art is not read when it is met").is_not_null()
	if body != null:
		assert_bool(body.studied).is_true()
	CrisisVeins._bodies.merge(read)
