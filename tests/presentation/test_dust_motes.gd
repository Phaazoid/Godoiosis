# The dust hanging in a clear board's air (#551), on the real Battle3D host: when it is out, how much of it
# there is, where it is born and what re-deals it. A GPU particle is never read back, so what a mote LOOKS
# like, that it goes dark in shadow, and that one was drawn at all are tools/weather_probe's (only=motes)
# and the dev's eye.
#
# Every case writes the knob and lets battle3d's own frames run it, so a node nobody hosts, feeds or sweeps
# goes red here.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const GRASS := Vector2i(5, 0)
const DENSITY := 3.0

var _board := SharedBoard.new(SCENE_PATH)
var _scene: Node3D
var _game: Node2D
var _dust: DustMotes


func before() -> void:
	await _board.open(self, _clear_the_board)


func _clear_the_board() -> void:
	_board.game.scenario_manager.clear_board()
	_board.game.game_state = _board.game.GameState.IDLE


# Dev mode, where a painted cell reaches the diorama by the host's own sync.
func before_test() -> void:
	await _board.reset(self)
	_scene = _board.scene
	_game = _board.game
	_dust = _scene.get_node_or_null("DustMotes") as DustMotes
	_game.game_state = _game.GameState.DEV_MODE
	await _settle()


func after_test() -> void:
	_dust.density = 0.0
	_scene.view = _scene.View.HD_2D
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_game.scenario_manager.current_wind = Wind.Kind.CALM
	await _settle()
	await _board.check(self)


func after() -> void:
	_board.close()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


func _paint(cells: Rect2i) -> void:
	for x in range(cells.position.x, cells.end.x):
		for y in range(cells.position.y, cells.end.y):
			(_game.grid as BoardGrid).set_cell(Vector2i(x, y), 0, GRASS)


func _system() -> GPUParticles3D:
	return _dust._motes.system


func _drawn() -> bool:
	return _system().emitting and _system().visible


# How many motes the emitter carries into the air at once: its slots, less the births `keep` turns away.
func _in_the_air() -> float:
	return _system().amount * float(_dust._motes.process.get_shader_parameter("keep"))


func test_a_board_with_no_density_draws_no_motes() -> void:
	_dust.density = 0.0
	await _settle()
	assert_bool(_system().emitting or _system().visible).override_failure_message(
			"density 0 still runs the motes").is_false()
	_dust.density = DENSITY
	await _settle()
	assert_bool(_drawn()).override_failure_message("raising the density drew no motes").is_true()


# Under every weather the board can name, and in the flat view, they stand down, and come back after.
func test_only_a_clear_sky_in_the_3d_view_holds_dust() -> void:
	_dust.density = DENSITY
	for kind: Weather.Kind in Weather.Kind.values():
		_game.scenario_manager.current_weather = kind
		await _settle()
		assert_bool(_drawn()).override_failure_message(
				"dust under %s: %s" % [Weather.name_of(kind), _drawn()]).is_equal(kind == Weather.Kind.CLEAR)
	_game.scenario_manager.current_weather = Weather.Kind.CLEAR
	_scene.view = _scene.View.FLAT_2D
	await _settle()
	assert_bool(_drawn()).override_failure_message("the flat view draws dust").is_false()
	_scene.view = _scene.View.HD_2D
	await _settle()
	assert_bool(_drawn()).override_failure_message("the dust did not come back with the 3D view").is_true()


# As many motes over each cell whatever the board's size, and over the board as it is now: grown a third
# wider, it carries a third more, born over the new ground too.
func test_the_count_follows_the_board() -> void:
	_dust.density = DENSITY
	await _settle()
	var grid: BoardGrid = _game.grid
	var was := grid.get_used_rect()
	var before := _in_the_air()
	assert_float(before).override_failure_message("fixture: the board holds no dust").is_greater(1.0)
	_paint(Rect2i(was.end.x, was.position.y, ceili(was.size.x / 3.0), 1))
	await _settle()
	var now := grid.get_used_rect()
	assert_int(now.get_area()).override_failure_message("fixture: the board did not grow").is_greater(was.get_area())
	assert_float(_in_the_air()).is_equal_approx(before * now.get_area() / was.get_area(), before * 0.02)
	var box_max: Vector3 = _dust._motes.process.get_shader_parameter("box_max")
	assert_float(box_max.x).override_failure_message("the dust is born over the old board").is_equal(
			now.end.x * BoardSpace.CELL_SIZE)


# A shorter life puts the same number in the air, for less time each. Down and not up: the shared sizer
# lengthens a lifetime by itself and never shortens one.
func test_a_shorter_life_reaches_motes_already_out() -> void:
	_dust.density = DENSITY
	await _settle()
	var was := _system().lifetime
	var count := _in_the_air()
	var authored := _dust.mote_life
	_dust.mote_life = authored * 0.5
	await _settle()
	var now := _system().lifetime
	var kept := _in_the_air()
	_dust.mote_life = authored
	assert_float(now).is_equal_approx(was * 0.5, 0.01)
	assert_float(kept).is_equal_approx(count, count * 0.02)


# Setting an emitter's amount, or its seed, deals every mote afresh, so neither may move with the camera.
func test_a_zoom_never_re_deals_the_motes() -> void:
	_dust.density = DENSITY
	await _settle()
	var amount := _system().amount
	var seed_was := _system().seed
	var rig: CameraRig3D = _scene.get_node("CameraRig")
	var camera: Camera3D = _scene.get_node("CameraRig/Pitch/Camera")
	var from := camera.position.z
	rig.set_zoom(from * 0.5)
	for i in 30:
		await await_idle_frame()
	assert_bool(is_equal_approx(camera.position.z, from)).override_failure_message(
			"fixture: the camera never zoomed").is_false()
	assert_int(_system().amount).is_equal(amount)
	assert_int(_system().seed).is_equal(seed_was)


# The free seed policy: each deal is a new scatter, drawn from a generator of the dust's own. The global
# one is what a rule would roll on, and an emitter left to seed itself draws from it.
func test_a_new_board_is_a_new_scatter_and_never_the_global_generators() -> void:
	_dust.density = DENSITY
	await _settle()
	var seeds: Array[int] = [_system().seed]
	for i in 3:
		seed(551)
		var want := randi()
		seed(551)
		_dust.redeal()
		_dust._process(0.0)
		assert_int(randi()).override_failure_message("dealing the dust drew on the global generator").is_equal(want)
		assert_array(seeds).override_failure_message("a new deal repeated an old scatter").not_contains([_system().seed])
		seeds.append(_system().seed)
	randomize()


# The wire from battle3d: a loaded board deals its own dust.
func test_loading_a_board_deals_its_dust_afresh() -> void:
	_dust.density = DENSITY
	await _settle()
	var was := _system().seed
	_scene._on_board_loaded()
	_dust.density = DENSITY   # the load put the board's own Mood back on
	await _settle()
	assert_int(_system().seed).override_failure_message("the new board kept the last board's dust").is_not_equal(was)


# An emitter whose cull box misses the board draws NOTHING (#656), with every other case here green.
func test_the_sweep_gives_the_dust_a_box_that_holds_the_board_and_its_stage() -> void:
	var board: AABB = _scene._board_volume()
	_system().visibility_aabb = AABB()
	_scene._cover_effects(board)
	var box := _system().visibility_aabb
	assert_bool(box.encloses(board)).override_failure_message("the dust's cull box misses the board").is_true()
	assert_bool(box.encloses(AABB(board.position + BoardSpace.lift_offset(), board.size))).override_failure_message(
			"the dust's cull box misses the battle zoom's stage").is_true()


# Never over a unit, a readout or a tile marking: it sorts under all of them, and over the wind's specks,
# which share its sky. And off the ground's render layer, or the damp-blot decal darkens it.
func test_the_dust_sorts_under_the_units_and_every_piece_of_markup() -> void:
	var lowest := mini(BoardOverlays.GAS_FLOOR_SORT, BoardOverlays.UNIT_RENDER_PRIORITY)
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		lowest = mini(lowest, int(BoardOverlays.LAYERS[layer]["sort"]))
	assert_int(_dust._motes.draw.render_priority).is_less(lowest)
	assert_int(_dust._motes.draw.render_priority).is_greater(BoardOverlays.SPECK_RENDER_PRIORITY)
	assert_int(_system().layers).is_equal(BoardOverlays.WORLD_RENDER_LAYER)


# Both shaders parse, declare everything set on them, and hold what the knobs say. A parameter set on a
# uniform that does not exist is dropped in silence.
func test_every_knob_reaches_a_uniform_the_shader_declares() -> void:
	_dust.density = DENSITY
	var knobs := {"brightness": [_dust._motes.draw, "glow"], "tint": [_dust._motes.draw, "tint"],
			"forward_glow": [_dust._motes.draw, "forward"], "mote_size": [_dust._motes.draw, "size"],
			"mote_height": [_dust._motes.process, "height"], "drift": [_dust._motes.process, "drift"]}
	for knob: String in knobs:
		var was: Variant = _dust.get(knob)
		var moved: Variant = Color(0.2, 0.4, 0.6) if was is Color else float(was) * 0.5 + 0.1
		_dust.set(knob, moved)
		await _settle()
		var material: ShaderMaterial = knobs[knob][0]
		assert_that(material.get_shader_parameter(knobs[knob][1])).override_failure_message(
				"%s reaches no uniform" % knob).is_equal(moved)
		_dust.set(knob, was)
	for material: ShaderMaterial in [_dust._motes.draw, _dust._motes.process]:
		var names: Array[String] = []
		for entry: Dictionary in material.shader.get_shader_uniform_list():
			names.append(String(entry["name"]))
		var wanted := ["glow", "tint", "forward", "size", "texel"] if material == _dust._motes.draw \
				else ["mask", "mask_origin", "cell_size", "box_min", "box_max", "keep", "wind", "height", "hangs", "drift", "rise"]
		assert_array(names).override_failure_message(
				"%s failed to parse, or lacks one of %s" % [material.shader.resource_path, wanted]).contains(wanted)
