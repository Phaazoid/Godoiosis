# The ice on frozen cells (#1630, #584), on the real Battle3D host: that a freeze reaches the drawn sheet
# and the mask the water reads, that it goes when the ice does, and that it stays laid on the board
# through a slope, a tear-out, a hidden column and a resized board. What the ice LOOKS like, and that
# the water under it is seen to stop, is the dev's to judge (the PR's How to check this).
#
# Every case freezes through the store and waits for the poll, so a surface that only works when a test
# calls it goes red here.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const DEEP_WATER := Vector2i(5, 6)   # TestTiles' deep water
const GRASS := Vector2i(5, 0)
const HERE := Vector2i(2, 1)         # ground, on the river's bank
const RIVER := Vector2i(3, 1)
const TOLERANCE := 0.0001

var _board := SharedBoard.new(SCENE_PATH)
var _scene: Node3D
var _game: Node2D
var _mirror: BoardMirror
var _overlays: BoardOverlays


func before() -> void:
	await _board.open(self, _clear_the_board)


# A patch of ground with a river down x = 3, in dev mode, where a painted cell reaches the diorama by
# the host's own per-frame sync.
func _clear_the_board() -> void:
	_board.game.scenario_manager.clear_board()
	_board.game.game_state = _board.game.GameState.IDLE


func before_test() -> void:
	await _board.reset(self)
	_scene = _board.scene
	_game = _board.game
	_mirror = _scene.get_node("BoardMirror") as BoardMirror
	_overlays = _scene.get_node("BoardOverlays") as BoardOverlays
	_game.game_state = _game.GameState.DEV_MODE
	for x in range(0, 7):
		for y in range(0, 4):
			_paint(Vector2i(x, y), DEEP_WATER if x == 3 else GRASS)
	await _settle()


func after_test() -> void:
	BoardSpace.clear_staging()
	await _board.check(self)


func after() -> void:
	_board.close()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


func _paint(cell: Vector2i, atlas: Vector2i) -> void:
	(_game.grid as BoardGrid).paint(cell, 0, atlas)


func _change(cell: Vector2i, freeze: bool) -> void:
	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	if freeze:
		effect.states_added.assign([Terrain.TileState.FROZEN])
	else:
		effect.states_removed.assign([Terrain.TileState.FROZEN])
	_game.terrain_states.apply(effect)


func _queue_freeze(cells: Array[Vector2i]) -> void:
	var deposits: Array[Dictionary] = []
	for cell in cells:
		deposits.append({"cell": cell, "state": Terrain.TileState.FROZEN})
	_game.overlay_manager.show_terrain_preview(deposits)


# The mask's texel for a cell. The water and the ice both find it from the board's own rect, so that is
# what it is looked up by here.
func _mask_at(cell: Vector2i) -> Color:
	var at: Vector2i = cell - _game.grid.get_used_rect().position
	assert_that(_mirror.ice_mask_built.get_size()).override_failure_message(
			"the ice's mask is not the board's size, so every cell in it reads the wrong texel") \
			.is_equal(_game.grid.get_used_rect().size)
	return _mirror.ice_mask_built.get_pixelv(at)


# The cells a drawn sheet covers, off its triangles rather than off any list the mirror keeps.
func _drawn_cells(sheet: IceSurface.Sheet) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var nodes: Array[MeshInstance3D] = [sheet.rest]
	nodes.append_array(sheet.staged.values())
	for node in nodes:
		if node.mesh == null or not node.is_visible_in_tree():
			continue
		var arrays := node.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, index.size(), 3):
			var middle := (verts[index[i]] + verts[index[i + 1]] + verts[index[i + 2]]) / 3.0
			var cell := Vector2i(floori(middle.x), floori(middle.z))
			if not out.has(cell):
				out.append(cell)
	out.sort()
	return out


func test_a_freeze_is_drawn_and_masked_and_a_thaw_takes_both_away() -> void:
	_change(HERE, true)
	_change(RIVER, true)
	await _settle()
	assert_array(_drawn_cells(_mirror.ice.standing)).contains_exactly([HERE, RIVER])
	assert_float(_mask_at(HERE).r).is_equal(1.0)
	assert_float(_mask_at(RIVER).r).override_failure_message(
			"the frozen water is not in the mask, so it goes on moving under its ice").is_equal(1.0)
	assert_float(_mask_at(RIVER + Vector2i.DOWN).r).is_equal(0.0)

	_change(RIVER, false)
	await _settle()
	assert_array(_drawn_cells(_mirror.ice.standing)).contains_exactly([HERE])
	assert_float(_mask_at(RIVER).r).override_failure_message(
			"thawed water is still held still").is_equal(0.0)


# A board swap takes the ice with it: both stores are per board, and the poll is what must notice.
func test_a_cleared_board_leaves_no_ice() -> void:
	_change(RIVER, true)
	await _settle()
	assert_array(_drawn_cells(_mirror.ice.standing)).is_not_empty()
	_game.scenario_manager.clear_board()
	await _settle()
	assert_array(_drawn_cells(_mirror.ice.standing)).is_empty()
	assert_bool(_mirror.ice_mask_built.get_data().count(0) == _mirror.ice_mask_built.get_data().size()) \
			.override_failure_message("an empty board still masks ice").is_true()


# The mask is painted over the board's rect, so a board that grows to the west moves every texel. The ice
# did not change; only the rect under it did.
func test_the_mask_follows_a_board_that_grows() -> void:
	_change(RIVER, true)
	await _settle()
	_paint(_game.grid.get_used_rect().position + Vector2i.LEFT, GRASS)
	await _settle()
	assert_float(_mask_at(RIVER).r).override_failure_message(
			"the board grew and the ice's mask stayed where it was").is_equal(1.0)
	assert_float(_mask_at(RIVER + Vector2i.RIGHT).r).is_equal(0.0)


func test_a_queued_freeze_is_drawn_apart_and_goes_with_the_plan() -> void:
	_change(RIVER, true)
	_queue_freeze([RIVER, HERE])
	await _settle()
	assert_array(_drawn_cells(_mirror.ice.planned)).override_failure_message(
			"a queued freeze draws where it will freeze, and not over ice already there") \
			.contains_exactly([HERE])
	assert_array(_overlays.markers_of(BoardOverlays.Layer.TERRAIN_PREVIEW)).override_failure_message(
			"the queued freeze wears the old icon as well").is_empty()
	assert_float(_mask_at(HERE).g).is_equal(1.0)
	assert_float(_mask_at(HERE).r).override_failure_message(
			"a freeze only queued already stops the water").is_equal(0.0)

	_game.overlay_manager.clear_terrain_preview()
	await _settle()
	assert_array(_drawn_cells(_mirror.ice.planned)).is_empty()
	assert_array(_drawn_cells(_mirror.ice.standing)).contains_exactly([RIVER])


# Blue and red fills, the gas and the fog must all read over ice (#894's law for the queued one: over the
# aim's fill, under the arrows). Two halves: the order they draw in, and the height they lie at.
func test_the_ice_lies_under_every_piece_of_markup() -> void:
	var priority := _mirror.ice.standing.material.render_priority
	for other: int in [BoardOverlays.AURORA_RENDER_PRIORITY, BoardOverlays.CLOUD_RENDER_PRIORITY,
			BoardOverlays.FOG_RENDER_PRIORITY, BoardOverlays.GAS_FLOOR_SORT]:
		assert_int(priority).is_less(other)
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		assert_int(priority).is_less(BoardOverlays.LAYERS[layer]["sort"])
		assert_float(IceSurface.LIFT).is_less(_overlays.marker_lift(layer))
	var queued := _mirror.ice.planned.material.render_priority
	assert_int(queued).is_greater(BoardOverlays.LAYERS[BoardOverlays.Layer.AIM]["sort"])
	assert_int(queued).is_less(BoardOverlays.LAYERS[BoardOverlays.Layer.PATH_ARROWS]["sort"])


# Every corner of the ice against the surface the RULES stand a body on, on a cell bent so the two
# triangles are not one plane -- the fold is what a flat quad, or the wrong diagonal, gets wrong.
func test_the_ice_lies_on_the_slope_it_froze() -> void:
	for bend: Vector4i in [Vector4i(0, 0, 0, 4), Vector4i(0, 0, 4, 0), Vector4i(0, 4, 4, 0)]:
		_game.board_heights.set_corners(HERE, bend)
		_change(HERE, true)
		await _settle()
		var arrays := _mirror.ice.standing.rest.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, index.size(), 3):
			var middle := (verts[index[i]] + verts[index[i + 1]] + verts[index[i + 2]]) / 3.0
			var level := Terrain.height_at_uv(bend, middle.x - HERE.x, middle.z - HERE.y)
			assert_float(middle.y).override_failure_message(
					"the ice over a tile bent %s is off its surface" % bend) \
					.is_equal_approx(BoardSpace.world_y_of_height(level) + IceSurface.LIFT, TOLERANCE)


func test_the_ice_on_a_river_drops_with_the_water() -> void:
	_change(RIVER, true)
	_change(HERE, true)
	await _settle()
	var low := INF
	var high := -INF
	for at in _mirror.ice.standing.rest.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		low = minf(low, at.y)
		high = maxf(high, at.y)
	assert_float(BoardSpace.basin_drop(RIVER)).override_failure_message(
			"fixture: this water is not drawn low, so the drop is never asked").is_greater(0.0)
	assert_float(high - low).is_equal_approx(BoardSpace.basin_drop(RIVER), TOLERANCE)


# A torn-out tile carries its ice, and a flight moves it every frame without a rebuild (#521).
func test_a_torn_out_tile_carries_its_ice() -> void:
	_change(HERE, true)
	_change(RIVER, true)
	await _settle()
	BoardSpace.stage([HERE] as Array[Vector2i], Vector3(0.0, 7.0, 0.0))
	await _settle()
	assert_array(_mirror.ice.standing.staged.keys()).contains_exactly([HERE])
	var node := _mirror.ice.standing.staged[HERE]
	assert_that(node.position).is_equal(BoardSpace.staged_offset(HERE))
	BoardSpace._flight[HERE] = Vector3(0.0, 3.0, 0.0)
	await _settle()
	assert_bool(is_instance_valid(node) and _mirror.ice.standing.staged[HERE] == node) \
			.override_failure_message("a tile in flight rebuilt its ice").is_true()
	assert_that(node.position).override_failure_message(
			"the tile moved in flight and its ice did not").is_equal(BoardSpace.staged_offset(HERE))
	BoardSpace.clear_staging()
	await _settle()
	assert_dict(_mirror.ice.standing.staged).is_empty()
	assert_array(_drawn_cells(_mirror.ice.standing)).contains_exactly([HERE, RIVER])


# The battle zoom hides a column that stands in its way (#1132): its ice must not hang there. It stays in
# the mask, so the ice beside it grows no rim where the column stood.
func test_a_hidden_column_hides_its_ice() -> void:
	_change(HERE, true)
	_change(RIVER, true)
	await _settle()
	# Handed over and polled within one frame: the host hands its own set every frame.
	_mirror.set_camera_hidden({HERE: true}, {}, _game.grid, _game.board_heights,
			_mirror.floor_row_of(_game.board_heights))
	(_scene.get_node("OverlayMirror") as OverlayMirror)._process(0.0)
	assert_array(_drawn_cells(_mirror.ice.standing)).contains_exactly([RIVER])
	assert_float(_mask_at(HERE).r).is_equal(1.0)


# Every row of the knob group reaches the sheet that draws it, live.
func test_every_ice_knob_reaches_the_material() -> void:
	var moved := 0
	for knob: Dictionary in GameKnobs.CLASS_KNOBS:
		if knob["group"] != "Ice surface":
			continue
		var name: String = knob["static"]
		var was: Variant = GameKnobs.read_static(name)
		var value: Variant = Color(0.1, 0.2, 0.3) if was is Color else float(knob["max"]) * 0.9
		GameKnobs.write_static(_scene, name, value)
		await _settle()
		var sheet := _mirror.ice.planned if name == "ice_queued" else _mirror.ice.standing
		var uniform := "presence" if name == "ice_queued" else name
		assert_that(sheet.material.get_shader_parameter(uniform)).override_failure_message(
				"the %s knob moved and the ice did not" % name).is_equal(value)
		GameKnobs.write_static(_scene, name, was)
		moved += 1
	assert_int(moved).override_failure_message("no ice knob was found, so the case is vacuous").is_greater(0)
