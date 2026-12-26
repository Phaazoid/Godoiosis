# Ball lightning (#1308): a storm's loose globes, driven here by hand over a bare board of its own, so
# nothing below leans on an authored weather or mission. What it holds:
#   - how many a board carries, by its size, never under one nor over the cap;
#   - an orb's course is its own number's: two skies run the same, and the global generator is untouched;
#   - #217's limit: pops come a second apart over the board, and under photosensitivity none pops at all;
#   - an orb leaving the board fades, never pops over the void, and none is ever born off the ground;
#   - many ribbons go into one surface with the bridge between two drawing nothing.
# That WeatherMirror drives it, and when, is test_weather_mirror.gd's.
extends GdUnitTestSuite

const STEP := 1.0 / 30.0


# The sky an orb asks: a board rect and a wind of this suite's own.
class FakeSky extends WeatherMirror:
	var rect := Rect2i(0, 0, 20, 10)
	var blowing := Vector2.ZERO

	func board_rect() -> Rect2i:
		return rect

	func board_wind() -> Vector2:
		return blowing


func after_test() -> void:
	PlayerSettings.reset_for_test()


func _sky(rect := Rect2i(0, 0, 20, 10)) -> FakeSky:
	var grid: BoardGrid = auto_free(BoardGrid.new())
	grid.tile_set = load(GridUtils.TILESET_PATH)
	add_child(grid)
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			grid.paint(Vector2i(x, y), 0, Vector2i(5, 0))
	assert_bool(GridUtils.has_surface(grid, rect.position)).override_failure_message(
			"fixture: the painted tile is no ground, so nothing can be born").is_true()
	var sky: FakeSky = auto_free(FakeSky.new())   # never in the tree: only its answers are read
	sky.rect = rect
	sky.grid = grid
	return sky


func _orbs(sky: FakeSky) -> BallLightning:
	var orbs: BallLightning = auto_free(BallLightning.new())
	orbs.weather = sky
	add_child(orbs)
	return orbs


# A look of this suite's own numbers: many orbs that live a few seconds, so ends come thick.
func _look() -> WeatherLook:
	var look := WeatherLook.new()
	look.orbs = 5.0
	look.orb_life = 3.0
	look.orb_end = BallLightning.End.POP
	look.grade_fade = 0.1
	return look


func _pops(orbs: BallLightning) -> Array[int]:
	var keys: Array[int] = []
	for orb in orbs._orbs:
		if orb.wait <= 0.0 and orb.ending >= 0.0 and orb.end == BallLightning.End.POP:
			keys.append(orb.key)
	return keys


func test_the_count_follows_the_board_between_one_and_the_cap() -> void:
	assert_int(BallLightning.count_for(1.0, 600)).is_equal(6)
	assert_int(BallLightning.count_for(0.5, 600)).is_equal(3)
	assert_int(BallLightning.count_for(1.0, 12)).override_failure_message("a small board lost its one orb").is_equal(1)
	assert_int(BallLightning.count_for(6.0, 100000)).is_equal(BallLightning.MAX_ORBS)
	assert_int(BallLightning.count_for(0.0, 600)).override_failure_message("a look with none drew one").is_equal(0)
	assert_int(BallLightning.count_for(1.0, 0)).is_equal(0)


# Two skies started from different global seeds run orb for orb alike, and the global generator is where
# it would have been had no orb ever flown.
func test_an_orbs_course_is_its_own_numbers_and_never_the_global_generators() -> void:
	var courses: Array[Array] = []
	for global_seed in [11, 22]:
		seed(global_seed)
		var expected := randi()
		seed(global_seed)
		var orbs := _orbs(_sky())
		var course: Array = []
		var look := _look()
		for i in 240:
			orbs.drive(look, STEP)
			for orb in orbs._orbs:
				course.append([orb.key, orb.at, orb.y])
		assert_int(randi()).override_failure_message("an orb drew on the global generator").is_equal(expected)
		courses.append(course)
	assert_int(courses[0].size()).override_failure_message("fixture: no orb flew").is_greater(0)
	assert_bool(courses[0] == courses[1]).override_failure_message(
			"the same orbs flew another course on a second run").is_true()


func test_pops_come_a_gap_apart_over_the_whole_board() -> void:
	var orbs := _orbs(_sky())
	var look := _look()
	var began: Array[float] = []
	var known: Dictionary[int, bool] = {}
	for i in 900:
		orbs.drive(look, STEP)
		for key in _pops(orbs):
			if not known.has(key):
				known[key] = true
				began.append(float(i) * STEP)
	assert_int(began.size()).override_failure_message("fixture: too few pops to space").is_greater(10)
	for i in range(1, began.size()):
		assert_float(began[i] - began[i - 1]).override_failure_message(
				"pops %d and %d came %.2f s apart" % [i - 1, i, began[i] - began[i - 1]]) \
				.is_greater_equal(BallLightning.BURST_GAP - STEP * 0.5)


func test_under_photosensitivity_every_orb_fades_and_holds_its_threads_still() -> void:
	var orbs := _orbs(_sky())
	var look := _look()
	orbs.drive(look, STEP)
	assert_float(float(orbs._material.get_shader_parameter("still"))).is_equal(0.0)
	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, true)
	var fades := 0
	for i in 300:
		orbs.drive(look, STEP)
		assert_int(_pops(orbs).size()).override_failure_message("an orb popped under photosensitivity").is_equal(0)
		for orb in orbs._orbs:
			fades += 1 if orb.wait <= 0.0 and orb.ending >= 0.0 else 0
	assert_int(fades).override_failure_message("fixture: no orb ended, so no pop could be seen").is_greater(0)
	assert_float(float(orbs._material.get_shader_parameter("still"))).override_failure_message(
			"the threads still turn under photosensitivity").is_equal(1.0)


# A wind that carries every orb off the board in well under its life: each goes by fading, near the edge.
func test_an_orb_blown_off_the_board_fades() -> void:
	var sky := _sky()
	sky.blowing = Vector2(8.0, 0.0)
	var orbs := _orbs(sky)
	var look := _look()
	look.orb_life = 60.0
	look.orb_wind = 1.0
	var gone := 0
	for i in 300:
		orbs.drive(look, STEP)
		assert_int(_pops(orbs).size()).override_failure_message("an orb popped as it left the board").is_equal(0)
		for orb in orbs._orbs:
			gone += 1 if orb.wait <= 0.0 and orb.ending >= 0.0 else 0
			var past := orb.at.x - float(sky.rect.end.x) * BoardSpace.CELL_SIZE
			assert_float(past).override_failure_message("an orb sailed %.1f past the edge" % past) \
					.is_less(sky.blowing.x * (BallLightning.FADE_OUT + STEP) + 1.0)
	assert_int(gone).override_failure_message("fixture: nothing was blown off").is_greater(0)


# A board mostly holes: an orb is only ever born over ground, and a board with none at all shows none.
func test_an_orb_is_never_born_over_a_hole() -> void:
	var sky := _sky()
	for y in 10:
		for x in 20:
			if x > 2:
				sky.grid.erase(Vector2i(x, y))
	var orbs := _orbs(sky)
	var look := _look()
	var born := 0
	var last: Dictionary[int, bool] = {}
	for i in 300:
		orbs.drive(look, 0.0 if i == 0 else STEP)
		for orb in orbs._orbs:
			if orb.wait > 0.0 or last.has(orb.key):
				continue
			last[orb.key] = true
			born += 1
			assert_float(orb.at.x).override_failure_message("orb %d was born over a hole at %s" % [orb.key, orb.at]) \
					.is_less(3.2 * BoardSpace.CELL_SIZE)
	assert_int(born).override_failure_message("fixture: nothing was born").is_greater(0)
	for y in 10:
		for x in 3:
			sky.grid.erase(Vector2i(x, y))
	var bare := _orbs(sky)
	bare.drive(look, STEP)
	assert_int(bare._bodies.multimesh.visible_instance_count).override_failure_message(
			"a board with no ground drew an orb").is_equal(0)


# One surface for every line, each in its own tint, and the triangles bridging two lines have no area --
# or a stray blade of light would join one pop's thread to the next.
func test_many_ribbons_are_one_surface_and_the_bridges_draw_nothing() -> void:
	var lines: Array[PackedVector3Array] = [
		PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3(2.0, 1.0, 0.0)]),
		PackedVector3Array([Vector3(9.0, 9.0, 9.0)]),   # one point: no ribbon
		PackedVector3Array([Vector3(5.0, 0.0, 0.0), Vector3(6.0, 0.0, 0.0)])]
	var tints: Array[Color] = [Color.RED, Color.GREEN, Color.BLUE]
	var mesh := ImmediateMesh.new()
	assert_bool(BoardOverlays.add_beam_strips(mesh, lines, tints)).is_true()
	assert_int(mesh.get_surface_count()).is_equal(1)
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var sides: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	# A drawn vertex is its point AND its side: the shader pushes the two sides apart.
	var bridged := 0
	for i in range(2, points.size()):
		var red := 0
		for j in range(i - 2, i + 1):
			red += 1 if colours[j].is_equal_approx(Color.RED) else 0
		if red == 0 or red == 3:
			continue
		bridged += 1
		var same := false
		for pair: Array in [[i - 2, i - 1], [i - 1, i], [i - 2, i]]:
			same = same or (points[pair[0]] == points[pair[1]] and sides[pair[0]].is_equal_approx(sides[pair[1]]))
		assert_bool(same).override_failure_message("triangle %d joins two ribbons and has an area" % i).is_true()
	assert_int(bridged).override_failure_message("fixture: no triangle spans the two ribbons").is_greater(0)
	assert_bool(BoardOverlays.add_beam_strips(ImmediateMesh.new(), [] as Array[PackedVector3Array], [] as Array[Color])) \
			.is_false()
