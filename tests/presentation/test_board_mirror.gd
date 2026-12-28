# BoardMirror (#215): the Kind->item table's completeness (law-style: every Kind
# except the declared NONE skip), the board wire against the REAL Prolog mission
# loaded through the real funnel inside the Battle3D fixture, fire markers derived
# from terrain_states.burning_cells (never a pinned count), and clear-board
# emptiness. The fixture disables auto_play so no AI churns during asserts.
#
# The live half (#231) is the second section: terrain paints and state changes reach
# the diorama without an F2 or a turn boundary. Those cases drive the AUTHORITY —
# game.grid / terrain_states.apply — and never call sync()/refresh_states themselves,
# so a mirror that only works when a test pokes it goes red rather than green.
#
# WHAT THOSE CASES NO LONGER PROVE, said out loud because it was deliberate (#319). They used to
# write through the raw TileMapLayer API, which meant they also proved the poll caught a writer
# that announced nothing — the poll re-walked the whole board, so there was nothing TO announce.
# That walk was O(board) per frame and cost Prolog a whole 60fps frame budget, so writes now go
# through BoardGrid's paint()/erase() doors and the mirror reconciles only what was announced.
# These cases still drive the authority and still fail if the wire breaks; the guarantee that a
# NEW writer cannot forget the door moved to tests/law/test_board_writes_announce.gd.
# (Heights need no such rename: BoardHeights.set_cell IS its own door.)
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"
const PROLOG := "res://Scenarios/missions/Prolog.tres"
# A board that authors VOID, which #968's same-tick case needs a hole tile off.
const TERRACES := "res://Scenarios/missions/Terraces.tres"

# ONE Battle3D for the whole suite (#622). The cases below are untouched: _scene and _game still
# mean what they always did, they are just re-pointed at the shared scene each case instead of a
# freshly built one. The pristine board is EMPTY, matching what the old before_test produced -- the
# cases that want terrain load a mission themselves, and the reset puts the board back afterwards.
#
# after_test's check() resets and then verifies the board came back, so a case that loads Prolog or
# calls clear_board is doing its job rather than leaking; anything the reset door CANNOT undo fails
# here, at the case that did it. IOSIS_FRESH_FIXTURE=1 restores the old per-case rebuild exactly.
var _board := SharedBoard.new(SCENE_PATH)
var _scene: Node3D
var _game: Node2D


func before() -> void:
	await _board.open(self)


func before_test() -> void:
	await _board.reset(self)
	_scene = _board.scene
	_game = _board.game


func after_test() -> void:
	await _board.check(self)


func after() -> void:
	_board.close()


func test_every_kind_is_mapped_or_declared_skip() -> void:
	# Two declared skips with opposite meanings: NONE renders ground via FALLBACK_ITEM,
	# VOID (#259) renders NO column at all — the hole is the absence of the block.
	for kind: Terrain.Kind in Terrain.Kind.values():
		if kind == Terrain.Kind.NONE or kind == Terrain.Kind.VOID:
			assert_bool(BoardMirror.KIND_TO_ITEM.has(kind)).is_false()
		else:
			assert_bool(BoardMirror.KIND_TO_ITEM.has(kind)).is_true()


func test_prolog_mirrors_cell_for_cell() -> void:
	_scene.load_mission(PROLOG)
	await await_idle_frame()
	var board := _scene.get_node("Board") as GridMap
	var grid_cells: Array[Vector2i] = _game.grid.get_used_cells()
	assert_bool(grid_cells.is_empty()).override_failure_message(
			"the mission painted no tiles; a footprint compare over nothing proves nothing").is_false()
	# FOOTPRINTS, not a cell count. `used_cells.size()` on both sides was an equality that only
	# holds while the board is FLAT — one raised cell writes a whole column — so painting three
	# tiles onto Prolog reddened this and aborted the other 31 cases in this file (measured).
	# column_tops_from is keyed by column, so its keys are the footprint.
	var mirrored: Array[Vector2i] = []
	mirrored.assign(BoardPicker.column_tops_from(board).keys())
	mirrored.sort()
	var expected_columns := grid_cells.duplicate()
	expected_columns.sort()
	assert_that(mirrored).is_equal(expected_columns)
	# Spot-check: every mirrored block is the block for THAT TILE, named off the 2D cell's own
	# atlas coords. Deliberately not asked through item_for_cell — that would assert the mirror
	# against itself. Prolog paints only single-cell tiles, so every one has an item of its own.
	for i in 25:
		var cell := grid_cells[i * maxi(1, grid_cells.size() / 25)]
		var source_id: int = _game.grid.get_cell_source_id(cell)
		var coords: Vector2i = _game.grid.get_cell_atlas_coords(cell)
		var expected := BoardMirror.tile_item_name(source_id, coords)
		var item := board.get_cell_item(_surface_of(cell))
		assert_str(board.mesh_library.get_item_name(item)).override_failure_message(
				"cell %s paints tile %s but got block '%s'" \
				% [cell, coords, board.mesh_library.get_item_name(item)]).is_equal(expected)


# The mirror cell holding this 2D cell's SURFACE block, at whatever level the board is painted to.
# Every case below that inspects "the block for this cell" goes through here rather than assuming
# level 0 — that assumption is a bet on the fixture staying flat, and it is exactly the bet that
# broke when the height brush reached Level_1 (b057f6e). Deliberately the elevation and NOT the
# column top: a ramp's top block is the generated wedge, not the cell's own tile.
func _surface_of(cell: Vector2i) -> Vector3i:
	var heights: BoardHeights = _game.board_heights
	return BoardSpace.of_cell(cell, BoardSpace.top_row_of(heights.elevation_at(cell)))


# Which cells burn comes off the ONE enumeration form (Terrain.gd: "no reader may
# enumerate fire members itself"). This helper used to walk FIRE_STATES itself — a third
# copy beside BoardMirror._has_fire, both deleted by #231.
func _burning() -> Array[Vector2i]:
	return _game.terrain_states.burning_cells()


func test_fire_markers_match_the_games_own_burning_cells() -> void:
	_scene.load_mission(PROLOG)
	await await_idle_frame()
	var expected := _burning().size()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	assert_int(mirror.fire_marker_count()).is_equal(expected)
	assert_bool(expected > 0).override_failure_message(
			"nothing on this board burns, so marker parity is a comparison of two zeroes").is_true()


func test_the_flame_actually_carries_the_flame_priority() -> void:
	# Test the WIRE: a sort constant is worth nothing if no flame reads it, and this one exists
	# because the flame read NOTHING — it sat at the default 0, below every overlay layer, so
	# painting a frost icon onto a burning tile drew straight over the fire and it looked erased
	# (#245, found in play). The store was correct throughout, which is why only a render-side
	# assertion could ever have caught it.
	_scene.load_mission(PROLOG)
	await await_idle_frame()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(burning.size() > 0).override_failure_message(
			"precondition: nothing is burning, so there is no flame to inspect").is_true()
	var marker := mirror.fire_marker_at(burning[0])
	assert_object(marker).override_failure_message("no marker for a burning cell").is_not_null()
	var flame: MeshInstance3D = null
	for child in marker.get_children():
		var mesh_child := child as MeshInstance3D
		if mesh_child != null:
			flame = mesh_child
			break
	assert_object(flame).override_failure_message("the fire marker has no mesh child").is_not_null()
	var material := (flame.mesh as QuadMesh).material as StandardMaterial3D
	assert_int(material.render_priority).override_failure_message(
			"the flame does not apply EFFECT_RENDER_PRIORITY — the constant is inert and overlay markup draws over fire again"
	).is_equal(BoardOverlays.EFFECT_RENDER_PRIORITY)


func test_a_unit_going_down_on_fire_does_not_take_the_flame_with_it() -> void:
	# Reported in play: a unit downed while standing in fire makes that fire vanish for the
	# rest of the turn, returning at the next turn boundary. This isolates WHICH half is
	# wrong — the marker being freed, or the marker still existing and being drawn under the
	# downed sprite (both flame and unit are transparent quads at the same standing point).
	# A held count means the node is alive and it is a render-order question, not a logic one.
	# That report stopped reproducing (#243 closed 2026-08-15); the live artefact is the flame
	# and the sprite z-fighting (#298). This case pins the half that is still true.
	_scene.load_mission(PROLOG)
	await await_idle_frame()
	#
	# NB the reason this still holds CHANGED with #231. It used to be true by construction
	# — nothing freed a marker between turn boundaries. Now the reconcile runs every frame,
	# and it holds because a downing alters no terrain state, so the cell stays in
	# burning_cells and its marker is left standing. That is a weaker guarantee, which is
	# why test_a_standing_flame_survives_a_reconcile_that_lights_another exists beside it.
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	var fire_cell: Vector2i = burning[0]

	var unit: Unit = null
	for child in _game.units_root.get_children():
		var candidate := child as Unit
		if candidate != null:
			unit = candidate
			break
	assert_object(unit).is_not_null()
	unit.movement.set_cell(fire_cell)   # teleport onto the burning tile
	await await_idle_frame()
	var before := mirror.fire_marker_count()
	assert_int(before).override_failure_message("no flame to lose; the case is vacuous").is_greater(0)

	unit.force_down()
	await await_idle_frame()
	await await_idle_frame()
	assert_int(mirror.fire_marker_count()).override_failure_message(
			"the flame marker was FREED when the unit went down").is_equal(before)


func test_rebuild_tracks_the_authority_after_clear_board() -> void:
	_scene.load_mission(PROLOG)
	await await_idle_frame()
	_game.scenario_manager.clear_board()
	# clear_board detaches units then queue_frees them ("same-frame respawns don't
	# see dying units") — flush the deferred deletions or they read as orphans.
	await await_idle_frame()
	_scene.rebuild()
	var board := _scene.get_node("Board") as GridMap
	# clear_board deliberately leaves TERRAIN painted (the pieces clear, the map
	# stays — sandbox behavior). The mirror's contract is parity with the
	# authority, whatever the authority does — never an assumption of emptiness.
	#
	# Parity of COLUMNS, not of cells: a column is however many rows tall its height makes it
	# (UNITS_PER_LEVEL per level since #427 slice 2), so counting mirror cells was measuring the
	# vertical metric rather than the parity this case is about.
	var columns: Dictionary[Vector2i, bool] = {}
	for mirrored: Vector3i in board.get_used_cells():
		columns[BoardSpace.flat(mirrored)] = true
	assert_int(columns.size()).is_equal(_game.grid.get_used_cells().size())
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	assert_int(mirror.fire_marker_count()).is_equal(_burning().size())


# --- Live mirroring (#231) -------------------------------------------------------

func _settle() -> void:
	# process_frame resumes coroutines BEFORE node _process — one frame reads stale.
	await await_idle_frame()
	await await_idle_frame()


func test_a_standing_flame_survives_a_reconcile_that_lights_another() -> void:
	# fire_marker_count() is BLIND to churn: free-all-and-recreate reads identical through
	# it, so node identity is the only thing that can tell a reconcile from a rebuild.
	#
	# The change of state is load-bearing, and its absence made an earlier version of this
	# case VACUOUS — it passed against the free-all mutant. OverlayMirror value-diffs the
	# burning set before pushing, so with a static board refresh_states is never called
	# twice and nothing gets the chance to churn. Only a reconcile that actually RUNS,
	# while an unrelated cell keeps burning, can distinguish the two.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	var standing: Vector2i = burning[0]
	var id := mirror.fire_marker_at(standing).get_instance_id()

	var effect := ResolvedCellEffect.new()
	effect.cell = _a_cell_that_is_not_burning()
	effect.states_added.assign([Terrain.TileState.BURNING])
	_game.terrain_states.apply(effect)
	await _settle()
	assert_object(mirror.fire_marker_at(effect.cell)).override_failure_message(
			"the reconcile never ran; the case proves nothing").is_not_null()
	assert_int(mirror.fire_marker_at(standing).get_instance_id()).override_failure_message(
			"an untouched flame was rebuilt rather than left standing").is_equal(id)


func test_fire_lit_mid_turn_appears_without_a_turn_boundary() -> void:
	# The retirement of the v1 approximation: an ignition used to wait for turn_started.
	# Deposited through terrain_states.apply — the sim's OWN seam, not a dev-only path.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var before := mirror.fire_marker_count()
	var cell := _a_cell_that_is_not_burning()
	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	effect.states_added.assign([Terrain.TileState.BURNING])
	_game.terrain_states.apply(effect)
	await _settle()
	assert_int(mirror.fire_marker_count()).override_failure_message(
			"a mid-turn ignition did not reach the diorama").is_equal(before + 1)
	assert_object(mirror.fire_marker_at(cell)).is_not_null()


func test_fire_going_out_frees_its_marker() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	var cell: Vector2i = burning[0]
	var before := mirror.fire_marker_count()
	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	effect.states_removed.assign(_game.terrain_states.states_at(cell))
	_game.terrain_states.apply(effect)
	await _settle()
	assert_int(mirror.fire_marker_count()).is_equal(before - 1)
	assert_object(mirror.fire_marker_at(cell)).override_failure_message(
			"the reconcile adds but never removes").is_null()


func _a_cell_that_is_not_burning() -> Vector2i:
	var burning := _burning()
	for cell: Vector2i in _game.grid.get_used_cells():
		if not burning.has(cell):
			return cell
	return Vector2i.ZERO


func test_a_live_terrain_paint_reaches_the_3d_board_per_cell() -> void:
	# The WIRE case: it writes through game.grid and never calls sync() itself, so a
	# mirror that only works when a test drives it by hand goes red here.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	var at := _surface_of(cell)
	var before := board.get_cell_item(at)
	var other := _a_tile_of_a_different_kind(cell)
	assert_bool(other.source >= 0).override_failure_message(
			"the tileset offers no second kind; the case is vacuous").is_true()
	_game.grid.paint(cell, other.source, other.coords)
	await _settle()
	var after := board.get_cell_item(at)
	assert_int(after).override_failure_message("the paint never reached the 3D board").is_not_equal(before)
	assert_str(board.mesh_library.get_item_name(after)).is_equal(
			BoardMirror.tile_item_name(other.source, other.coords))


# VOID's declared-skip half made real (#259): painting a hole tile CLEARS the standing column,
# so the pit is the absence of the block rather than dirt ground wearing hole art.
func test_a_void_tile_clears_its_column() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	var at := _surface_of(cell)
	assert_int(board.get_cell_item(at)).is_not_equal(GridMap.INVALID_CELL_ITEM)
	var hole := _a_tile_of_kind(Terrain.Kind.VOID)
	assert_bool(hole.source >= 0).override_failure_message(
			"the tileset authors no VOID tile; the case is vacuous").is_true()
	_game.grid.paint(cell, hole.source, hole.coords)
	await _settle()
	assert_int(board.get_cell_item(at)).override_failure_message(
			"a VOID tile still stands a column — the hole renders as ground").is_equal(
			GridMap.INVALID_CELL_ITEM)


func test_an_erased_cell_leaves_a_hole_in_the_3d_board() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	var at := _surface_of(cell)
	assert_int(board.get_cell_item(at)).is_not_equal(GridMap.INVALID_CELL_ITEM)
	_game.grid.erase(cell)
	await _settle()
	assert_int(board.get_cell_item(at)).override_failure_message(
			"sync paints but never erases").is_equal(GridMap.INVALID_CELL_ITEM)


# The FOOTPRINT half of the incremental poll (#319), and it exists because a mutant found nothing:
# disabling the shrink re-derive left all 239 presentation cases green. _board_rect is not
# decoration — it is the camera's pan limit (_board_volume) and the authoring paint plane the 3D
# pointer can hit (_paint_plane), so a stale one lets you pan past an edge that is no longer there
# and paint on empty space, which is exactly the "panning stops at the old edge" failure the poll's
# own comment warns about in the other direction.
#
# Both directions in one case on purpose: growing merges in place while shrinking re-derives, so
# they are different branches and a case covering one says nothing about the other. Every
# coordinate is DERIVED from the live rect rather than named, per the content razor — this runs on
# a real mission whose shape is authored and free to change.
func test_painting_past_the_edge_grows_the_board_rect_and_erasing_shrinks_it_back() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE

	var start: Rect2i = _scene._board_rect
	assert_bool(start.has_area()).override_failure_message(
			"the mission painted no columns; a footprint comparison over nothing proves nothing").is_true()

	# One cell beyond the right edge, on a row the board already occupies.
	var outside := Vector2i(start.end.x, start.position.y)
	var donor: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(outside, _game.grid.get_cell_source_id(donor),
			_game.grid.get_cell_atlas_coords(donor))
	await _settle()
	assert_bool(_scene._board_rect.has_point(outside)).override_failure_message(
			"painting at %s left the board rect at %s — the new column is unreachable by the "
			% [outside, _scene._board_rect]
			+ "pointer and outside the camera's pan limit").is_true()

	_game.grid.erase(outside)
	await _settle()
	assert_that(_scene._board_rect).override_failure_message(
			"erasing the only cell of the outermost column left the rect at %s instead of "
			% [_scene._board_rect] + "returning to %s — the camera still pans to a column that is "
			% [start] + "gone, and the paint plane still answers clicks out there").is_equal(start)


func test_a_drag_of_paints_inside_one_frame_costs_one_sync_pass() -> void:
	# The falsifiable form of "coalesced": per-event syncing would cost N.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	var before := mirror.sync_passes
	for i in 8:
		_game.grid.erase(cells[i])
	await await_idle_frame()
	var spent := mirror.sync_passes - before
	assert_int(spent).override_failure_message(
			"8 writes in one frame cost %s sync passes" % spent).is_less_equal(2)


# --- COVER bumps (#326) ----------------------------------------------------------------------
#
# Cover is a runtime terrain STATE that stands objects up, so it takes fire's route: this mirror
# owns its 3D form and OverlayMirror keeps only the preview icon. Every case here deposits through
# terrain_states.apply — the sim's own seam, the same one Burrow uses — and never calls
# refresh_states, so a form that only appears when a test pokes it goes red.

func _cover_cells() -> Array[Vector2i]:
	return _game.terrain_states.cells_with(Terrain.TileState.COVER)


func _dig_in(cell: Vector2i) -> void:
	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	effect.states_added.assign([Terrain.TileState.COVER])
	_game.terrain_states.apply(effect)


# The bumps of a cover marker, in build order.
func _bumps_of(marker: Node3D) -> Array[Sprite3D]:
	var out: Array[Sprite3D] = []
	for child in marker.get_children():
		var sprite := child as Sprite3D
		if sprite != null:
			out.append(sprite)
	return out


func test_cover_dug_mid_turn_stands_up_without_a_turn_boundary() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var before := mirror.cover_marker_count()
	var cell := _a_cell_that_is_not_burning()
	_dig_in(cell)
	await _settle()
	assert_int(mirror.cover_marker_count()).override_failure_message(
			"a dug-in Cover tile did not reach the diorama").is_equal(before + 1)
	assert_int(mirror.cover_marker_count()).is_equal(_cover_cells().size())


func test_cover_stands_up_one_bump_per_drawn_cluster_at_its_own_place() -> void:
	# The dev's whole ask: THREE MUD BUMPS, not the icon rotating vertical. The count comes off
	# the ART, so this asserts the property rather than the number — more than one bump, each at
	# its own spot on the cell, each planted ON the surface. A single popped sprite of the whole
	# icon satisfies none of those, and that is exactly the outcome being ruled out.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var cell := _a_cell_that_is_not_burning()
	_dig_in(cell)
	await _settle()
	var marker := mirror.cover_marker_at(cell)
	assert_object(marker).override_failure_message("no marker for a covered cell").is_not_null()
	var bumps := _bumps_of(marker)
	assert_int(bumps.size()).override_failure_message(
			"cover popped as ONE sprite — the whole icon standing vertical is the thing this replaces"
	).is_greater(1)
	var seen: Array[Vector2] = []
	for bump in bumps:
		var spot := Vector2(bump.position.x, bump.position.z)
		assert_bool(seen.has(spot)).override_failure_message(
				"two bumps share a spot — the art's own places were not read").is_false()
		seen.append(spot)
		assert_float(bump.position.y).override_failure_message(
				"a bump hangs off the ground; a top-down icon's y is DEPTH, never height"
		).is_equal_approx(0.0, 0.001)
		# The density RELATIONSHIP, never a tuned number: the knob scales the art through
		# pixel_size, which is what keeps a bump's PLACE out of the knob's reach.
		assert_float(bump.pixel_size).is_equal_approx(
				mirror.cover_scale / BoardOverlays.ART_PIXELS_PER_CELL, 0.0001)


func test_the_cover_scale_knob_resizes_bumps_already_standing() -> void:
	# What makes it a knob rather than a value baked into whatever was built last: cover markers
	# are only rebuilt when the state changes, so a build-time read would need a re-dig to show.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var cell := _a_cell_that_is_not_burning()
	_dig_in(cell)
	await _settle()
	var bump := _bumps_of(mirror.cover_marker_at(cell))[0]
	var before := bump.pixel_size
	mirror.cover_scale = mirror.cover_scale * 2.0
	assert_float(bump.pixel_size).override_failure_message(
			"the knob does not reach bumps that are already standing").is_equal_approx(before * 2.0, 0.0001)


func test_cover_cleared_frees_its_bumps() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var cell := _a_cell_that_is_not_burning()
	_dig_in(cell)
	await _settle()
	assert_object(mirror.cover_marker_at(cell)).is_not_null()
	var effect := ResolvedCellEffect.new()
	effect.cell = cell
	effect.states_removed.assign([Terrain.TileState.COVER])
	_game.terrain_states.apply(effect)
	await _settle()
	assert_object(mirror.cover_marker_at(cell)).override_failure_message(
			"the reconcile adds but never removes").is_null()


func _a_tile_of_a_different_kind(cell: Vector2i) -> Dictionary:
	var current := GridUtils.get_terrain_kind_at_cell(_game.grid, cell)
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			var data := source.get_tile_data(coords, 0)
			if data == null or not data.has_custom_data("terrain_type"):
				continue
			var kind: int = data.get_custom_data("terrain_type")
			# VOID is excluded the same way NONE is: a tile that deliberately draws NO
			# column (#259) cannot serve a case asserting the paint produced a block.
			if kind != current and kind != Terrain.Kind.NONE and kind != Terrain.Kind.VOID:
				return {"source": source_id, "coords": coords}
	return {"source": -1, "coords": Vector2i.ZERO}


# The first tile of exactly this kind the tileset declares; source -1 = none authored.
func _a_tile_of_kind(wanted: Terrain.Kind) -> Dictionary:
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			var data := source.get_tile_data(coords, 0)
			if data != null and GridUtils.terrain_kind_of(data) == wanted:
				return {"source": source_id, "coords": coords}
	return {"source": -1, "coords": Vector2i.ZERO}


# --- #250: the SURFACE question -------------------------------------------------------------

# Every single-cell tile the tileset declares, in atlas order. The completeness cases and the
# fallback case all need to walk the real tileset rather than name coordinates that an atlas
# swap would invalidate.
func _declared_tiles(multi_cell: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			var is_multi := source.get_tile_size_in_atlas(coords) != Vector2i.ONE
			if is_multi == multi_cell:
				out.append({"source": source_id, "coords": coords})
	return out


# THE case #250 exists for. Four grass variants are one Terrain.Kind, so a board keyed on kind
# renders them as one repeated block — which is what the 3D did for every board ever loaded.
# Nothing else in this suite can see it: kind-keyed and atlas-keyed agree on every assertion
# that only ever looks at one tile per kind.
func test_two_tiles_of_one_kind_render_as_two_different_blocks() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var pair := _two_tiles_sharing_a_kind()
	assert_bool(not pair.is_empty()).override_failure_message(
			"the tileset has no kind with two single-cell tiles; the case is vacuous").is_true()

	var board := _scene.get_node("Board") as GridMap
	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	var a: Vector2i = cells[0]
	var b: Vector2i = cells[1]
	_game.grid.paint(a, pair[0].source, pair[0].coords)
	_game.grid.paint(b, pair[1].source, pair[1].coords)
	await _settle()

	var item_a := board.get_cell_item(_surface_of(a))
	var item_b := board.get_cell_item(_surface_of(b))
	assert_int(item_a).override_failure_message(
			"two tiles of the same kind (%s and %s) render as the SAME block — the board is still keyed on Kind" \
			% [pair[0].coords, pair[1].coords]).is_not_equal(item_b)


# Two single-cell tiles that share a Terrain.Kind, or [] if the tileset offers none.
func _two_tiles_sharing_a_kind() -> Array[Dictionary]:
	var by_kind: Dictionary[int, Array] = {}
	var tiles: TileSet = _game.grid.tile_set
	for entry in _declared_tiles(false):
		var source := tiles.get_source(entry.source) as TileSetAtlasSource
		var kind := GridUtils.terrain_kind_of(source.get_tile_data(entry.coords, 0))
		if kind == Terrain.Kind.NONE:
			continue
		if not by_kind.has(kind):
			by_kind[kind] = []
		by_kind[kind].append(entry)
		if by_kind[kind].size() == 2:
			return [by_kind[kind][0], by_kind[kind][1]]
	return []


# Law-style, beside test_every_kind_is_mapped_or_declared_skip: the generated meshlib must cover
# every single-cell tile the brush can paint. A tile with no block of its own is not broken —
# it falls back — but it is silently back to kind-keyed rendering, which is the bug this closes.
func test_every_single_cell_tile_has_a_block_of_its_own() -> void:
	var board := _scene.get_node("Board") as GridMap
	var library := board.mesh_library
	var missing: PackedStringArray = []
	for entry in _declared_tiles(false):
		var wanted := BoardMirror.tile_item_name(entry.source, entry.coords)
		if library.find_item_by_name(wanted) < 0:
			missing.append(wanted)
	assert_int(missing.size()).override_failure_message(
			"%d declared tiles have no block: %s — rerun tools/lookdev/gen_lookdev_assets.gd --meshlib" \
			% [missing.size(), ", ".join(missing)]).is_equal(0)


# The declared fallback, and the one thing it must never do. A multi-cell tile is skipped by the
# generator on purpose (its art is taller than a cell and would squash onto a 1x1 top face), so
# it lands on its Kind block — NOT on INVALID_CELL_ITEM, which would be a hole in the board where
# the 2D shows a tile.
func test_a_tile_with_no_block_of_its_own_falls_back_to_its_kind() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var multi := _declared_tiles(true)
	assert_bool(not multi.is_empty()).override_failure_message(
			"the tileset declares no multi-cell tile; the case is vacuous").is_true()

	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	var entry: Dictionary = multi[0]
	_game.grid.paint(cell, entry.source, entry.coords)
	await _settle()

	var item := board.get_cell_item(_surface_of(cell))
	assert_int(item).override_failure_message(
			"a skipped tile left the cell EMPTY — the 2D paints a tile there and the 3D shows a hole" \
			).is_not_equal(GridMap.INVALID_CELL_ITEM)
	var kind := GridUtils.get_terrain_kind_at_cell(_game.grid, cell)
	assert_int(item).is_equal(BoardMirror.KIND_TO_ITEM.get(kind, BoardMirror.FALLBACK_ITEM))


# --- #255: props stand up --------------------------------------------------------------------

# Tiles carrying stands_up (or not), in atlas order. Derived from the tileset so an atlas swap
# cannot invalidate a hardcoded coordinate.
func _tiles_that_stand(standing: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			if GridUtils.stands_up_of(source.get_tile_data(coords, 0)) == standing:
				out.append({"source": source_id, "coords": coords})
	return out


# Tiles carrying one specific shape, in atlas order. The shape-blind _tiles_that_stand above stays
# for the cases that only care WHETHER a tile stands; a case asserting HOW it is built must name
# the shape, or it silently depends on which tile the atlas happens to list first.
func _tiles_with_shape(shape: GridUtils.PropShape) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			if GridUtils.prop_shape_of(source.get_tile_data(coords, 0)) == shape:
				out.append({"source": source_id, "coords": coords})
	return out


# Every tile in the sheet, in atlas order, each entry carrying its atlas SIZE — the shape-blind walk
# the three filters above are specialisations of. It exists because #342 gave every 1x1 tile a cap,
# so "which tiles does this rule cover?" stopped being answerable by whether a tile stands up.
func _all_tiles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			out.append({"source": source_id, "coords": coords,
					"size": source.get_tile_size_in_atlas(coords)})
	return out


# Tiles whose ART spans more than one atlas cell — the class the meshlib generator skips outright,
# and so the one that genuinely reaches BoardMirror's cap fallback (#342). Asked of the SIZE and not
# of `prop_shape`: a standing tile has had a cap of its own since #342, so a shape-based pick here
# would be asserting the ordinary path while claiming to assert the fallback.
func _tiles_bigger_than_one_cell() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for tile in _all_tiles():
		if tile.size != Vector2i.ONE:
			out.append(tile)
	return out


func _tile_named(name: String) -> Dictionary:
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			if GridUtils.authored_tile_display_name(source.get_tile_data(coords, 0)) == name:
				return {"source": source_id, "coords": coords}
	return {}


func _light_under(node: Node3D) -> OmniLight3D:
	for child in node.get_children():
		var light := child as OmniLight3D
		if light != null:
			return light
	return null


# THE case #255 exists for. Before it, a tree was painted flat into the ground it should be
# standing on; the fix is only real if a stands_up tile produces a standing node and a ground
# tile produces none — the second half matters as much, or "props stand up" degenerates into
# "everything stands up".
func test_a_standing_tile_stands_up_and_a_ground_tile_does_not() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var standing := _tiles_that_stand(true)
	var flat := _tiles_that_stand(false)
	assert_bool(not standing.is_empty()).override_failure_message(
			"no tile carries stands_up; the case is vacuous").is_true()

	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	var prop_cell: Vector2i = cells[0]
	var ground_cell: Vector2i = cells[1]
	_game.grid.paint(prop_cell, standing[0].source, standing[0].coords)
	_game.grid.paint(ground_cell, flat[0].source, flat[0].coords)
	await _settle()

	assert_object(mirror.prop_at(prop_cell)).override_failure_message(
			"a stands_up tile did not stand up — it is still painted flat into the ground").is_not_null()
	assert_object(mirror.prop_at(ground_cell)).override_failure_message(
			"a GROUND tile stood up; stands_up is not being read").is_null()


# The other half of standing up: the cell's top face must go back to being ground, or the tree
# renders twice — once flat under itself and once standing. Asserted against the SOURCE atlas
# rather than against a colour: a prop's baked region must DIFFER from its art (the art was left
# off), while an opaque ground tile's must match it exactly (nothing was left off).
func test_a_prop_cell_bakes_ground_not_the_prop() -> void:
	var board := _scene.get_node("Board") as GridMap
	var tiles: TileSet = _game.grid.tile_set
	var source_id := tiles.get_source_id(0)
	var source := tiles.get_source(source_id) as TileSetAtlasSource
	var baked := _baked_atlas(board, source_id)
	assert_object(baked).override_failure_message("the meshlib carries no baked atlas").is_not_null()
	var art := source.texture.get_image()
	if art.is_compressed():
		art.decompress()

	# The prop must be an OPAQUE one, and that is not a detail — it is the whole reason this case
	# has teeth. The art is BLENDED over the kind base, so wherever the art is transparent the bake
	# shows the base through it and the regions differ no matter what. A 43%-open tile (Tree, which
	# this case used until #264) therefore cannot match its art even when the bug is present:
	# measured by falsification, a mutant that baked every prop's art passed against it. Picking the
	# most opaque standing tile off the tileset keeps that true through an atlas swap.
	var prop := _most_opaque_tile_baked_as_bare_ground(source, art)
	assert_bool(not prop.is_empty()).override_failure_message("no standing tile; the case is vacuous").is_true()
	assert_int(prop.clear).override_failure_message(
			"the most opaque standing tile still has %s see-through pixels — this case cannot tell a " \
			% [prop.clear] + "baked prop from a based one, and would pass against the bug").is_equal(0)
	assert_bool(_regions_match(baked, art, source.get_tile_texture_region(prop.coords, 0))) \
			.override_failure_message("the prop's own art is baked onto its top face — it will render twice") \
			.is_false()

	var ground := _tile_named("Grass Basic")
	assert_bool(not ground.is_empty()).override_failure_message("no grass tile; the case is vacuous").is_true()
	assert_bool(_regions_match(baked, art, source.get_tile_texture_region(ground.coords, 0))) \
			.override_failure_message("a GROUND tile lost its art — stands_up is being read too broadly") \
			.is_true()


# The baked ground atlas for ONE source. The generator writes one atlas PER SOURCE
# (`ground_atlas_%d`), so since #891 put a second source in the tileset "the baked atlas" stopped
# being a question with one answer: a tile's region coords are relative to its OWN sheet, and
# reading them out of another source's atlas compares a tile against whatever happens to sit at
# those coords over there. It took the first source before that and was right only by there being
# one.
func _baked_atlas(board: GridMap, source_id: int) -> Image:
	var prefix := "tile_%d_" % source_id
	for id: int in board.mesh_library.get_item_list():
		if not board.mesh_library.get_item_name(id).begins_with(prefix):
			continue
		var material := board.mesh_library.get_item_mesh(id).surface_get_material(0) as StandardMaterial3D
		if material == null or material.albedo_texture == null:
			return null
		return material.albedo_texture.get_image()
	return null


# The tile baked as BARE GROUND with the fewest see-through pixels, and how many it has. Measured
# rather than named, so the case above states its own precondition instead of trusting a tile to
# stay opaque.
#
# TUFT is excluded, and inline rather than behind a predicate because this is the only caller that
# wants the distinction: a tuft stands up like a prop but its top face is SPECKLED rather than left
# as the kind base (#280), and being 100% opaque grass it would otherwise win this search and quietly
# move the case off the props it is about.
func _most_opaque_tile_baked_as_bare_ground(source: TileSetAtlasSource, art: Image) -> Dictionary:
	var best: Dictionary = {}
	for i in source.get_tiles_count():
		var coords := source.get_tile_id(i)
		if source.get_tile_size_in_atlas(coords) != Vector2i.ONE:
			continue
		var data := source.get_tile_data(coords, 0)
		if not GridUtils.stands_up_of(data) \
				or GridUtils.prop_shape_of(data) == GridUtils.PropShape.TUFT:
			continue
		var clear := _clear_pixels(art, source.get_tile_texture_region(coords, 0))
		if best.is_empty() or clear < int(best.clear):
			best = {"coords": coords, "clear": clear}
	return best


# How many pixels of a region are not fully opaque. The measurement both bake cases state their own
# precondition with: a see-through tile is blended over its kind base, so its baked region differs
# from its art whatever the code does.
func _clear_pixels(art: Image, region: Rect2i) -> int:
	var clear := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if art.get_pixel(x, y).a < 1.0:
				clear += 1
	return clear


func _regions_match(a: Image, b: Image, region: Rect2i) -> bool:
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				return false
	return true


# The multi-cell case 5a could not serve: a 1x2 lantern is 16x32 of art, which cannot go onto a
# 1x1 top face un-squashed but is exactly what a billboard is for. Two cells tall, measured in
# world units off the sprite's own density rather than from a pinned number.
func test_the_lantern_stands_two_cells_tall() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var lantern := _tile_named("Lantern")
	assert_bool(not lantern.is_empty()).override_failure_message("no Lantern tile; the case is vacuous").is_true()

	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, lantern.source, lantern.coords)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var prop := mirror.prop_at(cell)
	assert_object(prop).override_failure_message("the lantern did not stand up").is_not_null()
	var sprite := prop.get_child(0) as Sprite3D
	assert_object(sprite).is_not_null()
	# TALLER THAN ONE CELL is the property, not exactly two. The point of this case is that
	# multi-cell art survives instead of being cropped onto a 1x1 face — and since the sprite is now
	# planted by its DRAWN pixels rather than by its region, the exact height is the art's, not the
	# region's. Asserted against the art itself so a crop-to-one-cell mutant still reds it.
	var height: float = sprite.texture.region.size.y * sprite.pixel_size
	assert_bool(height > BoardSpace.CELL_SIZE * 1.05).override_failure_message(
			"the lantern stands %s cells tall — its multi-cell art was cropped to a single cell" \
			% [height / BoardSpace.CELL_SIZE]).is_true()
	var source := _game.grid.tile_set.get_source(lantern.source) as TileSetAtlasSource
	var drawn := _opaque_bounds(_readable(source.texture), source.get_tile_texture_region(lantern.coords, 0))
	assert_float(height).override_failure_message(
			"the lantern is %s tall but its art measures %s" \
			% [height, drawn.size.y * sprite.pixel_size]) \
			.is_equal_approx(drawn.size.y * sprite.pixel_size, 0.001)


# The lamp floated for months and nobody could say why: the quad was planted correctly and its ART
# was not. A tile region may carry transparent padding — the lantern's stops 5 rows above its
# region's bottom edge — so planting by the REGION leaves the visible sprite hanging 5/16 of a cell
# in the air. Stated as a property of every billboard rather than as that one measurement.
func test_a_billboard_is_planted_by_its_art_not_by_its_region() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var tiles: TileSet = _game.grid.tile_set
	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	var checked := 0
	for entry in _tiles_with_shape(GridUtils.PropShape.BILLBOARD):
		var cell: Vector2i = cells[checked]
		_game.grid.paint(cell, entry.source, entry.coords)
		await _settle()
		var sprite := mirror.prop_at(cell).get_child(0) as Sprite3D
		assert_object(sprite).override_failure_message("a BILLBOARD tile did not build a sprite").is_not_null()
		var source := tiles.get_source(entry.source) as TileSetAtlasSource
		var art := _readable(source.texture)
		var region := Rect2i(sprite.texture.region)
		var drawn := 0
		for x in range(region.position.x, region.end.x):
			if art.get_pixel(x, region.end.y - 1).a >= 0.5:
				drawn += 1
		assert_int(drawn).override_failure_message(
				"'%s' is planted by a rectangle whose bottom row is empty — its art floats above " \
				% [GridUtils.authored_tile_display_name(source.get_tile_data(entry.coords, 0))] \
				+ "the tile instead of standing on it").is_greater(0)
		checked += 1
	assert_int(checked).override_failure_message(
			"no BILLBOARD tiles authored; the case is vacuous").is_greater(0)


func _readable(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	return image


# Test the WIRE: a light rule nothing reads looks exactly like a rule with no entries. The negative
# half is what gives it teeth — every prop lighting up would also pass the first, so the pairing must
# be two things that BOTH stand up and differ only in whether they glow.
#
# The pair is DERIVED from the tileset's own prop_lit column since #272 slice 2, where the rule moved
# off BoardMirror's LIT_PROPS name list. That is also what took the last authored name out of this
# case: it used to ask for "Lantern" and "Tree" by name, i.e. pin content the dev may re-author.
func test_an_object_authored_as_lit_carries_a_light_and_an_unlit_one_does_not() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var lit := _object_tile(true)
	var unlit := _object_tile(false)
	assert_bool(not lit.is_empty() and not unlit.is_empty()).override_failure_message(
			"the tileset has no lit object, or no unlit one; the case is vacuous").is_true()

	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	_game.grid.paint(cells[0], lit.source_id, lit.coords)
	_game.grid.paint(cells[1], unlit.source_id, unlit.coords)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	assert_object(_light_under(mirror.prop_at(cells[0]))).override_failure_message(
			"an object authored prop_lit casts no light — the column is inert").is_not_null()
	assert_object(_light_under(mirror.prop_at(cells[1]))).override_failure_message(
			"an unlit object casts light — every prop is lit, so the column is not being read").is_null()


# The first object tile whose prop_lit says what we are looking for, or {}.
func _object_tile(lit: bool) -> Dictionary:
	for entry: Dictionary in ObjectKnobs.object_tiles(_game.grid.tile_set):
		if GridUtils.prop_lit_of(entry["data"]) == lit:
			return entry
	return {}


# lights() keeps its list between calls (#1525), so every door that brings a prop or a fire, or takes
# one away, must say so. Each step holds the kept list against a fresh walk, in order; the camera's
# hide is asked live, so its steps prove the filter rather than the list.
func test_the_lamp_list_follows_every_door_that_moves_a_lamp() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var lit := _object_tile(true)
	var unlit := _object_tile(false)
	assert_bool(not lit.is_empty() and not unlit.is_empty()).override_failure_message(
			"the tileset has no lit object, or no unlit one; the case is vacuous").is_true()
	var burning := _burning()
	var bare: Array[Vector2i] = []
	for cell: Vector2i in _game.grid.get_used_cells():
		if not burning.has(cell):
			bare.append(cell)
	var prop_cell := bare[0]
	var fire_cell := bare[1]
	_assert_lamps_current(mirror, "loading Prolog")

	_game.grid.paint(prop_cell, lit.source_id, lit.coords)
	await _settle()
	_assert_lamps_current(mirror, "painting a lit object")
	var lamp := _light_under(mirror.prop_at(prop_cell))
	assert_bool(mirror.lights().has(lamp)).override_failure_message(
			"a painted lamp is not listed").is_true()
	_game.grid.paint(prop_cell, unlit.source_id, unlit.coords)
	await _settle()
	_assert_lamps_current(mirror, "replacing it with an unlit object")
	_game.grid.paint(prop_cell, lit.source_id, lit.coords)
	await _settle()
	_assert_lamps_current(mirror, "painting the lit object back")

	lamp = _light_under(mirror.prop_at(prop_cell))
	var none: Dictionary[Vector2i, bool] = {}
	var hidden: Dictionary[Vector2i, bool] = {prop_cell: true}
	var floor_row := mirror.floor_row_of(_game.board_heights)
	mirror.set_camera_hidden(none, hidden, _game.grid, _game.board_heights, floor_row)
	_assert_lamps_current(mirror, "the camera hiding it")
	assert_bool(mirror.lights().has(lamp)).override_failure_message(
			"a lamp the camera hid is still listed").is_false()
	mirror.set_camera_hidden(none, none, _game.grid, _game.board_heights, floor_row)
	_assert_lamps_current(mirror, "the camera showing it again")
	assert_bool(mirror.lights().has(lamp)).override_failure_message(
			"a lamp the camera showed again is not listed").is_true()

	mirror.drop_prop_at(prop_cell)
	_assert_lamps_current(mirror, "dropping that prop")
	_scene.rebuild()
	_assert_lamps_current(mirror, "rebuilding after the drop")
	mirror.drop_props()
	_assert_lamps_current(mirror, "dropping every prop")
	_scene.rebuild()
	_assert_lamps_current(mirror, "rebuilding every prop")
	_game.grid.erase(prop_cell)
	await _settle()
	_assert_lamps_current(mirror, "erasing the cell")

	var effect := ResolvedCellEffect.new()
	effect.cell = fire_cell
	effect.states_added.assign([Terrain.TileState.BURNING])
	_game.terrain_states.apply(effect)
	await _settle()
	_assert_lamps_current(mirror, "lighting a fire")
	assert_bool(mirror.lights().has(_light_under(mirror.fire_marker_at(fire_cell)))).override_failure_message(
			"a fire's lamp is not listed").is_true()
	var range_was := mirror.flame_light_range
	mirror.flame_light_range = range_was + 1.0
	_assert_lamps_current(mirror, "dragging a fire knob")
	mirror.flame_light_range = range_was
	_assert_lamps_current(mirror, "putting the knob back")
	effect = ResolvedCellEffect.new()
	effect.cell = fire_cell
	effect.states_removed.assign(_game.terrain_states.states_at(fire_cell))
	_game.terrain_states.apply(effect)
	await _settle()
	_assert_lamps_current(mirror, "putting the fire out")


# The kept list against a fresh walk of the stores. Validity first, while the list claims to be
# current (a stale one still holds what it will drop): a light freed under a list nobody marked stale
# would otherwise fail as an engine error rather than a message.
func _assert_lamps_current(mirror: BoardMirror, step: String) -> void:
	for light in [] if mirror._lamps_stale else mirror._lamp_candidates:
		assert_bool(is_instance_valid(light)).override_failure_message(
				"after %s the kept lamp list holds a freed lamp" % step).is_true()
		if not is_instance_valid(light):
			return
	var kept := mirror.lights()
	mirror._lamps_stale = true
	var walked := mirror.lights()
	assert_array(kept).override_failure_message(
			"after %s the kept lamp list is not what a fresh walk finds: %s, not %s" % [step, kept, walked]
			).is_equal(walked)


# A per-TYPE field only reaches the board if something invalidates what is already standing:
# _reconcile_prop's diff key is the TILE, so a prop whose tile is unchanged is deliberately left
# alone — correct for painting, and blind to the tile itself gaining a value. This is the #308 shape
# and drop_props is the same answer, invalidate at the source.
func test_dropping_props_makes_the_next_reconcile_rebuild_them() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var standing := _tiles_that_stand(true)
	assert_bool(not standing.is_empty()).override_failure_message(
			"no standing tiles; the case is vacuous").is_true()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, standing[0].source, standing[0].coords)
	await _settle()
	var first := mirror.prop_at(cell)
	assert_object(first).is_not_null()

	mirror.drop_props()
	_scene.rebuild()
	var second := mirror.prop_at(cell)
	assert_object(second).override_failure_message(
			"the prop did not come back after being dropped").is_not_null()
	assert_object(second).override_failure_message(
			"the same node is still standing — a changed field would never reach the board"
			).is_not_same(first)


# A prop REPLACED on a cell must be rebuilt, and a prop merely re-seen must be left standing.
# The second half cannot be seen through prop_count(), which is why the pin is node identity —
# the same lesson the fire markers already carry.
func test_a_prop_is_rebuilt_only_when_its_tile_changes() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var standing := _tiles_that_stand(true)
	assert_bool(standing.size() >= 2).override_failure_message(
			"fewer than two standing tiles; the case is vacuous").is_true()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	_game.grid.paint(cell, standing[0].source, standing[0].coords)
	await _settle()
	var first := mirror.prop_at(cell)
	assert_object(first).is_not_null()

	await _settle()   # reconciled again, same tile
	assert_object(mirror.prop_at(cell)).override_failure_message(
			"the prop is rebuilt every frame").is_same(first)

	_game.grid.paint(cell, standing[1].source, standing[1].coords)
	await _settle()
	assert_object(mirror.prop_at(cell)).override_failure_message(
			"painting a DIFFERENT prop left the old one standing").is_not_same(first)

	_game.grid.erase(cell)
	await _settle()
	assert_object(mirror.prop_at(cell)).override_failure_message(
			"erasing the tile left its prop standing").is_null()


# Props sort against units by DEPTH, not by a hand-maintained priority — which is only true while
# they write depth. Cut-out alpha in the opaque pass is what buys that, so it is the property
# worth pinning rather than the render layer (nothing culls by layer in this project).
func test_props_write_depth_so_units_sort_against_them() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var standing := _tiles_with_shape(GridUtils.PropShape.BILLBOARD)
	assert_bool(not standing.is_empty()).override_failure_message(
			"no BILLBOARD tile; the case is vacuous").is_true()
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, standing[0].source, standing[0].coords)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var sprite := mirror.prop_at(cell).get_child(0) as Sprite3D
	assert_int(sprite.alpha_cut).override_failure_message(
			"a prop that does not write depth loses its sort against unit sprites" \
			).is_equal(SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS)
	assert_int(sprite.layers).is_equal(BoardOverlays.WORLD_RENDER_LAYER)


# --- #264: solid props get real geometry -----------------------------------------------------

# The DEFAULT is the whole reason a retype from a bool was safe: every tile that was never authored
# has to keep reading as ground. A null TileData is the same question asked from the other end —
# item_for_cell reaches it on an empty cell.
func test_an_unauthored_tile_reads_flat() -> void:
	assert_int(GridUtils.prop_shape_of(null)).override_failure_message(
			"a tile with no data does not read FLAT — empty cells would sprout props" \
			).is_equal(GridUtils.PropShape.FLAT)
	var ground := _tile_named("Grass Basic")
	assert_bool(not ground.is_empty()).override_failure_message("no grass tile; the case is vacuous").is_true()
	var source := _game.grid.tile_set.get_source(ground.source) as TileSetAtlasSource
	assert_int(GridUtils.prop_shape_of(source.get_tile_data(ground.coords, 0))).override_failure_message(
			"an unauthored GROUND tile no longer reads FLAT — the retype changed what it means" \
			).is_equal(GridUtils.PropShape.FLAT)


# THE wire this issue exists for: the authored column has to reach the RENDERER, not merely be
# readable. Both halves matter — a mirror that built geometry for everything would pass the first
# assert alone, and that is exactly the failure #255 shipped in reverse.
func test_a_solid_tile_builds_geometry_and_a_thin_one_builds_a_sprite() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var crate := _tile_named("Crate")
	var tree := _tile_named("Tree")
	assert_bool(not crate.is_empty() and not tree.is_empty()).override_failure_message(
			"Crate or Tree missing from the tileset; the case is vacuous").is_true()

	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	_game.grid.paint(cells[0], crate.source, crate.coords)
	_game.grid.paint(cells[1], tree.source, tree.coords)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	assert_object(mirror.prop_at(cells[0]).get_child(0) as MeshInstance3D).override_failure_message(
			"a CUBE tile did not build geometry — it is still the billboard the dev rejected" \
			).is_not_null()
	assert_object(mirror.prop_at(cells[1]).get_child(0) as Sprite3D).override_failure_message(
			"a BILLBOARD tile built geometry — every prop is solid, so the column is not being read" \
			).is_not_null()


# A prop's mesh is sized by its ART's opaque bounds, not by the cell. Measured here from the atlas
# independently rather than read back off the generator, so the case can disagree with it: a rock
# is 32% clear, and a cell-wide box around it would be mostly air. The base sitting at y = 0 is the
# other half — the mesh is planted on the tile's top face, so a centred one would be half buried.
#
# PLANE is excluded, and the exclusion is the rule rather than a concession (#263): a wall is thin BY
# DEFINITION in the axis it does not run along, so a bound measured off its sprite is not what sizes
# it. The half of the rule a plane DOES obey — standing at y = 0 — is asserted in its own case below,
# so nothing is dropped by narrowing this one.
#
# The HEIGHT half is narrower still (#323): the art's vertical extent is a height only where the art
# is drawn UPRIGHT. A crate and a barrel are, so they are held to it exactly. A rock sprite is a
# top-down cluster of boulders whose rows are mostly DEPTH into the cell, so FACETED declares its own
# height instead — and what is asserted for it is the DESIGN, that a boulder is shorter than its own
# footprint is wide, which is precisely what the pillar violated. That survives any retune of
# FACETED_HEIGHT_OF_WIDTH below 1.0, so it pins the rule and not the feel value.
func test_a_prop_block_is_sized_by_its_art_not_by_the_cell() -> void:
	var board := _scene.get_node("Board") as GridMap
	var tiles: TileSet = _game.grid.tile_set
	var checked := 0
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		var art := source.texture.get_image()
		if art.is_compressed():
			art.decompress()
		for entry in _solid_entries(source, source_id):
			var item_name: String = BoardMirror.prop_item_name(source_id, entry.coords)
			var mesh := _mesh_named(board, item_name)
			assert_object(mesh).override_failure_message(
					"no geometry item '%s' — the generator skipped a solid tile" % item_name).is_not_null()
			var bounds := _opaque_bounds(art, source.get_tile_texture_region(entry.coords, 0))
			var aabb := mesh.get_aabb()
			var width := float(bounds.size.x) / GridUtils.TILE_SIZE
			if GridUtils.prop_shape_of(source.get_tile_data(entry.coords, 0)) \
					== GridUtils.PropShape.FACETED:
				# Not held to the art's vertical extent -- see the header. What it IS held to is
				# being squatter than its own footprint, the property a column cannot have.
				assert_bool(aabb.size.y < width).override_failure_message(
						"'%s' is %s tall against a %s footprint — a boulder that is taller than it " \
						% [item_name, aabb.size.y, width] + "is wide reads as a column (#323)") \
						.is_true()
			else:
				# HEIGHT is the exact one for upright art: a prism's cap sits at the full height
				# while its jittered footprint is INSCRIBED in the width, so only the vertical extent
				# is the measurement itself rather than something inside it.
				assert_float(aabb.size.y).override_failure_message(
						"'%s' is %s tall but its art measures %s — the bounds are not being read" \
						% [item_name, aabb.size.y, float(bounds.size.y) / GridUtils.TILE_SIZE]) \
						.is_equal_approx(float(bounds.size.y) / GridUtils.TILE_SIZE, 0.001)
			assert_bool(aabb.size.x <= width + 0.001) \
					.override_failure_message("'%s' is wider than its own art (%s vs %s)" \
					% [item_name, aabb.size.x, width]).is_true()
			assert_float(aabb.position.y).override_failure_message(
					"'%s' starts at y=%s — a prop must stand ON the tile, not sink into it" \
					% [item_name, aabb.position.y]).is_equal_approx(0.0, 0.001)
			checked += 1
	assert_int(checked).override_failure_message(
			"no solid tiles authored; the case is vacuous").is_greater(0)


func _solid_entries(source: TileSetAtlasSource, source_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in source.get_tiles_count():
		var coords := source.get_tile_id(i)
		if source.get_tile_size_in_atlas(coords) != Vector2i.ONE:
			continue
		var shape := GridUtils.prop_shape_of(source.get_tile_data(coords, 0))
		if shape == GridUtils.PropShape.PLANE:
			continue   # sized by the wall convention, not by its art — see the caller
		if GridUtils.SOLID_SHAPES.has(shape):
			out.append({"source": source_id, "coords": coords})
	return out


func _mesh_named(board: GridMap, item_name: String) -> Mesh:
	for id: int in board.mesh_library.get_item_list():
		if board.mesh_library.get_item_name(id) == item_name:
			return board.mesh_library.get_item_mesh(id)
	return null


# The test's OWN measurement of the art's opaque extent — deliberately a second implementation, so
# the case is evidence about the generator rather than a restatement of it.
func _opaque_bounds(image: Image, region: Rect2i) -> Rect2i:
	var min_p := region.size
	var max_p := Vector2i(-1, -1)
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if image.get_pixel(x, y).a < 0.5:
				continue
			var p := Vector2i(x, y) - region.position
			min_p = Vector2i(mini(min_p.x, p.x), mini(min_p.y, p.y))
			max_p = Vector2i(maxi(max_p.x, p.x), maxi(max_p.y, p.y))
	if max_p.x < 0:
		return Rect2i(Vector2i.ZERO, region.size)
	return Rect2i(min_p, max_p - min_p + Vector2i.ONE)


# --- #274: generated side faces ---------------------------------------------------------------

# THE bug this issue exists for, stated directly. #264 put the whole texture on EVERY facet, because
# that texture was the tile's sprite and a sprite cannot wrap -- so a 10-sided pot rendered as ten
# overlapping copies of itself. Every facet must own a DISTINCT, contiguous, equal slice of the strip.
#
# The facet count is derived from the mesh rather than read from the generator's table: a prism's
# side surface is one 6-vertex quad plus one 3-vertex bottom-cap triangle per facet, so the vertex
# count is 9 per facet. That keeps the case independent of the constant it is checking.
func test_every_facet_of_a_prism_owns_a_distinct_slice_of_its_side_strip() -> void:
	var board := _scene.get_node("Board") as GridMap
	var checked := 0
	for entry in _prism_entries():
		var item_name: String = BoardMirror.prop_item_name(entry.source, entry.coords)
		var mesh := _mesh_named(board, item_name)
		assert_object(mesh).override_failure_message(
				"no geometry item '%s'" % item_name).is_not_null()
		var spans := _facet_spans(mesh)
		# How many facets there SHOULD be, read off the mesh rather than off the table this case
		# exists to check: the top surface is both caps, one apex triangle plus one foot triangle per
		# facet, so it holds exactly twice the facet count. A hardcoded floor here used to stand in
		# for that, and it silently encoded the old count of 7 (#323).
		var facets := _cap_triangles(mesh) / 2
		assert_int(facets).override_failure_message(
				"'%s' has %d cap triangles; a prism needs at least three sides" \
				% [item_name, facets * 2]).is_greater_equal(3)
		assert_int(spans.size()).override_failure_message(
				"'%s' cuts its side strip into %d slices for %d facets — the strip and the geometry " \
				% [item_name, spans.size(), facets] + "disagree about how many faces there are") \
				.is_equal(facets)

		var texel := 1.0 / _atlas_size(mesh).x
		var width: float = spans[0].y - spans[0].x
		for i in spans.size():
			# Non-overlapping: the whole failure was every facet sharing one span.
			if i > 0:
				assert_bool(spans[i].x >= spans[i - 1].y - texel).override_failure_message(
						"'%s' facets %d and %d overlap (%s vs %s) -- the strip is not being sliced" \
						% [item_name, i - 1, i, spans[i - 1], spans[i]]).is_true()
				# Contiguous: only the two half-texel insets may sit between neighbours.
				assert_bool(spans[i].x - spans[i - 1].y <= texel * 2.0).override_failure_message(
						"'%s' leaves a gap between facets %d and %d" % [item_name, i - 1, i]).is_true()
			# Equal: a wrap that is not evenly divided stretches some facets and squashes others.
			assert_bool(absf((spans[i].y - spans[i].x) - width) <= texel).override_failure_message(
					"'%s' facet %d is %s wide against %s for facet 0" \
					% [item_name, i, spans[i].y - spans[i].x, width]).is_true()
		checked += 1
	assert_int(checked).override_failure_message(
			"no FACETED or ROUND props authored; the case is vacuous").is_greater(0)


# The faces are GENERATED, but their colours are MEASURED -- that is what keeps #274 from
# contradicting #250 (the 3D shows the game's tiles). Every colour a prop wears must be one its own
# sprite contains, within one quantization bucket, since a palette shade is a bucket's mean.
func test_a_generated_face_only_wears_colours_from_its_own_sprite() -> void:
	var board := _scene.get_node("Board") as GridMap
	var tiles: TileSet = _game.grid.tile_set
	var bucket := 1.0 / 32.0   # the generator groups colours at 5 bits per channel
	var checked := 0
	for entry in _prism_entries():
		var source := tiles.get_source(entry.source) as TileSetAtlasSource
		var art := source.texture.get_image()
		if art.is_compressed():
			art.decompress()
		var mesh := _mesh_named(board, BoardMirror.prop_item_name(entry.source, entry.coords))
		var atlas := _baked_atlas(board, entry.source)
		var spans := _facet_spans(mesh)
		var size := _atlas_size(mesh)
		# Read exactly what the mesh points at: facet 0's own slice, inset a pixel off each edge so
		# the half-texel inset cannot put the sample on a neighbour.
		var from := int(spans[0].x * size.x) + 1
		var to := int(spans[0].y * size.x) - 1
		var rows := _uv_rows(mesh, size)
		var painted := _distinct_colours(atlas, Rect2i(Vector2i(from, rows.x + 1),
				Vector2i(maxi(1, to - from), maxi(1, rows.y - rows.x - 2))))
		var sprite := _distinct_colours(art, source.get_tile_texture_region(entry.coords, 0))
		assert_bool(not painted.is_empty()).override_failure_message("read no generated pixels").is_true()
		for c: Color in painted:
			assert_bool(_nearest_distance(c, sprite) <= bucket).override_failure_message(
					"a generated face wears %s, which is not a colour tile %s contains -- the " \
					% [c, entry.coords] + "palette is not being read off the art").is_true()
		checked += 1
	assert_int(checked).is_greater(0)


# #323: a rock read as a column, and the geometric fact behind that was a single straight run from a
# wide base to a narrow top — a truncated cone, which is what any TWO-ring profile must be. A boulder
# is widest somewhere in its middle, so the widest ring is neither the bottom one nor the top one.
#
# Asserted as a property of the vertices, never against the profile table: a case that restated the
# numbers would agree with any shape the generator happened to build, including the pillar.
#
# ROUND rides along on purpose — the barrel earned the same silhouette in #279, so the property is
# genuinely shared and a case that held it for only one shape would be the narrower claim.
func test_a_prism_is_widest_between_its_base_and_its_crown() -> void:
	var board := _scene.get_node("Board") as GridMap
	var checked := 0
	for entry in _prism_entries():
		var item_name: String = BoardMirror.prop_item_name(entry.source, entry.coords)
		var mesh := _mesh_named(board, item_name)
		assert_object(mesh).override_failure_message("no geometry item '%s'" % item_name).is_not_null()
		var verts: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		var top := 0.0
		for v in verts:
			top = maxf(top, v.y)
		assert_float(top).override_failure_message(
				"'%s' has no height at all" % item_name).is_greater(0.0)

		var widest_y := 0.0
		var widest := -1.0
		for v in verts:
			var r := Vector2(v.x, v.z).length()
			if r > widest:
				widest = r
				widest_y = v.y
		assert_bool(widest_y > 0.0).override_failure_message(
				"'%s' is widest at its base (y=%s of %s) — that is a truncated cone, which is the " \
				% [item_name, widest_y, top] + "shape that reads as a column (#323)").is_true()
		assert_bool(widest_y < top).override_failure_message(
				"'%s' is widest at its crown (y=%s of %s) — a prism standing on its narrow end" \
				% [item_name, widest_y, top]).is_true()
		checked += 1
	assert_int(checked).override_failure_message(
			"no FACETED or ROUND props authored; the case is vacuous").is_greater(0)


# Triangles on the top surface, which carries BOTH caps and nothing else (#279) — so it is two per
# facet, and that is how a case can know the facet count without reading the generator's table.
func _cap_triangles(mesh: Mesh) -> int:
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return verts.size() / 3


func _prism_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			if source.get_tile_size_in_atlas(coords) != Vector2i.ONE:
				continue
			var shape := GridUtils.prop_shape_of(source.get_tile_data(coords, 0))
			if shape == GridUtils.PropShape.FACETED or shape == GridUtils.PropShape.ROUND:
				out.append({"source": source_id, "coords": coords})
	return out


# Each facet's [min u, max u], read off the side surface as the set of DISTINCT triangle u-spans.
#
# Derived rather than counted: a facet is one quad per profile band, so the vertices-per-facet is
# whatever the mesh's silhouette needs and cannot be assumed. What IS structural is that the side
# surface holds facet quads and nothing else — both caps live on the top surface — so every triangle
# spans exactly one facet's slice, and the distinct spans ARE the facets. That keeps the case
# independent of the facet table it exists to check.
func _facet_spans(mesh: Mesh) -> Array[Vector2]:
	var uvs: PackedVector2Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV]
	var spans: Array[Vector2] = []
	for t in uvs.size() / 3:
		var lo := 1.0
		var hi := 0.0
		for k in 3:
			var u := uvs[t * 3 + k].x
			lo = minf(lo, u)
			hi = maxf(hi, u)
		var seen := false
		for s: Vector2 in spans:
			if absf(s.x - lo) < 0.0001 and absf(s.y - hi) < 0.0001:
				seen = true
				break
		if not seen:
			spans.append(Vector2(lo, hi))
	spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	return spans


# The vertical extent of the side strip in atlas pixels, taken from the same surface.
func _uv_rows(mesh: Mesh, size: Vector2) -> Vector2i:
	var uvs: PackedVector2Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_TEX_UV]
	var lo := 1.0
	var hi := 0.0
	for uv in uvs:
		lo = minf(lo, uv.y)
		hi = maxf(hi, uv.y)
	return Vector2i(int(lo * size.y), int(hi * size.y))


func _atlas_size(mesh: Mesh) -> Vector2:
	var material := mesh.surface_get_material(1) as StandardMaterial3D
	return Vector2(material.albedo_texture.get_size())


func _distinct_colours(image: Image, region: Rect2i) -> Array[Color]:
	var seen: Dictionary[Color, bool] = {}
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var c := image.get_pixel(x, y)
			if c.a >= 0.5:
				seen[Color(c.r, c.g, c.b)] = true
	return seen.keys()


func _nearest_distance(c: Color, palette: Array[Color]) -> float:
	var best := 1.0
	for p: Color in palette:
		best = minf(best, maxf(absf(c.r - p.r), maxf(absf(c.g - p.g), absf(c.b - p.b))))
	return best


func test_the_flame_never_sits_in_the_ground_plane() -> void:
	# A QuadMesh is centred on its origin, so a 0.7-tall flame lifted 0.35 has its BOTTOM EDGE
	# at exactly y = 0 — coplanar with the tile top face it stands on. Harmless while the
	# flame did not write depth; the worst z-fighting on the board once it did. Clamped in
	# flame_base_lift, so this holds for any authored knob value, including a hostile one.
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	mirror.flame_writes_depth = true
	for lift in [0.0, 0.1, 0.35, 0.4, 2.0]:
		mirror.flame_lift = lift
		var bottom: float = mirror.flame_base_lift() - mirror.flame_size.y * 0.5
		assert_float(bottom).override_failure_message(
				"flame_lift %s puts the flame's bottom edge at %s — in/through the ground plane" \
				% [lift, bottom]).is_greater_equal(mirror.flame_ground_gap)
	# Non-vacuous: the clamp is doing work at the authored default, not just at absurd values.
	mirror.flame_lift = 0.35
	assert_float(mirror.flame_base_lift()).override_failure_message(
			"the clamp is inert at the value that caused the bug").is_greater(0.35)

	# ...and with depth off — the shipped default — the authored lift stands untouched, so
	# the flame renders exactly as it did before #236 rather than approximately.
	mirror.flame_writes_depth = false
	assert_float(mirror.flame_base_lift()).override_failure_message(
			"the clamp moved the flame even with depth-write off, so the revert is not exact" \
			).is_equal_approx(0.35, 0.0001)


# --- Elevation (#273) --------------------------------------------------------------

# All three drive the AUTHORITY (game.board_heights) and never call sync() themselves — the same
# rule the #231 live cases follow, so a mirror that only works when a test pokes it goes red.

func test_a_raised_cell_fills_its_whole_column() -> void:
	# A terrace is a slab with a FACE, not a floating tile: under the surface block its buried block
	# (#1773) repeats down to the floor. A mirror that writes only the top leaves the board hovering.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	var surface := board.get_cell_item(_surface_of(cell))

	_game.board_heights.set_cell(cell, 4, Terrain.RampRise.NONE)
	await _settle()

	var top := BoardSpace.top_row_of(4)
	var mirror: BoardMirror = _scene._board_mirror
	for row in range(0, top + 1):
		assert_int(board.get_cell_item(BoardSpace.of_cell(cell, row))) \
			.override_failure_message("row %d of the column is missing" % row) \
			.is_equal(surface if row == top else mirror.buried_block_of(surface))
	assert_int(board.get_cell_item(BoardSpace.of_cell(cell, top + 1))) \
		.override_failure_message("the column runs past the height it was painted at") \
		.is_equal(GridMap.INVALID_CELL_ITEM)


func test_lowering_a_cell_clears_the_column_it_used_to_fill() -> void:
	# The stranding case: a 3-level cut leaves 3 orphans if the erase assumes one stale block.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.board_heights.set_cell(cell, 6, Terrain.RampRise.NONE)
	await _settle()

	_game.board_heights.set_cell(cell, 0, Terrain.RampRise.NONE)
	await _settle()

	for row in range(BoardSpace.top_row_of(0) + 1, BoardSpace.top_row_of(6) + 1):
		assert_int(board.get_cell_item(BoardSpace.of_cell(cell, row))) \
			.override_failure_message("row %d survived the cut" % row) \
			.is_equal(GridMap.INVALID_CELL_ITEM)


# The lowest row a cell's column occupies; 9999 when it holds nothing, which reads as a loud miss
# against any real floor rather than colliding with a legitimate negative row.
func _lowest_row_of(board: GridMap, cell: Vector2i) -> int:
	var lowest := 9999
	for c: Vector3i in board.get_used_cells():
		if c.x == cell.x and c.z == cell.y:
			lowest = mini(lowest, c.y)
	return lowest


func _rows_held(board: GridMap, cell: Vector2i) -> int:
	var held := 0
	for c: Vector3i in board.get_used_cells():
		if c.x == cell.x and c.z == cell.y:
			held += 1
	return held


func test_raising_the_floor_leaves_no_column_below_it() -> void:
	# The twin of the case above, one axis over. That one cuts a cell DOWN and strands the rows above
	# its new top; this raises the board FLOOR out from under rows that are already drawn. floor_row
	# is board-WIDE, so sinking one cell deepens EVERY column and raising it back re-floors every
	# column at once -- and #885 hangs each hole's shaft from the LIVE underside, so anything left
	# below that is terrain for the shaft to run through and tear against (#968).
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var mirror: BoardMirror = _scene._board_mirror
	var heights: BoardHeights = _game.board_heights
	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	assert_int(cells.size()).override_failure_message(
			"the mission painted fewer than two tiles, so this walks over nothing").is_greater(1)

	var sunk: Vector2i = cells[0]
	var neighbour: Vector2i = cells[1]
	var was: int = heights.elevation_at(sunk)
	heights.set_cell(sunk, mirror.floor_row_of(heights) - 6, Terrain.RampRise.NONE)
	await _settle()
	heights.set_cell(sunk, was, Terrain.RampRise.NONE)
	await _settle()

	var floor_row: int = mirror.floor_row_of(heights)
	# The cell that MOVED is the sharp one: sunk six units under the floor, its own column spanned
	# only its two rows down there, so what it strands is separated from the risen floor by a GAP --
	# the shape no "clear until the first gap" walk can reach from above.
	assert_int(_lowest_row_of(board, sunk)).override_failure_message(
			"the cell that was sunk and raised still holds rows beneath the floor") \
		.is_equal(floor_row)
	# ...and an untouched neighbour, whose stranded rows ARE contiguous with the floor.
	assert_int(_lowest_row_of(board, neighbour)).override_failure_message(
			"an untouched neighbour's column still reaches below the floor").is_equal(floor_row)
	# The property, over the whole board and stated as a relationship, so retuning any authored
	# height can never red it.
	for c: Vector3i in board.get_used_cells():
		assert_int(c.y).override_failure_message(
				"%s is drawn at row %d, below the board's floor of %d" % [c, c.y, floor_row]) \
			.is_greater_equal(floor_row)


func test_a_cell_turned_void_as_the_floor_rises_holds_nothing() -> void:
	# The same-tick race, and the one path the end-sweep's OTHER clause cannot answer: a PAINTED void
	# still has a tile, so `live` holds it and only the floor test reaches its rows. Measured
	# reachable before this was built (#968).
	_scene.load_mission(TERRACES)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var mirror: BoardMirror = _scene._board_mirror
	var heights: BoardHeights = _game.board_heights

	# Found by SCANNING, never by coordinate -- the board is authored content.
	var void_src := -1
	var void_coords := Vector2i.ZERO
	var ground: Array[Vector2i] = []
	for cell: Vector2i in _game.grid.get_used_cells():
		if GridUtils.is_void_at(_game.grid, cell):
			if void_src == -1:
				void_src = _game.grid.get_cell_source_id(cell)
				void_coords = _game.grid.get_cell_atlas_coords(cell)
		elif ground.size() < 2:
			ground.append(cell)
	assert_int(void_src).override_failure_message(
			"this board authors no VOID tile, so there is nothing to repaint a cell into") \
		.is_not_equal(-1)
	assert_int(ground.size()).override_failure_message(
			"this board has fewer than two ground cells to drive the race with").is_equal(2)

	var low: Vector2i = ground[0]
	var turning: Vector2i = ground[1]
	var was: int = heights.elevation_at(low)
	heights.set_cell(low, mirror.floor_row_of(heights) - 6, Terrain.RampRise.NONE)
	await _settle()

	# ONE frame, both edits: the floor rises AND the cell turns void, so it is reconciled down the
	# void branch against a floor that has already moved.
	heights.set_cell(low, was, Terrain.RampRise.NONE)
	_game.grid.paint(turning, void_src, void_coords)
	await _settle()

	assert_int(_rows_held(board, turning)).override_failure_message(
			"a cell that turned void as the floor rose still holds column rows").is_equal(0)


func test_erasing_the_lowest_cell_is_already_clean() -> void:
	# A CHARACTERIZATION, not a guard for the floor clause: an erased cell has no tile, so the
	# end-sweep's `live` half already clears every row it owns at any depth, and this case passes
	# with the floor test deleted. It is here because it is the brush gesture the dev actually makes.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var mirror: BoardMirror = _scene._board_mirror
	var heights: BoardHeights = _game.board_heights
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	heights.set_cell(cell, mirror.floor_row_of(heights) - 6, Terrain.RampRise.NONE)
	await _settle()
	# The brush's own pair: erase the tile, then prune the height that went with it (#245).
	_game.grid.erase(cell)
	heights.prune_groundless(func(c: Vector2i) -> bool: return GridUtils.has_ground(_game.grid, c))
	await _settle()

	assert_int(_rows_held(board, cell)).override_failure_message(
			"the erased cell still holds column rows").is_equal(0)


func test_a_ramp_puts_its_wedge_one_row_above_its_own_surface() -> void:
	# The off-by-one that is INVISIBLE on a flat board: a ramp whose elevation is its LOW side must
	# slope UP from its own surface, so its wedge sits on the row directly above it.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var mirror: BoardMirror = _scene._board_mirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	_game.board_heights.set_cell(cell, 2, Terrain.RampRise.NORTH)
	await _settle()

	assert_int(mirror.ramp_item(Terrain.UNITS_PER_LEVEL)).override_failure_message(
			"the meshlib has no '%s'; the case is vacuous"
			% BoardMirror.RAMP_ITEM_NAMES[Terrain.UNITS_PER_LEVEL]) \
		.is_not_equal(GridMap.INVALID_CELL_ITEM)
	# Which wedge is the cell's own question (#340); this case is only about WHERE it sits.
	assert_int(board.get_cell_item(BoardSpace.of_cell(cell, BoardSpace.top_row_of(2) + 1))) \
		.override_failure_message("the wedge is not one row above the ramp's own surface") \
		.is_equal(mirror.ramp_item_for_cell(_game.grid, cell, Terrain.UNITS_PER_LEVEL))


# #427 slice 2. The two halves of "a wedge is as many rows tall as it climbs", checked together
# because the second is what a gentler slope would have hidden: BoardPicker reads a column's height
# from which rows are OCCUPIED, so a 45 degree wedge that declared only its bottom row would be
# clickable to mid-slope. Asked of the real column rather than of _write_column's arithmetic.
func test_a_wedge_occupies_a_row_per_unit_it_climbs() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var mirror: BoardMirror = _scene._board_mirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	for climb in [1, Terrain.UNITS_PER_LEVEL]:
		_game.board_heights.set_cell(cell, 2, Terrain.RampRise.NORTH, climb)
		await _settle()
		var base := BoardSpace.top_row_of(2)
		assert_int(board.get_cell_item(BoardSpace.of_cell(cell, base + 1))) \
			.override_failure_message("climb %d: the wedge is not the one the cell asks for" % climb) \
			.is_equal(mirror.ramp_item_for_cell(_game.grid, cell, climb))
		for row in range(base + 2, base + climb + 1):
			assert_int(board.get_cell_item(BoardSpace.of_cell(cell, row))) \
				.override_failure_message(
					"climb %d: row %d is inside the wedge but reads as empty" % [climb, row]) \
				.is_equal(mirror.ramp_fill_item())
		assert_int(board.get_cell_item(BoardSpace.of_cell(cell, base + climb + 1))) \
			.override_failure_message("climb %d: the column runs past the wedge's top" % climb) \
			.is_equal(GridMap.INVALID_CELL_ITEM)


func test_a_cap_always_has_a_solid_block_directly_under_it() -> void:
	# The assumption the cap MESHES lean on, and until this case it held only by construction. A cap
	# draws nothing on its own floor plane -- that half of an outer corner's surface IS the top face
	# of the block below, which is why drawing both fought. Stop writing that block and the flat half
	# of every outer corner becomes a hole, with the meshes correct and nothing else red.
	#
	# Swept over the corner forms rather than checked on a ramp, because they are the ones that have
	# a flat half at all.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	for climb in [1, Terrain.UNITS_PER_LEVEL]:
		for form: Terrain.Form in [Terrain.Form.OUTER, Terrain.Form.INNER]:
			var mask: int = Terrain.CANONICAL_MASKS[form]
			_game.board_heights.set_corners(cell, Terrain.corners_of_form(2, mask, climb))
			await _settle()
			var under := BoardSpace.of_cell(cell, BoardSpace.top_row_of(2))
			assert_int(board.get_cell_item(under)).override_failure_message(
					"%s at climb %d: the row under its cap is empty, so the cap's floor plane has "
					% [BoardMirror.form_suffix(form), climb]
					+ "no ground drawing it").is_not_equal(GridMap.INVALID_CELL_ITEM)


# The first flat tile the generator actually emitted a ramp variant for. Asked of the LIBRARY rather
# than assumed: the generator skips multi-cell art, and a case that happened to pick a skipped tile
# would be asserting the FALLBACK while claiming to assert the variant.
func _tile_with_a_ramp_variant(board: GridMap) -> Dictionary:
	var names: Dictionary[String, bool] = {}
	for id in board.mesh_library.get_item_list():
		names[board.mesh_library.get_item_name(id)] = true
	for tile in _tiles_that_stand(false):
		if names.has(BoardMirror.ramp_item_name(tile.source, tile.coords, Terrain.UNITS_PER_LEVEL)):
			return tile
	return {}


func test_a_ramp_wears_the_tile_painted_on_it_rather_than_the_generic_wedge() -> void:
	# #340. Every ramp used to render as the one generated `dirt_ramp` whatever was painted under it,
	# so a stone ramp read as dirt. The is_not_equal half is the load-bearing one: without it this
	# passes against a ramp_item_for_cell that always falls back.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var mirror: BoardMirror = _scene._board_mirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	var tile := _tile_with_a_ramp_variant(board)
	assert_bool(tile.is_empty()).override_failure_message(
			"the meshlib emitted no per-tile ramp variant at all; the case is vacuous").is_false()

	_game.grid.paint(cell, tile.source, tile.coords)
	_game.board_heights.set_cell(cell, 0, Terrain.RampRise.NORTH)
	await _settle()

	var wedge := board.get_cell_item(BoardSpace.of_cell(cell, BoardSpace.top_row_of(0) + 1))
	assert_int(wedge).override_failure_message(
			"the wedge is not the one this cell's tile asks for"
			).is_equal(mirror.ramp_item_for_cell(_game.grid, cell, Terrain.UNITS_PER_LEVEL))
	assert_int(wedge).override_failure_message(
			"the ramp fell back to the generic dirt wedge instead of wearing its own tile"
			).is_not_equal(mirror.ramp_item(Terrain.UNITS_PER_LEVEL))


func test_a_tile_with_no_ramp_variant_falls_back_to_the_generic_wedge() -> void:
	# The fallback must be the dirt wedge rather than INVALID_CELL_ITEM, or the cell renders as a
	# hole. It is asked of a MULTI-CELL tile since #342, which is the case that genuinely has no cap:
	# art taller than a cell cannot go onto a 1x1 face un-squashed, so the generator skips those tiles
	# entirely and they get no block either. This case used to pick a STANDING tile, on the old rule
	# that only FLAT tiles were given a variant — that gate is gone, so a rock now wears its own
	# ground on a slope and asking it here would assert nothing.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror: BoardMirror = _scene._board_mirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	var oversized := _tiles_bigger_than_one_cell()
	assert_bool(oversized.is_empty()).override_failure_message(
			"the tileset declares no multi-cell tile; the case is vacuous").is_false()

	_game.grid.paint(cell, oversized[0].source, oversized[0].coords)
	await _settle()

	assert_int(mirror.ramp_item_for_cell(_game.grid, cell, Terrain.UNITS_PER_LEVEL)).override_failure_message(
			"a tile with no ramp variant did not fall back to the generic wedge"
			).is_equal(mirror.ramp_item(Terrain.UNITS_PER_LEVEL))


# The UV rect a surface actually occupies. Surface 0 is the top face and surface 1 the sides, for
# both _block_mesh and _ramp_mesh.
func _uv_bounds(mesh: Mesh, surface: int) -> Rect2:
	var uvs: PackedVector2Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
	var bounds := Rect2(uvs[0], Vector2.ZERO)
	for uv in uvs:
		bounds = bounds.expand(uv)
	return bounds


func test_a_ramp_variant_wears_the_same_atlas_REGIONS_its_block_does() -> void:
	# Found in play (#340): the wedge took a top_uv but no side_uv, so its sides fell back to the
	# whole 0..1 sheet. Harmless for dirt and stone, whose side material IS one tile -- but WATER
	# wears its own surface down the sides, where the material is the composited atlas, so every
	# water slope was papered with a copy of the entire tilesheet.
	#
	# A LAW over every emitted variant rather than a water case: both meshes are handed the same
	# pair by the same loop, so any divergence is the bug, and a tile that grows an atlas-backed
	# side later is covered without anyone remembering to add a case.
	#
	# It walked FLAT tiles only until #342, which is why it did not cover the variants that ticket
	# added — #342's own issue text had claimed it would cover them "for free". The block guard below
	# is what keeps the widened walk honest: a tile with no block is skipped rather than asserted.
	_scene.load_mission(PROLOG)
	await _settle()
	var lib: MeshLibrary = (_scene.get_node("Board") as GridMap).mesh_library
	var by_name: Dictionary[String, int] = {}
	for id in lib.get_item_list():
		by_name[lib.get_item_name(id)] = id

	# EVERY authorable climb, since #427 slice 2 emits one variant each: the gentle wedge is built by
	# the same call with the same pair, so a divergence there is the same bug one argument along.
	var checked := 0
	for tile in _all_tiles():
		var block: String = BoardMirror.tile_item_name(tile.source, tile.coords)
		if not by_name.has(block):
			continue
		var block_mesh: Mesh = lib.get_item_mesh(by_name[block])
		for climb: int in BoardMirror.RAMP_ITEM_NAMES:
			var ramp: String = BoardMirror.ramp_item_name(tile.source, tile.coords, climb)
			if not by_name.has(ramp):
				continue
			var ramp_mesh: Mesh = lib.get_item_mesh(by_name[ramp])
			for surface in [0, 1]:
				assert_vector(_uv_bounds(ramp_mesh, surface).size).override_failure_message(
						"%s surface %d spans a different atlas region than its block: %s vs %s"
						% [ramp, surface, _uv_bounds(ramp_mesh, surface), _uv_bounds(block_mesh, surface)]
						).is_equal_approx(_uv_bounds(block_mesh, surface).size, Vector2(0.001, 0.001))
			checked += 1
	assert_int(checked).override_failure_message(
			"no tile had BOTH a block and a ramp variant; the law is vacuous").is_greater(0)


func test_each_rise_points_the_wedges_high_side_the_way_it_names() -> void:
	# The orientation is DERIVED from Terrain.rise_direction, so this asserts the GEOMETRY rather
	# than a magic orthogonal index: rotating the authored wedge's high side by the basis the
	# mirror chose must land on the direction the rise names.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	for rise: Terrain.RampRise in [Terrain.RampRise.NORTH, Terrain.RampRise.EAST,
			Terrain.RampRise.SOUTH, Terrain.RampRise.WEST]:
		_game.board_heights.set_cell(cell, 0, rise)
		await _settle()
		var basis := board.get_cell_item_basis(BoardSpace.of_cell(cell, BoardSpace.top_row_of(0) + 1))
		var high := basis * BoardMirror.RAMP_MESH_HIGH_SIDE
		var want := Terrain.rise_direction(rise)
		assert_float(high.x).override_failure_message(
			"%s rises the wrong way on X" % Terrain.ramp_rise_display_name(rise)) \
			.is_equal_approx(float(want.x), 0.01)
		assert_float(high.z).override_failure_message(
			"%s rises the wrong way on Z" % Terrain.ramp_rise_display_name(rise)) \
			.is_equal_approx(float(want.y), 0.01)


# --- #263: oriented planes ---------------------------------------------------------------------

# Every tile authored PLANE in this atlas, with the mask it carries. A content law's input, so it is
# read off the tileset rather than listed here — the point is that an ATLAS SWAP cannot slip a
# directionless plane past the cases below.
func _plane_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			var data := source.get_tile_data(coords, 0)
			if GridUtils.prop_shape_of(data) != GridUtils.PropShape.PLANE:
				continue
			out.append({"source": source_id, "coords": coords,
					"edges": GridUtils.wall_edges_of(data),
					"data": data,
					"name": GridUtils.authored_tile_display_name(data)})
	return out


# WHICH of a wall's slabs wear the tile's OWN sprite is a fact about how this SHEET draws that
# material, and the meshlib generator is its only reader — so a wrong answer reddens nothing in a
# running game, it just bakes a wall you can see over (#554, and the artifact half is
# tests/law/test_a_wall_face_covers_its_slab.gd). Pinned per MATERIAL rather than per tile: a
# palisade is drawn face-on across and foreshortened along, masonry is drawn as a PLAN of its
# footprint in both axes, so its sprite is a picture of no wall at all.
func test_a_wooden_wall_wears_its_own_art_across_and_a_stone_one_wears_none() -> void:
	var wooden := 0
	var stone := 0
	for entry in _plane_entries():
		var data: TileData = entry["data"]
		var own := GridUtils.plane_own_art_edges(data)
		if GridUtils.terrain_kind_of(data) == Terrain.Kind.ROCK:
			stone += 1
			assert_int(own).override_failure_message(
					"'%s' is masonry — its art is a PLAN of the wall, so wearing it on a slab " \
					% entry["name"] + "bakes a floating ribbon").is_equal(0)
		else:
			wooden += 1
			assert_int(own).override_failure_message(
					"'%s' is a palisade, drawn face-on across — its east/west slabs must wear the " \
					% entry["name"] + "sprite, or a straight run stops reassembling un-squashed") \
					.is_equal(GridUtils.EW_EDGES)
	assert_bool(wooden > 0 and stone > 0).override_failure_message(
			"the sheet has no wall in both materials (%d wooden, %d stone); the case is vacuous" \
			% [wooden, stone]).is_true()


# A PLANE is real geometry, not the billboard #255 shipped and the dev rejected: *"the fences don't
# work at all."* The mirror needs no code of its own for this — the generator bakes each piece's
# orientation into that tile's mesh — so what this really pins is that PLANE reaches _make_prop_block
# rather than falling through to the sprite branch.
func test_a_plane_tile_builds_geometry_not_a_billboard() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var planes := _plane_entries()
	assert_bool(not planes.is_empty()).override_failure_message(
			"no PLANE tiles authored; the case is vacuous").is_true()

	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, planes[0].source, planes[0].coords)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var prop := mirror.prop_at(cell)
	assert_object(prop).override_failure_message("a PLANE tile did not stand up").is_not_null()
	assert_object(prop.get_child(0) as MeshInstance3D).override_failure_message(
			"a PLANE tile built a sprite — it is still the billboard a camera turns to face" \
			).is_not_null()


# The block twin of the tuft and cover knob cases, and it shipped MISSING (#264 → found in play
# 2026-08-16, "I can't see it changing things"). Props reconcile only when their tile changes, so a
# value read at build time is a slider that moves nothing until you repaint under it.
#
# Asserted as the knob's own RATIO, never a height: what a crate measures is the art's business
# (#323 above pins that), and doubling the knob must double whatever that came out as.
func test_the_block_height_knob_restretches_props_already_standing() -> void:
	_game.game_state = _game.GameState.DEV_MODE
	var solids := _any_solid_entry()
	assert_bool(not solids.is_empty()).override_failure_message(
			"no solid tiles authored; the case is vacuous").is_true()
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, solids.source, solids.coords)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var block := mirror.prop_at(cell).get_child(0) as MeshInstance3D
	assert_object(block).override_failure_message("a solid tile did not build a block").is_not_null()
	var before := block.scale.y
	mirror.block_height_scale = mirror.block_height_scale * 2.0
	assert_float(block.scale.y).override_failure_message(
			"the knob does not reach a block that is already standing — it is baked in at build time" \
			).is_equal_approx(before * 2.0, 0.0001)


# The first solid tile the tileset declares, or {} when it declares none.
func _any_solid_entry() -> Dictionary:
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		var entries := _solid_entries(source, source_id)
		if not entries.is_empty():
			return entries[0]
	return {}


# THE case #263 exists for, in the issue's own words: *a horizontal run and a vertical run must be
# visibly different.* A billboard cannot satisfy this from any angle, which is the whole ticket.
#
# Asserted as a RELATIONSHIP between each piece's authored mask and its geometry, never against a
# measured extent: a wall is thin across the axis it does not run along, so an east-west piece is thin
# in Z and a north-south one is thin in X. Nothing here pins PLANE_THICKNESS, so the dev can retune
# the look without reddening it — only IGNORING the mask reddens it.
func test_a_plane_is_thin_across_the_axis_it_runs_along() -> void:
	var board := _scene.get_node("Board") as GridMap
	var checked := 0
	for entry in _plane_entries():
		var item_name: String = BoardMirror.prop_item_name(entry.source, entry.coords)
		var mesh := _mesh_named(board, item_name)
		assert_object(mesh).override_failure_message(
				"no geometry item '%s' — the generator skipped a PLANE tile" % item_name).is_not_null()
		var size := mesh.get_aabb().size
		var runs_ew: bool = (entry.edges & GridUtils.EW_EDGES) != 0
		var runs_ns: bool = (entry.edges & GridUtils.NS_EDGES) != 0
		if runs_ew and not runs_ns:
			assert_bool(size.x > size.z).override_failure_message(
					"'%s' runs east-west but is not wider than it is deep (%s)" \
					% [entry.name, size]).is_true()
		elif runs_ns and not runs_ew:
			assert_bool(size.z > size.x).override_failure_message(
					"'%s' runs north-south but is not deeper than it is wide (%s)" \
					% [entry.name, size]).is_true()
		else:
			# A corner runs BOTH ways, so it is thin in neither — that is what makes it an L rather
			# than a wall, and it is the clause a "treat every plane as one axis" mutant cannot meet.
			assert_bool(absf(size.x - size.z) < 0.001).override_failure_message(
					"'%s' is a corner but reaches further one way than the other (%s)" \
					% [entry.name, size]).is_true()
		# The half of the block rule a plane still obeys: it stands ON the tile, never sunk into it.
		assert_float(mesh.get_aabb().position.y).override_failure_message(
				"'%s' starts at y=%s — a wall must stand on the tile" \
				% [entry.name, mesh.get_aabb().position.y]).is_equal_approx(0.0, 0.001)
		checked += 1
	assert_int(checked).override_failure_message(
			"no PLANE tiles authored; the case is vacuous").is_greater(0)


# The two straight runs must differ from EACH OTHER, not merely each match its own mask. Stated
# separately because the case above is satisfied by any consistent rule — including one that reads the
# mask and then builds every piece the same way, which is precisely the bug a billboard has.
func test_a_horizontal_run_and_a_vertical_run_are_different_meshes() -> void:
	var board := _scene.get_node("Board") as GridMap
	var ew: Array[Vector3] = []
	var ns: Array[Vector3] = []
	for entry in _plane_entries():
		var mesh := _mesh_named(board, BoardMirror.prop_item_name(entry.source, entry.coords))
		if mesh == null:
			continue
		if entry.edges == GridUtils.EW_EDGES:
			ew.append(mesh.get_aabb().size)
		elif entry.edges == GridUtils.NS_EDGES:
			ns.append(mesh.get_aabb().size)
	assert_bool(not ew.is_empty() and not ns.is_empty()).override_failure_message(
			"the atlas has no straight run in both axes; the case is vacuous").is_true()
	assert_bool(absf(ew[0].x - ns[0].x) > 0.001).override_failure_message(
			"a horizontal run and a vertical one measure the same (%s vs %s) — they read identically " \
			% [ew[0], ns[0]] + "from every angle, which is the billboard behaviour #263 replaces").is_true()


# A content law over the tileset (#263). A PLANE with no authored edges has no geometry to build, and
# the generator refuses it loudly — but a refusal at generate time is only a backstop, and the sheet
# itself is where the mistake would be made. The non-empty guard is load-bearing, not decoration: the
# loop passes over zero tiles otherwise.
func test_every_plane_tile_declares_which_way_it_runs() -> void:
	var checked := 0
	for entry in _plane_entries():
		assert_int(entry.edges).override_failure_message(
				"'%s' is a PLANE with no wall_edges — it declares a form but not a facing, so nothing " \
				% [entry.name] + "can say which way it points").is_greater(0)
		checked += 1
	assert_int(checked).override_failure_message(
			"no PLANE tiles authored; the case is vacuous").is_greater(0)


# --- #280: grass tufts -------------------------------------------------------------------------

# A tuft's cell bakes GROUND, not its own plants — the dev's feel-check: drawing the flowers flat as
# well as standing them up "looks very silly", which is #255's double-render in miniature. But it
# cannot bake the bare KIND BASE either, because that base is a muted olive while the sheet's grass
# is a bright green, so the cell would read as a patch among its neighbours. Three things, and the
# middle one is the whole reason a tuft's ground is generated rather than left alone:
#   * the plants are gone       — the baked region does not match the tile's art
#   * it still looks like this tile's grass — its most common colour is the tile's OWN field colour,
#     the same one BoardMirror keys out to cut the plants, so the plants stand on what they came from
#   * it is not a flat mat      — more than one colour, i.e. actually speckled
#
# The opacity precondition is what gives the first comparison teeth: a see-through tile is blended
# over its kind base, so its regions would differ no matter what the code did (measured on #264).
func test_a_tuft_bakes_speckled_ground_and_not_its_own_plants() -> void:
	var board := _scene.get_node("Board") as GridMap
	var tiles: TileSet = _game.grid.tile_set
	var tufts := _tiles_with_shape(GridUtils.PropShape.TUFT)
	assert_bool(not tufts.is_empty()).override_failure_message(
			"no TUFT tiles authored; the case is vacuous").is_true()
	for entry in tufts:
		# Per ENTRY, not once for the case: tufts live in more than one source since #891, and a
		# region read out of the wrong source's atlas is a comparison against a different tile.
		var baked := _baked_atlas(board, entry.source)
		assert_object(baked).override_failure_message(
				"the meshlib carries no baked atlas for source %d" % [entry.source]).is_not_null()
		var source := tiles.get_source(entry.source) as TileSetAtlasSource
		var art := _readable(source.texture)
		var region := source.get_tile_texture_region(entry.coords, 0)
		var name: String = GridUtils.authored_tile_display_name(source.get_tile_data(entry.coords, 0))
		assert_int(_clear_pixels(art, region)).override_failure_message(
				"'%s' has see-through pixels, so its bake shows the kind base through them — this case " \
				% [name] + "cannot tell a baked tuft from a based one").is_equal(0)
		assert_bool(_regions_match(baked, art, region)).override_failure_message(
				"'%s' bakes its own plants onto the ground as well as standing them up — the cell shows " \
				% [name] + "the flowers twice").is_false()
		var field := BoardMirror.background_colour(art, region)
		assert_bool(BoardMirror.background_colour(baked, region) == field).override_failure_message(
				"'%s' bakes a ground whose field colour is %s, not the tile's own %s — its plants stand " \
				% [name, BoardMirror.background_colour(baked, region), field] \
				+ "on a patch that does not match the grass they were cut out of").is_true()
		assert_int(_distinct_colours(baked, region).size()).override_failure_message(
				"'%s' bakes a flat mat of one colour — nothing was speckled onto it" % [name]) \
				.is_greater(1)


# EVERY plant on the tile stands on the tile. This is the case the first build got wrong and the
# dev caught by eye: the art is a TOP-DOWN tile, so a flower's y inside it is DEPTH, and standing
# the whole rectangle up turned each depth into an altitude — two flowers drawn at different depths
# came out one above the other with the lower one hanging in the air.
#
# Stated over ALL of a tuft's sprites rather than the first, because one plant landing right is
# exactly what the bug looked like. Measured off each sprite's own AABB, so no tuning of the scale
# can move it (#279's planting rule, restated for quads whose size is a live knob).
func test_every_plant_in_a_tuft_stands_on_the_tile_and_faces_the_camera() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var richest := _richest_tuft_tile()
	assert_bool(not richest.is_empty()).override_failure_message(
			"no TUFT tile draws more than one plant; this case cannot see the depth-as-height bug " \
			+ "and would pass against it").is_true()

	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, richest.source, richest.coords)
	await _settle()

	var root := mirror.prop_at(cell)
	assert_object(root).override_failure_message(
			"a TUFT tile stood nothing up — its flowers are still lying flat in the ground").is_not_null()
	var feet: Array[Vector2] = []
	for child in root.get_children():
		var sprite := child as Sprite3D
		assert_object(sprite).override_failure_message(
				"a TUFT built geometry instead of a sprite — a tuft is thin, and a solid one cannot " \
				+ "face the camera").is_not_null()
		assert_int(sprite.billboard).override_failure_message(
				"a tuft that does not billboard shows its edge as the camera orbits").is_equal(
				BaseMaterial3D.BILLBOARD_FIXED_Y)
		# The surface under THIS plant, not under the cell centre (#342). Identical on a level cell,
		# which is every cell this case paints — stated the general way so it cannot come to depend
		# on the fixture's first cell happening to be flat.
		var surface: float = BoardSpace.surface_height_at(cell,
				root.position.x + sprite.position.x, root.position.z + sprite.position.z,
				_game.board_heights)
		assert_float(root.position.y + sprite.position.y + sprite.get_aabb().position.y) \
				.override_failure_message("a plant on this tuft has its bottom edge at %s instead of the " \
				% [root.position.y + sprite.position.y + sprite.get_aabb().position.y] \
				+ "cell surface — its depth in the tile is being read as height") \
				.is_equal_approx(surface, 0.001)
		feet.append(Vector2(sprite.position.x, sprite.position.z))

	# ...and they are not all in the same spot, which is the other half: planting them all correctly
	# at the cell centre would satisfy every assert above and still be one stack of flowers.
	assert_int(feet.size()).override_failure_message(
			"the tile draws several plants but only %d stood up" % [feet.size()]).is_greater(1)
	for i in feet.size():
		for j in range(i + 1, feet.size()):
			assert_bool(feet[i].distance_to(feet[j]) > 0.001).override_failure_message(
					"two plants stand at the same spot %s — the art's own positions are being " \
					% [feet[i]] + "discarded").is_true()


# THE decomposition, asserted against a SECOND implementation of it written here — the same
# discipline _opaque_bounds uses, so the case can disagree with the mirror rather than agree with
# it by construction. Derived from the art, never from a pinned count, per the content razor: the
# sheet may be re-drawn or swapped and this still states the rule.
func test_a_tuft_stands_up_one_plant_per_cluster_the_art_draws() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var tiles: TileSet = _game.grid.tile_set
	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	var checked := 0
	for entry in _tiles_with_shape(GridUtils.PropShape.TUFT):
		var source := tiles.get_source(entry.source) as TileSetAtlasSource
		var wanted := _drawn_clusters(_readable(source.texture),
				source.get_tile_texture_region(entry.coords, 0))
		var cell: Vector2i = cells[checked]
		_game.grid.paint(cell, entry.source, entry.coords)
		await _settle()

		var root := mirror.prop_at(cell)
		var stood := 0 if root == null else root.get_child_count()
		assert_int(stood).override_failure_message(
				"'%s' draws %d cluster(s) big enough to stand up and produced %d sprite(s) — the tile " \
				% [GridUtils.authored_tile_display_name(source.get_tile_data(entry.coords, 0)),
				wanted, stood] + "is not being decomposed into the things drawn on it") \
				.is_equal(wanted)
		checked += 1
	assert_int(checked).override_failure_message(
			"no TUFT tiles authored; the case is vacuous").is_greater(0)


# --- #342: a tuft on sloping ground -------------------------------------------------------------

# A tuft is the one prop whose parts are SPREAD ACROSS the square, so one surface point for the whole
# assembly is only right while the square is level — and since the corner tool went in, a tuft cell
# slopes whenever a neighbouring vertex is dragged. Planted flat, the plants toward the high side are
# buried in their own ground and the ones toward the low side hang over it.
#
# Two shapes, because they fail differently: a cardinal ramp tilts the WHOLE cell, while an outer
# corner has a flat half and a sloped half, so a plant may legitimately not move at all. The rule is
# stated per plant against BoardSpace.surface_height_at — the same answer a sliding sprite reads —
# and the "something actually lifted" assertion at the end is what stops the whole case passing
# against plants still sown at the cell centre.
func test_every_plant_in_a_tuft_stands_on_the_TILTED_face_of_its_own_cell() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var richest := _richest_tuft_tile()
	assert_bool(not richest.is_empty()).override_failure_message(
			"no TUFT tile draws more than one plant; one plant cannot show a tilt").is_true()

	var shapes: Dictionary[String, Vector4i] = {
		"a 45 degree ramp climbing north": Terrain.corners_of_ramp(0, Terrain.RampRise.NORTH,
				Terrain.UNITS_PER_LEVEL),
		"an outer corner raised at NW": Vector4i(Terrain.UNITS_PER_LEVEL, 0, 0, 0),
	}
	var cells: Array[Vector2i] = _game.grid.get_used_cells()
	var lifted := 0
	var index := 0
	for what: String in shapes:
		var cell: Vector2i = cells[index]
		index += 1
		_game.grid.paint(cell, richest.source, richest.coords)
		_game.board_heights.set_corners(cell, shapes[what])
		await _settle()

		var root := mirror.prop_at(cell)
		assert_object(root).override_failure_message(
				"%s: the tuft stood nothing up at all" % what).is_not_null()
		for child in root.get_children():
			var sprite := child as Sprite3D
			if sprite == null:
				continue
			var foot := Vector3(root.position.x + sprite.position.x,
					root.position.y + sprite.position.y + sprite.get_aabb().position.y,
					root.position.z + sprite.position.z)
			assert_float(foot.y).override_failure_message(
					"%s: a plant's base sits at %s while the ground under it is at %s — it is " \
					% [what, foot.y, BoardSpace.surface_height_at(cell, foot.x, foot.z,
					_game.board_heights)] + "planted against the cell's centre, not against the " \
					+ "face it grows on").is_equal_approx(BoardSpace.surface_height_at(
					cell, foot.x, foot.z, _game.board_heights), 0.001)
			if absf(sprite.position.y) > 0.001:
				lifted += 1
	assert_int(lifted).override_failure_message(
			"every plant sat exactly at the cell centre's height on BOTH a full ramp and a corner, " \
			+ "so this case would pass against plants that never leave the flat").is_greater(0)


# The other half, and it is not tuft-shaped: EVERY prop stands at surface_point, so the ground moving
# under one has to re-place it. _reconcile_prop early-outs on identity, and until #342 that identity
# was the TILE alone — which is exactly #471's law, a poll comparing fewer inputs than its answer
# depends on. Unreachable-looking, because the tile brush writes tile and height together; reachable
# in two ways all the same, by repainting the SAME tile at a new height, and since #427 slice 4 by
# the corner tool, which moves ground without touching a tile at all.
#
# Asserted on a BILLBOARD rather than a tuft, deliberately: the fix has to live in the reconcile, and
# a tuft would also pass if the plants alone had been taught to re-derive. The other side of that
# choice is the case below (#992) — this one watches a prop's ROOT, and nothing here can see a plant
# that disagrees with the root it hangs from.
func test_a_standing_prop_follows_its_ground_when_only_the_HEIGHT_changes() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var standing := _tiles_with_shape(GridUtils.PropShape.BILLBOARD)
	assert_bool(standing.is_empty()).override_failure_message(
			"the tileset authors no BILLBOARD tile; the case is vacuous").is_false()

	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, standing[0].source, standing[0].coords)
	_game.board_heights.set_corners(cell, Vector4i.ZERO)
	await _settle()
	var before := mirror.prop_at(cell)
	assert_object(before).override_failure_message(
			"a BILLBOARD tile stood nothing up; there is nothing to move").is_not_null()
	var sown: float = before.position.y

	# The HEIGHT alone. No repaint, so the tile the old diff key compared is untouched.
	_game.board_heights.set_corners(cell, Vector4i(Terrain.UNITS_PER_LEVEL,
			Terrain.UNITS_PER_LEVEL, Terrain.UNITS_PER_LEVEL, Terrain.UNITS_PER_LEVEL))
	await _settle()

	var after := mirror.prop_at(cell)
	assert_object(after).override_failure_message(
			"raising the ground left the cell with no prop at all").is_not_null()
	var surface: float = mirror.surface_point(cell, _game.board_heights).y
	assert_float(after.position.y).override_failure_message(
			"the ground rose to %s and the prop stayed at %s — it is buried in the cell it stands on" \
			% [surface, after.position.y]).is_equal_approx(surface, 0.001)
	# The control: without it this passes against a board whose surface never moved.
	assert_bool(absf(surface - sown) > 0.001).override_failure_message(
			"raising the cell did not move its surface, so the case asserts nothing").is_true()


# ...and the half neither guard above can make (#992): a TUFT is the one prop whose PARTS carry
# their own placement, so its root following the ground is not enough. Each plant's lift is a DELTA
# against the cell's surface, and measuring it off the STAGED point cancels the tear-out exactly —
# root up 40, every plant down 40, grass left standing on the board its own cell left.
#
# Asserted on a plant's WORLD height under a SETTLED tear-out, which is what makes it a different
# question from #893's flight lag: nothing is moving here, and a rebuild has already run.
# The #280/#342 tuft cases cannot see it — they run on a board that never stages, where the offset
# is zero and the bug term vanishes with it.
func test_every_plant_in_a_tuft_rides_the_tear_out_with_its_own_cell() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var richest := _richest_tuft_tile()
	assert_bool(not richest.is_empty()).override_failure_message(
			"no TUFT tile draws more than one plant; this case would watch one sprite").is_true()

	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, richest.source, richest.coords)
	await _settle()
	var sown := _plant_points(mirror.prop_at(cell))
	assert_int(sown.size()).override_failure_message(
			"the tuft stood nothing up, so there is nothing to lift").is_greater(0)

	BoardSpace.stage([cell] as Array[Vector2i], BoardSpace.lift_offset())
	await _settle()

	# The REBUILT prop: _sync_staging drops the old node, so the root `sown` was read off is freed
	# by now and holding it would be a freed-reference read rather than a stale one.
	var lifted := _plant_points(mirror.prop_at(cell))
	var offset := BoardSpace.stage_offset()
	assert_float(offset.length()).override_failure_message(
			"the lift is zero, so this case cannot fail").is_greater(0.1)
	assert_int(lifted.size()).override_failure_message(
			"the tear-out changed how many plants the tuft stands up").is_equal(sown.size())
	for i in lifted.size():
		assert_vector(lifted[i]).override_failure_message(
				"plant %s sits at %s with its ground torn out to %s — it stayed on the board its own " \
				% [i, lifted[i], sown[i] + offset] + "cell left").is_equal_approx(
				sown[i] + offset, Vector3.ONE * 0.01)

	# Put the board down with the case rather than leaving the next one a staged cell.
	BoardSpace.clear_staging()
	await _settle()


# ...and the half the case above states it cannot make (#893): the plants ride the tile WHILE IT IS
# STILL IN THE AIR. Its own header calls this "a different question -- nothing is moving here, and a
# rebuild has already run", and that is exactly the blindness: staging BUMPS the version, the bump
# rebuilds the prop, and the rebuild puts it in the right place. The lag lives between two bumps,
# where the version deliberately holds still (#521 rejected the per-frame rebuild) so nothing asked
# staged_offset for an answer it was already giving.
#
# The dev's report was "tall grass", so this watches EVERY PLANT rather than the root -- the root is
# what moves, but a tuft is the prop that can have a correct root and wrong plants, which is the
# whole of #992. Frames are driven by hand: an `await` would let _process advance the flight by a
# real delta under the assertion, and _drive_transition is the door that owns the call, so reaching
# past it to _sync_flight_maps would pin the helper rather than the wire.
func test_every_plant_in_a_tuft_rides_its_tile_MID_FLIGHT() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var richest := _richest_tuft_tile()
	assert_bool(not richest.is_empty()).override_failure_message(
			"no TUFT tile draws more than one plant; this case would watch one sprite").is_true()

	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, richest.source, richest.coords)
	await _settle()

	var lift := BoardSpace.lift_offset()
	BoardSpace.stage([cell] as Array[Vector2i], lift)
	await _settle()   # settled at the diorama, which is the state #992 pinned
	var settled := _plant_points(mirror.prop_at(cell))
	assert_int(settled.size()).override_failure_message(
			"the tuft stood nothing up, so there is nothing to fly").is_greater(0)

	# Airborne from here, and no frame runs until the assertions are done.
	var plan := StagingFlight.schedule([cell] as Array[Vector2i])
	BoardSpace.begin_flight(plan, -lift, Vector3.ZERO, true)
	BoardSpace.advance_flight(StagingFlight.total(plan) * 0.5)
	_scene._drive_transition(0.0)

	# The guards WITHOUT WHICH THE OLD CODE PASSES: begin_flight seats every cell at `from`, which on
	# an entry is -lift and makes staged_offset exactly ZERO -- board level, where the unfixed
	# placement is already correct. Airborne has to be proved before position means anything.
	var in_air := BoardSpace.flight_offset(cell)
	assert_bool(BoardSpace.in_flight(cell)).override_failure_message(
			"the tile is not in flight, so this case is asking about a settled board").is_true()
	assert_float(in_air.length()).override_failure_message(
			"the tile has already landed -- the rebuild would have re-placed the plants anyway"
			).is_greater(0.1)
	assert_float((in_air - (-lift)).length()).override_failure_message(
			"the tile has not left its socket, where the unstaged placement is already right"
			).is_greater(0.1)

	# The prop is NOT rebuilt here, on purpose -- no frame ran, so _sync_staging never dropped it.
	# That is the property: a standing node follows its ground without being remade.
	var flying := _plant_points(mirror.prop_at(cell))
	var travelled := BoardSpace.staged_offset(cell) - lift   # from the settled diorama to right now
	assert_int(flying.size()).override_failure_message(
			"the flight changed how many plants the tuft stands up").is_equal(settled.size())
	for i in flying.size():
		assert_vector(flying[i]).override_failure_message(
				"plant %s is at %s with its tile mid-flight; it should have travelled to %s -- it " \
				% [i, flying[i], settled[i] + travelled] + "stayed where the tile last LANDED"
				).is_equal_approx(settled[i] + travelled, Vector3.ONE * 0.01)

	BoardSpace.end_flight_now()
	BoardSpace.clear_staging()
	await _settle()


# Where each of a tuft's plants stands, in world terms — the root's own point plus the plant's place
# within the cell. Empty for a cell that stood nothing up.
func _plant_points(root: Node3D) -> Array[Vector3]:
	var points: Array[Vector3] = []
	if root == null:
		return points
	for child in root.get_children():
		var sprite := child as Sprite3D
		if sprite != null:
			points.append(root.position + sprite.position)
	return points


# The TUFT tile whose art draws the most separate plants, or {} if none draws more than one.
func _richest_tuft_tile() -> Dictionary:
	var tiles: TileSet = _game.grid.tile_set
	var best: Dictionary = {}
	var most := 1
	for entry in _tiles_with_shape(GridUtils.PropShape.TUFT):
		var source := tiles.get_source(entry.source) as TileSetAtlasSource
		var found := _drawn_clusters(_readable(source.texture),
				source.get_tile_texture_region(entry.coords, 0))
		if found > most:
			most = found
			best = entry
	return best


# How many stand-up-able clusters this tile's art holds — the suite's own decomposition, written
# independently of BoardMirror's. It reads the SIZE THRESHOLD from the mirror on purpose (that
# const is the rule, not the thing under test) but finds the background and walks the pixels itself.
func _drawn_clusters(art: Image, region: Rect2i) -> int:
	var counts: Dictionary[Color, int] = {}
	var ground := Color(0, 0, 0, 0)
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var c := art.get_pixel(x, y)
			counts[c] = counts.get(c, 0) + 1
			if counts[c] > counts.get(ground, 0):
				ground = c

	var found := 0
	var seen: Dictionary[Vector2i, bool] = {}
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var start := Vector2i(x, y)
			if seen.has(start) or art.get_pixel(x, y) == ground:
				continue
			seen[start] = true
			var queue: Array[Vector2i] = [start]
			var drawn := 0
			while not queue.is_empty():
				var p: Vector2i = queue.pop_back()
				drawn += 1
				for dy: int in [-1, 0, 1]:
					for dx: int in [-1, 0, 1]:
						var n := p + Vector2i(dx, dy)
						if not region.has_point(n) or seen.has(n) or art.get_pixel(n.x, n.y) == ground:
							continue
						seen[n] = true
						queue.push_back(n)
			if drawn >= BoardMirror.TUFT_MIN_CLUSTER_PIXELS:
				found += 1
	return found


# The KNOB is a wire, and this is the case that fires it. A tuft is a runtime Sprite3D, so unlike
# the baked block props its size can be found by eye in play — but only if the setter reaches the
# tufts that are ALREADY standing: props reconcile when their tile changes and sync() runs in
# DEV_MODE alone, so a build-time-only read gives a slider that moves and changes nothing.
#
# Two values, both DERIVED from the knob, so nothing here pins a feel number and any scale the dev
# settles on keeps the case green. The identity assert inside the loop is the case's guard against
# going blind: a REBUILT tuft would pick the new scale up at build time and pass against exactly
# the bug this exists for, so the sprite being measured has to be the one that was already standing.
func test_the_tuft_knob_resizes_a_tuft_that_is_already_standing() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var tufts := _tiles_with_shape(GridUtils.PropShape.TUFT)
	assert_bool(not tufts.is_empty()).override_failure_message(
			"no TUFT tiles authored; the case is vacuous").is_true()

	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, tufts[0].source, tufts[0].coords)
	await _settle()
	var root := mirror.prop_at(cell)
	var sprite := root.get_child(0) as Sprite3D
	assert_object(sprite).override_failure_message("a TUFT tile stood no sprite up").is_not_null()

	var art_height := float(sprite.texture.region.size.y)
	var surface: float = mirror.surface_point(cell, _game.board_heights).y
	var foot_at_default := Vector2(sprite.position.x, sprite.position.z).length()
	for wanted: float in [0.2, 0.8]:
		mirror.tuft_scale = wanted
		# SpriteBase3D rebuilds its quad DEFERRED, so its AABB is a frame behind the write.
		await await_idle_frame()
		assert_object(mirror.prop_at(cell).get_child(0)).override_failure_message(
				"the tuft was rebuilt between the write and the read — a rebuilt one picks the new " \
				+ "scale up at build time, so this case can no longer see the bug it exists for" \
				).is_same(sprite)
		assert_float(sprite.get_aabb().size.y).override_failure_message(
				"at tuft_scale %s the standing tuft is %s tall, not %s — the knob does not reach a tuft " \
				% [wanted, sprite.get_aabb().size.y, art_height * wanted / GridUtils.TILE_SIZE] \
				+ "that is already built, so tuning it does nothing until the cell is repainted") \
				.is_equal_approx(art_height * wanted / GridUtils.TILE_SIZE, 0.001)
		assert_float(root.position.y + sprite.position.y + sprite.get_aabb().position.y) \
				.override_failure_message("resizing the tuft lifted it off its tile — the scale has to " \
				+ "shrink each plant TOWARD the ground it stands on").is_equal_approx(surface, 0.001)
		assert_float(Vector2(sprite.position.x, sprite.position.z).length()).override_failure_message(
				"the knob moved the plant's place in the cell — scale is a size, and where a flower " \
				+ "grows is not a matter of taste").is_equal_approx(foot_at_default, 0.001)

# ---- the brush ghost at height (#285) ----
#
# The 3D preview of what an elevation click would produce. The height is the BRUSH's, not the
# cell's current one, which is the whole point: hovering a flat cell with the wheel up has to
# show a block that far up, or the ghost is previewing the thing you are replacing.
#
# It is stated in the BRUSH'S OWN UNIT since #427 slice 2, and that is a correction rather than a
# rename: #427 slice 1 made the brush author in half-level units while this case still said
# "levels", so `3` meant one and a half — and the case kept passing only because show_brush_ghost
# was reading the same field as a whole level. A test and the code it covers agreeing about a
# mistake is the shape that survives every mutant.

func _ghost_node() -> MeshInstance3D:
	return (_scene._board_mirror as BoardMirror)._brush_ghost


# The ghost's drawn VOLUME, in the board's own frame -- the same frame BoardSpace.surface_y answers
# in, so the two can be compared without a second conversion.
func _ghost_extent() -> AABB:
	var node := _ghost_node()
	return node.transform * node.get_aabb()


func test_the_ghost_hangs_at_the_height_the_click_would_produce() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene._board_mirror as BoardMirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	# A DELTA, so no item's authored offset can be mistaken for the height -- and so the mutant
	# that reads heights.elevation_at(cell) instead reports 0 rather than a near-miss.
	mirror.show_brush_ghost(BrushGhost.make(cell, 0, _game.grid))
	var at_zero: float = _ghost_node().position.y
	mirror.show_brush_ghost(BrushGhost.make(cell, 3, _game.grid))
	var at_three: float = _ghost_node().position.y

	# THREE UNITS is a level and a half, not three cells. Reading the field as a whole level -- what
	# slice 1 shipped -- doubles this.
	assert_float(at_three - at_zero).override_failure_message(
			"three UNITS of BRUSH height moved the ghost %s, not three rows -- it is reading the "
			% (at_three - at_zero) + "cell's own elevation, or reading units as levels").is_equal_approx(
			3.0 * BoardSpace.ROW_HEIGHT, 0.01)


func test_the_ghost_wears_the_art_the_cell_already_has() -> void:
	# Raising a cell keeps its tile, so the preview resolves off the GRID -- the same call the
	# real column uses, which is what stops the two disagreeing about what a cell looks like.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene._board_mirror as BoardMirror
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	mirror.show_brush_ghost(BrushGhost.make(cell, 2, _game.grid))

	var want: Mesh = board.mesh_library.get_item_mesh(mirror.item_for_cell(_game.grid, cell))
	assert_object(_ghost_node().mesh).is_same(want)


func test_a_rise_previews_the_wedge_one_row_above_its_own() -> void:
	# _write_column's rule, mirrored: a level-E block occupies [E..E+1], so the slope that starts
	# at E's surface sits at E+1. Preview it at E and the ramp appears to sink into the terrace.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene._board_mirror as BoardMirror
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	mirror.show_brush_ghost(BrushGhost.make(cell, 2, _game.grid))
	var flat_top := _ghost_extent().end.y
	mirror.show_brush_ghost(BrushGhost.make(cell, 2, _game.grid, Terrain.RampRise.EAST))
	var wedge_base := _ghost_extent().position.y

	# The ghost reads its art off the same layer it is handed, so the wedge it picks is that cell's
	# own (#340) — asked the same way show_brush_ghost asks, never assumed to be the generic one.
	assert_object(_ghost_node().mesh).override_failure_message(
			"a rise still previewed the flat block").is_same(
			board.mesh_library.get_item_mesh(mirror.ramp_item_for_cell(_game.grid, cell, Terrain.UNITS_PER_LEVEL)))
	# Their SURFACES, not their node origins. The origin delta said the same thing until the selector
	# grew a depth (#427 slice 2 follow-up), which legitimately moves the flat ghost's centre and
	# nothing else — so the delta stopped measuring "one row" while still being one number. The
	# surfaces are what the rule is actually about, and they cannot be moved by a display preference:
	# the wedge's base rests exactly where the block it climbs from tops out.
	assert_float(wedge_base).override_failure_message(
			"the wedge's base sits at %s, not on the surface of the block it climbs from (%s) -- "
			% [wedge_base, flat_top] + "preview it a row low and the ramp sinks into the terrace"
			).is_equal_approx(flat_top, 0.01)
	assert_float(flat_top).override_failure_message(
			"both ghosts agree, but with each other rather than with the board").is_equal_approx(
			BoardSpace.surface_y(BoardSpace.top_row_of(2)), 0.01)


# ---- the ghost draws the BLOCK a paint makes (#427 slice 2 follow-up) ----
#
# A ground block mesh became ONE ROW in slice 2 -- half a level -- and the ghost draws one of them at
# the column's TOP row, so it previewed the upper half of the level-deep slab a paint actually makes.
# The top face was right the whole time; the bottom was half a level up.
#
# Deliberately NOT a setting: how deep a PREVIEW draws is the slab the paint makes, and a WYSIWYG
# preview with a knob is one that can be wrong on purpose. The knob the dev asked for belongs to the
# hover SELECTOR (tests/presentation/test_board_overlays.gd), which is the object he reported.
#
# Measured in ROWS, never in world Y, so a re-metric moves the code and not the expectation.

func test_the_ghost_covers_the_whole_block_a_paint_makes() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene._board_mirror as BoardMirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	mirror.show_brush_ghost(BrushGhost.make(cell, 2, _game.grid))

	assert_float(_ghost_extent().size.y).override_failure_message(
			"the ghost spans %s, not the LEVEL a paint makes -- one block mesh is one ROW since "
			% _ghost_extent().size.y + "slice 2, so drawing a single one covers half the slab"
			).is_equal_approx(Terrain.UNITS_PER_LEVEL * BoardSpace.ROW_HEIGHT, 0.01)


func test_the_ghost_sits_on_the_surface_the_click_authors() -> void:
	# Size is half the claim: a box of the right height in the wrong place previews a paint that
	# lands somewhere else. The top face is the surface about to be authored, and it is what must
	# not move -- the block grows DOWNWARD from it.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene._board_mirror as BoardMirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	mirror.show_brush_ghost(BrushGhost.make(cell, 2, _game.grid))

	var want := BoardSpace.surface_y(BoardSpace.top_row_of(2))
	assert_float(_ghost_extent().end.y).override_failure_message(
			"the ghost's top face is at %s, not on the surface the click authors (%s)"
			% [_ghost_extent().end.y, want]).is_equal_approx(want, 0.01)


func test_a_rise_previews_its_own_volume_not_a_deepened_block() -> void:
	# A wedge already draws exactly the volume it authors, so stretching it would preview a slope
	# that is not the one being painted. Asserted rather than left implicit: the flat branch does the
	# deepening and the two sit in one function, so a widened condition would silently stretch every
	# ramp preview -- and its own climb is the only thing that may set its height.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene._board_mirror as BoardMirror
	var board := _scene.get_node("Board") as GridMap
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	mirror.show_brush_ghost(BrushGhost.make(cell, 2, _game.grid, Terrain.RampRise.EAST, 1))
	var gentle := _ghost_extent()
	var want: AABB = board.mesh_library.get_item_mesh(
			mirror.ramp_item_for_cell(_game.grid, cell, 1)).get_aabb()

	assert_float(gentle.size.y).override_failure_message(
			"the gentle wedge was drawn %s tall, not the height its own mesh is -- something other "
			% gentle.size.y + "than its climb is setting a ramp preview's height"
			).is_equal_approx(want.size.y, 0.01)


func test_the_ghost_wedge_points_the_way_its_rise_names() -> void:
	# The geometry, not a magic orthogonal index -- the same shape the real wedge's case asserts.
	# A ghost that previews the slope climbing the wrong way is worse than no ghost.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene._board_mirror as BoardMirror
	var cell: Vector2i = _game.grid.get_used_cells()[0]

	for rise: Terrain.RampRise in [Terrain.RampRise.NORTH, Terrain.RampRise.EAST,
			Terrain.RampRise.SOUTH, Terrain.RampRise.WEST]:
		mirror.show_brush_ghost(BrushGhost.make(cell, 0, _game.grid, rise))
		var high: Vector3 = _ghost_node().basis * BoardMirror.RAMP_MESH_HIGH_SIDE
		var want := Terrain.rise_direction(rise)
		assert_float(high.x).override_failure_message(
			"the ghost's %s wedge rises the wrong way on X" % Terrain.ramp_rise_display_name(rise)) \
			.is_equal_approx(float(want.x), 0.01)
		assert_float(high.z).override_failure_message(
			"the ghost's %s wedge rises the wrong way on Z" % Terrain.ramp_rise_display_name(rise)) \
			.is_equal_approx(float(want.y), 0.01)


# --- The fire EFFECT (#324) -------------------------------------------------------
#
# Structure only, said plainly: headless cannot see whether fire looks like fire, and every case
# below is written so that a re-tune cannot redden it — no fps, no spread, no count is asserted as
# a number (the tuning razor). What they pin is that a burning cell stands up MORE THAN ONE flame,
# that each one clears the ground its own size says it must, that the clock reaches the material,
# and that two cells do not burn in step.

func _flames_of(mirror: BoardMirror, cell: Vector2i) -> Array[MeshInstance3D]:
	var flames: Array[MeshInstance3D] = []
	var marker := mirror.fire_marker_at(cell)
	if marker == null:
		return flames
	for child in marker.get_children():
		var mesh_child := child as MeshInstance3D
		if mesh_child != null:
			flames.append(mesh_child)
	return flames


func _frame_of(flame: MeshInstance3D) -> float:
	return ((flame.mesh as QuadMesh).material as StandardMaterial3D).uv1_offset.x


func test_a_burning_cell_stands_up_a_whole_fire_not_one_sprite() -> void:
	# The ticket's own complaint: one quad in the middle of a 1x1 square. Asserted as "more than
	# one", never as flame_count's value -- the count is a feel knob and the dev may set it to
	# anything. An extinguished cell holding none is the other half, and is what says the flames
	# belong to the marker rather than to the mirror.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	assert_int(_flames_of(mirror, burning[0]).size()).override_failure_message(
			"a burning cell still stands up a single sprite").is_greater(1)
	assert_int(_flames_of(mirror, _a_cell_that_is_not_burning()).size()).override_failure_message(
			"an unlit cell has flames standing on it").is_equal(0)


func test_every_flame_of_a_fire_clears_the_ground_it_stands_on() -> void:
	# flame_base_lift's clamp, now owed per QUAD rather than once: the scatter's smaller flames sit
	# proportionally lower, and a clearance that scaled with them would shrink toward zero. Driven
	# through the depth switch because that is the only configuration where coplanarity costs
	# anything -- which is the rule the clamp itself states.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	mirror.flame_writes_depth = true
	await _settle()
	var flames := _flames_of(mirror, burning[0])
	assert_bool(not flames.is_empty()).override_failure_message(
			"the depth switch left the cell with no flames at all").is_true()
	for flame in flames:
		var height: float = (flame.mesh as QuadMesh).size.y
		var bottom := flame.position.y - height * 0.5
		assert_float(bottom).override_failure_message(
			"a %.2f-tall flame's base sits at %.3f, inside the tile it stands on" % [height, bottom]
		).is_greater_equal(mirror.flame_ground_gap)


func test_the_fire_animates_while_animated_and_holds_still_when_not() -> void:
	# THE WIRE. A clock that ticks while nothing reads it is invisible to every other case in this
	# file -- the marker count, the identity pin and the priority read are all identical against a
	# fire that never moves, which is exactly the state #324 was filed about. Driven through the
	# public step rather than by waiting frames, so the case measures the wire and not the
	# scheduler.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	var flame := _flames_of(mirror, burning[0])[0]

	# Enough steps that a frame boundary is crossed whatever the authored fps is, and the frames
	# are COLLECTED rather than compared end to end: a full loop lands back where it started.
	var seen: Dictionary[float, bool] = {}
	for i in 40:
		mirror._flame_time += 1.0
		mirror.advance_flames()
		seen[_frame_of(flame)] = true
	assert_int(seen.size()).override_failure_message(
			"the fire never changed frame -- the clock reaches no material").is_greater(1)

	mirror.flame_animated = false
	mirror.advance_flames()
	var still := _frame_of(flame)
	for i in 40:
		mirror._flame_time += 1.0
		mirror.advance_flames()
		assert_float(_frame_of(flame)).override_failure_message(
			"the fire kept moving with flame_animated off -- #217's toggle would only hide it"
		).is_equal(still)


func test_the_photosensitivity_setting_holds_the_fire_still() -> void:
	# #217's player-facing half. The setting drives the SAME seam the authored flag does, so a
	# player who asks for steady effects gets them on a board whose fire is authored animated. The
	# precondition guard keeps the "still" half honest: a fire that never moves passes it vacuously.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	var flame := _flames_of(mirror, burning[0])[0]

	# Precondition: the fire really does animate with the setting off.
	var seen: Dictionary[float, bool] = {}
	for i in 40:
		mirror._flame_time += 1.0
		mirror.advance_flames()
		seen[_frame_of(flame)] = true
	assert_int(seen.size()).override_failure_message(
			"the fire never moved with the setting off; the toggle case proves nothing").is_greater(1)

	PlayerSettings.set_on(PlayerSettings.Setting.PHOTOSENSITIVITY, true)
	mirror.advance_flames()   # settle onto the steady frame BEFORE capturing it, as the sibling test does
	var still := _frame_of(flame)
	for i in 40:
		mirror._flame_time += 1.0
		mirror.advance_flames()
		assert_float(_frame_of(flame)).override_failure_message(
				"the fire kept moving with the photosensitivity setting on -- the player's toggle would only hide it"
		).is_equal(still)
	# Steady state means steady ENERGY too: a still frame under a flickering lamp is still a strobe.
	# Approximate: the light stores single precision, so an exact compare passes only for a tuned
	# value that happens to be exact in 32 bits (2.0 did, 1.95 does not).
	var light := _light_under(mirror.fire_marker_at(burning[0]))
	assert_float(light.light_energy).override_failure_message(
			"the flame's light still flickers with the setting on -- steady state means steady energy"
	).is_equal_approx(mirror.flame_light_energy, 0.0001)


func test_two_burning_cells_do_not_burn_in_lockstep() -> void:
	# The scatter and the phase are seeded from the CELL, so one tile always burns the same way and
	# no two burn together. Reads the phases the mirror actually built rather than re-deriving them
	# -- a case that hashed the cells itself would pass against a mirror that ignored the seed.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var lit := _a_cell_that_is_not_burning()
	var effect := ResolvedCellEffect.new()
	effect.cell = lit
	effect.states_added.assign([Terrain.TileState.BURNING])
	_game.terrain_states.apply(effect)
	await _settle()
	var burning := _burning()
	assert_bool(burning.size() > 1).override_failure_message(
			"only one cell burns; two fires cannot be compared").is_true()
	# Across the WHOLE set rather than one pair: the seed is a bucketed hash, so one unlucky
	# collision between two particular authored cells is not the mirror flickering as one board.
	var phases: Dictionary[float, bool] = {}
	for cell: Vector2i in burning:
		var flames := _flames_of(mirror, cell)
		if not flames.is_empty():
			phases[flames[0].get_meta(BoardMirror.FLAME_PHASE_META)] = true
	assert_int(phases.size()).override_failure_message(
			"every fire on the board starts on the same beat -- they flicker as one"
	).is_greater(1)


# --- #380: the lamp defaults are LIVE knobs -----------------------------------------------------

# The #264 law, for lights: a knob on a thing that is built once and reconciled moves nothing until
# a repaint unless a setter re-applies it. The four prop_light_* globals gained rows on the Game tab
# in #380, so this pins that tuning one re-lights a STANDING lamp -- no repaint, no reconcile.
func test_a_standing_lamps_light_follows_the_global_knob_without_a_repaint() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var lit := _object_tile(true)
	assert_bool(not lit.is_empty()).override_failure_message(
			"the tileset has no lit object; the case is vacuous").is_true()
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, lit.source_id, lit.coords)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var light := _light_under(mirror.prop_at(cell))
	assert_object(light).override_failure_message("the lit object stood up no light").is_not_null()

	var want: float = light.light_energy + 1.5
	mirror.prop_light_energy = want

	assert_float(light.light_energy).override_failure_message(
			"a standing lamp ignored the global light knob -- the #264 born-dead slider, for lights"
	).is_equal_approx(want, 0.001)
	# The other three ride the same sweep; height is the one applied as position rather than a
	# light property, so it is the second most likely to silently not arrive.
	var lifted: float = light.position.y + 0.4
	mirror.prop_light_height = lifted
	assert_float(light.position.y).is_equal_approx(lifted, 0.001)


# The sweep's isolation: fire's own OmniLight is flame_light_*'s business and lives in a different
# store, so tuning a LAMP default must not move a FIRE. This is what makes walking _props (and not
# every OmniLight under the mirror) load-bearing rather than an implementation detail.
func test_a_fires_light_does_not_move_when_a_lamp_default_is_tuned() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var fire_light := _light_under(mirror.fire_marker_at(burning[0]))
	assert_object(fire_light).override_failure_message("the fire stood up no light").is_not_null()
	var before: float = fire_light.light_energy

	mirror.prop_light_energy = mirror.prop_light_energy + 2.0

	assert_float(fire_light.light_energy).override_failure_message(
			"tuning a LAMP default moved a FIRE's light -- the sweep is walking the wrong store"
	).is_equal_approx(before, 0.001)


# --- The per-source glow knobs (#420) ------------------------------------------------------
#
# Both cases assert on a fire that is ALREADY BURNING, which is the whole question. Emission is
# written once into the flame's material and the light's range once into its OmniLight3D, so a
# plain @export moves the next fire built and nothing on screen -- #264's born-dead slider, which
# flame_light_range had actually shipped with (_animate_flames refreshes ENERGY alone).
#
# The marker is re-fetched after the write because the sweep re-stands it: a reference taken
# before the tune points at a freed node, so a case holding one would fail for the wrong reason.

func _flame_material(mirror: BoardMirror, cell: Vector2i) -> StandardMaterial3D:
	var flames := _flames_of(mirror, cell)
	if flames.is_empty():
		return null
	var quad := flames[0].mesh as QuadMesh
	return null if quad == null else quad.material as StandardMaterial3D


func test_tuning_the_flames_glow_reaches_a_fire_already_burning() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	var before := _flame_material(mirror, burning[0])
	assert_object(before).override_failure_message(
			"the fire stood up no material to tune").is_not_null()
	var moved: float = before.emission_energy_multiplier + 1.5

	mirror.flame_glow_energy = moved
	await _settle()

	var after := _flame_material(mirror, burning[0])
	assert_object(after).override_failure_message(
			"tuning the glow left the cell with no flames at all").is_not_null()
	assert_float(after.emission_energy_multiplier).override_failure_message(
			"a burning cell kept its old emission -- the knob only reaches the NEXT fire built"
	).is_equal_approx(moved, 0.001)


func test_tuning_the_flames_light_range_reaches_a_fire_already_burning() -> void:
	# The regression half: this knob had no setter at all, so it moved nothing until the tile
	# under it was repainted. Range rather than energy on purpose -- energy is refreshed by
	# _animate_flames every frame, so it would pass with or without the sweep.
	_scene.load_mission(PROLOG)
	await _settle()
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var burning := _burning()
	assert_bool(not burning.is_empty()).override_failure_message(
			"Prolog authored no fire; the case is vacuous").is_true()
	var moved: float = mirror.flame_light_range + 2.0

	mirror.flame_light_range = moved
	await _settle()

	var light := _light_under(mirror.fire_marker_at(burning[0]))
	assert_object(light).override_failure_message(
			"tuning the range left the fire with no light").is_not_null()
	assert_float(light.omni_range).override_failure_message(
			"a burning cell kept its old light range -- the sweep never re-stood it"
	).is_equal_approx(moved, 0.001)


# --- Hole lips (#876) ---------------------------------------------------------------------------
#
# A hole is still the absence of a column; what these pin is the DRESSING hung round it. Headless
# cannot see a mesh, so every case here asks arithmetic (how many walls, at what heights, facing
# which way) or a WIRE (did the neighbour's edit reach this hole).

# A cell with ground on all four sides, so "every edge meets ground" is not vacuously true.
func _an_inland_cell() -> Vector2i:
	for cell: Vector2i in _game.grid.get_used_cells():
		var ringed := true
		for dir in GridUtils.CARDINAL_DIRECTIONS:
			if not GridUtils.has_ground(_game.grid, cell + dir):
				ringed = false
				break
		if ringed:
			return cell
	return GridUtils.NO_CELL


func _mirror() -> BoardMirror:
	return _scene.get_node("BoardMirror") as BoardMirror


# WALLS specifically -- a shaft also carries a floor, and a test that means "how many sides are
# closed" must not count it.
func _walls_at(cell: Vector2i) -> int:
	return _mirror().lip_parts(cell, "wall")


func test_a_hole_grows_one_wall_per_edge_that_meets_ground() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	assert_bool(cell != GridUtils.NO_CELL).override_failure_message(
			"no cell on this board has ground on all four sides; the case is vacuous").is_true()
	assert_int(_walls_at(cell)).override_failure_message(
			"ground already wears a lip").is_equal(0)
	_game.grid.erase(cell)
	await _settle()
	assert_int(_walls_at(cell)).override_failure_message(
			"an erased cell ringed by ground should hang a wall on all four edges").is_equal(4)


func test_two_holes_side_by_side_draw_nothing_between_them() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	var beside: Vector2i = cell + Vector2i.RIGHT
	if not GridUtils.has_ground(_game.grid, beside + Vector2i.RIGHT):
		return   # the pair would touch the board edge; nothing to prove here
	_game.grid.erase(cell)
	_game.grid.erase(beside)
	await _settle()
	# Three walls each, not four: the shared edge is where the two holes meet, and a chasm has to
	# read as ONE pit rather than as adjacent postholes (dev ruling 6).
	assert_int(_walls_at(cell)).override_failure_message(
			"a lip was drawn between two holes").is_equal(3)
	assert_int(_walls_at(beside)).is_equal(3)


# THE WIRE. A lip is built from facts about the cells AROUND it, and the cell whose ground changed is
# the one the dirty set names -- so without the dilation in sync_cells the hole next door keeps a
# wall hanging off ground that is no longer there. Both ends were correct in the first draft and
# nothing connected them, which is #103's shape.
func test_erasing_beside_a_hole_re_cuts_that_holes_lip() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	var beside: Vector2i = cell + Vector2i.RIGHT
	if not GridUtils.has_ground(_game.grid, beside + Vector2i.RIGHT):
		return
	_game.grid.erase(cell)
	await _settle()
	assert_int(_walls_at(cell)).is_equal(4)
	# Erase the NEIGHBOUR. Nothing about `cell` is announced, and its own wall count must still fall.
	_game.grid.erase(beside)
	await _settle()
	assert_int(_walls_at(cell)).override_failure_message(
			"the hole kept a wall facing ground that was erased next to it -- the dilation "
			+ "in sync_cells never reached it").is_equal(3)


# Every wall faces INTO the pit. With CULL_BACK on since #559 a mis-wound quad does not look wrong,
# it VANISHES -- so this is the one thing about the geometry a headless suite can and must check.
# Asked per wall against that wall's own centroid, never against a table of directions, so it cannot
# pass by agreeing with the same mistake twice.
func test_every_hole_wall_faces_into_the_pit() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	_game.grid.erase(cell)
	await _settle()
	var lip := _mirror().lip_at(cell)
	assert_object(lip).is_not_null()
	var centre := BoardSpace.standing_point(BoardSpace.of_cell(cell, 0))
	var checked := 0
	for child in lip.get_children():
		# WALLS only: the shaft's floor is a child too and faces UP by design.
		if not (child.has_meta(BoardMirror.LIP_PART_META)
				and child.get_meta(BoardMirror.LIP_PART_META) == "wall"):
			continue
		var mesh_node := child as MeshInstance3D
		assert_object(mesh_node).is_not_null()
		var arrays: Array = mesh_node.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var middle := Vector3.ZERO
		for v in verts:
			middle += v
		middle /= float(verts.size())
		var toward_centre := Vector3(centre.x - middle.x, 0.0, centre.z - middle.z).normalized()
		# ASK THE ENGINE which way the triangles wind, never the authored normal array. Culling
		# reads WINDING; the normal attribute is a separate channel this material does not even
		# use (it is unshaded). Reading normals[0] pins a value the builder writes unconditionally,
		# so it cannot fail -- which is exactly what a mutant proved before this line existed.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in verts:
			st.add_vertex(v)
		st.generate_normals()
		var wound: Array = st.commit().surface_get_arrays(0)
		var geometric: PackedVector3Array = wound[Mesh.ARRAY_NORMAL]
		assert_float(geometric[0].dot(toward_centre)).override_failure_message(
				"a hole wall winds away from the pit; with backface culling on it draws "
				+ "nothing at all").is_greater(0.5)
		checked += 1
	assert_int(checked).override_failure_message("no walls were examined").is_equal(4)


# The FULL path, which is structurally blind to an erased hole without its own walk: sync() iterates
# grid.get_used_cells(), and a cell whose ground was erased has no tile to be listed by. A board swap
# or a lowered floor takes that path, so a chasm dug with the brush would come back undressed.
func test_a_full_rebuild_still_dresses_an_erased_hole() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	_game.grid.erase(cell)
	await _settle()
	assert_int(_walls_at(cell)).is_equal(4)
	# Drop everything and take the WHOLE-board path, the one a board swap runs.
	_scene.rebuild_props()
	await _settle()
	assert_int(_walls_at(cell)).override_failure_message(
			"a full rebuild left the erased hole bare -- sync() never visited a cell with no "
			+ "tile, which is the walk it needs of its own").is_equal(4)


# The PAINTED half of the same ruling, and the one a mutant caught missing: two `hole` TILES side by
# side. An erased cell has no ground, so a lip rule asking only has_ground already skips it -- an
# authored VOID tile HAS ground, and only is_void_at knows it is a hole. Without that half the two
# grow a wall between them, which is the egg carton in its original form.
func test_two_painted_hole_tiles_side_by_side_draw_nothing_between_them() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var hole := _a_tile_of_kind(Terrain.Kind.VOID)
	assert_bool(hole.source >= 0).override_failure_message(
			"the tileset authors no VOID tile; the case is vacuous").is_true()
	var cell := _an_inland_cell()
	var beside: Vector2i = cell + Vector2i.RIGHT
	if not GridUtils.has_ground(_game.grid, beside + Vector2i.RIGHT):
		return
	_game.grid.paint(cell, hole.source, hole.coords)
	_game.grid.paint(beside, hole.source, hole.coords)
	await _settle()
	assert_int(_walls_at(cell)).override_failure_message(
			"a lip was drawn between two painted holes").is_equal(3)
	assert_int(_walls_at(beside)).is_equal(3)


# THE REGRESSION GUARD, and the one that would have caught what slice 1 shipped: no part of a shaft
# may sit in the span the board's own columns occupy. Every ground block emits all four side faces
# (#559), so a wall hung anywhere above the board's underside shares a plane with the neighbour's
# and tears against it per pixel -- which is what the dev saw. Asked of every vertex against
# BoardSpace.board_underside, so it cannot pass by agreeing with the builder's own arithmetic.
func test_no_part_of_a_shaft_reaches_up_into_the_board() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	_game.grid.erase(cell)
	await _settle()
	var lip := _mirror().lip_at(cell)
	assert_object(lip).is_not_null()
	var underside := BoardSpace.board_underside(
			_mirror().floor_row_of(_game.board_heights))
	var checked := 0
	for child in lip.get_children():
		var mesh_node := child as MeshInstance3D
		var arrays: Array = mesh_node.mesh.surface_get_arrays(0)
		for v: Vector3 in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			assert_float(v.y).override_failure_message(
					"%s reaches up to y=%f, above the board's underside at y=%f -- it shares a "
					% [child.name, v.y, underside]
					+ "plane with the neighbouring column's own side face").is_less_equal(underside)
			checked += 1
	assert_int(checked).override_failure_message("no vertices were examined").is_greater(0)


# The shaft is CLOSED at the bottom. Without this you look down the pit and out of the world, and
# what you see is the sky -- the pale grey-blue the dev's four reports were full of.
func test_a_shaft_is_floored_so_the_sky_does_not_show_through_it() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	_game.grid.erase(cell)
	await _settle()
	var lip := _mirror().lip_at(cell)
	assert_object(lip).is_not_null()
	assert_int(_mirror().lip_parts(cell, "floor")).override_failure_message(
			"the shaft has no floor -- the pit is open to the sky").is_equal(1)
	# ...and it has to FACE UP, or culling drops it and the sky is back with the pit still
	# looking correctly built. Asked of the engine's own winding, as the walls are.
	for child in lip.get_children():
		if not (child.has_meta(BoardMirror.LIP_PART_META)
				and child.get_meta(BoardMirror.LIP_PART_META) == "floor"):
			continue
		var arrays: Array = (child as MeshInstance3D).mesh.surface_get_arrays(0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v: Vector3 in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			st.add_vertex(v)
		st.generate_normals()
		var wound: Array = st.commit().surface_get_arrays(0)
		assert_float((wound[Mesh.ARRAY_NORMAL] as PackedVector3Array)[0].dot(Vector3.UP)) 				.override_failure_message(
				"the shaft floor winds downward; culling drops it and the sky shows through"
				).is_greater(0.9)


# ...and a shaft rides its own cell through a tear-out FLIGHT (#893). A lip is keyed on the HOLE's
# cell, not on the ground around it, so this needs the hole itself staged -- which a cell attack
# aimed into a chasm does. The mid-flight window is the same one #893 is about: the version bumps on
# landings only, so nothing re-placed what was already standing.
#
# It is here rather than beside the prop and flame cases because the LIP IS THE ONE PER-CELL NODE IN
# BoardMirror NOT PLACED BY surface_point -- it is built in world vertices spanning shared edges and
# takes the bare offset -- so it is the one arm of the re-seat that a prop case structurally cannot
# cover. ADDED AFTER a mutant deleting exactly that arm survived all 122 cases in both suites.
func test_a_hole_shaft_rides_its_own_cell_mid_flight() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	assert_bool(cell != GridUtils.NO_CELL).override_failure_message(
			"no cell on this board has ground on all four sides; the case is vacuous").is_true()
	_game.grid.erase(cell)
	await _settle()
	assert_int(_walls_at(cell)).override_failure_message(
			"the hole grew no walls, so there is no shaft to fly").is_equal(4)

	var lift := BoardSpace.lift_offset()
	BoardSpace.stage([cell] as Array[Vector2i], lift)
	await _settle()
	assert_vector(_mirror().lip_at(cell).position).override_failure_message(
			"the settled shaft is not at the diorama, so this case starts from the wrong place"
			).is_equal_approx(lift, Vector3.ONE * 0.01)

	# Airborne, by hand -- a frame would let _process move the flight under the assertion.
	var plan := StagingFlight.schedule([cell] as Array[Vector2i])
	BoardSpace.begin_flight(plan, -lift, Vector3.ZERO, true)
	BoardSpace.advance_flight(StagingFlight.total(plan) * 0.5)
	_scene._drive_transition(0.0)

	var in_air := BoardSpace.flight_offset(cell)
	assert_bool(BoardSpace.in_flight(cell)).override_failure_message(
			"the tile is not in flight, so this case is asking about a settled board").is_true()
	assert_float(in_air.length()).override_failure_message(
			"the tile has already landed -- the rebuild would have re-seated the shaft anyway"
			).is_greater(0.1)
	assert_float((in_air - (-lift)).length()).override_failure_message(
			"the tile has not left its socket, where the unstaged placement is already right"
			).is_greater(0.1)

	assert_vector(_mirror().lip_at(cell).position).override_failure_message(
			"the shaft hung behind the cell it belongs to: it is at %s and its cell is at %s" \
			% [_mirror().lip_at(cell).position, BoardSpace.staged_offset(cell)]
			).is_equal_approx(BoardSpace.staged_offset(cell), Vector3.ONE * 0.01)

	BoardSpace.end_flight_now()
	BoardSpace.clear_staging()
	await _settle()


# --- The rim (#876 slice 2) ----------------------------------------------------------------------
#
# Headless renders nothing, so none of these can see whether a rim LOOKS like the mouth of a pit.
# What they can see is where its vertices are, and after #885 that is the half that has been wrong
# twice: slice 1 put a surface in a plane something else already drew, and this slice's first draft
# seated the frame at the hole's own height, which on Terraces is 1-3 levels BELOW the ground it
# meets -- a shelf partway down the pit wall.

func _rim_pieces_at(cell: Vector2i) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	var lip := _mirror().lip_at(cell)
	if lip == null:
		return found
	for child in lip.get_children():
		if child.has_meta(BoardMirror.LIP_PART_META) \
				and child.get_meta(BoardMirror.LIP_PART_META) == "rim":
			found.append(child as MeshInstance3D)
	return found


func _rim_vertices_at(cell: Vector2i) -> PackedVector3Array:
	var points := PackedVector3Array()
	for piece in _rim_pieces_at(cell):
		var arrays: Array = piece.mesh.surface_get_arrays(0)
		points.append_array(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return points


# The dev's ruling, 2026-09-10: a PAINTED hole is a dressed mouth and an ERASED cell is a bare pit.
# Both halves in one case on purpose -- either alone passes while the rim is drawn for everything or
# for nothing, which is exactly the state this slice starts and ends in.
func test_a_painted_hole_wears_a_rim_and_an_erased_cell_does_not() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var painted := _an_inland_cell()
	assert_bool(painted != GridUtils.NO_CELL).override_failure_message(
			"no cell on this board has ground on all four sides; the case is vacuous").is_true()
	var erased := _an_inland_cell_other_than(painted)
	assert_bool(erased != GridUtils.NO_CELL).override_failure_message(
			"needed a second inland cell; the case is vacuous").is_true()
	var hole := _a_tile_of_kind(Terrain.Kind.VOID)
	assert_bool(hole.source >= 0).override_failure_message(
			"the tileset authors no VOID tile; the case is vacuous").is_true()
	_game.grid.paint(painted, hole.source, hole.coords)
	_game.grid.erase(erased)
	await _settle()
	assert_int(_mirror().lip_parts(painted, "rim")).override_failure_message(
			"a painted hole ringed by ground should wear a rim on all four sides "
			+ "and in all four corners").is_equal(8)
	assert_int(_mirror().lip_parts(erased, "rim")).override_failure_message(
			"an erased cell has no tile and no art, so it must stay a bare pit").is_equal(0)
	# The pit itself is unchanged by any of this: the erased cell still hangs its walls.
	assert_int(_walls_at(erased)).override_failure_message(
			"an erased cell lost its walls when it lost its rim").is_equal(4)


# THE MITRE. Two coplanar quads sharing a span is the z-fight slice 1 shipped, and a frame assembled
# from strips that each ran the cell's full width would rebuild it in every corner. Asked as
# geometry rather than as a piece count, so it cannot pass by counting the right number of wrong
# pieces.
func test_no_two_pieces_of_one_rim_overlap() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	var hole := _a_tile_of_kind(Terrain.Kind.VOID)
	_game.grid.paint(cell, hole.source, hole.coords)
	await _settle()
	var pieces := _rim_pieces_at(cell)
	assert_int(pieces.size()).override_failure_message("no rim to check").is_equal(8)
	var boxes: Array[Rect2] = []
	for piece in pieces:
		var box := piece.mesh.get_aabb()
		# FLATTENED to the ground plane: two pieces at different heights still fight when they
		# share a footprint, because the seating is what decides which is on top and a ramped
		# neighbour can put them level.
		boxes.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			# Shrunk, so pieces that merely TOUCH along a shared edge are not counted as overlapping
			# -- that is the frame joining up, which is the point.
			var overlap := boxes[i].grow(-0.01).intersects(boxes[j].grow(-0.01))
			assert_bool(overlap).override_failure_message(
					("rim pieces %d and %d share footprint %s / %s -- two coplanar quads, "
					+ "which is the #885 z-fight rebuilt") % [i, j, boxes[i], boxes[j]]).is_false()


# THE SEAT, and the finding that forced it. A rim hangs at the height of the GROUND IT MEETS, never
# at the hole's own -- measured on Terraces, 10 of its 14 ground-facing hole edges have the ground
# 1-3 levels above the hole, and no shipped board has ever raised a hole at all. Seated at its own
# height the frame is a shelf partway down the pit wall.
func test_a_rim_seats_at_its_neighbours_height_not_the_holes_own() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	var hole := _a_tile_of_kind(Terrain.Kind.VOID)
	_game.grid.paint(cell, hole.source, hole.coords)
	var raised := cell + Vector2i.UP
	var climb := Terrain.UNITS_PER_LEVEL
	_game.board_heights.set_corners(raised, Vector4i(climb, climb, climb, climb))
	await _settle()
	var points := _rim_vertices_at(cell)
	assert_int(points.size()).override_failure_message("no rim to measure").is_greater(0)
	var highest := -INF
	var lowest := INF
	for point: Vector3 in points:
		highest = maxf(highest, point.y)
		lowest = minf(lowest, point.y)
	assert_float(highest).override_failure_message(
			"no part of the rim reached the raised neighbour's surface, so the frame is seated at "
			+ "the hole's own height -- a shelf partway down the pit wall").is_equal_approx(
			BoardSpace.world_y_of_height(float(climb)), 0.001)
	assert_float(lowest).override_failure_message(
			"the whole rim rose with one neighbour; each edge seats at its OWN neighbour"
			).is_equal_approx(BoardSpace.world_y_of_height(0.0), 0.001)


# A ramped neighbour's shared edge is TILTED, and one height for the edge cannot follow it -- which
# is why the seat reads edge_of_corners' TWO corner heights and interpolates along the edge. Asked
# of the north MID STRIP rather than of every vertex on the north edge: the corners there answer to
# two neighbours and take the lower, which is the cliff and not the ramp.
func test_a_rim_follows_a_tilted_neighbour_edge() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	var hole := _a_tile_of_kind(Terrain.Kind.VOID)
	_game.grid.paint(cell, hole.source, hole.coords)
	# Corners run (NW, NE, SE, SW), and the north neighbour's SOUTH edge is the one facing this hole
	# -- so lifting SE against SW tilts exactly the edge the hole's north rim sits on.
	var climb := Terrain.UNITS_PER_LEVEL
	_game.board_heights.set_corners(cell + Vector2i.UP, Vector4i(0, climb, climb, 0))
	await _settle()
	var strip := _widest_rim_piece_on_north(cell)
	assert_object(strip).override_failure_message(
			"no rim piece spans the north edge").is_not_null()
	var arrays: Array = strip.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var west_x := INF
	var east_x := -INF
	var west_y := 0.0
	var east_y := 0.0
	for point: Vector3 in points:
		if point.x < west_x:
			west_x = point.x
			west_y = point.y
		if point.x > east_x:
			east_x = point.x
			east_y = point.y
	assert_float(east_y).override_failure_message(
			"the north strip is flat across a neighbour whose edge rises west to east -- the seat "
			+ "is reading ONE height for the edge (its midpoint) instead of its two corners"
			).is_greater(west_y + 0.001)


# #308's law: the key has to name the TILE, or repainting one hole tile as another leaves the first
# one's ring lying in the second one's pit.
func test_repainting_a_hole_replaces_its_rim() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var voids := _tiles_of_kind(Terrain.Kind.VOID)
	assert_int(voids.size()).override_failure_message(
			"the tileset authors fewer than two VOID tiles; the case is vacuous").is_greater(1)
	var cell := _an_inland_cell()
	_game.grid.paint(cell, voids[0].source, voids[0].coords)
	await _settle()
	var before := _rim_material_of(cell)
	var first_uv := _rim_uv_of(cell)
	_game.grid.paint(cell, voids[1].source, voids[1].coords)
	await _settle()
	assert_object(_rim_material_of(cell)).override_failure_message(
			"the rim lost its material on repaint").is_not_null()
	assert_bool(_rim_uv_of(cell).is_equal_approx(first_uv)).override_failure_message(
			"the rim still samples the FIRST tile's patch after a repaint -- the diff key does not "
			+ "name the tile, so the old ring is left lying in the new pit").is_false()
	assert_object(before).is_not_null()


# The dev's per-placement toggle (2026-09-10). A merged hole drops the corner pieces that would
# otherwise carry the ring's art across an edge it shares with another hole, so two mouths read as
# one; an unmerged one keeps its whole ring. Both spellings of the same pair of cells, so the case
# cannot pass by drawing the same thing twice.
func test_merging_a_hole_opens_its_mouth_toward_the_hole_beside_it() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var cell := _an_inland_cell()
	var near := cell + Vector2i.RIGHT
	var hole := _a_tile_of_kind(Terrain.Kind.VOID)
	var merged := GridUtils.void_merge_alternative(_game.grid.tile_set, hole.source, hole.coords)
	assert_int(merged).override_failure_message(
			"the tileset authors no void_merge alternative; the case is vacuous").is_greater(0)
	_game.grid.paint(cell, hole.source, hole.coords)
	_game.grid.paint(near, hole.source, hole.coords)
	await _settle()
	# Three sides meet ground and the fourth is the hole next door: the whole ring, minus the strip
	# on that side -- three mid pieces and all four corners.
	var neighbour_before := _mirror().lip_parts(near, "rim")
	var whole := _mirror().lip_parts(cell, "rim")
	assert_int(whole).override_failure_message(
			"an unmerged hole beside another should keep every corner of its ring").is_equal(7)
	_game.grid.paint(cell, hole.source, hole.coords, merged)
	await _settle()
	assert_int(_mirror().lip_parts(cell, "rim")).override_failure_message(
			"merging did not drop the corners facing the hole next door, so the two mouths still "
			+ "read as separate pits").is_equal(5)
	# And the neighbour is untouched: a cell's flag governs its OWN rim, so there is no pair rule
	# to disagree about and a half-merged chasm is legible rather than contradictory.
	assert_int(_mirror().lip_parts(near, "rim")).override_failure_message(
			"merging one hole changed the rim of the hole beside it").is_equal(neighbour_before)


# A second inland cell, far enough from the first that painting one cannot change the other mask.
func _an_inland_cell_other_than(exclude: Vector2i) -> Vector2i:
	for cell: Vector2i in _game.grid.get_used_cells():
		if absi(cell.x - exclude.x) <= 1 and absi(cell.y - exclude.y) <= 1:
			continue
		var ringed := true
		for dir in GridUtils.CARDINAL_DIRECTIONS:
			if not GridUtils.has_ground(_game.grid, cell + dir):
				ringed = false
				break
		if ringed:
			return cell
	return GridUtils.NO_CELL


# Every tile of a kind rather than the first: the repaint case needs two DIFFERENT hole tiles, and
# naming their coordinates here is what an atlas swap would silently invalidate.
func _tiles_of_kind(wanted: Terrain.Kind) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var tiles: TileSet = _game.grid.tile_set
	for s in tiles.get_source_count():
		var source_id := tiles.get_source_id(s)
		var source := tiles.get_source(source_id) as TileSetAtlasSource
		if source == null:
			continue
		for i in source.get_tiles_count():
			var coords := source.get_tile_id(i)
			var data := source.get_tile_data(coords, 0)
			if data != null and GridUtils.terrain_kind_of(data) == wanted:
				found.append({"source": source_id, "coords": coords})
	return found


func _rim_material_of(cell: Vector2i) -> Material:
	var pieces := _rim_pieces_at(cell)
	if pieces.is_empty():
		return null
	return pieces[0].mesh.surface_get_material(0)


# WHERE IN THE ATLAS a rim samples, which is the one thing that says whose ring it is wearing. The
# two hole tiles are cut into patches of their own, so their UVs cannot collide.
func _rim_uv_of(cell: Vector2i) -> Vector2:
	var pieces := _rim_pieces_at(cell)
	if pieces.is_empty():
		return Vector2(-1.0, -1.0)
	var arrays: Array = pieces[0].mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	return uvs[0]


# The north MID strip: the widest piece touching the hole's north edge. The corners touch it too and
# are a fifth its width, which is what makes "widest" the discriminator rather than a part name no
# case outside BoardMirror should have to spell.
func _widest_rim_piece_on_north(cell: Vector2i) -> MeshInstance3D:
	var north := BoardSpace.vertex_point(cell, 0.0).z
	var widest: MeshInstance3D = null
	var span := 0.0
	for piece in _rim_pieces_at(cell):
		var box := piece.mesh.get_aabb()
		if absf(box.position.z - north) > 0.001:
			continue
		if box.size.x > span:
			span = box.size.x
			widest = piece
	return widest


# --- #904: how MANY blades a tuft plants ---------------------------------------------------------
#
# tuft_density is tuft_scale's twin for COUNT, and the same live-knob rule applies: a value read
# only at build time would need a repaint to show, which is the one failure that makes a tuning
# panel worthless. So the sweep is what these cases are about, not the arithmetic.
#
# Deliberately NOT pinned: how many plants any authored tile draws. That is content (the razor), so
# every expectation below derives from the tuft standing in front of it.

func test_the_density_knob_thins_a_tuft_that_is_already_standing() -> void:
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var richest := _richest_tuft_tile()
	assert_bool(not richest.is_empty()).override_failure_message(
			"no TUFT tile draws more than one plant, so there is nothing to thin and this case " \
			+ "would pass against any bug").is_true()

	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, richest.source, richest.coords)
	await _settle()
	var root := mirror.prop_at(cell)
	assert_object(root).override_failure_message("a TUFT tile stood nothing up").is_not_null()
	var planted := root.get_child_count()

	mirror.tuft_density = 1.0
	assert_int(_visible_blades(root)).override_failure_message(
			"at density 1.0 the tuft shows %s of its %s plants — full density must plant every one " \
			% [_visible_blades(root), planted] + "the art draws").is_equal(planted)

	mirror.tuft_density = 0.5
	assert_object(mirror.prop_at(cell)).override_failure_message(
			"the tuft was REBUILT between the writes — a rebuilt one picks the new density up at " \
			+ "build time, so this case can no longer see the knob failing to reach a standing tuft" \
			).is_same(root)
	assert_int(_visible_blades(root)).override_failure_message(
			"halving the density left %s of %s plants showing — the knob does not reach a tuft that " \
			% [_visible_blades(root), planted] + "is already built, so tuning it does nothing until " \
			+ "the cell is repainted").is_equal(int(ceil(planted * 0.5)))

	mirror.tuft_density = 0.0
	assert_int(_visible_blades(root)).override_failure_message(
			"at density 0 the tuft still shows plants").is_equal(0)

	mirror.tuft_density = 1.0
	assert_int(_visible_blades(root)).override_failure_message(
			"thinning a tuft and putting the knob back did not bring every plant back — the knob is " \
			+ "one-way, which makes it unusable for tuning by eye").is_equal(planted)


func test_thinning_hides_the_SAME_plants_every_time_a_tuft_is_built() -> void:
	# A tuft is rebuilt whenever its cell is repainted, so an unstable subset means the grass
	# reshuffles itself as the board is edited. The threshold is ranked off the cluster's own rect
	# for exactly this, and nothing else in the suite would notice it drifting.
	_scene.load_mission(PROLOG)
	await _settle()
	_game.game_state = _game.GameState.DEV_MODE
	var mirror := _scene.get_node("BoardMirror") as BoardMirror
	var richest := _richest_tuft_tile()
	assert_bool(not richest.is_empty()).override_failure_message(
			"no TUFT tile draws more than one plant; the case is vacuous").is_true()

	mirror.tuft_density = 0.5
	var cell: Vector2i = _game.grid.get_used_cells()[0]
	_game.grid.paint(cell, richest.source, richest.coords)
	await _settle()
	var first := _blade_visibility(mirror.prop_at(cell))
	assert_bool(first.has(true) and first.has(false)).override_failure_message(
			"half density hid all or none of this tile's plants, so this case cannot tell a stable " \
			+ "subset from an unstable one").is_true()

	# Repaint the same tile over the same cell: a fresh tuft off the same art.
	_game.grid.erase(cell)
	await _settle()
	_game.grid.paint(cell, richest.source, richest.coords)
	await _settle()
	assert_array(_blade_visibility(mirror.prop_at(cell))).override_failure_message(
			"rebuilding the tuft hid a different set of plants — the grass reshuffles itself every " \
			+ "time a cell is repainted").is_equal(first)


# How many of a standing tuft's plants are drawn.
func _visible_blades(root: Node3D) -> int:
	var shown := 0
	for child in root.get_children():
		var sprite := child as Sprite3D
		if sprite != null and sprite.has_meta(BoardMirror.TUFT_META) and sprite.visible:
			shown += 1
	return shown


# Which of them, in build order — an ORDERED answer, so a case can compare two builds rather than
# just counting and missing a reshuffle that kept the count.
func _blade_visibility(root: Node3D) -> Array[bool]:
	var out: Array[bool] = []
	for child in root.get_children():
		var sprite := child as Sprite3D
		if sprite != null and sprite.has_meta(BoardMirror.TUFT_META):
			out.append(sprite.visible)
	return out
