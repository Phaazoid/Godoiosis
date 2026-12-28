# THE law of #1773: below a column's surface, a wall is only ever the wall.
#
# Every ground block carries BoardSpace.SIDE_RIM of its GROUND art round its top edge, because at the
# surface that edge meets a level neighbour and a side reaching it is #559's brown hairline. A column
# used to repeat that same block down to the floor, so a tall wall held one hidden strip of grass or
# paving per layer -- thinner than a pixel, so each zoom step lit a different set of them.
#
# Asked of real columns, drawn by the real mirror from every tile the board can paint: what a row
# WEARS on its vertical faces, never which item it is, so a buried row may become any block at all as
# long as no ground shows on it. Swept flat and under every cap, because a cap moves which block is
# the last one below the surface.
#
# The block AT the surface is deliberately outside it: that rim is #559's, and
# test_a_side_face_never_reaches_the_surface.gd holds it.
extends GdUnitTestSuite

const MESHLIB_PATH := "res://Scenes/LookDev/lookdev_meshlib.tres"
const TILESET_PATH := "res://Resources/TestTiles.tres"
# Tall enough that every column buries several rows.
const HEIGHT := 4
const ROW_WIDTH := 24

var _mirror: BoardMirror
var _board: GridMap
var _grid: TileMapLayer
var _heights: BoardHeights


func before_test() -> void:
	_board = auto_free(GridMap.new())
	_board.cell_size = Vector3(BoardSpace.CELL_SIZE, BoardSpace.ROW_HEIGHT, BoardSpace.CELL_SIZE)
	_board.mesh_library = load(MESHLIB_PATH) as MeshLibrary
	add_child(_board)
	_mirror = auto_free(BoardMirror.new())
	add_child(_mirror)
	_mirror.board = _board
	_grid = auto_free(TileMapLayer.new())
	_grid.tile_set = load(TILESET_PATH) as TileSet
	add_child(_grid)
	_heights = BoardHeights.new()


# One column per paintable 1x1 tile that has ground at all, every one at HEIGHT in this shape.
func _raise_every_tile(mask: int, climb: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for s in _grid.tile_set.get_source_count():
		var source_id := _grid.tile_set.get_source_id(s)
		var atlas := _grid.tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas == null:
			continue
		for i in atlas.get_tiles_count():
			var coords := atlas.get_tile_id(i)
			if atlas.get_tile_size_in_atlas(coords) != Vector2i.ONE \
					or GridUtils.terrain_kind_of(atlas.get_tile_data(coords, 0)) == Terrain.Kind.VOID:
				continue
			var cell := Vector2i(cells.size() % ROW_WIDTH, cells.size() / ROW_WIDTH)
			_grid.set_cell(cell, source_id, coords)
			_heights.set_corners(cell, Terrain.corners_of_form(HEIGHT, mask, climb))
			cells.append(cell)
	return cells


# What a material is made of, so two materials reading one texture count as one look.
func _look_of(material: Material) -> Resource:
	var standard := material as StandardMaterial3D
	return material if standard == null else standard.albedo_texture


# Every look on the item's VERTICAL faces that is not `wall`.
func _strangers(item: int, wall: Resource) -> int:
	var mesh := _board.mesh_library.get_item_mesh(item)
	var count := 0
	for surface in mesh.get_surface_count():
		if _look_of(mesh.surface_get_material(surface)) == wall:
			continue
		var normals: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_NORMAL]
		for normal: Vector3 in normals:
			if absf(normal.y) < 0.5:
				count += 1
	return count


func _check(shape: String, cells: Array[Vector2i]) -> void:
	assert_int(cells.size()).override_failure_message(
			"the tileset has no ground tile at all; the case is vacuous").is_greater(0)
	var buried := 0
	var bad: Array[String] = []
	var top := BoardSpace.top_row_of(HEIGHT)
	for cell in cells:
		_mirror._write_column(cell, _grid, _mirror.item_for_cell(_grid, cell), _heights, 0)
		var surface := _board.get_cell_item(BoardSpace.of_cell(cell, top))
		var wall := _look_of(_board.mesh_library.get_item_mesh(surface).surface_get_material(1))
		for row in range(0, top):
			var item := _board.get_cell_item(BoardSpace.of_cell(cell, row))
			if item == GridMap.INVALID_CELL_ITEM:
				bad.append("%s row %d is EMPTY" % [_board.mesh_library.get_item_name(surface), row])
			elif _wears_water(wall):
				# Water's twin at the surface is a copy of its material; every face of both is the body.
				if not _wears_water(_look_of(
						_board.mesh_library.get_item_mesh(item).surface_get_material(0))):
					bad.append("%s row %d" % [_board.mesh_library.get_item_name(surface), row])
			elif _strangers(item, wall) > 0:
				bad.append("%s row %d" % [_board.mesh_library.get_item_name(surface), row])
			buried += 1
	assert_int(buried).override_failure_message("no buried rows; the case is vacuous").is_greater(0)
	assert_int(bad.size()).override_failure_message(
			"%s: %d of %d buried rows show something other than their own wall, e.g. %s -- a strip of " \
			% [shape, bad.size(), buried, ", ".join(bad.slice(0, 3))] + "ground per layer is #1773, " \
			+ "bright lines that flash down a tall wall as the camera zooms").is_equal(0)


func _wears_water(look: Resource) -> bool:
	return look is ShaderMaterial


func test_no_row_below_a_flat_surface_shows_ground_on_its_sides() -> void:
	_check("flat", _raise_every_tile(0, 0))


func test_no_row_below_a_sloped_surface_shows_ground_on_its_sides() -> void:
	for form: Terrain.Form in [Terrain.Form.WEDGE, Terrain.Form.OUTER, Terrain.Form.INNER]:
		_check(BoardMirror.form_suffix(form),
				_raise_every_tile(Terrain.CANONICAL_MASKS[form], Terrain.UNITS_PER_LEVEL))


# The other half, on the same columns: the surface row must NOT be the plain wall block, or the brown
# hairline of #559 comes straight back between level tiles.
func test_the_surface_row_keeps_its_own_ground() -> void:
	var cells := _raise_every_tile(0, 0)
	var plain: Array[String] = []
	for cell in cells:
		_mirror._write_column(cell, _grid, _mirror.item_for_cell(_grid, cell), _heights, 0)
		var item := _board.get_cell_item(BoardSpace.of_cell(cell, BoardSpace.top_row_of(HEIGHT)))
		var item_name := _board.mesh_library.get_item_name(item)
		if item_name.ends_with(BoardMirror.BURIED_BLOCK_SUFFIX):
			plain.append(str(_grid.get_cell_atlas_coords(cell)))
	assert_int(cells.size()).is_greater(0)
	assert_int(plain.size()).override_failure_message(
			"%d surfaces are drawn as a buried block, e.g. %s" \
			% [plain.size(), ", ".join(plain.slice(0, 3))]).is_equal(0)
