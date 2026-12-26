# GasMirror (#508): the store reaching the 3D drawing, on the real Battle3D host. The
# volume's compute passes cannot run headless (no RenderingDevice), so what is asserted here is what
# the mirror HANDS them -- the snapshot, the board textures, the region boxes -- plus the two parts it
# draws itself, the fog floor's mesh and the puffs' instances. Whether any of it LOOKS right is the
# dev's to judge in play; see the PR's How to check this.
#
# Every case paints through the store (GasField.set_level), never pokes the mirror, and waits for
# its poll -- a mirror that only works when a test calls it goes red here.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const PROLOG := "res://Scenarios/missions/Prolog.tres"
const H := preload("res://tests/support/squad_fixtures.gd")
# Where a gas's drift sits among the floats GasMirror._pack_looks writes per look (gas_volume.glsl's `wind`).
const GAS_WIND_SLOT := 20

var _board := SharedBoard.new(SCENE_PATH)
var _scene: Node3D
var _game: Node2D
var _gas: GasMirror
# The sprite density as the board set it: a STATIC, so a case that moves it moves it for the process.
var _density := 0.0


func before() -> void:
	await _board.open(self)


func before_test() -> void:
	await _board.reset(self)
	_scene = _board.scene
	_game = _board.game
	_gas = _scene.get_node("GasMirror") as GasMirror
	_density = UnitSprite3D.texels_per_unit


func after_test() -> void:
	UnitSprite3D.texels_per_unit = _density
	Input.action_release(GasMirror.FLOOR_ACTION)
	BoardSpace.clear_staging()
	await _board.check(self)


func after() -> void:
	_board.close()


func _settle() -> void:
	await await_idle_frame()
	await await_idle_frame()


func _field() -> GasField:
	return _game.gas_field


# A cell with ground on all eight sides, so its neighbours are free to hold gas or not.
func _inland_cell() -> Vector2i:
	for cell: Vector2i in _game.grid.get_used_cells():
		var ringed := true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if not GridUtils.has_ground(_game.grid, cell + Vector2i(dx, dy)):
					ringed = false
		if ringed:
			return cell
	return GridUtils.NO_CELL


func _loaded_cell() -> Vector2i:
	_scene.load_mission(PROLOG)
	await _settle()
	var cell := _inland_cell()
	assert_bool(cell != GridUtils.NO_CELL).override_failure_message(
		"no cell here is ringed by ground, so no case can paint around one").is_true()
	return cell


func _mix(index: int) -> void:
	Experiments.set_choice(Experiments.Flag.GAS_STYLE, index)
	await _settle()


# The real action, pressed the way the key presses it, so the mirror's own Input read is what answers.
func _hold_floor(held: bool) -> void:
	if held:
		Input.action_press(GasMirror.FLOOR_ACTION)
	else:
		Input.action_release(GasMirror.FLOOR_ACTION)
	await _settle()


# A kind whose look carries this extra, or the case has nothing to ask about.
func _kind_with(extra: GasLook.Extra) -> Gas.Kind:
	for kind: Gas.Kind in Gas.Kind.values():
		if GasLook.for_kind(kind).extra == extra:
			return kind
	assert_bool(false).override_failure_message(
		"no gas look carries extra %s, so this case asks about nothing" % GasLook.Extra.keys()[extra]).is_true()
	return Gas.Kind.STEAM


# Where the puff instances of one role stand. Read off the mirror's own record of what it handed the
# MultiMesh: the dummy renderer a headless run uses keeps no instance data, so every transform and
# custom datum read back off the MultiMesh is zero.
func _instances_of(role: int) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for entry: Array in _gas.puff_entries():
		if int(entry[2]) == role:
			found.append(entry[0])
	return found


func test_the_camera_carries_the_volume_effect() -> void:
	var camera := _scene.get_node("CameraRig/Pitch/Camera") as Camera3D
	assert_object(camera.compositor).is_not_null()
	assert_bool(camera.compositor.compositor_effects.has(_gas.volume_effect())).override_failure_message(
		"the gas mirror's effect is not on the Battle3D camera, so the volume is never drawn").is_true()


func test_an_empty_board_hands_the_volume_nothing() -> void:
	await _loaded_cell()
	assert_object(_gas.volume_effect().current()).is_null()
	assert_bool(_gas.floor_node().visible or _gas.puff_node().visible).is_false()


func test_every_mix_draws_the_volume_and_the_puffs_and_no_floor() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.STEAM, Gas.MAX_LEVEL)
	for index in GasMirror.MIXES.size():
		await _mix(index)
		assert_object(_gas.volume_effect().current()).override_failure_message(
			"mix %d hands the volume nothing" % index).is_not_null()
		assert_bool(_gas.puff_node().visible).override_failure_message("mix %d draws no puffs" % index).is_true()
		assert_bool(_gas.floor_node().visible).override_failure_message(
			"mix %d draws the floor with the key up" % index).is_false()


func test_holding_the_key_shows_the_floor_and_fades_the_cloud() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.SMOKE, Gas.Level.THICK)
	await _settle()
	assert_float(_gas.volume_effect().current().params.march3.w).is_equal(1.0)
	await _hold_floor(true)
	assert_bool(_gas.floor_node().visible).override_failure_message(
		"holding the floor key does not show the floor").is_true()
	assert_bool(_gas.puff_node().visible).override_failure_message(
		"the puffs still stand over the floor while the key is held").is_false()
	assert_float(_gas.volume_effect().current().params.march3.w).override_failure_message(
		"the volume is not handed the held strength").is_equal(_gas.held_cloud_strength)
	await _hold_floor(false)
	assert_bool(_gas.floor_node().visible).is_false()
	assert_bool(_gas.puff_node().visible).is_true()
	assert_float(_gas.volume_effect().current().params.march3.w).is_equal(1.0)


func test_the_flat_view_stands_the_gas_down() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.STEAM, Gas.Level.THICK)
	await _hold_floor(true)
	var was: int = _scene.get("view")
	_scene.set("view", 1)   # View.FLAT_2D (HD_2D, FLAT_2D, CORNER)
	await _settle()
	assert_bool(_gas.floor_node().visible or _gas.puff_node().visible).is_false()
	assert_object(_gas.volume_effect().current()).is_null()
	_scene.set("view", was)


func test_the_layering_switch_picks_the_callback_point() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.SMOKE, Gas.Level.THICK)
	Experiments.set_on(Experiments.Flag.GAS_OVER_UNITS, true)
	await _settle()
	assert_int(_gas.volume_effect().effect_callback_type).is_equal(
		CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT)
	Experiments.set_on(Experiments.Flag.GAS_OVER_UNITS, false)
	await _settle()
	assert_int(_gas.volume_effect().effect_callback_type).is_equal(
		CompositorEffect.EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT)


func test_the_board_texture_says_what_the_store_holds() -> void:
	var cell := await _loaded_cell()
	var east := cell + Vector2i(1, 0)
	_field().set_level(cell, Gas.Kind.STEAM, Gas.Level.THICK)
	_field().set_level(cell, Gas.Kind.SMOKE, Gas.Level.THIN)
	_field().set_level(east, Gas.Kind.POISON, Gas.Level.MEDIUM)
	await _settle()
	var image := (_gas.board_textures()[0] as Texture2D).get_image()
	var rect: Rect2i = _game.grid.get_used_rect()
	var bits := image.get_pixelv(cell - rect.position)
	var held := roundi(bits.r * 255.0)
	var near := roundi(bits.g * 255.0)
	var neighbours := roundi(bits.b * 255.0)
	assert_int(held).is_equal(Gas.kind_mask(_field().packed_at(cell)))
	assert_int(near).override_failure_message("the poison next door is not among the kinds near").is_equal(
		Gas.kind_mask(_field().packed_at(cell)) | Gas.kind_mask(_field().packed_at(east)))
	# The neighbour bits run row by row from the north-west, skipping the cell itself: east is bit 4.
	assert_int(neighbours).is_equal(1 << 4)


# A mask is resized only round its gas (#1518), yet every texel must be what resizing the WHOLE mask
# gives, byte for byte, wherever the gas lies. This leans on how far Godot's cubic resize reaches, so
# an engine whose resize reaches further reds here.
func test_a_mask_resized_round_its_gas_is_the_whole_mask_resized() -> void:
	var size := Vector2i(23, 17)
	var dense: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			if posmod(hash(Vector2i(x, y)), 5) == 0:
				dense.append(Vector2i(x, y))
	var patterns := {
		"no gas": [],
		"the corners and edges": [Vector2i(0, 0), Vector2i(22, 0), Vector2i(0, 16), Vector2i(22, 16),
			Vector2i(11, 0), Vector2i(0, 8), Vector2i(22, 9), Vector2i(1, 15)],
		"one cloud": [Vector2i(10, 7), Vector2i(11, 7), Vector2i(10, 8), Vector2i(11, 8), Vector2i(12, 8)],
		"two clouds far apart": [Vector2i(3, 3), Vector2i(4, 3), Vector2i(18, 13), Vector2i(19, 14)],
		"a diagonal chain": [Vector2i(5, 2), Vector2i(7, 4), Vector2i(9, 6), Vector2i(11, 8), Vector2i(13, 10)],
		"a dense field": dense,
	}
	var nothing := Image.create_empty(size.x * GasMirror.MASK_SCALE, size.y * GasMirror.MASK_SCALE, false,
		Image.FORMAT_R8).get_data()
	for name: String in patterns:
		var cells: Array[Vector2i] = []
		cells.assign(patterns[name])
		var mask := Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
		for at in cells:
			mask.set_pixelv(at, Color(1, 0, 0))
		var whole := mask.duplicate() as Image
		whole.resize(size.x * GasMirror.MASK_SCALE, size.y * GasMirror.MASK_SCALE, Image.INTERPOLATE_CUBIC)
		assert_bool(cells.is_empty() == (whole.get_data() == nothing)).override_failure_message(
			"%s: the whole resize disagrees with whether there is gas; vacuous" % name).is_true()
		assert_int(_differing_bytes(GasMirror.upscaled_mask(mask, cells), whole)).override_failure_message(
			"%s: the mask resized round its gas is not the whole mask resized" % name).is_equal(0)


static func _differing_bytes(a: Image, b: Image) -> int:
	var x := a.get_data()
	var y := b.get_data()
	if x.size() != y.size():
		return maxi(x.size(), y.size())
	var count := 0
	for i in x.size():
		if x[i] != y[i]:
			count += 1
	return count


# The ground half of the board textures is kept until the ground moves (#1518), so a height change
# under gas that stays put still has to reach the volume's ground.
func test_the_volume_ground_follows_a_height_change_under_still_gas() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.STEAM, Gas.Level.THICK)
	await _settle()
	var gas_version := _field().dirty.version
	var base: int = _game.board_heights.elevation_at(cell)
	var corners := Vector4i(base + Terrain.UNITS_PER_LEVEL, base, base, base)
	assert_bool(Terrain.is_legal_corners(corners) and corners != _game.board_heights.corners_at(cell)) \
		.override_failure_message("the test's corner form %s is illegal or no change; vacuous" % corners).is_true()
	_game.board_heights.set_corners(cell, corners)
	await _settle()
	assert_int(_field().dirty.version).override_failure_message("the gas moved; this case is about still gas") \
		.is_equal(gas_version)
	var at: Vector2i = cell - _game.grid.get_used_rect().position
	var ground := (_gas.board_textures()[3] as Texture2D).get_image().get_pixelv(at)
	var drop := BoardSpace.basin_drop(cell)
	var heights := [corners.x, corners.y, corners.z, corners.w]
	var drawn := [ground.r, ground.g, ground.b, ground.a]
	for i in 4:
		assert_float(drawn[i]).override_failure_message("corner %d of the volume's ground kept its old height" % i) \
			.is_equal_approx(BoardSpace.world_y_of_height(heights[i]) - drop, 0.0001)
	var mid := (_gas.board_textures()[4] as Texture2D).get_image().get_pixelv(at).r
	assert_float(mid).override_failure_message("the volume's ground kept its old centre").is_equal_approx(
		BoardSpace.world_y_of_height(Terrain.height_at_uv(corners, 0.5, 0.5)) - drop, 0.0001)


func test_the_regions_follow_the_paint() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.STEAM, Gas.Level.THICK)
	await _settle()
	assert_int(_gas.region_boxes().size()).is_equal(1)
	assert_bool(_gas.region_boxes()[0].has_point(BoardSpace.surface_point(cell, _game.board_heights)
		+ Vector3(0, 0.1, 0))).is_true()
	_field().clear()
	await _settle()
	assert_int(_gas.region_boxes().size()).is_equal(0)


func test_gas_on_a_staged_cell_rides_the_diorama() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.STEAM, Gas.Level.THICK)
	var cells: Array[Vector2i] = [cell]
	var lift := Vector3(0.0, 40.0, 0.0)
	BoardSpace.stage(cells, lift)
	await _settle()
	var boxes := _gas.region_boxes()
	assert_int(boxes.size()).is_equal(1)
	var on_the_board := BoardSpace.surface_point(cell, _game.board_heights)
	assert_bool(boxes[0].has_point(on_the_board + lift + Vector3(0, 0.1, 0))).override_failure_message(
		"the staged cell's gas stayed behind on the board instead of going up with it").is_true()
	assert_float(_gas.volume_effect().current().params.stage.w).is_equal(1.0)


func test_the_floor_lies_on_the_true_surface_of_a_corner_cell() -> void:
	var cell := await _loaded_cell()
	var base: int = _game.board_heights.elevation_at(cell)
	var corners := Vector4i(base + Terrain.UNITS_PER_LEVEL, base, base, base)
	assert_bool(Terrain.is_legal_corners(corners) and not Terrain.is_planar_form(corners)) \
		.override_failure_message("the test's corner form %s is not a legal non-planar cell" % corners).is_true()
	_game.board_heights.set_corners(cell, corners)
	_field().set_level(cell, Gas.Kind.FROST, Gas.Level.MEDIUM)
	await _settle()
	var mesh := _gas.floor_node().mesh as ArrayMesh
	assert_object(mesh).is_not_null()
	var lift := (_scene.get_node("BoardOverlays") as BoardOverlays).gas_floor_lift()
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_int(vertices.size()).is_greater(0)
	for v in vertices:
		var want := BoardSpace.world_y_of_height(Terrain.height_at_uv(corners, v.x - cell.x, v.z - cell.y)) + lift
		assert_float(v.y).override_failure_message(
			"a floor vertex at %s floats off the surface (want y %f)" % [v, want]).is_equal_approx(want, 0.0001)


func test_puff_counts_follow_each_mix_slot_table() -> void:
	var cell := await _loaded_cell()
	# Any gas drawn as puffs: a film gas has none, and its extras are its own.
	var kind := Gas.Kind.STEAM
	for k: Gas.Kind in Gas.Kind.values():
		if GasLook.for_kind(k).puffs:
			kind = k
			break
	var extra := GasLook.for_kind(kind).extra
	var extras := 2 if extra == GasLook.Extra.SNOW or extra == GasLook.Extra.SOOT else 1
	_field().set_level(cell, kind, Gas.MAX_LEVEL)
	for index in GasMirror.MIXES.size():
		var shown_slots := 0
		for slot: Array in GasMirror.MIXES[index].slots:
			if Gas.MAX_LEVEL >= int(slot[1]):
				shown_slots += 1
		await _mix(index)
		# A full cell shows every slot of the mix's table plus its extras.
		assert_int(_gas.puff_node().multimesh.instance_count).override_failure_message(
			"mix %d" % index).is_equal(shown_slots + extras)


func test_every_strike_throws_its_arcs_and_motes_from_its_own_tiles() -> void:
	var cell := await _loaded_cell()
	var kind := _kind_with(GasLook.Extra.ARC)
	var look := GasLook.for_kind(kind)
	assert_float(look.flash).override_failure_message(
		"the gas whose extra is the arc does not flash, so no strike would carry it").is_greater(0.0)
	var cells: Array[Vector2i] = []
	for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, -1), Vector2i(1, 1)]:
		cells.append(cell + offset)
	var drawn: Array[int] = []
	for level: int in [Gas.Level.THIN, Gas.Level.THICK]:
		for at in cells:
			_field().set_level(at, kind, level)
		await _settle()
		var arcs := _instances_of(GasMirror.EXTRA_ROLES[GasLook.Extra.ARC])
		assert_int(_gas.strike_points().size()).override_failure_message("the storm has no strikes at all").is_greater(0)
		assert_int(arcs.size()).override_failure_message("level %d draws the wrong number of arcs" % level) \
			.is_equal(_gas.strike_points().size() * level * look.arcs)
		assert_int(_instances_of(GasMirror.MOTE_ROLE).size()).is_equal(arcs.size() * look.motes)
		for arc in arcs:
			assert_bool(cells.has(Vector2i(floori(arc.x), floori(arc.z)))).override_failure_message(
				"an arc at %s jumps on a tile without its gas" % arc).is_true()
		drawn.append(arcs.size())
	assert_int(drawn[0]).override_failure_message("the look throws no arcs; vacuous").is_greater(0)


# --- the film gases (#1460, #1538): a colour on exactly the gas's tiles, and their own curls and strikes

# Ground area the film's mesh covers, per cell, read off its triangles.
func _film_area() -> Dictionary[Vector2i, float]:
	var area: Dictionary[Vector2i, float] = {}
	var mesh := _gas.film_node().mesh as ArrayMesh
	if mesh == null:
		return area
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if index.is_empty():
			index = PackedInt32Array(range(v.size()))
		for i in range(0, index.size(), 3):
			var a := Vector2(v[index[i]].x, v[index[i]].z)
			var b := Vector2(v[index[i + 1]].x, v[index[i + 1]].z)
			var c := Vector2(v[index[i + 2]].x, v[index[i + 2]].z)
			var cell := Vector2i(((a + b + c) / 3.0).floor())
			area[cell] = area.get(cell, 0.0) + absf((b - a).cross(c - a)) * 0.5
	return area


func _film_kinds() -> Array[Gas.Kind]:
	var kinds: Array[Gas.Kind] = []
	for kind: Gas.Kind in Gas.Kind.values():
		if GasLook.for_kind(kind).film > 0.0:
			kinds.append(kind)
	assert_int(kinds.size()).override_failure_message("no gas has a film, so this case asks about nothing").is_greater(0)
	return kinds


func test_a_film_covers_its_gas_s_tiles_exactly() -> void:
	var cell := await _loaded_cell()
	for kind in _film_kinds():
		_field().clear()
		var cells: Array[Vector2i] = [cell, cell + Vector2i(1, 0), cell + Vector2i(1, 1), cell + Vector2i(-1, -1)]
		for at in cells:
			_field().set_level(at, kind, Gas.Level.THIN)
		_field().set_level(cell + Vector2i(0, 1), Gas.Kind.STEAM, Gas.Level.THICK)   # no film of its own
		await _settle()
		assert_bool(_gas.film_node().visible).override_failure_message("%s's film is not up" % Gas.name_of(kind)).is_true()
		var area := _film_area()
		assert_int(area.size()).override_failure_message("%s: the film lies on %s, the gas on %s"
			% [Gas.name_of(kind), area.keys(), cells]).is_equal(cells.size())
		for at in cells:
			assert_float(area.get(at, 0.0)).override_failure_message("%s: the film does not fill tile %s"
				% [Gas.name_of(kind), at]).is_equal_approx(1.0, 0.001)
	_field().clear()
	await _settle()
	assert_bool(_gas.film_node().visible).override_failure_message("the film outlived its gas").is_false()


# The film gives way to the fog floor while the key is held, which draws the same tiles its own way.
func test_the_film_gives_way_to_the_held_floor() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, _film_kinds()[0], Gas.Level.THIN)
	await _settle()
	await _hold_floor(true)
	assert_bool(_gas.floor_node().visible).is_true()
	assert_bool(_gas.film_node().visible or _gas.puff_node().visible).is_false()
	await _hold_floor(false)
	assert_bool(_gas.film_node().visible).is_true()


func test_the_curls_count_the_level() -> void:
	var cell := await _loaded_cell()
	var kind := _kind_with(GasLook.Extra.HEAT)
	var each := GasLook.for_kind(kind).curls
	assert_int(each).override_failure_message("the look draws no curls; vacuous").is_greater(0)
	for level: int in range(Gas.Level.THIN, Gas.MAX_LEVEL + 1):
		_field().set_level(cell, kind, level)
		await _settle()
		var curls := _instances_of(GasMirror.EXTRA_ROLES[GasLook.Extra.HEAT])
		assert_int(curls.size()).override_failure_message("level %d" % level).is_equal(level * each)
		for curl in curls:
			assert_that(Vector2i(floori(curl.x), floori(curl.z))).override_failure_message(
				"a curl at %s rises off another tile" % curl).is_equal(cell)


# Every shock leaves both on the same tiles, and a cell's other extras are its thickest gas's alone.
func test_two_film_gases_on_one_tile_both_show() -> void:
	var cell := await _loaded_cell()
	var hot := _kind_with(GasLook.Extra.HEAT)
	var charged := _kind_with(GasLook.Extra.ARC)
	_field().set_level(cell, hot, Gas.Level.THIN)
	_field().set_level(cell, charged, Gas.Level.THIN)
	await _settle()
	assert_float(_film_area().get(cell, 0.0)).override_failure_message("the shared tile is laid twice, or not at all") \
		.is_equal_approx(1.0, 0.001)
	var at: Vector2i = cell - _game.grid.get_used_rect().position
	var held := roundi((_gas.board_textures()[0] as Texture2D).get_image().get_pixelv(at).r * 255.0)
	assert_int(held).override_failure_message("the film is told of one gas where two lie") \
		.is_equal(1 << int(hot) | 1 << int(charged))
	assert_int(_instances_of(GasMirror.EXTRA_ROLES[GasLook.Extra.HEAT]).size()).override_failure_message(
		"the heat lost its curls to the other gas").is_equal(GasLook.for_kind(hot).curls)
	assert_int(_instances_of(GasMirror.EXTRA_ROLES[GasLook.Extra.ARC]).size()).override_failure_message(
		"the charge lost its arcs to the other gas").is_equal(GasLook.for_kind(charged).arcs)


# A cloud keeps the look it has alone when a film gas shares its tile or lies beside it.
func test_a_film_gas_leaves_the_cloud_beside_it_alone() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.STEAM, Gas.Level.MEDIUM)
	await _settle()
	var alone := _gas.puff_entries().duplicate(true)
	assert_int(alone.size()).is_greater(0)
	for kind in _film_kinds():
		_field().set_level(cell, kind, Gas.Level.THICK)
		_field().set_level(cell + Vector2i(1, 0), kind, Gas.Level.THICK)
	await _settle()
	var steam := _gas.puff_entries().filter(func(entry: Array) -> bool: return entry[1] == Gas.Kind.STEAM)
	assert_int(_gas.puff_entries().size()).override_failure_message("the film gases added nothing; vacuous") \
		.is_greater(steam.size())
	assert_array(steam).override_failure_message("the steam's puffs moved, or lost a slot, to a gas that has none") \
		.is_equal(alone)


# A film gas is never marched, and only a gas that bends the view is handed to the shimmer.
func test_the_volume_and_the_shimmer_are_handed_only_their_own_gases() -> void:
	var cell := await _loaded_cell()
	var halves := _gas.shimmer_effects()
	assert_int(halves.size()).is_equal(GasShimmerEffect.Stage.size())
	var camera := _scene.get_node("CameraRig/Pitch/Camera") as Camera3D
	for half in halves:
		assert_bool(camera.compositor.compositor_effects.has(half)).override_failure_message(
			"a half of the shimmer is not on the camera").is_true()
	var asked := {}
	for kind: Gas.Kind in Gas.Kind.values():
		var look := GasLook.for_kind(kind)
		_field().clear()
		_field().set_level(cell, kind, Gas.Level.THICK)
		await _settle()
		assert_bool(_gas.volume_effect().current() != null).override_failure_message(
			"%s: the volume disagrees with the look" % Gas.name_of(kind)).is_equal(look.has_cloud())
		for half in halves:
			assert_bool(half.current() != null).override_failure_message(
				"%s: the shimmer disagrees with the look" % Gas.name_of(kind)).is_equal(look.shimmer > 0.0)
		asked[look.has_cloud()] = true
		asked[str(look.shimmer > 0.0)] = true
	assert_int(asked.size()).override_failure_message("every gas answers alike; vacuous").is_equal(4)


# The bars must never bend, so the shimmer is told where every one that is up stands.
func test_the_shimmer_is_told_where_the_health_readouts_are() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, _shimmer_kind(), Gas.Level.THICK)
	PlayerSettings.set_value(PlayerSettings.Setting.HEALTH_BARS, PlayerSettings.HealthBars.EVERY)
	await _settle()
	await _settle()
	var bars: Array[UnitHealthBar] = (_scene.get_node("UnitMirror") as UnitMirror).shown_bars()
	var told: Array[Vector4] = _gas.shimmer_effects()[0].current().readouts.duplicate()
	PlayerSettings.set_value(PlayerSettings.Setting.HEALTH_BARS,
		PlayerSettings.default_value(PlayerSettings.Setting.HEALTH_BARS))
	assert_int(bars.size()).override_failure_message("no readout is up; vacuous").is_greater(0)
	assert_int(told.size()).is_equal(bars.size() * 2)
	for i in bars.size():
		var slab := told[i * 2]
		assert_vector(Vector3(slab.x, slab.y, slab.z)).is_equal_approx(bars[i].global_position, Vector3.ONE * 0.001)
		assert_float(slab.w).is_greater_equal(bars[i].half_extents().x)
		assert_float(told[i * 2 + 1].z).is_greater_equal(bars[i].half_extents().y)


func _shimmer_kind() -> Gas.Kind:
	for kind: Gas.Kind in Gas.Kind.values():
		if GasLook.for_kind(kind).shimmer > 0.0:
			return kind
	assert_bool(false).override_failure_message("no gas shimmers, so this case asks about nothing").is_true()
	return Gas.Kind.STEAM


# Photosensitivity (#217): a steady dim film, and no arc or mote ever lit. The clock is walked by hand over
# many strikes, both ways, so the case cannot pass by looking between them.
func test_photosensitivity_holds_the_strikes_still() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, _kind_with(GasLook.Extra.ARC), Gas.Level.THICK)
	await _settle()
	_gas.set_process(false)
	var flashing := _strikes_over_time()
	PlayerSettings.set_value(PlayerSettings.Setting.PHOTOSENSITIVITY, true)
	var steady := _strikes_over_time()
	PlayerSettings.set_value(PlayerSettings.Setting.PHOTOSENSITIVITY, false)
	_gas.set_process(true)
	assert_float(flashing.arc).override_failure_message("no strike lit an arc with the setting off; vacuous").is_greater(0.5)
	assert_float(flashing.mote).override_failure_message("no strike threw a mote with the setting off; vacuous").is_greater(0.0)
	assert_int(flashing.film).override_failure_message("no strike lit the film with the setting off; vacuous").is_greater(0)
	assert_float(steady.arc).override_failure_message("an arc still flashes").is_equal(0.0)
	assert_float(steady.mote).override_failure_message("a mote still flies").is_equal(GasMirror.MOTE_NEVER)
	assert_int(steady.film).override_failure_message("the film is still handed strikes").is_equal(0)
	assert_float(steady.glow).is_equal(GasMirror.FLASH_SAFE_LEVEL)


# The brightest arc, the longest mote flight and the most strikes the film was handed over twelve seconds.
func _strikes_over_time() -> Dictionary:
	var out := {"arc": 0.0, "mote": GasMirror.MOTE_NEVER, "film": 0, "glow": 0.0}
	var film := _gas.film_node().material_override as ShaderMaterial
	for i in 240:
		_gas._time = 5.0 + i * 0.05
		_gas._process(0.0)
		for lit: Array in _gas.strike_lights():
			var key := "mote" if lit[0] == GasMirror.MOTE_ROLE else "arc"
			out[key] = maxf(out[key], lit[1])
		out.film = maxi(out.film, film.get_shader_parameter("strike_count"))
		out.glow = film.get_shader_parameter("steady_glow")
	return out


# The slider's path: a look edited live redraws, with no gas moving to prompt it.
func test_a_look_edited_live_redraws() -> void:
	var cell := await _loaded_cell()
	var kind := _kind_with(GasLook.Extra.HEAT)
	var look := GasLook.for_kind(kind)
	_field().set_level(cell, kind, Gas.Level.THIN)
	await _settle()
	var film_was := look.film
	var curls_was := look.curls
	var before := _instances_of(GasMirror.EXTRA_ROLES[GasLook.Extra.HEAT]).size()
	look.curls = curls_was + 1
	look.film = 0.0
	look.emit_changed()
	await _settle()
	var after := _instances_of(GasMirror.EXTRA_ROLES[GasLook.Extra.HEAT]).size()
	var film_up := _gas.film_node().visible
	look.curls = curls_was
	look.film = film_was
	look.emit_changed()
	await _settle()
	assert_int(after).override_failure_message("another curl a level drew nothing").is_equal(before + 1)
	assert_bool(film_up).override_failure_message("a film dialled to nothing is still up").is_false()


func test_the_haze_stands_lower_than_the_full_cloud() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, Gas.Kind.STEAM, Gas.MAX_LEVEL)
	await _mix(0)
	var full_top := _gas.region_boxes()[0].end.y
	var haze := -1
	for index in GasMirror.MIXES.size():
		if float(GasMirror.MIXES[index].height) < 1.0:
			haze = index
	assert_int(haze).override_failure_message("no mix thins the volume, so there is no haze to ask about") \
		.is_greater_equal(0)
	await _mix(haze)
	assert_float(_gas.region_boxes()[0].end.y).override_failure_message(
		"the haze's region box stands as tall as the full cloud's").is_less(full_top)


func test_frost_falls_as_snow_in_every_mix() -> void:
	var cell := await _loaded_cell()
	_field().set_level(cell, _kind_with(GasLook.Extra.SNOW), Gas.MAX_LEVEL)
	for index in GasMirror.MIXES.size():
		await _mix(index)
		assert_int(_instances_of(GasMirror.EXTRA_ROLES[GasLook.Extra.SNOW]).size()).override_failure_message(
			"mix %d draws no snow" % index).is_greater(0)


func test_every_gas_node_stays_off_the_ground_layer() -> void:
	# The damp blot's decal paints the ground layer (#358); anything else on it is darkened.
	for node: GeometryInstance3D in [_gas.floor_node(), _gas.puff_node(), _gas.film_node()]:
		assert_int(node.layers).is_equal(BoardOverlays.WORLD_RENDER_LAYER)


# The puffs and the floor draw at the sprites' own density, #250's dial (#1434), never a copy of it.
# The dial is written once, at UnitMirror._ready, before battle3d builds the mirror -- so a mirror
# built under a moved dial is what a relaunch at that setting draws. Halved rather than named, so the
# case still moves it whatever the board's dial already says.
func test_the_puffs_and_the_floor_follow_the_sprite_density() -> void:
	var moved := _density * 0.5
	UnitSprite3D.texels_per_unit = moved
	var mirror: GasMirror = auto_free(GasMirror.new())
	add_child(mirror)
	var quad := mirror.puff_node().multimesh.mesh as QuadMesh
	var puffs := mirror.puff_node().material_override as ShaderMaterial
	var fog_floor := mirror.floor_node().material_override as ShaderMaterial

	assert_vector(quad.size).override_failure_message(
		"a puff's quad is %s at %.0f texels a unit" % [quad.size, moved]).is_equal_approx(
		Vector2(GasPuffArt.LAYER_SIZE) / moved, Vector2(0.0001, 0.0001))
	assert_float(float(puffs.get_shader_parameter("pixel_size"))).override_failure_message(
		"the puffs snap to a grid the sprites do not").is_equal_approx(1.0 / moved, 0.00001)
	assert_float(float(fog_floor.get_shader_parameter("art_pixels"))).override_failure_message(
		"the fog floor's pixels are not the puffs'").is_equal_approx(moved, 0.0001)


# Holding the floor key also draws NEXT round (#508): the floor's shader in outline-only mode, built
# from GasField.next_round -- the round's own rule -- so the outline and the round cannot disagree.
# The cell is FOUND, not named: any one a thick puff would spill out of (the content razor).
func test_holding_the_key_outlines_next_round_as_the_round_will_play_it() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	var board: BoardContext = _game._board()
	var cell := GridUtils.NO_CELL
	for candidate: Vector2i in _game.grid.get_used_cells():
		_field().set_level(candidate, Gas.Kind.STEAM, Gas.Level.THICK)
		if _field().next_round(board).size() > 1:
			cell = candidate
			break
		_field().set_level(candidate, Gas.Kind.STEAM, Gas.Level.NONE)
	assert_bool(cell != GridUtils.NO_CELL).override_failure_message(
		"no cell on this board would spill a thick puff, so there is no next round to outline").is_true()
	await _settle()
	assert_bool(_gas.forecast_node().visible).override_failure_message(
		"next round is outlined with the key up").is_false()

	await _hold_floor(true)
	var expected := _field().next_round(_game._board())
	assert_bool(_gas.forecast_node().visible).override_failure_message(
		"holding the floor key does not outline next round").is_true()
	var drawn := _gas.forecast_cells()
	assert_int(drawn.size()).is_equal(expected.size())
	for at: Vector2i in expected:
		assert_int(drawn.get(at, -1)).override_failure_message("the outline disagrees with the round at %s" % [at]).is_equal(expected[at])

	await _hold_floor(false)
	assert_bool(_gas.forecast_node().visible).is_false()


func _assert_outline(expected: Dictionary[Vector2i, int], what: String) -> void:
	var drawn := _gas.forecast_cells()
	assert_int(drawn.size()).override_failure_message("the outline %s has %d cells, not %d" % [what, drawn.size(), expected.size()]) \
		.is_equal(expected.size())
	for at: Vector2i in expected:
		assert_int(drawn.get(at, -1)).override_failure_message("the outline %s disagrees at %s" % [what, at]).is_equal(expected[at])


# A free tile to stand on and a free tile to strike beside it, with two tiles beyond the struck one that
# gas may cross onto: what a two-tile shove needs to carry gas all the way. Empty when the board has none.
func _push_lane() -> Dictionary:
	var board: BoardContext = _game._board()
	for struck: Vector2i in _game.grid.get_used_cells():
		for away: Vector2i in GasSpread.SIDES:
			var stand := struck - away
			if _game.can_spawn_at(stand) and _game.can_spawn_at(struck) \
					and GasSpread.can_cross(stand, struck, board) \
					and GasSpread.can_cross(struck, struck + away, board) \
					and GasSpread.can_cross(struck + away, struck + away * 2, board):
				return {"stand": stand, "struck": struck}
	return {}


# #1332: holding the key with a push QUEUED outlines next round from where the push leaves the gas (the
# previewed plan's deposits folded in), and once the pass has played, from the live store alone, so
# nothing is counted twice. The tiles are FOUND (the content razor).
func test_the_outline_folds_a_queued_push_and_drops_it_once_played() -> void:
	_game.scenario_manager.clear_board()
	_game.game_state = _game.GameState.IDLE
	await _settle()
	var lane := _push_lane()
	assert_bool(lane.is_empty()).override_failure_message(
		"no free tile on this board has two tiles of open ground beyond it to blow gas across").is_false()
	if lane.is_empty():
		return
	var disperse: TerrainReaction = null
	for reaction in TerrainReactionCatalog.get_all():
		if reaction.in_the_air and reaction.disperses_gas:
			disperse = reaction
	assert_object(disperse).override_failure_message("fixture: no authored reaction disperses gas").is_not_null()
	var stand: Vector2i = lane["stand"]
	var struck: Vector2i = lane["struck"]
	var hero: Unit = _game.spawn_unit(H.make_unit_data({}, Team.Faction.PLAYER), stand)
	var foe: Unit = _game.spawn_unit(H.make_unit_data({}, Team.Faction.ENEMY), struck)
	assert_bool(hero != null and foe != null).override_failure_message("fixture: the pair never spawned").is_true()
	hero.equipped_weapon = H.make_weapon(1)
	var swing := hero.get_fired_attack()
	swing.elemental_damage_type = disperse.incoming_element
	swing.knockback = 2
	_field().set_level(struck, Gas.Kind.STEAM, Gas.Level.THICK)
	_game.squad_manager.active_squad = hero.squad
	var action := AttackAction.declare(hero, stand, struck)
	assert_bool(_game.squad_manager.queue_action(hero.squad, action)).override_failure_message(
		"fixture: the swing never queued (%s)" % [", ".join(action.validation_errors)]).is_true()
	_game.refresh_action_queue(hero.squad)
	var plan: ResolvedPlan = _game.squad_manager.resolved_plan_for(hero.squad)
	var folded := _field().next_round(_game._board().planned(plan.tiles))
	assert_bool(folded == _field().next_round(_game._board())).override_failure_message(
		"fixture: the queued push changes nothing about next round").is_false()

	await _hold_floor(true)
	_assert_outline(folded, "with the push queued")
	await _game.order_executor.execute_orders(hero)
	await _settle()
	_assert_outline(_field().next_round(_game._board()), "once the push has played")
	await _hold_floor(false)


# The billows drift with the board's wind (#1286), each gas its own share of it: what the mirror packs for
# the volume is the wind times the look's share, and a calm board packs none. Read off the packed looks,
# so a wind_source battle3d forgot to hand on reds here.
func test_the_billows_drift_with_the_board_wind() -> void:
	var sm = _game.scenario_manager
	sm.current_wind = Wind.Kind.GALE
	sm.current_wind_direction = Wind.Direction.SOUTH
	await _settle()
	var blown: PackedFloat32Array = _gas._looks
	sm.current_wind = Wind.Kind.CALM
	sm.current_wind_direction = Wind.Direction.EAST
	await _settle()
	var calm: PackedFloat32Array = _gas._looks
	var wind := WindLook.vector(Wind.Kind.GALE, Wind.Direction.SOUTH)
	var stride: int = blown.size() / Gas.Kind.size()
	assert_float(wind.length()).override_failure_message("fixture: the gale blows nothing").is_greater(0.1)
	for kind: Gas.Kind in Gas.Kind.values():
		var share := GasLook.for_kind(kind).wind_share
		var at := int(kind) * stride + GAS_WIND_SLOT
		assert_vector(Vector2(blown[at], blown[at + 1])).override_failure_message(
				"%s drifts %s, not the gale times its share" % [Gas.name_of(kind), Vector2(blown[at], blown[at + 1])]) \
				.is_equal_approx(wind * share, Vector2.ONE * 0.0001)
		assert_vector(Vector2(calm[at], calm[at + 1])).override_failure_message(
				"%s still drifts on a calm board" % Gas.name_of(kind)).is_equal_approx(Vector2.ZERO, Vector2.ONE * 0.0001)
