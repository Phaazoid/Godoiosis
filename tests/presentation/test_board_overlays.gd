# BoardOverlays (#213 / #222): the layer table's completeness (law-style), the
# unshaded ruling on every quad and billboard (the dev's markup-is-not-terrain
# call), set_cells/set_markers replace semantics (idempotent, no accumulation),
# the render-layer mask contract, the hover bracket, the ruling-respecting
# reachable set, and the demo wire in the real scene. Colors, sorts, lifts and
# bracket proportions are feel values — asserted present, never pinned to numbers.
extends GdUnitTestSuite

# preload, never load(): a per-test load() reloads the 5 MB mesh library every case (#621).
const SCENE: PackedScene = preload("res://Scenes/LookDev/LookDev.tscn")
const UnitWalkDemo := preload("res://Scenes/LookDev/unit_walk_demo.gd")

var _scene: Node3D
# MoveGrid's four statics as they stood before the case (#1074). The grid cases set them explicitly
# so they assert the RULE rather than the dev's tuned defaults, and a static outlives its case.
var _grid_saved: Array[float] = []
# ...and InsetSquare's one static (#1058 D2b), for the same reason.
var _inset_saved := 0.0


func before_test() -> void:
	_grid_saved = [MoveGrid.GRID_LINE_INSET, MoveGrid.GRID_LINE_WIDTH, MoveGrid.GRID_FILL_GAP,
		MoveGrid.GRID_FILL_ALPHA]
	_inset_saved = InsetSquare.PAYLOAD_INSET
	_scene = SCENE.instantiate() as Node3D
	get_tree().root.add_child(_scene)
	await await_idle_frame()


func after_test() -> void:
	MoveGrid.GRID_LINE_INSET = _grid_saved[0]
	MoveGrid.GRID_LINE_WIDTH = _grid_saved[1]
	MoveGrid.GRID_FILL_GAP = _grid_saved[2]
	MoveGrid.GRID_FILL_ALPHA = _grid_saved[3]
	InsetSquare.PAYLOAD_INSET = _inset_saved
	get_tree().root.remove_child(_scene)
	_scene.free()


func _overlays() -> BoardOverlays:
	return _scene.get_node("BoardOverlays") as BoardOverlays


# The sink deliberately has no whole-board wipe (#318): its layers are partitioned by writer, so
# emptying all of them is always one writer reaching across that line. A sweep over every visible
# quad still needs isolation, and arranging that is this suite's own business, not the sink's.
func _empty_every_layer(overlays: BoardOverlays) -> void:
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS.keys():
		overlays.clear(layer)


# --- Bracket tinting (#245) ---------------------------------------------------------

func test_a_bracket_layer_can_be_recoloured_at_runtime() -> void:
	# set_layer_modulate was FILL-only and push_error'd on anything else; the invalid-hover red
	# needs it on the BRACKET kind too. Asserted as a property (the layer took the tint, and the
	# tint is not the authored colour) rather than against a value -- the red is a knob.
	var overlays := _overlays()
	var authored := overlays.authored_color(BoardOverlays.Layer.HOVER)
	overlays.set_cells(BoardOverlays.Layer.HOVER, [Vector3i(0, 0, 0)])
	overlays.set_layer_modulate(BoardOverlays.Layer.HOVER, overlays.invalid_bracket_color)
	assert_that(overlays.layer_modulate(BoardOverlays.Layer.HOVER)).is_equal(overlays.invalid_bracket_color)
	assert_bool(overlays.invalid_bracket_color == authored).override_failure_message(
			"the invalid tint IS the authored colour, so nothing could ever look different").is_false()


func test_a_bracket_built_after_a_tint_comes_back_tinted() -> void:
	# The trap: the pool grows ON DEMAND, and _make_bracket read the AUTHORED colour. Tint a layer
	# whose pool is still empty, then ask for a marker, and the fresh node came back gold on a red
	# layer. Invisible to any case that tints a pool which already exists -- which is the only way
	# anyone would naturally write it, so the empty-pool ordering IS the case.
	var overlays: BoardOverlays = auto_free(BoardOverlays.new())
	add_child(overlays)
	var tint := overlays.invalid_bracket_color
	overlays.set_layer_modulate(BoardOverlays.Layer.HOVER, tint)   # pool still empty
	overlays.set_cells(BoardOverlays.Layer.HOVER, [Vector3i(0, 0, 0)])
	var seen := false
	for child in overlays.get_children():
		var bracket := child as MeshInstance3D
		if bracket == null:
			continue
		var material := bracket.material_override as StandardMaterial3D
		if material == null:
			continue
		seen = true
		assert_that(material.albedo_color).override_failure_message(
				"a bracket built after the tint came back the authored colour").is_equal(tint)
	assert_bool(seen).override_failure_message("no bracket node was built at all").is_true()


# --- The table and the contract ----------------------------------------------------

func test_every_layer_is_declared_in_the_table() -> void:
	for layer: BoardOverlays.Layer in BoardOverlays.Layer.values():
		assert_bool(BoardOverlays.LAYERS.has(layer)).is_true()
		var spec: Dictionary = BoardOverlays.LAYERS[layer]
		assert_bool(spec.has("color") and spec.has("sort") and spec.has("kind")).is_true()


func test_every_fill_and_marker_material_is_unshaded() -> void:
	# The dev's ruling (#214/#222): gameplay markup must never read as terrain, so
	# every quad is UNSHADED and every billboard unshaded — lighting cannot touch it.
	var overlays := _overlays()
	overlays.set_cells(BoardOverlays.Layer.MOVE, [Vector3i(2, 0, 2)])
	overlays.set_markers(BoardOverlays.Layer.TERRAIN,
			[{"pos": Vector3(2.5, 1.0, 2.5), "texture": GridUtils.ERROR_ICON, "modulate": Color.WHITE}])
	overlays.set_markers(BoardOverlays.Layer.ICONS,
			[{"pos": Vector3(2.5, 1.0, 2.5), "texture": GridUtils.ERROR_ICON, "modulate": Color.WHITE}])
	var quads := 0
	var billboards := 0
	for child in overlays.get_children():
		if child is Sprite3D:
			billboards += 1
			assert_bool((child as Sprite3D).shaded).is_false()
			continue
		var quad := child as MeshInstance3D
		if quad != null and quad.material_override is StandardMaterial3D:
			quads += 1
			var material := quad.material_override as StandardMaterial3D
			assert_int(material.shading_mode).is_equal(BaseMaterial3D.SHADING_MODE_UNSHADED)
	assert_bool(quads > 0 and billboards > 0).is_true()


func test_fill_quads_never_render_on_the_unit_layer() -> void:
	# The drift test: either side moving its layer bit reds this.
	var overlays := _overlays()
	overlays.set_cells(BoardOverlays.Layer.MOVE, [Vector3i(2, 0, 2)])
	var sprite: UnitSprite3D = auto_free(UnitSprite3D.new())
	var quad_seen := false
	for child in overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.material_override is StandardMaterial3D:
			quad_seen = true
			assert_int(int(quad.layers) & int(sprite.layers)).is_equal(0)
	assert_bool(quad_seen).is_true()


# --- set_cells semantics -----------------------------------------------------------

func test_set_cells_places_tinted_fills_at_the_cells() -> void:
	var overlays := _overlays()
	_empty_every_layer(overlays)  # the demo's zone patch legitimately coexists; isolate for the color sweep
	var cells: Array[Vector3i] = [Vector3i(2, 0, 2), Vector3i(3, 0, 2), Vector3i(9, 2, 3)]
	overlays.set_cells(BoardOverlays.Layer.MOVE, cells)
	assert_int(overlays.marker_count(BoardOverlays.Layer.MOVE)).is_equal(3)
	assert_that(overlays.cells_of(BoardOverlays.Layer.MOVE)).is_equal(cells)
	var expected_color: Color = BoardOverlays.LAYERS[BoardOverlays.Layer.MOVE]["color"]
	for child in overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.material_override is StandardMaterial3D:
			assert_that((quad.material_override as StandardMaterial3D).albedo_color).is_equal(expected_color)


# Per-CELL colours on a FILL layer (#1057 part 2, the aim's flash): a named cell wears its own
# colour and follows its CELL when the pool is reused for a new set, a layer recolour does not stamp
# over it, and an empty map puts every quad back on the layer's colour. Colours here are the test's
# own inputs, not the aim's tuned ones.
func test_per_cell_colours_follow_their_cells_and_survive_a_layer_recolour() -> void:
	var overlays := _overlays()
	var layer := BoardOverlays.Layer.AIM
	var a := Vector3i(2, 0, 2)
	var b := Vector3i(3, 0, 2)
	var lit := Color(1, 1, 1, 0.8)
	var base := Color(0.2, 0.4, 0.6, 0.9)
	var both: Array[Vector3i] = [a, b]
	overlays.set_cells(layer, both)
	overlays.set_layer_modulate(layer, base)
	var colors: Dictionary[Vector3i, Color] = {b: lit}
	overlays.set_cell_colors(layer, colors)
	assert_that(overlays.drawn_color(layer, a)).is_equal(base)
	assert_that(overlays.drawn_color(layer, b)).is_equal(lit)

	# The pool is reused in a new order: quad 0 now holds b, and must carry b's colour with it.
	var swapped: Array[Vector3i] = [b, a]
	overlays.set_cells(layer, swapped)
	assert_that(overlays.drawn_color(layer, b)).is_equal(lit)
	assert_that(overlays.drawn_color(layer, a)).is_equal(base)

	var recoloured := Color(0.9, 0.1, 0.1, 0.9)
	overlays.set_layer_modulate(layer, recoloured)
	assert_that(overlays.drawn_color(layer, b)).is_equal(lit)
	assert_that(overlays.drawn_color(layer, a)).is_equal(recoloured)

	var none: Dictionary[Vector3i, Color] = {}
	overlays.set_cell_colors(layer, none)
	assert_that(overlays.drawn_color(layer, b)).is_equal(recoloured)


func test_set_markers_replaces_wholesale_and_carries_the_variant() -> void:
	var overlays := _overlays()
	var arrow := GridUtils.ERROR_ICON
	var first: Array[Dictionary] = [
		{"pos": Vector3(2.5, 1.0, 2.5), "texture": arrow, "modulate": Color(1, 0.25, 0.25, 0.85)},
		{"pos": Vector3(3.5, 1.0, 2.5), "texture": arrow, "modulate": Color.WHITE},
	]
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, first)
	assert_int(overlays.marker_count(BoardOverlays.Layer.PATH_ARROWS)).is_equal(2)
	assert_that(overlays.markers_of(BoardOverlays.Layer.PATH_ARROWS)).is_equal(first)
	# The pool re-tints and re-textures on replace — a shrunk set hides extras, not leaks them.
	var second: Array[Dictionary] = [
		{"pos": Vector3(5.5, 1.0, 5.5), "texture": arrow, "modulate": Color(0.4, 1, 0.45, 0.9)},
	]
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, second)
	assert_int(overlays.marker_count(BoardOverlays.Layer.PATH_ARROWS)).is_equal(1)
	var tinted := 0
	for child in overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.material_override is StandardMaterial3D:
			var material := quad.material_override as StandardMaterial3D
			if material.albedo_texture == arrow:
				tinted += 1
				assert_that(material.albedo_color).is_equal(Color(0.4, 1, 0.45, 0.9))
	assert_int(tinted).is_equal(1)


func test_set_layer_modulate_recolors_a_fill_pool_live() -> void:
	# The heal-green reach / aim pulse channel: the 2D layer's live modulate arrives
	# as a runtime recolor, never a rebuild.
	var overlays := _overlays()
	overlays.set_cells(BoardOverlays.Layer.ATTACK, [Vector3i(2, 0, 2), Vector3i(3, 0, 2)])
	var green := Color(0, 1, 0, 0.5)
	overlays.set_layer_modulate(BoardOverlays.Layer.ATTACK, green)
	assert_that(overlays.layer_modulate(BoardOverlays.Layer.ATTACK)).is_equal(green)
	# A marker created AFTER the recolor joins at the live color, not the table's.
	overlays.set_cells(BoardOverlays.Layer.ATTACK,
			[Vector3i(2, 0, 2), Vector3i(3, 0, 2), Vector3i(4, 0, 2), Vector3i(5, 0, 2)])
	var seen := 0
	for child in overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.material_override is StandardMaterial3D:
			var material := quad.material_override as StandardMaterial3D
			if material.albedo_color == green:
				seen += 1
	assert_int(seen).is_equal(4)


func test_a_smaller_set_replaces_the_previous_one() -> void:
	var overlays := _overlays()
	overlays.set_cells(BoardOverlays.Layer.MOVE,
			[Vector3i(2, 0, 2), Vector3i(3, 0, 2), Vector3i(4, 0, 2)])
	overlays.set_cells(BoardOverlays.Layer.MOVE, [Vector3i(5, 0, 5)])
	assert_int(overlays.marker_count(BoardOverlays.Layer.MOVE)).is_equal(1)
	assert_int(overlays.cells_of(BoardOverlays.Layer.MOVE).size()).is_equal(1)


# Clearing is PER LAYER and reaches no further — the property the writer partition rests on
# (#318). A clear that spilled into a neighbouring layer would desync whichever writer caches
# for it, which is exactly the board-load bug in miniature.
func test_clear_empties_its_own_layer_and_leaves_the_others_standing() -> void:
	var overlays := _overlays()
	overlays.set_cells(BoardOverlays.Layer.MOVE, [Vector3i(2, 0, 2)])
	overlays.set_cells(BoardOverlays.Layer.ATTACK, [Vector3i(3, 0, 2)])
	overlays.clear(BoardOverlays.Layer.MOVE)
	assert_int(overlays.marker_count(BoardOverlays.Layer.MOVE)).is_equal(0)
	assert_int(overlays.marker_count(BoardOverlays.Layer.ATTACK)).is_equal(1)


func test_hover_is_a_bracket_mesh_at_the_cell() -> void:
	var overlays := _overlays()
	var cell := Vector3i(4, 0, 4)
	overlays.set_cells(BoardOverlays.Layer.HOVER, [cell])
	assert_int(overlays.marker_count(BoardOverlays.Layer.HOVER)).is_equal(1)
	var bracket_seen := false
	for child in overlays.get_children():
		var bracket := child as MeshInstance3D
		# Brackets are the code-built ArrayMesh; fill/sprite quads share a PlaneMesh.
		if bracket != null and bracket.visible and bracket.mesh is ArrayMesh:
			bracket_seen = true
			assert_float(bracket.position.x).is_equal_approx(BoardSpace.cell_center(cell).x, 0.001)
			assert_float(bracket.position.z).is_equal_approx(BoardSpace.cell_center(cell).z, 0.001)
	assert_bool(bracket_seen).is_true()


# --- how much column the hover SELECTOR encloses (#427 slice 2 follow-up) ------------
#
# The dev, with screenshots: "when I hover a block currently, my voxel selector hovers a half height
# too high ... hovering above a block, and not going to the floor." _build_bracket_mesh built a CUBE
# and _marker_transform centred it on cell_center -- one statement while a mirror cell WAS a cube,
# and slice 2 made a row half a level. A level-tall box centred on a half-level row hangs a QUARTER
# of a level high at BOTH ends.
#
# The case above asserted `bracket.position == cell_center(cell)` throughout, so the code and its
# test moved together and stayed green: a test and its code agreeing about a mistake, which no mutant
# can see. It now pins only what it was ever about -- the bracket is on the right COLUMN -- and the
# vertical half, which is what actually broke, is pinned here in ROWS.
#
# Measured at the box's CENTRE, and that is what makes these exact rather than fudged. The drawn AABB
# is bigger than the volume it marks in two ways -- bracket_scale swells it, and each arm pads itself
# by bracket_thickness -- but BOTH are symmetric, so they cancel at the centre and leave a number
# that can be compared to 0.001. The expected value is derived from BoardSpace and
# Terrain.UNITS_PER_LEVEL, never from BoardOverlays' own accessor, so a wrong DEPTH and a wrong
# PLACEMENT both redden and neither case can agree with the code about a mistake.

func _hover_bracket(overlays: BoardOverlays) -> MeshInstance3D:
	for child in overlays.get_children():
		var bracket := child as MeshInstance3D
		if bracket != null and bracket.visible and bracket.mesh is ArrayMesh:
			return bracket
	return null


# The drawn box in the board's own frame -- the frame BoardSpace.surface_y answers in.
func _bracket_extent(overlays: BoardOverlays) -> AABB:
	var bracket := _hover_bracket(overlays)
	return bracket.transform * bracket.get_aabb()


# The centre of the volume `rows` rows deep whose TOP face is this cell's surface -- the block the
# selector is supposed to be marking, derived from the board rather than from the selector.
func _volume_centre(cell: Vector3i, rows: int) -> float:
	return BoardSpace.surface_y(cell.y) - float(rows) * BoardSpace.ROW_HEIGHT * 0.5


func test_the_selector_encloses_the_whole_block() -> void:
	# THE case the bug owns. Under it the box was a level tall but centred on a half-level ROW, so it
	# sat a QUARTER of a level high -- proud of the block on top, short of the floor underneath.
	var overlays := _bare_overlays()
	var cell := Vector3i(4, BoardSpace.top_row_of(2), 4)
	overlays.set_cells(BoardOverlays.Layer.HOVER, [cell])

	var want := _volume_centre(cell, Terrain.UNITS_PER_LEVEL)
	assert_float(_bracket_extent(overlays).get_center().y).override_failure_message(
			"the selector is centred at %s, not on the block it marks (%s) -- a mirror row is half a "
			% [_bracket_extent(overlays).get_center().y, want]
			+ "level since slice 2, so a CUBE on a row encloses the wrong volume"
			).is_equal_approx(want, 0.001)


func test_the_knob_narrows_the_selector_to_one_unit() -> void:
	# The other half of the ask, and the same measurement one row along: a HALF selector marks the
	# top unit of the column, so its own centre drops by half a row rather than the box staying put
	# and shrinking about its middle.
	var overlays := _bare_overlays()
	overlays.selector_depth = BoardOverlays.SelectorDepth.HALF
	var cell := Vector3i(4, BoardSpace.top_row_of(2), 4)
	overlays.set_cells(BoardOverlays.Layer.HOVER, [cell])

	var want := _volume_centre(cell, 1)
	assert_float(_bracket_extent(overlays).get_center().y).override_failure_message(
			"the knob did not put the selector on the top UNIT of the column").is_equal_approx(
			want, 0.001)


func test_the_two_depths_differ_by_exactly_one_row() -> void:
	# The depth claim on its own, as a DIFFERENCE: bracket_scale and the arms' own thickness both
	# swell the drawn box, and both are identical in the two settings, so subtracting cancels them
	# and leaves the one number this knob is about. Nothing here restates the geometry it checks.
	var overlays := _bare_overlays()
	var cell := Vector3i(4, BoardSpace.top_row_of(2), 4)
	overlays.set_cells(BoardOverlays.Layer.HOVER, [cell])
	var deep := _bracket_extent(overlays).size.y
	overlays.selector_depth = BoardOverlays.SelectorDepth.HALF
	var shallow := _bracket_extent(overlays).size.y

	assert_float(deep - shallow).override_failure_message(
			"the two selector depths differ by %s, not the one ROW that separates a block from a "
			% (deep - shallow) + "half one").is_equal_approx(
			(Terrain.UNITS_PER_LEVEL - 1) * BoardSpace.ROW_HEIGHT * overlays.bracket_scale, 0.001)


func test_the_knob_moves_a_selector_that_is_already_standing() -> void:
	# The pointer bracket only repaints when the hovered CELL changes (battle3d._update_pointer
	# early-outs on an unchanged one), so a knob that only took effect on the next repaint would do
	# nothing at all while the mouse sat still -- a slider that appears dead. Both halves are
	# asserted because neither implies the other: the box is re-MESHED at the new height and
	# re-PLACED at the new centre.
	var overlays := _bare_overlays()
	var cell := Vector3i(4, BoardSpace.top_row_of(2), 4)
	overlays.set_cells(BoardOverlays.Layer.HOVER, [cell])
	var before := _bracket_extent(overlays)

	overlays.selector_depth = BoardOverlays.SelectorDepth.HALF   # no set_cells after it

	var after := _bracket_extent(overlays)
	assert_float(after.size.y).override_failure_message(
			"the live selector kept its old height -- the knob waits for a repaint that a still "
			+ "mouse never triggers").is_less(before.size.y - 0.01)
	assert_float(after.position.y).override_failure_message(
			"the live selector was re-meshed but not re-placed, so it shrank about its old centre "
			+ "instead of hanging from the surface").is_greater(before.position.y + 0.01)


# --- Markup lies on the surface it marks (#281) ------------------------------------

# A fresh sink rather than the demo scene's: these cases read a single quad's transform, and the
# demo's own zone patch would put other visible quads in the same child sweep.
func _bare_overlays() -> BoardOverlays:
	var overlays: BoardOverlays = auto_free(BoardOverlays.new())
	add_child(overlays)
	return overlays


func _ramp_at(cell: Vector2i, height: int) -> BoardHeights:
	var heights := BoardHeights.new()
	heights.set_cell(cell, height, Terrain.RampRise.EAST)
	return heights


# The FLAT quad's own facing, which is what "flat against the ground" means. basis.y is the normal;
# it carries no art scale, so it compares clean.
#
# It finds a PlaneMesh specifically, and that is a statement rather than a filter of convenience: on
# a corner cell there is no single normal to read, because the fold lives in an ArrayMesh and the
# basis is identity (#427 slice 4 follow-up). A case about a corner cell asks the mesh, below.
func _normal_of(overlays: BoardOverlays) -> Vector3:
	for child in overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.mesh is PlaneMesh:
			return quad.basis.y.normalized()
	return Vector3.ZERO


func test_a_fill_on_a_ramp_lies_on_the_slope_instead_of_hanging_level_through_it() -> void:
	# The fill half of #281, and with it the anchoring defect it shared a cause with: _fill resolved
	# a cell to its RULES level (the ramp's low edge) while every marker went through surface_point's
	# midpoint, so a move tile and a path arrow on one ramp cell disagreed by half a level.
	# Both halves are derived from the seam here, never from a literal.
	var cell := Vector2i(3, 2)
	var heights := _ramp_at(cell, 2)
	var overlays := _bare_overlays()
	overlays.set_cells(BoardOverlays.Layer.MOVE, [BoardSpace.of_cell(cell, BoardSpace.top_row_of(heights.elevation_at(cell)))], heights)

	var expected := BoardSpace.surface_transform(cell, heights)
	assert_that(_normal_of(overlays)).is_equal(expected.basis.y.normalized())
	assert_bool(_normal_of(overlays).is_equal_approx(Vector3.UP)).override_failure_message(
			"the fill is still level -- it would cut through the slope").is_false()

	for child in overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible and quad.mesh is PlaneMesh:
			# The clearance rides the surface normal, so the height is the surface's plus a lift
			# smaller than the half-level the ramp midpoint itself contributes.
			var above := quad.position.y - expected.origin.y
			assert_float(above).is_between(0.0, BoardSpace.CELL_SIZE * 0.5)


func test_a_marker_lies_on_the_slope_its_own_cell_carries() -> void:
	var cell := Vector2i(3, 2)
	var heights := _ramp_at(cell, 2)
	var surface := BoardSpace.surface_transform(cell, heights)
	var overlays := _bare_overlays()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, [{
		"pos": surface.origin, "texture": GridUtils.ERROR_ICON,
		"modulate": Color.WHITE, "basis": surface.basis,
	}])
	assert_that(_normal_of(overlays)).is_equal(surface.basis.y.normalized())


func test_an_entry_with_no_basis_still_draws_flat() -> void:
	# Every pre-#281 caller -- and the ghost channel, which ignores the key -- omits it.
	var overlays := _bare_overlays()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, [
		{"pos": Vector3(2.5, 1.0, 2.5), "texture": GridUtils.ERROR_ICON, "modulate": Color.WHITE}])
	assert_that(_normal_of(overlays)).is_equal(Vector3.UP)


func test_a_pooled_marker_reused_on_flat_ground_drops_the_tilt_it_had() -> void:
	# Marker nodes are REUSED between frames, so the tilt is written unconditionally rather than only
	# when a cell ramps. A mutant that sets the basis only for ramps passes every case above and
	# fails here: walk an arrow off a ramp and it keeps sloping over flat ground forever.
	var cell := Vector2i(3, 2)
	var surface := BoardSpace.surface_transform(cell, _ramp_at(cell, 2))
	var overlays := _bare_overlays()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, [{
		"pos": surface.origin, "texture": GridUtils.ERROR_ICON,
		"modulate": Color.WHITE, "basis": surface.basis,
	}])
	assert_that(_normal_of(overlays)).is_not_equal(Vector3.UP)   # the precondition, not the claim

	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, [
		{"pos": Vector3(9.5, 1.0, 9.5), "texture": GridUtils.ERROR_ICON, "modulate": Color.WHITE}])
	assert_that(_normal_of(overlays)).is_equal(Vector3.UP)


func test_a_fill_pooled_off_a_ramp_drops_the_tilt_too() -> void:
	# The same reuse hazard on the set_cells path, which writes a whole transform per frame.
	var cell := Vector2i(3, 2)
	var overlays := _bare_overlays()
	overlays.set_cells(BoardOverlays.Layer.MOVE, [BoardSpace.of_cell(cell, BoardSpace.top_row_of(2))], _ramp_at(cell, 2))
	assert_that(_normal_of(overlays)).is_not_equal(Vector3.UP)

	overlays.set_cells(BoardOverlays.Layer.MOVE, [BoardSpace.of_cell(Vector2i(9, 9), BoardSpace.top_row_of(0))], BoardHeights.new())
	assert_that(_normal_of(overlays)).is_equal(Vector3.UP)


# --- Markup stays on the cell it marks (#432) --------------------------------------

# Every visible quad in the order set_cells wrote them -- the pool is appended to and its nodes are
# children in that same order -- so a case can match a marker to the cell it asked for.
func _visible_quads(overlays: BoardOverlays) -> Array[MeshInstance3D]:
	var quads: Array[MeshInstance3D] = []
	for child in overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible:
			quads.append(quad)
	return quads


# The height of the PLANE a quad lies in at a given (x, z), which is not its centre's. What markup
# joining across a cell edge has to agree about is the plane; a tilted quad's centre says nothing
# about where its edge ended up.
func _plane_height(quad: MeshInstance3D, x: float, z: float) -> float:
	var n := quad.basis.y.normalized()
	var p := quad.position
	return p.y - ((x - p.x) * n.x + (z - p.z) * n.z) / n.y


# #432: the lift used to ride the marker's OWN basis.y, and a ramp's normal leans -- so a slope's
# markers were pushed downhill as well as up, out of the cell they mark, by lift*sin(45). Straight
# up keeps them centred. Compared against the cell's own surface point, so no lift value is pinned
# and the case survives any retune of fill_lift.
func test_a_fill_on_a_ramp_stays_centred_on_its_own_cell() -> void:
	var cell := Vector2i(3, 2)
	var heights := _ramp_at(cell, 2)
	var surface := BoardSpace.surface_transform(cell, heights)
	assert_bool(absf(surface.basis.y.y - 1.0) > 0.01).override_failure_message(
			"the ramp's normal is upright; the case cannot see the lean it is about").is_true()

	var overlays := _bare_overlays()
	overlays.set_cells(BoardOverlays.Layer.MOVE, [BoardSpace.of_cell(cell, BoardSpace.top_row_of(heights.elevation_at(cell)))], heights)
	var fill := _only_visible_quad(overlays)
	assert_float(fill.position.x).override_failure_message(
			"the fill slid off its own cell along the slope -- the lift is leaning downhill") \
			.is_equal_approx(surface.origin.x, 0.0001)
	assert_float(fill.position.z).is_equal_approx(surface.origin.z, 0.0001)
	assert_float(fill.position.y).override_failure_message(
			"the fill is not clear of the ground at all").is_greater(surface.origin.y)


# The same for the set_markers path, which applies the lift at its own site (_apply_marker's
# lift_dir) and can therefore drift from the fill's rule.
func test_a_sprite_marker_on_a_ramp_stays_centred_on_its_own_cell() -> void:
	var cell := Vector2i(3, 2)
	var surface := BoardSpace.surface_transform(cell, _ramp_at(cell, 2))
	var overlays := _bare_overlays()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, [{
		"pos": surface.origin, "texture": GridUtils.ERROR_ICON,
		"modulate": Color.WHITE, "basis": surface.basis,
	}])
	var arrow := _only_visible_quad(overlays)
	assert_float(arrow.position.x).override_failure_message(
			"the arrow slid off its own cell along the slope").is_equal_approx(surface.origin.x, 0.0001)
	assert_float(arrow.position.z).is_equal_approx(surface.origin.z, 0.0001)


# What the lift is FOR is a shared PLANE -- markup the same distance off the ground everywhere, so
# one ribbon can run through several markers (#431). BoardSpace.surface_height_at already meets
# exactly at a shared edge, so only a CONSTANT vertical offset leaves the markup meeting there too.
# Both candidate fixes for #432 centre the marker; only this one keeps the plane continuous, which
# is why the case reconstructs each quad's PLANE instead of reading its centre.
func test_markup_meets_across_a_flat_to_ramp_edge() -> void:
	var ramp := Vector2i(3, 2)
	var flat := Vector2i(2, 2)                    # the ramp rises EAST, so this is its low side
	var heights := _ramp_at(ramp, 2)
	heights.set_cell(flat, 2)                     # level with the ramp's low edge
	var edge_x := float(ramp.x)
	var mid_z := float(ramp.y) + 0.5
	var ground := BoardSpace.surface_height_at(ramp, edge_x, mid_z, heights)
	assert_float(BoardSpace.surface_height_at(flat, edge_x, mid_z, heights)).override_failure_message(
			"the two surfaces do not meet at the edge; markup on them has nothing to match") \
			.is_equal_approx(ground, 0.0001)

	var overlays := _bare_overlays()
	overlays.set_cells(BoardOverlays.Layer.MOVE,
			[BoardSpace.of_cell(ramp, BoardSpace.top_row_of(2)), BoardSpace.of_cell(flat, BoardSpace.top_row_of(2))], heights)
	var quads := _visible_quads(overlays)
	assert_int(quads.size()).is_equal(2)
	assert_bool(quads[0].basis.y.normalized().is_equal_approx(Vector3.UP)).override_failure_message(
			"the first quad is not the ramp's -- set_cells wrote the pool in another order").is_false()
	assert_bool(quads[1].basis.y.normalized().is_equal_approx(Vector3.UP)).override_failure_message(
			"the second quad is not the flat cell's").is_true()

	var on_ramp := _plane_height(quads[0], edge_x, mid_z)
	var on_flat := _plane_height(quads[1], edge_x, mid_z)
	assert_float(on_flat).override_failure_message(
			"the fill is not clear of the ground, so the case would pass with no lift at all") \
			.is_greater(ground)
	assert_float(on_ramp).override_failure_message(
			"the markup steps at the ramp's edge -- the two cells' fills no longer meet") \
			.is_equal_approx(on_flat, 0.0001)


# --- find_reachable under the traversal ruling -------------------------------------

func test_reachable_respects_the_ramp_ruling_and_the_cap() -> void:
	var tops: Dictionary[Vector2i, int] = {
		Vector2i(0, 0): 1, Vector2i(1, 0): 2, Vector2i(2, 0): 2, Vector2i(3, 0): 2,
	}
	var exits: Dictionary[Vector2i, Array] = {
		Vector2i(1, 0): [Vector2i(2, 0), Vector2i(0, 0)],
	}
	var one_step := UnitWalkDemo.find_reachable(Vector3i(0, 0, 0), 1, tops, {}, exits)
	assert_that(one_step).is_equal([Vector3i(1, 1, 0)] as Array[Vector3i])
	var three_steps := UnitWalkDemo.find_reachable(Vector3i(0, 0, 0), 3, tops, {}, exits)
	assert_int(three_steps.size()).is_equal(3)
	var no_ramp := UnitWalkDemo.find_reachable(Vector3i(0, 0, 0), 3, tops, {}, {})
	assert_int(no_ramp.size()).is_equal(0)  # the climb needs the ramp


# --- The demo wire -----------------------------------------------------------------

func test_selection_paints_move_and_attack_and_deselect_clears() -> void:
	var demo := _scene.get_node("WalkDemo")
	var overlays := _overlays()
	var unit: UnitSprite3D = demo.units()[0]  # on the plain at (5, 8)
	demo._select(unit)
	var move_cells := overlays.cells_of(BoardOverlays.Layer.MOVE)
	assert_bool(move_cells.size() > 0).is_true()
	assert_bool(move_cells.has(Vector3i(5, 0, 7))).is_true()  # an adjacent plain cell
	assert_bool(overlays.cells_of(BoardOverlays.Layer.ATTACK).size() > 0).is_true()
	demo._select(unit)  # clicking the selected unit deselects
	assert_int(overlays.marker_count(BoardOverlays.Layer.MOVE)).is_equal(0)
	assert_int(overlays.marker_count(BoardOverlays.Layer.ATTACK)).is_equal(0)


func test_the_zone_patch_outlives_selection_churn() -> void:
	var demo := _scene.get_node("WalkDemo")
	var overlays := _overlays()
	assert_int(overlays.cells_of(BoardOverlays.Layer.ZONE_EXTRACTION).size()).is_equal(9)
	var unit: UnitSprite3D = demo.units()[0]
	demo._select(unit)
	demo._select(unit)
	assert_int(overlays.cells_of(BoardOverlays.Layer.ZONE_EXTRACTION).size()).is_equal(9)


# --- Sort order against the 2D authority -------------------------------------------

func test_terrain_state_sorts_under_the_plan_exactly_as_2d_orders_it() -> void:
	# Reported in play: freeze icons drew over path arrows and over planning ghosts. The 2D is
	# the authority and it is unambiguous — TERRAIN_Z_INDEX is "above the board, below unit
	# sprites" while arrows sit higher — and the 3D table had TERRAIN at the TOP of its range.
	# Tie the two orders together rather than pinning either number, so changing EITHER side
	# reds and the sorts stay free to be retuned.
	var terrain_under_arrows_in_2d: bool = OverlayManager.TERRAIN_Z_INDEX < MoveAction.ARROW_BASE_Z_INDEX
	var terrain: int = BoardOverlays.LAYERS[BoardOverlays.Layer.TERRAIN]["sort"]
	var arrows: int = BoardOverlays.LAYERS[BoardOverlays.Layer.PATH_ARROWS]["sort"]
	assert_bool(terrain_under_arrows_in_2d).override_failure_message(
			"the 2D order changed; decide the 3D order deliberately rather than following this test").is_true()
	assert_bool(terrain < arrows).override_failure_message(
			"terrain state (%d) sorts at or above path arrows (%d) — the 3D contradicts the 2D" % [terrain, arrows]).is_true()


func test_the_ground_ghost_sorts_over_the_aim_fill_and_under_the_arrows() -> void:
	# #894: an open aim ghosts what it would leave, and a fire laid where it hits lands on the tiles the
	# aim fill covers, so the ghost left the live layer for a slot over the fill and under the arrows --
	# the 2D's order (test_aim_ground_ghost pins that side). A RELATIONSHIP, in priority AND in plane:
	# an equal plane with any layer it can share a cell with is a z-fight.
	var layers := BoardOverlays.LAYERS
	var ghost: Dictionary = layers[BoardOverlays.Layer.TERRAIN_PREVIEW]
	var ghost_plane: float = ghost.get("lift_sort", ghost["sort"])
	for under: BoardOverlays.Layer in [BoardOverlays.Layer.AIM, BoardOverlays.Layer.PAYLOAD]:
		var spec: Dictionary = layers[under]
		assert_bool(int(ghost["sort"]) > int(spec["sort"])).override_failure_message(
				"the ghost does not out-sort aim layer %d" % under).is_true()
		assert_bool(ghost_plane > float(spec.get("lift_sort", spec["sort"]))).override_failure_message(
				"the ghost lies at or under aim layer %d's plane" % under).is_true()
	for over: BoardOverlays.Layer in [BoardOverlays.Layer.PATH_ARROWS, BoardOverlays.Layer.KNOCKBACK]:
		var spec: Dictionary = layers[over]
		assert_bool(int(ghost["sort"]) < int(spec["sort"])).override_failure_message(
				"the ghost sorts at or over arrow layer %d" % over).is_true()
	var pick: Dictionary = layers[BoardOverlays.Layer.TARGET_PICK]
	assert_bool(ghost_plane != float(pick.get("lift_sort", pick["sort"]))).override_failure_message(
			"the ghost shares the target-pick mark's plane").is_true()


func test_the_zone_layers_copy_the_2d_zone_colors() -> void:
	# Parallel stacks: a mirrored colour is COPIED from the 2D's own constant, never
	# restated. Asserted against OverlayManager rather than against literals, so changing
	# one side alone goes red instead of silently drifting (#231). ZONE_HIGHLIGHT left this
	# case at #710: its colour is a knob now, so the mirror copies the 2D layer's live modulate
	# every poll (ATTACK's shape) -- test_overlay_mirror pins that wire.
	assert_that(BoardOverlays.LAYERS[BoardOverlays.Layer.ZONE_PATROL]["color"]) \
		.is_equal(OverlayManager.ZONE_PATROL_MODULATE)


func test_the_picked_zone_highlight_sorts_above_the_zones_it_highlights() -> void:
	# A RELATIONSHIP, not numbers. In 2D the highlight wins by tree order (it is appended
	# last); 3D has no tree order for this, so the sort number carries the whole fact — and
	# an equal sort would also mean an equal geometric lift, i.e. z-fighting.
	var highlight: int = BoardOverlays.LAYERS[BoardOverlays.Layer.ZONE_HIGHLIGHT]["sort"]
	for zone: BoardOverlays.Layer in [BoardOverlays.Layer.ZONE_PATROL,
			BoardOverlays.Layer.ZONE_CAPTURE, BoardOverlays.Layer.ZONE_EXTRACTION]:
		var sort: int = BoardOverlays.LAYERS[zone]["sort"]
		assert_int(highlight).override_failure_message(
				"the picked-zone highlight sorts at %d, not above zone layer %d at %d" \
				% [highlight, zone, sort]).is_greater(sort)
	# The three zone kinds share one band — they never overlap in 2D either.
	assert_int(BoardOverlays.LAYERS[BoardOverlays.Layer.ZONE_PATROL]["sort"]) \
		.is_equal(BoardOverlays.LAYERS[BoardOverlays.Layer.ZONE_CAPTURE]["sort"])


func test_the_zone_marks_sit_over_the_zone_band_and_under_every_range_tone() -> void:
	# #955, a RELATIONSHIP: a zone's edge replaces its kind's wash and its emblem stands on the edge,
	# so both sort above the zone band and the picked-zone highlight -- and under every range tone,
	# because a zone is ground and the interaction reads over it (#346).
	var marks: int = BoardOverlays.LAYERS[BoardOverlays.Layer.ZONE_MARKS]["sort"]
	var emblems: int = BoardOverlays.LAYERS[BoardOverlays.Layer.ZONE_EMBLEMS]["sort"]
	for below: BoardOverlays.Layer in [BoardOverlays.Layer.ZONE_PATROL, BoardOverlays.Layer.ZONE_CAPTURE,
			BoardOverlays.Layer.ZONE_EXTRACTION, BoardOverlays.Layer.ZONE_DEPLOYMENT,
			BoardOverlays.Layer.ZONE_DEFEND, BoardOverlays.Layer.ZONE_HIGHLIGHT]:
		assert_int(marks).is_greater(BoardOverlays.LAYERS[below]["sort"])
	assert_int(emblems).override_failure_message(
			"the emblem shares or sits under the edge it stands on -- a z-fight").is_greater(marks)
	for above: BoardOverlays.Layer in [BoardOverlays.Layer.THREAT, BoardOverlays.Layer.REACH,
			BoardOverlays.Layer.MOVE]:
		assert_int(emblems).is_less(BoardOverlays.LAYERS[above]["sort"])


func test_no_overlay_layer_can_sort_over_a_unit() -> void:
	# The structural half, and the one that covers planning ghosts: a ghost is a UnitSprite3D,
	# so board markup must sit below UNIT_RENDER_PRIORITY by construction — not because the
	# numbers happen to land that way today. A new layer added above units reds here.
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		var sort: int = BoardOverlays.LAYERS[layer]["sort"]
		assert_int(sort).override_failure_message(
				"layer %d sorts at %d, at or above UNIT_RENDER_PRIORITY — it would draw over units and ghosts" \
				% [layer, sort]).is_less(BoardOverlays.UNIT_RENDER_PRIORITY)


func test_the_focus_band_sorts_over_every_unit_and_every_readout() -> void:
	# The hovered unit's queued-attack marks draw over everything (#1247) -- a relationship to the two
	# bands it must clear, never a number. The readout claims UNIT_HUD_RENDER_PRIORITY and the six
	# above it, so the focus band has to start past all seven.
	assert_int(BoardOverlays.FOCUS_RENDER_PRIORITY).is_greater(BoardOverlays.UNIT_HUD_RENDER_PRIORITY + 6)
	assert_int(BoardOverlays.FOCUS_RENDER_PRIORITY).is_greater(BoardOverlays.UNIT_RENDER_PRIORITY)


func test_every_focus_tier_is_a_render_priority_godot_accepts() -> void:
	# The tiers stack upward from the band (#1251); the engine refuses anything past its maximum.
	assert_int(BoardOverlays.focus_priority(BoardOverlays.FOCUS_TIERS)).is_less_equal(
			RenderingServer.MATERIAL_RENDER_PRIORITY_MAX)
	# The one marker that asks for a tier is a queued-attack badge, whose tier is its focus rank (#1253).
	assert_int(OverlayMirror.STRIKE_LAYER_OF_RANK.size() - 1).override_failure_message(
			"a focus rank asks for a tier past FOCUS_TIERS").is_less_equal(BoardOverlays.FOCUS_TIERS)


func test_no_overlay_layer_can_sort_over_the_flame() -> void:
	# Fire's 3D form is a standing effect, not markup lying on the face (#245, found in play: a
	# frost icon at sort 2 drew over a flame sitting at the default 0, and the fire read as
	# erased). Structural, like the unit pin above — a new layer added above the flame reds here
	# rather than being discovered by painting ice on a bonfire.
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		var sort: int = BoardOverlays.LAYERS[layer]["sort"]
		assert_int(sort).override_failure_message(
				"layer %d sorts at %d, at or above EFFECT_RENDER_PRIORITY — it would draw over fire" \
				% [layer, sort]).is_less(BoardOverlays.EFFECT_RENDER_PRIORITY)
	# ...and the flame still sits BELOW units, so the flame-vs-sprite trade #236 argued over
	# (and the dev reverted) is untouched by giving the flame a band of its own.
	assert_int(BoardOverlays.EFFECT_RENDER_PRIORITY).override_failure_message(
			"the flame now sorts at or above units, which re-opens #236's swallowed-body trade") \
			.is_less(BoardOverlays.UNIT_RENDER_PRIORITY)


func test_your_own_two_tones_draw_over_the_enemys_field() -> void:
	# A DEV RULING made structural (#1066): the enemy is ONE field under BOTH of your tones, so a
	# cell you may step onto while it is threatened composites as blue TINTED purple rather than as
	# purple -- which is what says "both" with no third colour authored anywhere. Your reach sits
	# between them for the same reason the enemy's pair used to be ordered this way: the louder
	# fact draws on top, and the quieter survives as the halo past it.
	#
	# A sort IS a plane (_lift_of), which is what makes this expressible at all: these three
	# overlap on nearly every cell, and at equal render_priority and equal depth (a transparent
	# quad writes none) the winner falls to pool allocation order rather than to this table.
	var threat: int = BoardOverlays.LAYERS[BoardOverlays.Layer.THREAT]["sort"]
	var reach: int = BoardOverlays.LAYERS[BoardOverlays.Layer.REACH]["sort"]
	var own: int = BoardOverlays.LAYERS[BoardOverlays.Layer.MOVE]["sort"]
	assert_int(threat).override_failure_message(
			"the enemy's field sorts at %d and your reach at %d -- their purple would draw over your red" \
			% [threat, reach]).is_less(reach)
	assert_int(reach).override_failure_message(
			"your reach sorts at %d and your move range at %d -- the red would swallow the blue" \
			% [reach, own]).is_less(own)


func test_the_range_readout_speaks_in_three_layers_and_no_more() -> void:
	# Slice 4's dim pair is GONE (#1066, dev: "They shouldn't dim at all, the outline on the main
	# one should be the only differentiator"), and so is the enemy's own move/reach split. A law
	# over the table rather than a grep, because a layer left in LAYERS is a layer something can
	# still draw to -- which is how a deleted tier comes back wearing a stale caller's name.
	var names := BoardOverlays.Layer.keys()
	for gone: String in ["DANGER", "ENEMY_MOVE", "DANGER_DIM", "ENEMY_MOVE_DIM"]:
		assert_bool(names.has(gone)).override_failure_message(
				"Layer.%s is back -- the range readout is three layers now" % gone).is_false()


func test_the_lowest_markup_plane_still_clears_the_tile_it_lies_on() -> void:
	# THE FLOOR, not the gap (#710 slice 3). _lift_of is fill_lift + sort * lift_step and the
	# lowest sort is NEGATIVE, so fill_lift is the stack's zero rather than its bottom. Pushing
	# the negative stack down two put the zone band at exactly 0.0 against the old fill_lift --
	# coplanar with the tile's OPAQUE top face, which does write depth, so unlike the
	# transparent-on-transparent case this one really is a z-fight, on every zone on every board.
	# The next layer added below the zones reds here instead of shipping as speckle.
	var overlays := _overlays()
	var lowest := 9999
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		lowest = mini(lowest, BoardOverlays.LAYERS[layer]["sort"])
	# The gas's fog floor lies in the same stack, below every layer (#508).
	lowest = mini(lowest, BoardOverlays.GAS_FLOOR_SORT)
	# Non-vacuity: a non-negative floor would make the assert below trivially true.
	assert_int(lowest).override_failure_message(
			"no layer sorts below zero, so this case proves nothing").is_less(0)
	var floor_lift: float = overlays.fill_lift + lowest * overlays.lift_step
	# AT LEAST ONE SORT STEP of clearance, not merely a positive number -- slice 4 pushed the stack
	# down two more and landed the floor at 0.002, which is above zero and a tenth of what slice 3
	# left. A `> 0.0` law passes that and it is not a floor anybody chose. lift_step is the stack's
	# own unit, so this stays relational rather than becoming a second magic number to keep in step.
	assert_float(floor_lift).override_failure_message(
			"the lowest markup plane (sort %d) sits %f above the tile face, under one lift_step of %f -- raise fill_lift" \
			% [lowest, floor_lift, overlays.lift_step]).is_greater(overlays.lift_step)


func test_the_focus_outline_hangs_at_its_lift_sort_and_not_at_its_render_sort() -> void:
	# For a LINE layer `sort` has only ever meant render PRIORITY -- set_lines applies no lift at all
	# -- and the focus stroke needs a high one, since a board-wide outline can cross every other
	# layer's cells. Taking its HEIGHT from that number would hang it a tenth of a cell over the
	# terrain it outlines, so the spec names the two separately.
	var overlays := _overlays()
	var spec: Dictionary = BoardOverlays.LAYERS[BoardOverlays.Layer.ENEMY_FOCUS_EDGE]
	var lift: float = overlays.marker_lift(BoardOverlays.Layer.ENEMY_FOCUS_EDGE)
	var by_render_sort: float = overlays.fill_lift + spec["sort"] * overlays.lift_step
	assert_float(lift).override_failure_message(
			"the stroke hangs at its render sort (%f) -- it would float over the ground it outlines" \
			% by_render_sort).is_less(by_render_sort)
	# ...and it still clears every fill it can lie on top of, or the ground would win the depth test.
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		if BoardOverlays.LAYERS[layer]["kind"] != BoardOverlays.Kind.FILL:
			continue
		assert_float(lift).override_failure_message(
				"the stroke sits under a fill it crosses (%s)" % BoardOverlays.Layer.keys()[layer]
				).is_greater(overlays.marker_lift(layer))


func test_markup_that_hangs_in_the_air_sorts_above_markup_that_lies_on_the_floor() -> void:
	# A RELATIONSHIP, not a value (#325 follow-up, found in play: the crown drew under the
	# squad rings). Every FILL/SPRITE layer is markup lying on the board face; a BILLBOARD
	# stands in the volume above it, so it can never sort behind one -- the dev put it as
	# rings are on the floor and should not draw above anything. Pinning the relation rather
	# than the numbers leaves both free to be retuned.
	var floor_top := -9999
	var air_low := 9999
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		var spec: Dictionary = BoardOverlays.LAYERS[layer]
		if spec["kind"] == BoardOverlays.Kind.BILLBOARD:
			air_low = mini(air_low, spec["sort"])
		else:
			floor_top = maxi(floor_top, spec["sort"])
	# Non-vacuity: with no billboard layer declared, the compare below is trivially true.
	assert_int(air_low).override_failure_message(
			"no BILLBOARD layer is declared, so this case proves nothing").is_not_equal(9999)
	assert_int(air_low).override_failure_message(
			"a layer hanging in the air sorts at %d, at or below floor markup at %d" \
			% [air_low, floor_top]).is_greater(floor_top)


func test_a_unit_sprite_actually_carries_that_priority() -> void:
	# Test the wire: the constant is worth nothing if no sprite reads it, and ghosts are built
	# by UnitMirror through the same plain constructor rather than for_unit_data.
	var sprite := UnitSprite3D.new()
	assert_int(sprite.render_priority).override_failure_message(
			"UnitSprite3D does not apply UNIT_RENDER_PRIORITY — the constant is inert").is_equal(
			BoardOverlays.UNIT_RENDER_PRIORITY)
	sprite.free()


# --- Atlas cuts on a marker quad (#316) ---------------------------------------------

# A synthetic sheet, never the real overlay art: what a marker's tile looks like is authored
# content, and the rule under test is the UV arithmetic, which any two-cell sheet exercises.
func _atlas_cut(sheet: Vector2i, region: Rect2) -> AtlasTexture:
	var image := Image.create_empty(sheet.x, sheet.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var cut := AtlasTexture.new()
	cut.atlas = ImageTexture.create_from_image(image)
	cut.region = region
	return cut


func _only_visible_quad(overlays: BoardOverlays) -> MeshInstance3D:
	for child in overlays.get_children():
		var quad := child as MeshInstance3D
		if quad != null and quad.visible:
			return quad
	return null


func test_an_atlas_cut_draws_its_own_tile_and_not_the_whole_sheet() -> void:
	# #316: a StandardMaterial3D ignores an AtlasTexture's region, so the target-pick marker
	# came out as the ENTIRE 32x16 sheet squashed into one cell -- half the plain fill, half
	# the marker, both at 2:1. The quad's SIZE was right all along (AtlasTexture.get_size()
	# reports the region), which is exactly why this reads as a stretch rather than a miss.
	var overlays: BoardOverlays = auto_free(BoardOverlays.new())
	add_child(overlays)
	var cut := _atlas_cut(Vector2i(32, 16), Rect2(16, 0, 16, 16))
	overlays.set_markers(BoardOverlays.Layer.TARGET_PICK,
			[{"pos": Vector3(2.5, 1.0, 2.5), "texture": cut, "modulate": Color.WHITE}])
	var material := _only_visible_quad(overlays).material_override as StandardMaterial3D
	assert_that(material.uv1_scale).is_equal(Vector3(0.5, 1.0, 1.0))
	assert_that(material.uv1_offset).is_equal(Vector3(0.5, 0.0, 0.0))


func test_a_pooled_quad_drops_the_cut_uvs_when_it_next_draws_a_plain_texture() -> void:
	# The pooling trap the tilt and the art scale are already written against: the node that
	# drew the cut is REUSED, so UVs left behind would crop whatever art lands on it next.
	var overlays: BoardOverlays = auto_free(BoardOverlays.new())
	add_child(overlays)
	var cut := _atlas_cut(Vector2i(32, 16), Rect2(16, 0, 16, 16))
	overlays.set_markers(BoardOverlays.Layer.TARGET_PICK,
			[{"pos": Vector3(2.5, 1.0, 2.5), "texture": cut, "modulate": Color.WHITE}])
	var quad := _only_visible_quad(overlays)
	overlays.set_markers(BoardOverlays.Layer.TARGET_PICK,
			[{"pos": Vector3(3.5, 1.0, 2.5), "texture": GridUtils.ERROR_ICON, "modulate": Color.WHITE}])
	assert_object(_only_visible_quad(overlays)).override_failure_message(
			"the pool grew instead of reusing — this case no longer tests reuse").is_same(quad)
	var material := quad.material_override as StandardMaterial3D
	assert_that(material.uv1_scale).is_equal(Vector3.ONE)
	assert_that(material.uv1_offset).is_equal(Vector3.ZERO)


# --- markup on corner cells (#427 slice 4 follow-up) -----------------------------------

# Every legal CORNER form -- the shapes no transform can describe. Cardinal ramps and flat ground
# are excluded because they are planar and keep the shared quad; mask 15 by the round-trip, since
# all four corners raised IS a flat cell.
func _corner_forms() -> Array[Vector4i]:
	var forms: Array[Vector4i] = []
	for climb in [1, Terrain.UNITS_PER_LEVEL]:
		for mask in range(16):
			var corners := Terrain.corners_of_form(0, mask, climb)
			if Terrain.is_legal_corners(corners) and Terrain.corner_mask(corners) == mask \
					and not Terrain.is_planar_form(corners):
				forms.append(corners)
	return forms


func _one_marker(overlays: BoardOverlays, layer: BoardOverlays.Layer) -> MeshInstance3D:
	var pool: Array = overlays._markers[layer]
	return pool[0] as MeshInstance3D


func test_a_fill_on_a_corner_cell_lands_on_the_ground_at_every_corner() -> void:
	# The reported bug, at its seam. A tilted flat quad crossed a corner cell's surface by a quarter
	# of the climb -- two corners above it, two below -- which is six times fill_lift, so it read as
	# z-fighting on the tile's flat half. Every drawn corner must now sit exactly the layer's own
	# lift above the surface, and the surface is asked of the seam rather than spelled here.
	var cell := Vector2i(4, 6)
	var heights := BoardHeights.new()
	var overlays := _bare_overlays()
	var lift := overlays.marker_lift(BoardOverlays.Layer.MOVE)
	for corners in _corner_forms():
		heights.set_corners(cell, corners)
		overlays.set_cells(BoardOverlays.Layer.MOVE,
				[BoardSpace.of_cell(cell, BoardSpace.top_row_of(Terrain.low_of_corners(corners)))],
				heights)
		var quad := _one_marker(overlays, BoardOverlays.Layer.MOVE)
		var verts: PackedVector3Array = quad.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in verts:
			var world: Vector3 = quad.transform * v
			assert_float(world.y - lift).override_failure_message(
					"%s: a fill corner at %s is off the ground" % [corners, world]) \
				.is_equal_approx(
					BoardSpace.surface_height_at(cell, world.x, world.z, heights), 0.0005)


func test_a_bent_quad_splits_on_the_diagonal_the_surface_query_splits_on() -> void:
	# The cap law's shape one layer along. Two triangulations of one quad meet at all four CORNERS
	# and differ only INSIDE, so each drawn triangle is sampled at its own CENTROID -- the place
	# they are free to disagree. PlaneMesh's own split is fixed SW--NE, which is the wrong one for
	# every form where NE and SW differ, and those are the forms this reddens on.
	var overlays := _bare_overlays()
	for corners in _corner_forms():
		var arrays: Array = overlays._surface_mesh(corners).surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var centre := Terrain.height_at_uv(corners, 0.5, 0.5)
		for t in range(0, index.size(), 3):
			var uv := (uvs[index[t]] + uvs[index[t + 1]] + uvs[index[t + 2]]) / 3.0
			var drawn := (verts[index[t]].y + verts[index[t + 1]].y + verts[index[t + 2]].y) / 3.0
			assert_float(drawn).override_failure_message(
					"%s: the drawn triangle at uv %s is not the surface there" % [corners, uv]) \
				.is_equal_approx(
					(Terrain.height_at_uv(corners, uv.x, uv.y) - centre) * BoardSpace.ROW_HEIGHT,
					0.0005)


func test_a_planar_cell_keeps_the_one_shared_flat_quad() -> void:
	# The scope guard, and the reason this costs nothing on the boards that exist: flat ground and
	# every cardinal ramp share ONE PlaneMesh, exactly as before. A fix that bent every cell would
	# allocate a mesh per marker and still pass every case above.
	var heights := BoardHeights.new()
	var overlays := _bare_overlays()
	heights.set_cell(Vector2i(1, 1), 0, Terrain.RampRise.NONE)
	heights.set_cell(Vector2i(2, 1), 2, Terrain.RampRise.EAST)
	overlays.set_cells(BoardOverlays.Layer.MOVE, [
		BoardSpace.of_cell(Vector2i(1, 1), BoardSpace.top_row_of(0)),
		BoardSpace.of_cell(Vector2i(2, 1), BoardSpace.top_row_of(2))], heights)
	var pool: Array = overlays._markers[BoardOverlays.Layer.MOVE]
	assert_object((pool[0] as MeshInstance3D).mesh).is_same((pool[1] as MeshInstance3D).mesh)
	assert_bool((pool[0] as MeshInstance3D).mesh is PlaneMesh).override_failure_message(
			"a planar cell stopped using the shared flat quad").is_true()


func test_a_pooled_fill_reused_on_flat_ground_drops_the_fold_it_had() -> void:
	# The marker nodes are REUSED, so the mesh is assigned unconditionally -- the twin of the tilt
	# rule the ramp cases already pin. A mutant that only bends and never un-bends passes every case
	# above and leaves a folded quad standing on flat ground forever.
	var cell := Vector2i(3, 3)
	var heights := BoardHeights.new()
	var overlays := _bare_overlays()
	heights.set_corners(cell, Terrain.corners_of_form(0, Terrain.CORNER_NE, 1))
	overlays.set_cells(BoardOverlays.Layer.MOVE,
			[BoardSpace.of_cell(cell, BoardSpace.top_row_of(0))], heights)
	assert_bool(_one_marker(overlays, BoardOverlays.Layer.MOVE).mesh is PlaneMesh) \
		.override_failure_message("precondition: a corner cell did not get a bent quad").is_false()

	heights.set_corners(cell, Vector4i.ZERO)
	overlays.set_cells(BoardOverlays.Layer.MOVE,
			[BoardSpace.of_cell(cell, BoardSpace.top_row_of(0))], heights)
	assert_bool(_one_marker(overlays, BoardOverlays.Layer.MOVE).mesh is PlaneMesh) \
		.override_failure_message("a fill kept its fold after moving to flat ground").is_true()


func test_a_sprite_marker_folds_through_the_corners_it_is_given() -> void:
	# The arrows. A SPRITE gets its surface from OverlayMirror rather than from a heights lookup, so
	# the cell's SHAPE has to travel in the marker entry -- drop that key and the arrow goes back to
	# cutting through the ground while every fill case above still passes.
	var corners := Terrain.corners_of_form(0, Terrain.CORNER_NE, Terrain.UNITS_PER_LEVEL)
	var overlays := _bare_overlays()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, [{
		"pos": Vector3(2.5, 1.0, 2.5), "texture": GridUtils.ERROR_ICON,
		"modulate": Color.WHITE, "basis": Basis.IDENTITY, "corners": corners,
	}])
	assert_bool(_one_marker(overlays, BoardOverlays.Layer.PATH_ARROWS).mesh is PlaneMesh) \
		.override_failure_message("a sprite over a corner cell drew a flat quad").is_false()


func test_a_sprite_with_no_corners_lies_on_nothing_and_stays_flat() -> void:
	# What an AIRBORNE marker wants -- the knockback trail hangs at its launch height and must not
	# take the shape of whatever it happens to be flying over. Absent reads as flat, which is also
	# what every caller written before this key existed gets.
	var overlays := _bare_overlays()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, [
		{"pos": Vector3(2.5, 1.0, 2.5), "texture": GridUtils.ERROR_ICON, "modulate": Color.WHITE}])
	assert_bool(_one_marker(overlays, BoardOverlays.Layer.PATH_ARROWS).mesh is PlaneMesh).is_true()


# --- The reach mark's own beam (#1042, re-pointed by #1069) -----------------------------------

# One MARK is several strokes, and the bead has to measure across the WHOLE of it. Each stroke is
# its own surface, so without a chained start every leg would begin at zero and run a little pulse
# of its own where the arrowhead is -- noise at exactly the point the mark exists to make.
func test_a_marks_bead_measure_chains_across_its_own_strokes() -> void:
	var overlays := _bare_overlays()
	var shaft := PackedVector3Array([Vector3(0, 1, 0), Vector3(4, 1, 0)])
	var leg := PackedVector3Array([Vector3(3.5, 1, 0.5), Vector3(4, 1, 0)])
	var marks: Array[Array] = [[shaft, leg]]
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE)

	var mesh := _one_marker(overlays, BoardOverlays.Layer.REACH_LINES).mesh as ImmediateMesh
	assert_int(mesh.get_surface_count()).override_failure_message(
			"the mark's strokes did not each become a surface").is_equal(2)
	var shaft_uv2: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var leg_uv2: PackedVector2Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV2]
	assert_float(shaft_uv2[0].x).override_failure_message(
			"the shaft does not begin its measure at the attacker").is_equal_approx(0.0, 0.001)
	assert_float(shaft_uv2[shaft_uv2.size() - 1].x).override_failure_message(
			"the shaft's measure is not its own world length").is_equal_approx(4.0, 0.001)
	assert_float(leg_uv2[0].x).override_failure_message(
			"the cone restarted the measure instead of continuing the arc's") \
		.is_greater(3.9)


# THE TAPER HAS TO REACH THE MESH (#1059). A ribbon's width is a material uniform, so the cone
# rides `UV2.y` as `scale - 1.0` -- and every assertion about the widths themselves is one
# ThreatLines2D answers on its own, which a strip builder that ignored them would still pass.
# This is the wire: the numbers are in the vertices the shader reads, or they are nowhere.
func test_a_strokes_width_scales_reach_the_vertices_the_shader_reads() -> void:
	var overlays := _bare_overlays()
	var cone := PackedVector3Array([Vector3(0, 1, 0), Vector3(1, 1, 0)])
	var marks: Array[Array] = [[cone]]
	var widths: Array[Array] = [[PackedFloat32Array([2.5, 0.0])]]
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE, widths)

	var mesh := _one_marker(overlays, BoardOverlays.Layer.REACH_LINES).mesh as ImmediateMesh
	var uv2: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	# Two vertices per point, both rims of the same width.
	assert_float(uv2[0].y).override_failure_message(
			"the base's width scale never reached the mesh -- the cone draws at the shaft's width") \
		.is_equal_approx(1.5, 0.001)
	assert_float(uv2[uv2.size() - 1].y).override_failure_message(
			"the point's width scale never reached the mesh -- the cone does not converge") \
		.is_equal_approx(-1.0, 0.001)


# ...and the OTHER half of that encoding: zero means UNCHANGED, which is what keeps the sight bead
# and ArcLightning's bolts out of this feature by construction rather than by anybody remembering.
func test_a_stroke_with_no_widths_asks_the_shader_for_no_change() -> void:
	var overlays := _bare_overlays()
	overlays.set_lines(BoardOverlays.Layer.SIGHT_TRACE,
			[PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)])], Color.WHITE)

	var mesh := _one_marker(overlays, BoardOverlays.Layer.SIGHT_TRACE).mesh as ImmediateMesh
	var uv2: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	for point in uv2:
		assert_float(point.y).override_failure_message(
				"a stroke that asked for no taper still moved the shader's width").is_equal_approx(0.0, 0.001)


# A second stroke of a DIFFERENT mark must NOT continue the first's, or every mark after the first
# on a layer reads as farther from its own attacker than it is.
func test_the_measure_restarts_between_marks() -> void:
	var overlays := _bare_overlays()
	var first := PackedVector3Array([Vector3(0, 1, 0), Vector3(4, 1, 0)])
	var second := PackedVector3Array([Vector3(0, 1, 2), Vector3(3, 1, 2)])
	var marks: Array[Array] = [[first], [second]]
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE)

	var mesh := _one_marker(overlays, BoardOverlays.Layer.REACH_LINES).mesh as ImmediateMesh
	var second_uv2: PackedVector2Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV2]
	assert_float(second_uv2[0].x).override_failure_message(
			"the second mark inherited the first mark's measure").is_equal_approx(0.0, 0.001)


# THE FELLING PAIR IS GONE (#1069) and nothing may quietly grow it back. A reach line answers who
# can REACH a cell, which cannot know lethality without running the ladder -- so the second layer
# had nothing left to express and the FLASH it existed to carry went with it. Asserted over the
# whole table rather than at the one name, because what would reintroduce this is a new layer
# declaring `flash`, not the old one coming back under its own name.
func test_no_layer_declares_a_flash_now_that_lethality_is_not_drawn() -> void:
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		var spec: Dictionary = BoardOverlays.LAYERS[layer]
		assert_bool(spec.get("flash", false)).override_failure_message(
				"%s declares a flash, but the channel that fed one retired with the intent readout"
				% BoardOverlays.Layer.keys()[layer]).is_false()


# #217's standing rule reaches the MATERIAL, not just the composer. With the setting on the mark
# still draws -- its direction is carried by the arrowhead, which is geometry -- and the flash holds
# at its bright point rather than vanishing, so a lethal mark stays the louder of the two.
func test_photosensitivity_freezes_the_marks_motion_and_the_beam_still_draws() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[PackedVector3Array([Vector3(0, 1, 0), Vector3(4, 1, 0)])]]
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE)
	var was := PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY)

	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, false)
	overlays.poll_beam_motion()
	assert_float(overlays.beam_parameter(BoardOverlays.Layer.REACH_LINES, &"motion")) \
		.override_failure_message("the mark is frozen with the setting OFF").is_equal_approx(1.0, 0.001)

	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, true)
	overlays.poll_beam_motion()
	assert_float(overlays.beam_parameter(BoardOverlays.Layer.REACH_LINES, &"motion")) \
		.override_failure_message("the photosensitivity setting never reached the beam's material") \
		.is_equal_approx(0.0, 0.001)
	assert_bool(_one_marker(overlays, BoardOverlays.Layer.REACH_LINES).visible) \
		.override_failure_message("freezing the motion stopped the mark being drawn at all").is_true()

	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, was)


# The bead belongs to the reach lines alone. Left on, the sight bead and the focus outline would
# both acquire a travelling pulse nobody asked for -- and #674 has already ruled what the AIM's
# motion is, which is a repeating dash pattern rather than this.
func test_only_the_reach_lines_carry_a_bead() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[PackedVector3Array([Vector3(0, 1, 0), Vector3(4, 1, 0)])]]
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE)
	overlays.set_marks(BoardOverlays.Layer.SIGHT_TRACE, marks, Color.WHITE)
	overlays.set_marks(BoardOverlays.Layer.ENEMY_FOCUS_EDGE, marks, Color.WHITE)

	assert_float(overlays.beam_parameter(BoardOverlays.Layer.REACH_LINES, &"bead_length")) \
		.override_failure_message("the reach mark has no bead").is_greater(0.0)
	for layer: BoardOverlays.Layer in [BoardOverlays.Layer.SIGHT_TRACE,
			BoardOverlays.Layer.ENEMY_FOCUS_EDGE]:
		assert_float(overlays.beam_parameter(layer, &"bead_length")).override_failure_message(
				"a beam that is not a reach mark picked up the travelling bead").is_equal_approx(0.0, 0.001)


# --- The squad's lines (#1070) --------------------------------------------------------------------

const SQUAD_LINE_LAYERS: Array[BoardOverlays.Layer] = [BoardOverlays.Layer.COHESION_EDGE,
	BoardOverlays.Layer.TETHERS, BoardOverlays.Layer.TETHER_GHOST, BoardOverlays.Layer.TETHER_STRAIN,
	BoardOverlays.Layer.TETHER_MOMENT]


# The marching DASHES are the squad's lines' and nobody else's: the range's stroke and the three
# tether layers read one dash, which is what makes them one system, and every other beam stays a
# solid stroke. (A tether's arrowhead carrying no BEAD is the see-through cone case below: its shader
# declares none.)
func test_only_the_squad_lines_are_dashed() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1}]
	var solid: Array[BoardOverlays.Layer] = [BoardOverlays.Layer.REACH_LINES,
		BoardOverlays.Layer.SIGHT_TRACE, BoardOverlays.Layer.ENEMY_FOCUS_EDGE, BoardOverlays.Layer.TETHER_GLOW]
	for layer: BoardOverlays.Layer in SQUAD_LINE_LAYERS + solid:
		overlays.set_marks(layer, marks, Color.WHITE, [], cones)

	for layer: BoardOverlays.Layer in SQUAD_LINE_LAYERS:
		assert_float(overlays.beam_parameter(layer, &"dash_period")).override_failure_message(
				"%s is a squad line and draws solid" % BoardOverlays.Layer.keys()[layer]).is_greater(0.0)
	for layer: BoardOverlays.Layer in solid:
		assert_float(overlays.beam_parameter(layer, &"dash_period")).override_failure_message(
				"%s picked up the squad's dashes" % BoardOverlays.Layer.keys()[layer]) \
			.is_equal_approx(0.0, 0.0001)
	# ...and the reach mark's cone still carries the bead its shaft does.
	assert_float(overlays.cone_parameter(BoardOverlays.Layer.REACH_LINES, &"bead_length")) \
		.override_failure_message("the reach mark's cone lost its bead").is_greater(0.0)


# The range's outline takes its OWN width (dev, 2026-09-22: its dashes read too faint on the ground)
# and the tethers keep theirs. Set apart, so a layer still reading the other's knob draws the wrong one.
func test_the_range_outline_and_the_tethers_each_take_their_own_width() -> void:
	var overlays := _bare_overlays()
	overlays.squad_line_width = 0.03
	overlays.cohesion_line_width = 0.11
	var segments: Array[PackedVector3Array] = [PackedVector3Array([Vector3(0, 1, 0), Vector3(1, 1, 0)])]
	overlays.set_lines(BoardOverlays.Layer.COHESION_EDGE, segments, Color.WHITE)
	var marks: Array[Array] = [[PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)])]]
	overlays.set_marks(BoardOverlays.Layer.TETHERS, marks, Color.WHITE)

	assert_float(overlays.beam_parameter(BoardOverlays.Layer.COHESION_EDGE, &"beam_width")) \
		.override_failure_message("the range's outline is not on its own width").is_equal_approx(0.11, 0.0001)
	assert_float(overlays.beam_parameter(BoardOverlays.Layer.TETHERS, &"beam_width")) \
		.override_failure_message("the tethers moved off their own width").is_equal_approx(0.03, 0.0001)


# --- The aim's source outline (#699) --------------------------------------------------------------

# It lies on the ground like the focus edge, so it must clear every fill it can cross -- the aim's red
# reach above all -- and sit on a plane of its own: two floor strokes on one plane would z-fight.
func test_the_source_outline_lies_above_every_fill_on_a_plane_of_its_own() -> void:
	var overlays := _overlays()
	var lift: float = overlays.marker_lift(BoardOverlays.Layer.SOURCE_EDGE)
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		if BoardOverlays.LAYERS[layer]["kind"] != BoardOverlays.Kind.FILL:
			continue
		assert_float(lift).override_failure_message(
				"the source outline sits under a fill it crosses (%s)" % BoardOverlays.Layer.keys()[layer]
				).is_greater(overlays.marker_lift(layer))
	for floor_line: BoardOverlays.Layer in [BoardOverlays.Layer.ENEMY_FOCUS_EDGE, BoardOverlays.Layer.COHESION_EDGE]:
		assert_bool(absf(lift - overlays.marker_lift(floor_line)) > 0.0001).override_failure_message(
				"the source outline shares %s's plane" % BoardOverlays.Layer.keys()[floor_line]).is_true()


# Its width is its own (the mock's focus-edge width could not be seen), and a moved knob reaches a stroke
# that is already standing.
func test_the_source_outline_takes_its_own_width_and_a_moved_knob_reaches_it() -> void:
	var overlays := _bare_overlays()
	overlays.outline_width = 0.03
	overlays.source_line_width = 0.12
	var segments: Array[PackedVector3Array] = [PackedVector3Array([Vector3(0, 1, 0), Vector3(1, 1, 0)])]
	overlays.set_lines(BoardOverlays.Layer.SOURCE_EDGE, segments, Color.WHITE)
	overlays.set_lines(BoardOverlays.Layer.ENEMY_FOCUS_EDGE, segments, Color.WHITE)

	assert_float(overlays.beam_parameter(BoardOverlays.Layer.SOURCE_EDGE, &"beam_width")) \
		.override_failure_message("the source outline is not on its own width").is_equal_approx(0.12, 0.0001)
	assert_float(overlays.beam_parameter(BoardOverlays.Layer.ENEMY_FOCUS_EDGE, &"beam_width")) \
		.override_failure_message("the focus edge moved off its own width").is_equal_approx(0.03, 0.0001)
	overlays.source_line_width = 0.07
	assert_float(overlays.beam_parameter(BoardOverlays.Layer.SOURCE_EDGE, &"beam_width")) \
		.override_failure_message("the width knob never reached the standing stroke").is_equal_approx(0.07, 0.0001)


# --- The CASING (#1109 round 2) -------------------------------------------------------------------

# Every LINE layer, drawn once with a cone, so each has its ribbon material and (where it draws one) its
# arrowhead built.
func _draw_every_line_layer(overlays: BoardOverlays) -> void:
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1}]
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		if BoardOverlays.LAYERS[layer]["kind"] == BoardOverlays.Kind.LINE:
			overlays.set_marks(layer, marks, Color.WHITE, [], cones)


# THE LAW: a line wears a casing exactly when its table entry DECLARES one. The dev asked for the squad's
# lines, both sides; the sight bead, the reach marks, the focus edge and the arc's bolts share the shader
# and must stay exactly what they were -- which zero width guarantees, and only a zero width.
func test_only_the_layers_that_declare_a_casing_wear_one() -> void:
	var overlays := _bare_overlays()
	_draw_every_line_layer(overlays)
	var cased := 0
	for layer: BoardOverlays.Layer in BoardOverlays.LAYERS:
		if BoardOverlays.LAYERS[layer]["kind"] != BoardOverlays.Kind.LINE:
			continue
		var name: String = BoardOverlays.Layer.keys()[layer]
		var width := float(overlays.beam_parameter(layer, &"casing_width"))
		if BoardOverlays.LAYERS[layer].get("casing", false):
			cased += 1
			assert_float(width).override_failure_message("%s declares a casing and draws none" % name) \
				.is_greater(0.0)
		else:
			assert_float(width).override_failure_message("%s wears a casing it never declared" % name) \
				.is_equal_approx(0.0, 0.00001)
	assert_int(cased).override_failure_message("no layer declares a casing, so the law above checked nothing") \
		.is_greater(0)
	# ...and every squad line is one of them, both sides' and every state's.
	for layer: BoardOverlays.Layer in SQUAD_LINE_LAYERS + [BoardOverlays.Layer.TETHER_SHARDS]:
		assert_bool(BoardOverlays.LAYERS[layer].get("casing", false)).override_failure_message(
				"%s is a squad line without a casing" % BoardOverlays.Layer.keys()[layer]).is_true()


# The WIRE from both knobs to a line that is already standing -- the width on the node, the colour on
# SquadLines2D -- through the re-apply the Game tab calls. A width set and never pushed is #264's slider.
func test_the_casing_follows_its_two_knobs_onto_a_standing_line() -> void:
	var saved := SquadLines2D.CASING_COLOR
	var overlays := _bare_overlays()
	_draw_every_line_layer(overlays)
	var width := overlays.squad_casing_width + 0.017
	var color := Color(0.2, 0.4, 0.6, 0.7)
	# The width is read BEFORE the restyle below, which re-pushes every beam and would hide a setter
	# that never re-applied its own knob.
	overlays.squad_casing_width = width
	var ribbon_width := float(overlays.beam_parameter(BoardOverlays.Layer.TETHERS, &"casing_width"))
	SquadLines2D.CASING_COLOR = color
	overlays.restyle_squad_lines()
	var ribbon_color: Color = overlays.beam_parameter(BoardOverlays.Layer.TETHERS, &"casing_color")
	var hull_color: Color = overlays.hull_material_of(BoardOverlays.Layer.TETHERS) \
		.get_shader_parameter(&"casing_color")
	SquadLines2D.CASING_COLOR = saved

	assert_float(ribbon_width).override_failure_message("the width knob never reached a standing tether") \
		.is_equal_approx(width, 0.0001)
	assert_bool(ribbon_color.is_equal_approx(color)).override_failure_message(
			"the casing colour never reached a standing tether").is_true()
	assert_bool(hull_color.is_equal_approx(color)).override_failure_message(
			"the casing colour never reached a standing arrowhead's outline").is_true()


# Distance from a point INSIDE a cone to its surface -- the nearer of the slanted face and the base cap.
func _depth_inside(point: Vector3, cone: Dictionary) -> float:
	var base: Vector3 = cone["base"]
	var tip: Vector3 = cone["tip"]
	var length := base.distance_to(tip)
	var down := (base - tip) / length
	var half_angle := atan2(float(cone["radius"]), length)
	var along := (point - tip).dot(down)
	var out := (point - tip - down * along).length()
	return minf(along * sin(half_angle) - out * cos(half_angle), length - along)


# The arrowhead's outline is a cone that WRAPS its own by the casing width all round: every point of the
# arrowhead -- the tip, the base ring -- sits exactly that deep inside it, at the same apex angle. Asked
# of the pure builder, so the geometry is checked rather than photographed.
func test_the_casing_cone_wraps_its_cone_by_the_width_all_round() -> void:
	var base := Vector3(3, 1, 0)
	var tip := Vector3(3.6, 1.2, 0.3)
	var radius := 0.07
	var width := 0.025
	var hull := BoardOverlays.casing_cone(base, tip, radius, width)
	var axis := (tip - base).normalized()
	var seed := axis.cross(Vector3.UP).normalized()
	var points: Array[Vector3] = [tip]
	for i in 6:
		points.append(base + seed.rotated(axis, TAU * float(i) / 6.0) * radius)
	for p in points:
		assert_float(_depth_inside(p, hull)).override_failure_message(
				"%s on the arrowhead is not the casing width inside its outline" % p) \
			.is_equal_approx(width, 0.0001)
	var hull_base: Vector3 = hull["base"]
	var hull_tip: Vector3 = hull["tip"]
	assert_float(atan2(float(hull["radius"]), hull_base.distance_to(hull_tip))) \
		.override_failure_message("the outline is not the arrowhead's own shape") \
		.is_equal_approx(atan2(radius, base.distance_to(tip)), 0.0001)
	# ...and no width is the arrowhead it was handed.
	var same := BoardOverlays.casing_cone(base, tip, radius, 0.0)
	assert_bool((same["base"] as Vector3).is_equal_approx(base) and (same["tip"] as Vector3).is_equal_approx(tip)
			and is_equal_approx(float(same["radius"]), radius)).is_true()


# The outline DRAWS with a cased layer's arrowhead, UNDER it, and carries each cone's own fade; an uncased
# layer's arrowhead builds none, and a zero width takes it away.
func test_a_cased_arrowhead_draws_its_outline_beneath_it_and_an_uncased_one_none() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1,
		"tint": Color(1, 1, 1, 0.4)}]
	overlays.set_marks(BoardOverlays.Layer.TETHERS, marks, Color.WHITE, [], cones)
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE, [], cones)

	var hull := overlays.hull_vertices_of(BoardOverlays.Layer.TETHERS)
	assert_int(hull.size()).override_failure_message("a cased arrowhead drew no outline").is_greater(0)
	for vertex: Dictionary in hull:
		assert_float((vertex["color"] as Color).a).override_failure_message(
				"the outline did not take its cone's own fade").is_equal_approx(0.4, 1.5 / 255.0)
	assert_int(overlays.hull_material_of(BoardOverlays.Layer.TETHERS).render_priority) \
		.override_failure_message("the outline sorts level with its arrowhead, so its far side can land on top") \
		.is_less(overlays.cone_material_of(BoardOverlays.Layer.TETHERS).render_priority)
	assert_object(overlays.hull_material_of(BoardOverlays.Layer.REACH_LINES)) \
		.override_failure_message("the reach mark's arrowhead grew an outline it never declared").is_null()

	overlays.squad_casing_width = 0.0
	assert_array(overlays.hull_vertices_of(BoardOverlays.Layer.TETHERS)).override_failure_message(
			"a zero casing width left the arrowhead's outline standing").is_empty()


# The PLUCK reaches the strained tethers and no other line (#1070): a refused click shakes the tether
# it would break, and the solid tethers beside it hold still. That is the whole reason STRAIN is a
# layer of its own -- a layer is one material, and the shake is a uniform.
func test_the_pluck_reaches_only_the_strained_tethers() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)])]]
	overlays.set_marks(BoardOverlays.Layer.TETHERS, marks, Color.WHITE)
	overlays.set_marks(BoardOverlays.Layer.TETHER_STRAIN, marks, Color.WHITE)

	overlays.set_tether_shake(0.25)

	assert_float(overlays.beam_parameter(BoardOverlays.Layer.TETHER_STRAIN, &"shake")) \
		.override_failure_message("the pluck never reached the strained tether").is_equal_approx(0.25, 0.0001)
	var still: Variant = overlays.beam_parameter(BoardOverlays.Layer.TETHERS, &"shake")
	assert_float(0.0 if still == null else float(still)).override_failure_message(
			"a tether the move does not break shook too").is_equal_approx(0.0, 0.0001)


# --- Membership moments (#367) --------------------------------------------------------------------

# Every strip vertex of one mark, off the layer's one pooled mesh: its colour and its dash measure.
func _strip_vertices(overlays: BoardOverlays, layer: BoardOverlays.Layer, surface: int) -> Dictionary:
	var arrays := (_one_marker(overlays, layer).mesh as ImmediateMesh).surface_get_arrays(surface)
	return {"colors": arrays[Mesh.ARRAY_COLOR], "uv2": arrays[Mesh.ARRAY_TEX_UV2]}


# Several moments play at once, at different colours and ages, on ONE material -- so a mark's tint rides
# its own vertices and reaches no other mark's.
func test_a_marks_tint_reaches_its_own_vertices_and_no_other_marks() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [
		[PackedVector3Array([Vector3(0, 1, 0), Vector3(2, 1, 0)])],
		[PackedVector3Array([Vector3(0, 1, 1), Vector3(2, 1, 1)])],
	]
	var tints: Array[Color] = [Color(1, 0.5, 0, 0.9), Color(0.2, 0.4, 1, 0.3)]
	overlays.set_marks(BoardOverlays.Layer.TETHER_MOMENT, marks, Color.WHITE, [], [], tints)
	for m in 2:
		var colors: PackedColorArray = _strip_vertices(overlays, BoardOverlays.Layer.TETHER_MOMENT, m)["colors"]
		assert_int(colors.size()).override_failure_message("mark %d drew no vertices" % m).is_greater(0)
		for color in colors:
			assert_bool(_same_colour(color, tints[m])).override_failure_message(
					"mark %d wore %s, not its own tint %s" % [m, color, tints[m]]).is_true()


# A vertex colour is stored at EIGHT BITS a channel (measured: 0.5 reads back 0.498), so two colours
# are the same one when every channel agrees to within a step.
func _same_colour(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= 1.5 / 255.0 and absf(a.g - b.g) <= 1.5 / 255.0 \
			and absf(a.b - b.b) <= 1.5 / 255.0 and absf(a.a - b.a) <= 1.5 / 255.0


# A part-drawn tether keeps its dashes where the whole one's would be: `starts` is where along its line
# a mark BEGINS, and the dash measure counts on from there rather than from zero.
func test_a_marks_start_offsets_its_dash_measure() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[PackedVector3Array([Vector3(1.5, 1, 0), Vector3(3, 1, 0)])]]
	overlays.set_marks(BoardOverlays.Layer.TETHER_MOMENT, marks, Color.WHITE, [], [], [],
			PackedFloat32Array([1.5]))
	var uv2: PackedVector2Array = _strip_vertices(overlays, BoardOverlays.Layer.TETHER_MOMENT, 0)["uv2"]
	assert_float(uv2[0].x).override_failure_message("the mark's measure restarted at zero") \
		.is_equal_approx(1.5, 0.0001)
	assert_float(uv2[uv2.size() - 1].x).is_equal_approx(3.0, 0.0001)


# A cone's tint multiplies INTO its baked facet shade, so a moment's arrowhead fades and colours with
# its shaft while its facets still read as a volume.
func test_a_cone_tint_multiplies_into_the_facet_shade() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var tint := Color(1.0, 0.5, 0.25, 0.4)
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1}]
	overlays.set_marks(BoardOverlays.Layer.TETHER_MOMENT, marks, Color.WHITE, [], cones)
	var plain := overlays.cone_vertices_of(BoardOverlays.Layer.TETHER_MOMENT)
	cones[0]["tint"] = tint
	overlays.set_marks(BoardOverlays.Layer.TETHER_MOMENT, marks, Color.WHITE, [], cones)
	var tinted := overlays.cone_vertices_of(BoardOverlays.Layer.TETHER_MOMENT)
	assert_int(tinted.size()).is_equal(plain.size())
	assert_int(plain.size()).override_failure_message("no cone was emitted").is_greater(0)
	for i in plain.size():
		var shade: float = plain[i]["shade"]
		var want := Color(shade * tint.r, shade * tint.g, shade * tint.b, tint.a)
		assert_bool(_same_colour(tinted[i]["color"], want)).override_failure_message(
				"vertex %d is %s, not its shade %.3f times the tint" % [i, tinted[i]["color"], shade]).is_true()


# WHITE CHANGES NOTHING, and that is what keeps every standing tether, reach mark and sight bead
# exactly as it was: none of them passes a tint, and the defaults must be the untinted build.
func test_a_white_tint_and_no_tint_build_the_same_mesh() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1}]
	overlays.set_marks(BoardOverlays.Layer.TETHERS, marks, Color.WHITE, [], cones)
	var bare_strip := _strip_vertices(overlays, BoardOverlays.Layer.TETHERS, 0)
	var bare_cone := overlays.cone_vertices_of(BoardOverlays.Layer.TETHERS)
	var white: Array[Color] = [Color.WHITE]
	cones[0]["tint"] = Color.WHITE
	overlays.set_marks(BoardOverlays.Layer.TETHERS, marks, Color.WHITE, [], cones, white,
			PackedFloat32Array([0.0]))
	assert_that(_strip_vertices(overlays, BoardOverlays.Layer.TETHERS, 0)).is_equal(bare_strip)
	assert_that(overlays.cone_vertices_of(BoardOverlays.Layer.TETHERS)).is_equal(bare_cone)


func test_the_moment_layer_draws_the_see_through_cone() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1}]
	overlays.set_marks(BoardOverlays.Layer.TETHER_MOMENT, marks, Color.WHITE, [], cones)
	assert_str(overlays.cone_material_of(BoardOverlays.Layer.TETHER_MOMENT).shader.resource_path) \
		.override_failure_message("a moment's arrowhead is on the solid cone, so it cannot fade") \
		.is_equal(BoardOverlays.REACH_CONE_ALPHA_SHADER_PATH)


# --- The SOLID cone (#1069) ---------------------------------------------------------------------

# THE DEV'S REPORT WAS "a see through triangle", and the cause was structural rather than tuned:
# sight_beam.gdshader's falloff reaches ZERO alpha at both rims by construction, so no width or
# intensity could make a ribbon read as a volume. The fix is geometry on a DIFFERENT shader, and
# this is the case that refuses a tidy-up putting the cone back on the beam's material -- which
# would compile, draw, and be translucent again.
func test_the_cone_is_solid_geometry_on_its_own_shader_not_a_ribbon() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1}]
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE, [], cones)

	assert_array(overlays.cone_vertices_of(BoardOverlays.Layer.REACH_LINES)).override_failure_message(
			"the cone was never emitted as geometry").is_not_empty()
	assert_that(overlays.cone_parameter(BoardOverlays.Layer.REACH_LINES, &"cone_intensity")) \
		.override_failure_message("the cone is not on its own shader -- it has no cone_intensity, so it is "
				+ "still the beam's translucent material").is_not_null()
	# ...and the SHAFT stops where the cone starts, rather than a tapering ribbon surviving inside
	# the solid. One stroke of the two-stroke mark reaches the strip builder.
	var mesh := _one_marker(overlays, BoardOverlays.Layer.REACH_LINES).mesh as ImmediateMesh
	assert_int(mesh.get_surface_count()).override_failure_message(
			"the cone's own stroke was still drawn as a ribbon underneath the solid").is_equal(1)


# A TETHER's arrowhead fades with its colour (dev, 2026-09-22: he lowered the ghost tether's alpha and
# the shaft faded while the arrow did not). The three tether layers draw the SEE-THROUGH cone, at their
# own sort because it blends like the ribbons beside it; the reach mark's stays the SOLID one, which
# was #1069's ruling for an intent -- so the fix is per layer, not a new look for every cone.
func test_a_tethers_arrowhead_is_see_through_and_the_reach_marks_stays_solid() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1}]
	var tethers: Array[BoardOverlays.Layer] = [BoardOverlays.Layer.TETHERS,
		BoardOverlays.Layer.TETHER_GHOST, BoardOverlays.Layer.TETHER_STRAIN]
	for layer: BoardOverlays.Layer in tethers + [BoardOverlays.Layer.REACH_LINES]:
		overlays.set_marks(layer, marks, Color(1, 1, 1, 0.3), [], cones)

	for layer: BoardOverlays.Layer in tethers:
		var name: String = BoardOverlays.Layer.keys()[layer]
		var material := overlays.cone_material_of(layer)
		assert_str(material.shader.resource_path).override_failure_message(
				"%s's arrowhead is on the solid cone, which reads no alpha" % name) \
			.is_equal(BoardOverlays.REACH_CONE_ALPHA_SHADER_PATH)
		assert_int(material.render_priority).override_failure_message(
				"%s's see-through arrowhead is not at its layer's sort" % name) \
			.is_equal(BoardOverlays.LAYERS[layer]["sort"])
		assert_float((material.get_shader_parameter(&"beam_color") as Color).a).override_failure_message(
				"%s's arrowhead never received its colour's alpha" % name).is_equal_approx(0.3, 0.001)
		assert_that(material.get_shader_parameter(&"bead_length")).override_failure_message(
				"%s's arrowhead was handed the reach mark's bead" % name).is_null()
	assert_str(overlays.cone_material_of(BoardOverlays.Layer.REACH_LINES).shader.resource_path) \
		.override_failure_message("the reach mark's cone went see-through too") \
		.is_equal(BoardOverlays.REACH_CONE_SHADER_PATH)


# EVERY TRIANGLE FACES OUT. The see-through cone culls back faces, which is what keeps it one layer
# of blend per pixel -- and Godot's front face is (v0-v2)x(v0-v1) (#876), the opposite turn to the
# outward normal the facets were first emitted by. So the cone was wound inside out, invisibly while
# every cone culled nothing; a windowed render probe measured the outside as a BACK face before the
# swap and a front face after. This pins the geometry the probe measured, side faces and cap alike.
func test_every_cone_triangle_faces_out_by_godots_winding() -> void:
	var overlays := _bare_overlays()
	var base := Vector3(3, 1, 0)
	var tip := Vector3(3.6, 1.2, 0.3)
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), base]),
		PackedVector3Array([base, tip]),
	]]
	var cones: Array[Dictionary] = [{"base": base, "tip": tip, "radius": 0.15}]
	overlays.set_marks(BoardOverlays.Layer.TETHERS, marks, Color.WHITE, [], cones)

	var vertices := overlays.cone_vertices_of(BoardOverlays.Layer.TETHERS)
	assert_int(vertices.size()).override_failure_message("no cone was emitted").is_greater(0)
	assert_int(vertices.size() % 3).is_equal(0)
	# A cone's centroid sits a quarter of the way up from its base: inside the solid, so every face
	# whose front points away from it faces out.
	var inside := base.lerp(tip, 0.25)
	var inward := 0
	for t in vertices.size() / 3:
		var v0: Vector3 = vertices[t * 3]["point"]
		var v1: Vector3 = vertices[t * 3 + 1]["point"]
		var v2: Vector3 = vertices[t * 3 + 2]["point"]
		var front := (v0 - v2).cross(v0 - v1)
		if front.dot((v0 + v1 + v2) / 3.0 - inside) <= 0.0:
			inward += 1
	assert_int(inward).override_failure_message(
			"%d of %d cone triangles face INTO the cone by Godot's winding, so the see-through cone "
			% [inward, vertices.size() / 3] + "culls its outside and draws its inside").is_equal(0)


# Every facet carries a BAKED shade, which is the only way a face can differ from its neighbour on
# an unshaded material -- and unshaded is this file's own standing law for board markup. A cone
# whose facets all read the same value is a flat silhouette, which is what the ribbon already was.
func test_the_cones_facets_carry_their_own_baked_shade() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.6, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.6, 1, 0), "radius": 0.15}]
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE, [], cones)

	var shades := {}
	for vertex: Dictionary in overlays.cone_vertices_of(BoardOverlays.Layer.REACH_LINES):
		shades[snappedf(float(vertex["shade"]), 0.001)] = true
	assert_int(shades.size()).override_failure_message(
			"every facet came back at one shade -- the cone is a silhouette, not a volume") \
		.is_greater(1)


# The bead runs off the shaft and THROUGH the cone as one sweep, which is what the two halves
# sharing a world measure buys. Measured at the tip: it has to continue the arc's count, not
# restart at zero the way a second mark's would.
func test_the_bead_measure_continues_from_the_shaft_into_the_cone() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(4, 1, 0)]),
		PackedVector3Array([Vector3(4, 1, 0), Vector3(4.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(4, 1, 0), "tip": Vector3(4.5, 1, 0), "radius": 0.1}]
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE, [], cones)

	var furthest := 0.0
	for vertex: Dictionary in overlays.cone_vertices_of(BoardOverlays.Layer.REACH_LINES):
		furthest = maxf(furthest, float(vertex["dist"]))
	assert_float(furthest).override_failure_message(
			"the cone restarted the bead's measure instead of continuing the shaft's") \
		.is_greater(4.0)


# A knob that bakes into the MESH has to rebuild it, where one that is a material uniform only has
# to be re-pushed. Both shapes exist on this node and only one of them is obvious, so the facet
# count is pinned as the case that would otherwise ship as #264's born-dead slider.
func test_turning_the_facet_count_rebuilds_a_standing_cone() -> void:
	var overlays := _bare_overlays()
	var marks: Array[Array] = [[
		PackedVector3Array([Vector3(0, 1, 0), Vector3(3, 1, 0)]),
		PackedVector3Array([Vector3(3, 1, 0), Vector3(3.5, 1, 0)]),
	]]
	var cones: Array[Dictionary] = [{"base": Vector3(3, 1, 0), "tip": Vector3(3.5, 1, 0), "radius": 0.1}]
	overlays.cone_facets = 8
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks, Color.WHITE, [], cones)
	var coarse := overlays.cone_vertices_of(BoardOverlays.Layer.REACH_LINES).size()

	overlays.cone_facets = 24
	assert_int(overlays.cone_vertices_of(BoardOverlays.Layer.REACH_LINES).size()) \
		.override_failure_message("turning the facet count left the standing cone at its old shape") \
		.is_greater(coarse)


# --- The movement range draws as GRIDLINES (#1069, generated since #1074) -----------------------

# The dev, on 3D FE: "the player movement tiles don't actually flood fill, only the gridlines of the
# tiles get the color highlights." It is still a Kind.FILL -- different ART, not a new render kind --
# which is what keeps the sort, the lift, the ramp tilt and the corner fold applying to it.
#
# Asserted as a DIFFERENCE between the three range layers rather than against a filename: what
# would break this is somebody giving them one texture again, and the filename is a value the dev
# may change.
func test_your_movement_range_draws_different_art_from_the_two_washes_under_it() -> void:
	var overlays := _bare_overlays()
	var cells: Array[Vector3i] = [Vector3i(0, 0, 0)]
	for layer: BoardOverlays.Layer in [BoardOverlays.Layer.MOVE, BoardOverlays.Layer.REACH,
			BoardOverlays.Layer.THREAT]:
		overlays.set_cells(layer, cells)

	var move_art := _albedo_of(overlays, BoardOverlays.Layer.MOVE)
	var reach_art := _albedo_of(overlays, BoardOverlays.Layer.REACH)
	var threat_art := _albedo_of(overlays, BoardOverlays.Layer.THREAT)
	assert_object(move_art).override_failure_message(
			"the movement range has no art at all, so it cannot be drawing gridlines").is_not_null()
	assert_bool(move_art == reach_art).override_failure_message(
			"your movement range is drawing the same wash as your reach -- the centres are back") \
		.is_false()
	assert_bool(reach_art == threat_art).override_failure_message(
			"the two washes stopped sharing one texture, which is a second file to keep in step") \
		.is_true()


# ...and the DEFAULT is untouched: a layer not marked `"grid"` goes on wearing the fill. Without this
# the key could be read backwards -- grid by default, wash by exception -- and every other markup
# layer in the game would quietly hollow out.
func test_a_layer_not_marked_grid_still_draws_the_fill() -> void:
	var overlays := _bare_overlays()
	var cells: Array[Vector3i] = [Vector3i(0, 0, 0)]
	overlays.set_cells(BoardOverlays.Layer.ZONE_CAPTURE, cells)
	assert_object(_albedo_of(overlays, BoardOverlays.Layer.ZONE_CAPTURE)).override_failure_message(
			"a layer with no grid key came up with the wrong art").is_same(overlays.fill_texture)


# ...and the OUT-OF-RANGE tiles wear the move range's own lattice (#1070): the grid switched off,
# which is what "you could walk here, not now" is. It was a mauve wash in the enemy purple's family.
func test_the_out_of_range_tiles_draw_the_move_ranges_grid() -> void:
	var overlays := _bare_overlays()
	var cells: Array[Vector3i] = [Vector3i(0, 0, 0)]
	overlays.set_cells(BoardOverlays.Layer.MOVE, cells)
	overlays.set_cells(BoardOverlays.Layer.INVALID_MOVE, cells)
	assert_object(_albedo_of(overlays, BoardOverlays.Layer.INVALID_MOVE)).override_failure_message(
			"the out-of-range tiles are not drawn with the move range's grid") \
		.is_same(_albedo_of(overlays, BoardOverlays.Layer.MOVE))


# --- The grid reaches the tile's EDGE, with a faint square inside (#1074) ------------------------

# The dev's second look: "that space between tiles should be highlighted too, so the range doesn't
# look as disconnected" -- the #1069 art softened its outermost ring, so two neighbours put a dim seam
# between two bright bands. So at an inset of 0 the line must reach the LAST texel on every side at
# full strength, where it meets the neighbour's. The four values are set here rather than read, so
# this is the rule and not the dev's tuning.
func test_at_no_inset_the_grid_line_runs_to_the_tiles_edge_on_every_side() -> void:
	_grid(0.0, 2.0, 0.0, 0.3)
	var img := MoveGrid.image(MoveGrid.ART_TEXELS)
	var last := MoveGrid.ART_TEXELS - 1
	var mid := MoveGrid.ART_TEXELS / 2
	for texel: Vector2i in [Vector2i(0, mid), Vector2i(last, mid), Vector2i(mid, 0), Vector2i(mid, last)]:
		assert_float(img.get_pixelv(texel).a).override_failure_message(
				"the edge texel at %s is not full line -- the seam between tiles is back" % texel) \
			.is_equal_approx(1.0, 0.01)
	assert_float(img.get_pixel(mid, mid).a).override_failure_message(
			"the centre of the tile is not the inner square's strength") \
		.is_equal_approx(0.3, 0.01)


# ...and each knob MOVES something, in the place its name says. An inset clears the edge, a gap
# clears the ring inside the line, and a line-width of zero draws no line at all.
func test_each_grid_value_moves_the_part_it_names() -> void:
	_grid(3.0, 2.0, 2.0, 0.3)
	var img := MoveGrid.image(MoveGrid.ART_TEXELS)
	var mid := MoveGrid.ART_TEXELS / 2
	assert_float(img.get_pixel(0, mid).a).override_failure_message(
			"an inset left the tile's edge drawn").is_equal_approx(0.0, 0.01)
	assert_float(img.get_pixel(3, mid).a).override_failure_message(
			"the line did not start where the inset ends").is_equal_approx(1.0, 0.01)
	assert_float(img.get_pixel(5, mid).a).override_failure_message(
			"the gap between the line and the inner square is drawn").is_equal_approx(0.0, 0.01)
	assert_float(img.get_pixel(7, mid).a).override_failure_message(
			"the inner square does not start after the gap").is_equal_approx(0.3, 0.01)
	_grid(0.0, 0.0, 0.0, 0.3)
	assert_float(MoveGrid.image(MoveGrid.ART_TEXELS).get_pixel(0, mid).a).override_failure_message(
			"a zero-width line still drew a line").is_equal_approx(0.3, 0.01)


# The flat view cuts a tile at HALF the texels, and a one-pixel line must not vanish there. A texel
# judged by its centre would miss a band that narrow entirely -- which is the width the dev picked.
func test_a_one_pixel_line_survives_the_flat_views_half_size_tile() -> void:
	_grid(0.0, 1.0, 0.0, 0.3)
	var half := MoveGrid.ART_TEXELS / 2
	var img := MoveGrid.image(half)
	assert_float(img.get_pixel(0, half / 2).a).override_failure_message(
			"a one-pixel line vanished at the flat view's tile size").is_equal_approx(1.0, 0.01)
	assert_float(img.get_pixel(1, half / 2).a).override_failure_message(
			"the flat view's line is thicker than one of its texels").is_equal_approx(0.3, 0.01)


# A turned knob reaches the range ALREADY STANDING, the born-dead-slider rule -- every marker in it,
# and a marker the pool grows afterwards too.
func test_restyling_the_grid_repaints_every_standing_move_marker() -> void:
	_grid(0.0, 2.0, 0.0, 0.3)
	var overlays := _bare_overlays()
	var cells: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0)]
	overlays.set_cells(BoardOverlays.Layer.MOVE, cells)
	var mid := MoveGrid.ART_TEXELS / 2
	assert_float(_albedo_of(overlays, BoardOverlays.Layer.MOVE).get_image().get_pixel(mid, mid).a) \
		.is_equal_approx(0.3, 0.01)   # precondition, not the claim

	_grid(0.0, 2.0, 0.0, 0.8)
	overlays.restyle_grid()
	for node: Node3D in overlays._markers[BoardOverlays.Layer.MOVE]:
		var art := ((node as MeshInstance3D).material_override as StandardMaterial3D).albedo_texture
		assert_float(art.get_image().get_pixel(mid, mid).a).override_failure_message(
				"a standing move marker still shows the old inner fill after the knob moved") \
			.is_equal_approx(0.8, 0.01)
	var grown: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(2, 0, 0)]
	overlays.set_cells(BoardOverlays.Layer.MOVE, grown)
	var newest := (overlays._markers[BoardOverlays.Layer.MOVE][2] as MeshInstance3D)
	assert_float((newest.material_override as StandardMaterial3D).albedo_texture.get_image() \
			.get_pixel(mid, mid).a).override_failure_message(
			"a marker built after the restyle came up with the old grid").is_equal_approx(0.8, 0.01)


# --- A payload's tile is an INSET (#1058 D2b) --------------------------------------------------

# The rule, at a share this case sets rather than the dev's tuned one: a clear margin of that share of
# the tile on every side, solid inside it. Asked at the diorama's 32 texels and the flat view's 16.
func test_the_inset_square_is_solid_inside_a_clear_margin() -> void:
	InsetSquare.PAYLOAD_INSET = 0.25
	for size: int in [MoveGrid.ART_TEXELS, MoveGrid.ART_TEXELS / 2]:
		var img := InsetSquare.image(size)
		var margin := size / 4
		var mid := size / 2
		for texel: Vector2i in [Vector2i(margin - 1, mid), Vector2i(size - margin, mid),
				Vector2i(mid, margin - 1), Vector2i(mid, size - margin)]:
			assert_float(img.get_pixelv(texel).a).override_failure_message(
					"texel %s is drawn inside the %d-texel tile's margin" % [texel, size]).is_equal(0.0)
		for texel: Vector2i in [Vector2i(margin, mid), Vector2i(size - margin - 1, mid), Vector2i(mid, mid)]:
			assert_float(img.get_pixelv(texel).a).override_failure_message(
					"texel %s is not part of the %d-texel tile's square" % [texel, size]).is_equal(1.0)


# The payload layer wears that square, not the aim's full wash -- the whole difference between a tile
# the aim strikes and one only what it drops reaches.
func test_the_payload_layer_draws_the_inset_and_not_the_aims_wash() -> void:
	var overlays := _bare_overlays()
	var cells: Array[Vector3i] = [Vector3i(0, 0, 0)]
	overlays.set_cells(BoardOverlays.Layer.AIM, cells)
	overlays.set_cells(BoardOverlays.Layer.PAYLOAD, cells)
	assert_object(_albedo_of(overlays, BoardOverlays.Layer.PAYLOAD)).override_failure_message(
			"the payload layer is not drawn with the inset square").is_same(overlays.inset_texture())
	assert_object(_albedo_of(overlays, BoardOverlays.Layer.AIM)).is_same(overlays.fill_texture)


func test_restyling_the_inset_repaints_every_standing_payload_marker() -> void:
	var overlays := _bare_overlays()
	var cells: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0)]
	overlays.set_cells(BoardOverlays.Layer.PAYLOAD, cells)
	var before := overlays.inset_texture()

	InsetSquare.PAYLOAD_INSET = 0.1
	overlays.restyle_inset()
	assert_object(overlays.inset_texture()).is_not_same(before)
	for node: Node3D in overlays._markers[BoardOverlays.Layer.PAYLOAD]:
		var art := ((node as MeshInstance3D).material_override as StandardMaterial3D).albedo_texture
		assert_object(art).override_failure_message(
				"a standing payload marker still wears the old square").is_same(overlays.inset_texture())


func _grid(inset: float, width: float, gap: float, fill: float) -> void:
	MoveGrid.GRID_LINE_INSET = inset
	MoveGrid.GRID_LINE_WIDTH = width
	MoveGrid.GRID_FILL_GAP = gap
	MoveGrid.GRID_FILL_ALPHA = fill


func _albedo_of(overlays: BoardOverlays, layer: BoardOverlays.Layer) -> Texture2D:
	var marker := _one_marker(overlays, layer) as MeshInstance3D
	var material := marker.material_override as StandardMaterial3D
	return null if material == null else material.albedo_texture


# --- Path arrow styles (#227) -------------------------------------------------------------------

# One arrow per kind of ground -- flat, a ramp, a corner cell -- as OverlayMirror hands them over.
func _arrow_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var shapes: Array[Vector4i] = [Vector4i.ZERO,
		Terrain.corners_of_ramp(0, Terrain.RampRise.EAST), Terrain.corners_of_ramp(0, Terrain.RampRise.SOUTH),
		Terrain.corners_of_form(0, Terrain.CORNER_NE), Terrain.corners_of_form(0, Terrain.CORNER_SW)]
	for i in shapes.size():
		var surface := BoardSpace.lie_on(Vector3i(i * 2, 0, 0), shapes[i])
		entries.append({"pos": surface.origin, "texture": GridUtils.ERROR_ICON, "modulate": Color.WHITE,
			"basis": surface.basis, "corners": shapes[i]})
	return entries


# A camera this suite turns, looking down at the board from `yaw` degrees round it.
func _camera_at(yaw: float) -> Camera3D:
	var camera: Camera3D = auto_free(Camera3D.new())
	add_child(camera)
	camera.make_current()
	camera.rotation_degrees = Vector3(-45.0, yaw, 0.0)
	return camera


func _placements(overlays: BoardOverlays, layer: BoardOverlays.Layer) -> Array[Transform3D]:
	var placed: Array[Transform3D] = []
	for quad: MeshInstance3D in overlays._pool_for(layer):
		placed.append(quad.transform)
	return placed


func test_switching_the_arrow_style_and_back_leaves_every_arrow_where_it_was() -> void:
	_camera_at(30.0)
	var overlays := _bare_overlays()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, _arrow_entries())
	overlays.set_markers(BoardOverlays.Layer.KNOCKBACK, _arrow_entries())
	var flat := _placements(overlays, BoardOverlays.Layer.PATH_ARROWS)
	assert_array(flat).is_equal(_placements(overlays, BoardOverlays.Layer.KNOCKBACK))   # one recipe, unstyled
	for style: BoardOverlays.PathArrowStyle in [BoardOverlays.PathArrowStyle.RAISED,
			BoardOverlays.PathArrowStyle.LEANING]:
		overlays.path_arrow_style = style
		var styled := _placements(overlays, BoardOverlays.Layer.PATH_ARROWS)
		for i in flat.size():
			assert_bool(styled[i] == flat[i]).override_failure_message(
					"arrow %d did not move for style %d" % [i, style]).is_false()
		assert_array(_placements(overlays, BoardOverlays.Layer.KNOCKBACK)).override_failure_message(
				"the shove trail moved with the path arrows' style").is_equal(flat)
		overlays.path_arrow_style = BoardOverlays.PathArrowStyle.FLAT
		assert_array(_placements(overlays, BoardOverlays.Layer.PATH_ARROWS)).override_failure_message(
				"back on Flat, an arrow is not exactly where it started").is_equal(flat)


func test_a_raised_arrow_is_the_flat_one_straight_up_by_the_height() -> void:
	var overlays := _bare_overlays()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, _arrow_entries())
	var flat := _placements(overlays, BoardOverlays.Layer.PATH_ARROWS)
	overlays.path_arrow_style = BoardOverlays.PathArrowStyle.RAISED
	var raised := _placements(overlays, BoardOverlays.Layer.PATH_ARROWS)
	for i in flat.size():
		assert_that(raised[i].basis).is_equal(flat[i].basis)
		assert_vector(raised[i].origin).is_equal_approx(
				flat[i].origin + Vector3.UP * overlays.path_arrow_height, Vector3.ONE * 0.0001)


# Every corner of a leaning arrow stays at or above the ground under it, whatever the ground's shape
# and wherever the camera stands. Compared with the flat arrow's own clearance, so no lift is pinned.
func test_a_leaning_arrow_faces_the_camera_and_never_dips_into_its_tile() -> void:
	var camera := _camera_at(0.0)
	var overlays := _bare_overlays()
	var entries := _arrow_entries()
	overlays.set_markers(BoardOverlays.Layer.PATH_ARROWS, entries)
	var flat := _placements(overlays, BoardOverlays.Layer.PATH_ARROWS)
	overlays.path_arrow_style = BoardOverlays.PathArrowStyle.LEANING
	for yaw: float in [0.0, 40.0, 90.0, 135.0, 200.0, 290.0]:
		camera.rotation_degrees.y = yaw
		overlays.poll_path_arrows()   # what the mirror asks each frame
		var toward := camera.global_basis.z
		for i in entries.size():
			var quad: MeshInstance3D = overlays._pool_for(BoardOverlays.Layer.PATH_ARROWS)[i]
			var where := "arrow %d, camera at %d" % [i, yaw]
			# A ramp may face the camera already, and tipping it further would turn it past.
			var gained := quad.basis.y.normalized().dot(toward) - flat[i].basis.y.normalized().dot(toward)
			assert_float(gained).override_failure_message("%s: it tipped away from the camera" % where) \
					.is_greater_equal(-0.0001)
			if i == 0:
				assert_float(gained).override_failure_message("%s: it did not tip" % where).is_greater(0.0)
			var corners: Vector4i = entries[i]["corners"]
			var pos: Vector3 = entries[i]["pos"]
			var lift := flat[i].origin.y - pos.y
			for vertex: Vector3 in quad.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var at := quad.transform * vertex
				var u := clampf(at.x - pos.x + 0.5, 0.0, 1.0)
				var v := clampf(at.z - pos.z + 0.5, 0.0, 1.0)
				var ground := pos.y + (Terrain.height_at_uv(corners, u, v)
						- Terrain.height_at_uv(corners, 0.5, 0.5)) * BoardSpace.ROW_HEIGHT
				assert_float(at.y).override_failure_message("%s: a corner dips into the ground" % where) \
						.is_greater_equal(ground + lift - 0.0001)
