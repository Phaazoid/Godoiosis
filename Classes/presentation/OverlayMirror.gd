extends Node
class_name OverlayMirror

# The 4c observer (#222): polls the 2D OverlayManager's retained state every frame
# and diffs it into BoardOverlays / UnitMirror — board markup parity with ZERO
# trigger-site hooks (the alternative was ~40 sites across 9 files; UnitMirror's
# poll-don't-wire precedent, applied to overlays). The 2D stays the ONE authority:
# every cell set, texture, tint and animation arrives by copy — the aim's travel-order
# flash IS OverlayManager.aim_flash_levels(), polled; arrow textures arrive pre-picked on the retained
# preview sprites; validity tints arrive pre-applied. Value-diff before every push
# (fills compare SORTED — get_used_cells/Dictionary orderings aren't frame-stable),
# so a static board costs comparisons, not writes.
#
# Deliberately NOT mirrored: the 2D hover layer's POINTER role (battle3d's bracket
# is the 3D pointer; AIM covers the footprint role), CursorController, and the 2D
# brush ghost (the 3D has its own block ghost).
#
# ZONE_PATROL and the picked-zone highlight ARE mirrored as of #231, reversing this
# file's earlier "dev authoring stays on the 2D surface" exclusion: authoring moved
# into the 3D view, and patrol is the brush's DEFAULT zone kind, so leaving it out
# made zone painting invisible exactly where it is now done. They are the only two
# layers whose mirroring is VISIBILITY-GATED — they are authoring scaffolding the 2D
# shows solely while the Tile Brush tab is up, so mirroring their cells alone would
# leak patrol zones into play. Mirror the QUESTION ("should this be on screen"),
# which is cells AND visible, never just the field the cells happen to live in.
#
# It also owns the fire poll: BoardMirror's flame markers are board markup with the
# same cadence question, and this is the node that already runs every frame.


var game: Node2D            # the hidden Game coordinator; set by battle3d._ready
var overlays: BoardOverlays
var unit_mirror: UnitMirror
var board_mirror: BoardMirror   # for the fire poll; set by battle3d._ready

var _last_cells: Dictionary[BoardOverlays.Layer, Array] = {}
var _last_markers: Dictionary[BoardOverlays.Layer, Array] = {}
var _last_ghosts: Array[Dictionary] = []
var _last_fire: Array[Vector2i] = []
var _last_cover: Array[Vector2i] = []
var _queued_ice: Array[Vector2i] = []   # the cells the 2D ghosts a freeze on, read off its previews
var _pick_texture: Texture2D   # the (1,0) "pick this unit" tile art, cut lazily

# Every value-diff below is blind to the board's HEIGHTS (#308): a fill's tilt and a flame's
# footing both come from BoardHeights, and neither is in the cells being compared. Gated on the
# source changing rather than folded into every key -- one int compare per frame.
var _last_heights_version := -1
var _heights_moved := false

# ...and blind to the TEAR-OUT the same way (#521): a flame stands on its cell's surface, and the
# whole cell can lift off the board while the burning set stays byte-identical. #308's rule applied
# to the second store this poll now draws through -- gate on that store having moved, never on a
# copy of what it holds.
var _last_staging_version := -1
var _staging_moved := false
var _last_basin_version := -1
var _basin_moved := false
# ...and blind to BoardOverlays' own numbers this poll bakes in: a lift, a billboard's size, a cone's
# width (#1373). Moving one drops every cache below, so the frame re-hands everything.
var _last_geometry_version := -1

var _last_trace_version := -1   # OverlayManager.sight_trace_version -- the store's own signal (#308)
var _last_reach_line_version := -1   # ...and the reach lines, #710 slice 1 by way of #1069
var _last_strike_version := -1   # ...and the queued attacks' marks (#1247)
var _last_outline_version := -1  # ...and the focus stroke's (slice 4)
var _last_source_edges_version := -1   # ...and the aimed carving's source outline (#699)
var _last_source_reach_version := -1   # ...and its reach brackets (#1319)
var _last_squad_lines_version := -1   # ...and the squad's range and tethers (#1070)
var _shake_pushed := 0.0   # the last pluck pushed, so a still tether costs no per-frame write
var _moments_drawn := false   # whether the moment layers hold anything, so an idle board costs nothing (#367)
# A death's PULSE light (#1104) narrows to nothing at both ends and swells in the middle -- the shape,
# as per-point width scales along its sampled stroke (sin over nine points).
const GLOW_TAPER: Array[float] = [0.0, 0.383, 0.707, 0.924, 1.0, 0.924, 0.707, 0.383, 0.0]
# The zones' wall (#955), built on first need, and what it was last built from -- the zones, the
# knobs and the colours -- so a still board rebuilds nothing.
var _zone_walls: ZoneWalls
var _last_wall_key: Array = []
var _walls_staged := false   # a staging was up last frame, so the wall owes one placement home (#1118)

# How far over a leader's crown the finished tick stands (#1776), in world units: the crown's own ink
# clear of the tick's.
const TICK_OVER_CROWN := 0.4

# How far the drop pointer stands off the cliff face it hangs on (#431), in cells. A depth-buffer
# epsilon, not a feel value: big enough that a coplanar wall cannot stipple through it, small
# enough to be invisible -- roughly a sixteenth of a texture pixel, against a depth precision floor
# some three orders of magnitude finer at board distances. Anything the eye can resolve here reads
# as the ribbon breaking where the fall starts, which is what this pointer keeps being reported
# for. The two failure modes pull opposite ways: raise it if a wall ever stipples through, lower it
# if the corner ever gaps.
const WALL_CLEARANCE := 0.001

# How far the pointer runs PAST each of its join points, in cells. A butt joint between two quads
# meeting at a right angle can leave a sub-pixel sliver where neither covers the corner; a hair of
# overlap cannot, and costs nothing visually because both ends tuck into art of the same colour.
const JOIN_OVERLAP := 0.005


func _process(_delta: float) -> void:
	if game == null or overlays == null:
		return
	var om: OverlayManager = game.overlay_manager
	_heights_moved = _poll_heights()   # once per frame, ahead of every diff that reads it
	_staging_moved = _poll_staging()
	_basin_moved = _poll_basin()
	_poll_geometry()

	_fill(BoardOverlays.Layer.MOVE, om.move_overlay.get_used_cells())
	_fill(BoardOverlays.Layer.INVALID_MOVE, om.invalidmove_overlay.get_used_cells())
	# The four play kinds are not washed: _zones draws their rim marks, emblems and wall (#955).
	# Authoring scaffolding: cells AND the authoring INTENT, or patrol zones leak into play. The
	# highlight is ALSO the play-time leash reveal (#710), so its gate is either intent, and its
	# tint is copied from the 2D like AIM's since the colour became a knob.
	var authoring: bool = om.zones_authoring_visible
	_fill_gated(BoardOverlays.Layer.ZONE_PATROL, om.zone_overlay, authoring)
	_fill_gated(BoardOverlays.Layer.ZONE_HIGHLIGHT, om.zone_highlight_overlay, authoring or om.leash_revealed)
	if om.zone_highlight_overlay != null:
		overlays.set_layer_modulate(BoardOverlays.Layer.ZONE_HIGHLIGHT, om.zone_highlight_overlay.modulate)
	# YOUR unit's attack reach (#1066): cells and tint both copied from the 2D, ATTACK's shape.
	_fill_gated(BoardOverlays.Layer.REACH, om.reach_overlay, true)
	if om.reach_overlay != null:
		overlays.set_layer_modulate(BoardOverlays.Layer.REACH, om.reach_overlay.modulate)
	# ...and the enemy's ONE field under it. Its own layer rather than a second tint on REACH, because
	# a layer IS a plane and these two overlap wherever you are walking into danger -- which is the
	# cell the whole readout exists to flag.
	_fill_gated(BoardOverlays.Layer.THREAT, om.threat_overlay, true)
	if om.threat_overlay != null:
		overlays.set_layer_modulate(BoardOverlays.Layer.THREAT, om.threat_overlay.modulate)
	# A queued attack's footprint when it covers more than one tile (#1247), cells and tint by copy.
	_fill_gated(BoardOverlays.Layer.QUEUED_FOOTPRINT, om.queued_footprint_overlay, true)
	if om.queued_footprint_overlay != null:
		overlays.set_layer_modulate(BoardOverlays.Layer.QUEUED_FOOTPRINT, om.queued_footprint_overlay.modulate)

	# The aim footprint: its cells and steady colour by copy, then its travel-order flash per cell.
	_fill(BoardOverlays.Layer.AIM, om.hover_overlay.get_used_cells())
	overlays.set_layer_modulate(BoardOverlays.Layer.AIM, om.hover_overlay.modulate)
	# ...and its PAYLOAD tiles (#1058 D2b), in the footprint's colour: the 2D inset layer is the footprint's
	# child, so that modulate is the one it is drawn in there too.
	_fill_gated(BoardOverlays.Layer.PAYLOAD, om.payload_overlay, true)
	overlays.set_layer_modulate(BoardOverlays.Layer.PAYLOAD, om.hover_overlay.modulate)
	_aim_flash(om)

	_attack(om)
	_sight_trace(om)
	overlays.poll_beam_motion()   # #217 has no changed signal; this is the one composed read (#1042)
	_reach_lines(om)
	_queued_strikes(om)
	_focus_outline(om)
	_source_edges(om)
	_source_reach(om)
	_squad_lines(om)
	_tether_moments(om)
	_arrows(om)
	overlays.poll_path_arrows()   # a leaning arrow follows the camera (#227)

	var kb_trails: Array[Dictionary] = []
	var kb_ghosts: Array[Dictionary] = []
	_split_knockback(om, kb_trails, kb_ghosts)
	_markers(BoardOverlays.Layer.KNOCKBACK, kb_trails)

	_icons(om)
	_zones(om)
	_squad_count(om)
	_guard_links(om)
	_terrain(om)
	_ghost_sync(om, kb_ghosts)
	_standing_states()


# Did the board's height data move since the last frame? BoardHeights.dirty.version is the
# non-consuming read — it never takes the cell list away from battle3d's authoring poll, which is
# what that store's ONE-CONSUMER rule protects. Null heights (the headless Play boards) hold at -1,
# so a board with no store never reports a move.
func _poll_heights() -> bool:
	var heights := _heights()
	var version: int = -1 if heights == null else heights.dirty.version
	if version == _last_heights_version:
		return false
	_last_heights_version = version
	return true


# Has the tear-out moved since the last frame (#521)? BoardSpace.staging_version is monotonic and
# non-consuming -- DirtyCells.version's shape -- so battle3d's own staging poll and this one can
# both read it without either taking it away from the other.
func _poll_staging() -> bool:
	if BoardSpace.staging_version == _last_staging_version:
		return false
	_last_staging_version = BoardSpace.staging_version
	return true


# Has the water basin moved since the last frame (#654) -- its depth knob was dragged, or a cell
# started or stopped dipping? A fill diffs on its CELLS, which a dip leaves alone, so
# its gate reads this (#308's law: gate on the store the render reads). Markers need nothing: they diff
# on the positions _anchor computes, and _anchor subtracts the drop.
func _poll_basin() -> bool:
	if BoardSpace.basin_version == _last_basin_version:
		return false
	_last_basin_version = BoardSpace.basin_version
	return true


# Has a BoardOverlays number this poll composes into what it hands over moved (#1373)? A Game-tab
# lift or width turned on a still board would otherwise reach nothing until the next hover changed a
# key. Dropping the caches rather than threading a flag into each gate: every channel below already
# re-hands on a cold cache, so there is one place to get this right instead of eight.
func _poll_geometry() -> void:
	if overlays.geometry_version == _last_geometry_version:
		return
	_last_geometry_version = overlays.geometry_version
	_last_cells.clear()
	_last_markers.clear()
	_last_wall_key = []
	_last_reach_line_version = -1
	_last_strike_version = -1
	_last_outline_version = -1
	_last_source_edges_version = -1
	_last_source_reach_version = -1
	_last_squad_lines_version = -1


# Which cells are alight and which are dug in, each straight off its ONE enumeration form. Polled
# rather than wired because a states_changed signal would fire inside the resolver's per-effect
# loop and churn markers many times within a single pass; the poll coalesces a frame into one
# reconcile, and covers the sim, the dev brush, tick_states and load alike (#231).
func _standing_states() -> void:
	if board_mirror == null:
		return
	var frozen: Array[Vector2i] = game.terrain_states.cells_with(Terrain.TileState.FROZEN)
	frozen.sort()
	board_mirror.show_ice(_heights(), frozen, _queued_ice,
			overlays.marker_lift(BoardOverlays.Layer.TERRAIN_PREVIEW))
	var burning: Array[Vector2i] = game.terrain_states.burning_cells()
	burning.sort()
	var covered: Array[Vector2i] = game.terrain_states.cells_with(Terrain.TileState.COVER)
	covered.sort()
	# A marker STANDS on its cell's surface, so raising that cell moves it while the burning set
	# stays byte-identical (#308).
	if not _heights_moved and not _staging_moved and _last_fire == burning and _last_cover == covered:
		return
	_last_fire = burning
	_last_cover = covered
	var heights: BoardHeights = game.board_heights
	board_mirror.refresh_states(heights, burning, covered)


# --- Fills -------------------------------------------------------------------------

# _fill's twin for a layer the 2D shows and hides. `wanted` is the AUTHORING INTENT, passed
# in rather than read off the node's `.visible` — that field is the 2D's own render fact and
# is false in this very host, because Battle3D hides the whole 2D board behind the diorama.
# Keying on it made the mirror go dark exactly where it is needed (#231; #232's lesson, which
# the first draft of this function quoted and then broke). `source` is untyped (OverlayManager
# declares zone_overlay with no type) and NULL on headless Play boards, which supply bare
# Node2Ds and never build the highlight. Hiding costs one push: _fill's value-diff holds after.
func _fill_gated(layer: BoardOverlays.Layer, source, wanted: bool) -> void:
	var node := source as TileMapLayer
	var cells: Array[Vector2i] = []
	if wanted and node != null:
		cells = node.get_used_cells()
	_fill(layer, cells)


# Which row a marked cell's overlay lies on (#273) — a move-range tile on a terrace has to sit
# ON the terrace. Read off the hidden game rather than passed, unlike BoardMirror.sync: this class
# already POLLS the game for everything it draws, and nothing here takes board state as an
# argument. Null-guarded for the headless Play boards that never set `game`.
func _row_of(cell: Vector2i) -> int:
	var heights := _heights()
	return BoardSpace.top_row_of(heights.elevation_at(cell) if heights != null else 0)


# Null on the headless Play boards that never set `game`; BoardSpace.surface_point reads that as
# flat, so every anchor keeps working on a board with no heights wired.
func _heights() -> BoardHeights:
	if game == null:
		return null
	var heights: BoardHeights = game.board_heights
	return heights


# The cell list is only PART of the key: how a fill lies on its cell also depends on that cell's
# ramp rise (#281), and a Vector3i carries the row but not the rise. So a rise painted onto a
# cell whose elevation did not change leaves this array identical while the render must move —
# hence the heights gate rather than a per-cell rise lookup in the comparison (#308). Since #427
# slice 2 the same is true of a ramp's CLIMB, which the gate already covers for the same reason.
func _fill(layer: BoardOverlays.Layer, used: Array[Vector2i]) -> void:
	var cells: Array[Vector3i] = []
	for cell in used:
		cells.append(BoardSpace.of_cell(cell, _row_of(cell)))
	cells.sort()
	if not _heights_moved and not _basin_moved and _last_cells.get(layer, Array()) == cells:
		return
	_last_cells[layer] = cells
	overlays.set_cells(layer, cells, _heights())


# The aim's travel-order flash (#1057 part 2): each lit tile is the footprint's LIVE colour whitened
# by the 2D's level for it, so a watch aim and every aim palette flash from their own colour. There
# is no clock here -- the 2D holds it, under Game, so a modal freezes both views together.
# The PAYLOAD layer takes the same map: its cells and AIM's never meet, and a layer ignores a cell it
# does not hold, so one set of levels lights each tile on whichever layer drew it.
func _aim_flash(om: OverlayManager) -> void:
	var colors: Dictionary[Vector3i, Color] = {}
	var base: Color = om.hover_overlay.modulate
	var levels := om.aim_flash_levels()
	for cell: Vector2i in levels:
		if levels[cell] > 0.0:
			colors[BoardSpace.of_cell(cell, _row_of(cell))] = AimFlash2D.tint(base, levels[cell])
	overlays.set_cell_colors(BoardOverlays.Layer.AIM, colors)
	overlays.set_cell_colors(BoardOverlays.Layer.PAYLOAD, colors)


# ATTACK is TRIPLE-use in 2D: reach fill at (0,0), target-pick markers at (1,0), and the
# vertically-blocked reach cells at (2,0) (#258) — split by atlas coords; the heal-green arrives
# as the layer modulate. The split is EXPLICIT per coord: an `else` catch-all here silently drew
# any new coord as plain red reach, which is how the blocked state would have vanished in 3D.
#
# The reach half hands its cells to _fill rather than lifting and diffing them here: a hand-copied
# diff is a second copy of whatever _fill's key gets wrong, which is exactly how #308 had two homes.
func _attack(om: OverlayManager) -> void:
	var reach: Array[Vector2i] = []
	var blocked: Array[Vector2i] = []
	var picks: Array[Dictionary] = []
	for cell: Vector2i in om.attack_overlay.get_used_cells():
		var coords: Vector2i = om.attack_overlay.get_cell_atlas_coords(cell)
		if coords == OverlayManager.TARGET_ATLAS_COORDS:
			picks.append(_marker(_anchor(cell), _target_pick_texture(om), Color.WHITE))
		elif coords == OverlayManager.BLOCKED_ATLAS_COORDS:
			blocked.append(cell)
		else:
			reach.append(cell)
	_fill(BoardOverlays.Layer.ATTACK, reach)
	_fill(BoardOverlays.Layer.ATTACK_BLOCKED, blocked)
	overlays.set_layer_modulate(BoardOverlays.Layer.ATTACK, om.attack_overlay.modulate)
	# Derived, never a second colour: the 2D hatch tile wears the same modulate, so the 3D twin
	# is the same modulate dimmed by one tunable factor (a GameKnobs row).
	var dim: float = OverlayManager.BLOCKED_REACH_DIM
	var m: Color = om.attack_overlay.modulate
	overlays.set_layer_modulate(BoardOverlays.Layer.ATTACK_BLOCKED, Color(m.r * dim, m.g * dim, m.b * dim, m.a))
	_markers(BoardOverlays.Layer.TARGET_PICK, picks)


# The aim's sight line (#258), lifted into the diorama at the trajectory's own heights -- the arc
# a lob clears a wall by is literally visible, a gun's line is straight by construction. Gated on
# the store's own version, never a copied key (#308); the points and the verdict were computed ONCE
# by Reach.sight_trace, so this is a second projection of one answer, not a second computation.
func _sight_trace(om: OverlayManager) -> void:
	if om.sight_trace_version == _last_trace_version:
		return
	_last_trace_version = om.sight_trace_version
	var points := PackedVector3Array()
	var tint := SightTrace2D.CLEAR_COLOR   # colours COPIED from the 2D renderer, never restated
	var trace: Reach.SightTrace = om.sight_trace
	if trace != null:
		if trace.blocked:
			tint = SightTrace2D.BLOCKED_COLOR
		for p in trace.points:
			# The conversion is BoardSpace's since #887 -- the arc's sky strike draws the same
			# trajectory, and two spellings of "where does a trace point sit" is Law #4.
			points.append(BoardSpace.trace_point(p))
	overlays.set_line(BoardOverlays.Layer.SIGHT_TRACE, points, tint)


# Who reaches the hovered cell (#1069), gated on one version. The colour is COPIED from the 2D
# renderer, as the trace's is.
#
# ONE LAYER, where slice 2's intents were two. The split existed to carry a per-material FLASH for a
# felling intent, and a reach line cannot know lethality -- so there is nothing left for a second
# layer to express and #1069 deleted it rather than leaving an empty one standing.
#
# Marks rather than segments, so the bead measures along the arc and its cone as one run -- and the
# CONE rides alongside as a solid's own terms (base, tip, base radius), because the diorama draws it
# as geometry rather than as the tapering ribbon the flat view still uses. The radius is composed
# HERE and not in ThreatLines2D: the scale is a multiple of the shaft's width, and the shaft's width
# is a BoardOverlays export that a 2D node has no way to see.
func _reach_lines(om: OverlayManager) -> void:
	if om.reach_line_version == _last_reach_line_version:
		return
	_last_reach_line_version = om.reach_line_version
	var marks: Array[Array] = []
	# The width scales ride ALONGSIDE the strokes rather than being re-derived here: ThreatLines2D
	# owns the mark's shape, and the flat view lays out its cone polygon off the same answer (#1059).
	var widths: Array[Array] = []
	var cones: Array[Dictionary] = []
	for i in om.reach_line_marks.size():
		var flat: Array[PackedVector3Array] = []
		flat.assign(om.reach_line_marks[i])
		var strokes: Array[PackedVector3Array] = []
		for stroke: PackedVector3Array in flat:
			var points := PackedVector3Array()
			for p: Vector3 in stroke:
				points.append(BoardSpace.trace_point(p))
			strokes.append(points)
		marks.append(strokes)
		widths.append(ThreatLines2D.mark_widths(flat, ThreatLines2D.CONE_WIDTH_SCALE))
		var cone := ThreatLines2D.cone_of(flat, ThreatLines2D.CONE_WIDTH_SCALE)
		if cone.is_empty():
			cones.append({})
		else:
			# Lifted through the same trace_point the strokes are, so the solid sits exactly where
			# the stroke it replaces did rather than in a second space.
			cones.append({
				"base": BoardSpace.trace_point(cone["base"]),
				"tip": BoardSpace.trace_point(cone["tip"]),
				"radius": overlays.mark_width * float(cone["scale"]) * 0.5,
			})
	overlays.set_marks(BoardOverlays.Layer.REACH_LINES, marks,
			ThreatLines2D.MARK_LINE_COLOR, widths, cones)


# What a queued attack leaves (#1247), gated on one version: StrikeMarks2D's line work lifted through
# trace_point as the reach lines are, and its badge as a standing sprite at the same point. The marks
# the hovered unit is part of lift by their focus rank, badges over everything, its own attacks over
# the ones aimed at it (#1251). Each mark's colour rides its own tint. The POINTER rides its badge
# (#1253), so a mark's arrow and circle always draw as one; the line layers carry only the shafts, and
# both lifted ranks share one, the shafts staying depth-tested as #1247 declared.
const STRIKE_LAYER_OF_RANK: Array[BoardOverlays.Layer] = [BoardOverlays.Layer.QUEUED_STRIKES,
		BoardOverlays.Layer.QUEUED_STRIKES_FOCUS, BoardOverlays.Layer.QUEUED_STRIKES_FOCUS]


func _queued_strikes(om: OverlayManager) -> void:
	if om.queued_strike_version == _last_strike_version:
		return
	_last_strike_version = om.queued_strike_version
	var badges: Array[Dictionary] = []
	var pixel := StrikeMarks2D.STRIKE_BADGE_SIZE / float(StrikeMarks2D.BADGE_TEXELS)
	var shafts: Dictionary[BoardOverlays.Layer, Array] = {}
	var tints: Dictionary[BoardOverlays.Layer, Array] = {}
	for layer: BoardOverlays.Layer in STRIKE_LAYER_OF_RANK:
		shafts[layer] = []
		tints[layer] = []
	for entry: Dictionary in om.queued_strikes:
		var rank := om.strike_focus_rank(entry)
		var work := StrikeMarks2D.line_work(entry)
		if work.is_empty():
			continue
		var tint: Color = entry["tint"]
		var colour: Color = (entry["colour"] as Color) * tint
		var shaft: PackedVector3Array = work["shaft"]
		if shaft.size() == 2:
			var layer := STRIKE_LAYER_OF_RANK[rank]
			var strokes: Array[PackedVector3Array] = [PackedVector3Array([BoardSpace.trace_point(shaft[0]),
					BoardSpace.trace_point(shaft[1])])]
			shafts[layer].append(strokes)
			tints[layer].append(colour)
		badges.append({"pos": BoardSpace.trace_point(StrikeMarks2D.badge_point(entry)),
				"texture": StrikeMarks2D.badge_texture(entry["icon"], entry["colour"]), "modulate": tint,
				"exact": true, "pixel_size": pixel, "on_top": rank,
				"pointer": {"base": BoardSpace.trace_point(work["base"]), "tip": BoardSpace.trace_point(work["tip"]),
						"radius": overlays.mark_width * ThreatLines2D.CONE_WIDTH_SCALE * 0.5, "tint": colour}})
	for layer: BoardOverlays.Layer in shafts:
		var marks: Array[Array] = []
		marks.assign(shafts[layer])
		var colours: Array[Color] = []
		colours.assign(tints[layer])
		overlays.set_marks(layer, marks, Color.WHITE, [], [], colours)
	_markers(BoardOverlays.Layer.QUEUED_BADGES, badges)


func _target_pick_texture(om: OverlayManager) -> Texture2D:
	if _pick_texture == null:
		var source := om.attack_overlay.tile_set.get_source(OverlayManager.SOURCE_ID) as TileSetAtlasSource
		_pick_texture = GridUtils.tile_sprite(source, OverlayManager.TARGET_ATLAS_COORDS)
	return _pick_texture


# --- Sprite channels ---------------------------------------------------------------

# Planned + hover + group-preview path arrows: the retained preview Sprite2Ds carry
# the already-picked texture (14 authored variants) and the already-computed
# validity tint — copy, never re-derive.
func _arrows(om: OverlayManager) -> void:
	var entries: Array[Dictionary] = []
	var moves: Array = om.planned_move_by_unit.values()
	if om.hover_move_preview != null:
		moves.append(om.hover_move_preview)
	moves.append_array(om.hover_move_previews)
	for move in moves:
		var action := move as MoveAction
		if action == null:
			continue
		for sprite: Sprite2D in action.preview:
			if not is_instance_valid(sprite) or sprite.texture == null:
				continue
			entries.append(_marker(_anchor_px(sprite.global_position), sprite.texture, sprite.modulate))
	_markers(BoardOverlays.Layer.PATH_ARROWS, entries)


# knockback_preview_sprites holds BOTH halves of the preview; the parent says which:
# arrow trail under ArrowIconOverlay, landing ghost under ProjectedUnitOverlay.
#
# The trail is HONEST about height since the #259 rework: a sprite stamped kb_air_from is a
# FLOWN cell and hangs flat at the launch cell's level rather than lying on whatever is below
# (the hole it sails over, the ground under the cliff); the kb_drop_from sprite is the landing,
# anchored on its own surface; everything past it is a tumble step lying on its own slope. Where
# consecutive cells' surfaces do not MEET, _append_drop folds the ribbon down the gap -- "in the
# air until he would drop, then straight down to his destination" (dev).
func _split_knockback(om: OverlayManager, trails: Array[Dictionary], ghosts: Array[Dictionary]) -> void:
	# Which unit each landing ghost stands in for (#358) -- the 2D already keeps the pairing.
	var owner_of := {}
	for unit: Variant in om.knockback_ghost_by_unit.keys():
		owner_of[om.knockback_ghost_by_unit[unit]] = unit
	for node in om.knockback_preview_sprites:
		if not is_instance_valid(node):
			continue
		var sprite := node as Sprite2D
		if sprite == null:
			continue
		# The drop pointer is hung off a trail sprite BEFORE the flat-arrow skip: a void removal
		# nulls the landing's texture (no flat arrowhead on a hole) but the pointer still draws.
		if sprite.get_parent() == om.arrow_icon_overlay:
			_append_drop(trails, sprite)
		if sprite.texture == null:
			continue
		var entry: Dictionary
		if sprite.has_meta("kb_air_from"):
			entry = _marker(_air_anchor(sprite.global_position, sprite.get_meta("kb_air_from")),
					sprite.texture, sprite.modulate)
		else:
			entry = _marker(_anchor_px(sprite.global_position), sprite.texture, sprite.modulate)
		if sprite.get_parent() == om.arrow_icon_overlay:
			trails.append(entry)
		elif sprite.get_parent() == om.projected_unit_overlay:
			ghosts.append(_stands_for(entry, owner_of.get(sprite), sprite.global_position))


# The drop pointer (#431, replacing the #259 rework's stamped landing). THE RULE: a trail cell
# DROPS when the two surfaces meeting at the EDGE it was entered by are not at the same height.
# Nothing else is asked. That is why a shove that falls off a cliff, tumbles a ramp and then
# plummets off its lip now draws a pointer at BOTH breaks -- the old gate read a flag ("did this
# shove fall?") stamped on the ONE cell the flight ended on, so a second drop was unrepresentable
# however the flag was set. The heights the trail is already drawn at answer the question; the
# flag was a second seam for a fact the geometry holds (Law #4), and it went stale the moment the
# tumble learned to plummet.
#
# BoardSpace.surface_height_at_edge is the one answer to "how high is this cell's surface AT the
# edge it meets its neighbour on", and it carries exactly what this needs: a ramp's plane meets its
# neighbour's precisely at that edge. So a slide reads continuous and draws nothing, with no ramp
# special case anywhere. Since #472 the SPRITE'S OWN FALL is off the same call
# (MovementComponent._edge_drop) -- the pointer and the drop it promises are one question now,
# rather than two spellings that happened to agree on flat ground and not on a cliff.
#
# A break hangs ONE quad, and it starts falling AT THE EDGE (dev, round 5) -- the ribbon it has to
# meet begins at the back of the tile, so a fold placed anywhere further in leaves that much flat
# arrow sticking out behind the foot. On a ramp the same half cell is worse than untidy: a ramp's
# centre is half a level under its top edge, so a foot placed there lands mid-slope while the
# slope's own arrow starts at the top, and the mismatch reads as a tail. Both ends therefore land
# on the SAME point the flat markers do: the top on the ribbon crossing the edge above, the foot on
# the surface AT the edge -- never at the cell's centre, which is a different height on any slope.
#
# The layer's own clearance does the rest: at the edge this quad is coplanar with the cliff face it
# hangs on, and _apply_marker lifts every marker along its own plane normal -- which for a vertical
# quad IS the travel direction, i.e. straight out of that wall. That is what a coplanar marker has
# always needed, and it is why the pointer can depth-test honestly rather than x-raying the board.
func _append_drop(trails: Array[Dictionary], sprite: Sprite2D) -> void:
	# has_meta first, never a null default: get_meta(name, null) is a NO-OP -- Godot treats a null
	# default exactly like no default and raises for an absent key, so the guard that exists to
	# handle the missing-meta case was what error-spammed the log, once per cell per frame (#476).
	if not sprite.has_meta("kb_rail_texture") or not sprite.has_meta("kb_dir"):
		return   # the first cell of a trail: no edge was crossed to reach it
	var rail: Texture2D = sprite.get_meta("kb_rail_texture")
	var heights := _heights()
	var px := sprite.global_position
	var cell := _cell_of_px(px)
	var dir_2d: Vector2i = sprite.get_meta("kb_dir")
	var d := Vector3(dir_2d.x, 0.0, dir_2d.y)
	var centre := BoardSpace.of_pixels(px, 0.0)
	var edge := centre - d * (BoardSpace.CELL_SIZE * 0.5)
	# The upper side of the edge. A FLOWN cell and the LANDING both have the flight above them --
	# the launch cell's level, which is what the airborne arrows hang at -- and every cell past
	# the landing is a tumble step, whose upper side is the neighbouring surface read at the edge.
	var airborne := sprite.has_meta("kb_air_from")
	var flown := airborne or sprite.has_meta("kb_drop_from")
	var top := 0.0
	if flown:
		var launch: Vector2i = sprite.get_meta("kb_air_from") if airborne \
				else sprite.get_meta("kb_drop_from")
		top = BoardSpace.surface_transform(launch, heights).origin.y
	else:
		top = BoardSpace.surface_height_at_edge(cell - dir_2d, dir_2d, heights)
	# The lower side of the SAME edge. Both sides must be read at the edge or the test is not a
	# test of whether the surfaces meet: a slide onto a ramp's high shoulder enters level with the
	# flight and only then descends, so measuring this cell at its CENTRE would call every such
	# slide half a level of fall. An airborne cell hangs at the flight height on both sides, so it
	# can never break and needs no case of its own.
	var here := top if airborne else BoardSpace.surface_height_at_edge(cell, -dir_2d, heights)
	# A REMOVAL skips the break test outright: a hole is a terrain KIND, invisible to the height
	# store, so the two surfaces meet and the fall is real anyway. It drops the full plummet -- the
	# same distance the sprite itself falls in execution, off MovementComponent's one knob, because
	# a preview that promised less than the fall shows would be a Law #2 divergence.
	var bottom := here
	if bool(sprite.get_meta("kb_removed", false)):
		bottom -= MovementComponent.VOID_PLUMMET_CELLS * BoardSpace.CELL_SIZE
	elif top <= here or is_equal_approx(top, here):
		return
	# The ENDS are the points the arrows above and below are actually DRAWN at, never the raw
	# surface heights the break was measured from: the sink lifts every marker clear of the ground,
	# and joining the surface instead of the drawn plane put a seam on every ramp landing (#431).
	# Above the edge the ribbon is the FLIGHT unless this is a tumble step, where it is the
	# neighbouring slope; below it is always this cell's own markup. The flight hangs FLAT at the
	# launch level whatever it is passing over, so it takes the lift on its own height rather than
	# on the ground's -- it is not lying on the cell below and never took that cell's tilt, which is
	# the only reason it is spelled out here instead of going through _ribbon_point.
	var head := Vector3(edge.x, top, edge.z) + Vector3.UP * overlays.marker_lift(BoardOverlays.Layer.KNOCKBACK) \
			if flown else _ribbon_point(cell - dir_2d, edge)
	var foot := _ribbon_point(cell, edge) - Vector3.UP * (here - bottom)
	# The band is a CONSISTENT horizontal perpendicular -- absf() picks +Z for an X trail and +X
	# for a Z trail, and never flips with the travel sign. A band that flipped mirrored the rail's
	# sprite, and since that sprite's band sits half a pixel off the texture centre, the mirror
	# shifted it a full pixel -- "matches in one direction, off by one in the other" (dev). Forcing
	# it makes the basis LEFT-handed on one of the two signs, which is why the quad is also
	# double-sided (never culled) -- as it wants to be anyway, standing in the world under orbit.
	var band := Vector3(absf(d.z), 0.0, absf(d.x))
	# Local X (the texture's band axis) runs head-to-foot, stretched over the drop (#281's stretch
	# lesson) and overshooting both joins; the band axis stays a unit vector so the art scale the
	# flat markers use gives it the same one-cell width they wear. Local Y is the quad's normal,
	# derived so the plane stays square when a ramp foot leans the fall a fraction off vertical,
	# and turned to face the way the unit was travelling.
	var fall := foot - head
	var normal := band.cross(fall).normalized()
	if normal.dot(d) < 0.0:
		normal = -normal
	var down := (fall + fall.normalized() * (JOIN_OVERLAP * 2.0)) / BoardSpace.CELL_SIZE
	# The pointer's ends are already the drawn planes' own points, lift included, so the sink must
	# not add the layer lift a second time -- lift_dir ZERO says exactly that. What it does still
	# need is WALL_CLEARANCE: at the edge this quad is coplanar with the cliff face, and a hair of
	# depth keeps it from stippling through without being wide enough to read as a gap.
	# The tint is COPIED off the trail sprite the pointer hangs from, never a constant of its own:
	# the pointer is part of that trail, so a second answer here would leave it white the moment the
	# shove colour is tuned -- which reads as a bug rather than as a knob (Law #4).
	trails.append({"pos": (head + foot) * 0.5 + d * WALL_CLEARANCE,
			"texture": rail, "modulate": sprite.modulate, "lift_dir": Vector3.ZERO,
			"basis": Basis(down, normal, band), "double_sided": true})


# Where the markup DRAWN on this cell actually sits at a given (x, z): the surface there, plus the
# clearance the sink lifts that cell's markers by. Since #432 that lift is straight UP on a slope
# as much as on the flat, so this is a plain surface read again and a ramp's arrow no longer
# retreats from its own cell boundary. It stays a seam rather than being inlined because both ends
# of a pointer have to ask ONE question about where markup lies.
func _ribbon_point(cell: Vector2i, at: Vector3) -> Vector3:
	var y := BoardSpace.surface_height_at(cell, at.x, at.z, _heights())
	return Vector3(at.x, y, at.z) + Vector3.UP * overlays.marker_lift(BoardOverlays.Layer.KNOCKBACK)


# A FLYING trail arrow: flat at the shove's launch height, no tilt -- it hangs in the air rather
# than lying on a surface, so neither the level nor the slope of the cell below may touch it.
# Flat CORNERS for the same reason and it is the literal truth: it lies on nothing, so it takes the
# flat quad however folded the ground beneath it happens to be.
func _air_anchor(px: Vector2, from_cell: Vector2i) -> Dictionary:
	# The flight hangs over the cell it was LAUNCHED from, so it is that cell's tear-out it follows
	# (#521) -- the whole offset, since this builds its origin rather than inheriting one.
	var staged := BoardSpace.staged_offset(from_cell)
	var flight_y := BoardSpace.surface_transform(from_cell, _heights()).origin.y + staged.y
	return {"surface": Transform3D(Basis.IDENTITY,
			BoardSpace.of_pixels(px, flight_y) + Vector3(staged.x, 0.0, staged.z)),
			"corners": Vector4i.ZERO}


# Unit markers, routed by TYPE rather than by a style mode (#325 verdict, dev call after playing
# both, 2026-08-19). CROWN rides ICONS as a head billboard -- leadership is what a unit IS, and
# nothing has read better over a head than the original crown. FINISHED (#1776) rides there too, a
# step above the crown on a leader wearing both. Everything else (today, SQUADMEMBER)
# rides GROUND_ICONS as a surface decal in the squad's own hue, texture and tint arriving BY COPY
# from the 2D sprite, so the hue is authored in one place and never re-derived here.
#
# They were SELECTION icons until #423 slice 1; ALWAYS_SHOW_SQUAD_RINGS can now keep membership
# rings standing, which is why the anchor below asks the ICON where its unit is instead of reading
# a cell stamped when the marker was built.
#
# The leader wears BOTH: a ring because they are a member, the crown because they lead.
func _icons(om: OverlayManager) -> void:
	var heads: Array[Dictionary] = []
	var ground: Array[Dictionary] = []
	var wards: Array[Dictionary] = []
	for unit in om.icons_by_unit:
		var by_type: Dictionary = om.icons_by_unit[unit]
		for type in by_type:
			var icon := by_type[type] as OverlayIcon
			if icon == null or not is_instance_valid(icon) or not icon.has_unit():
				continue
			var entry := _marker(_anchor(icon.current_cell()), icon.sprite.texture,
					icon.sprite.modulate)
			if type == OverlayIcon.IconType.CROWN:
				entry["pos"] = _crown_base(icon.unit, icon.current_cell())
				heads.append(entry)
			elif type == OverlayIcon.IconType.FINISHED:
				entry["pos"] = _crown_base(icon.unit, icon.current_cell())
				if by_type.has(OverlayIcon.IconType.CROWN):
					entry["pos"] += Vector3.UP * TICK_OVER_CROWN
				heads.append(entry)
			elif type == OverlayIcon.IconType.GUARD_WARD:
				# Its own layer, not because it is a different KIND of markup -- it is a ground decal
				# like the rings -- but because a layer is a PLANE, and sharing one with the ring put
				# two coplanar quads on the same cell and made them z-fight (#414, found in play).
				wards.append(entry)
			else:
				ground.append(entry)
	# The QUEUED pair's ghosted shield joins the armed ones on their own layer (#450 part 2). Same
	# channel on purpose -- it is the same mark saying "not yet", and a layer of its own would be a
	# second plane for one question. Loose sprites rather than OverlayIcons, so they arrive by
	# position like the terrain ghosts do.
	for sprite in om.guard_preview_icons:
		if is_instance_valid(sprite) and sprite.texture != null:
			wards.append(_marker(_anchor_px(sprite.global_position), sprite.texture, sprite.modulate))
	_markers(BoardOverlays.Layer.ICONS, heads)
	_markers(BoardOverlays.Layer.GROUND_ICONS, ground)
	_markers(BoardOverlays.Layer.GUARD_ICONS, wards)
	# The watched footprint (#413), read off the SAME store the 2D sprites are built from
	# (OverlayManager.watch_cells) rather than off those sprites — parity is mandatory here, this is
	# gameplay information, and two derivations are how a #292 asymmetry starts. The texture and
	# tint come from the one authored pair, so tuning the knob moves both views.
	var watched: Array[Dictionary] = []
	for cell: Vector2i in om.watch_cells:
		watched.append(_marker(_anchor(cell), OverlayManager.WATCH_MARK_TEXTURE,
				OverlayManager.WATCH_MARK_COLOR))
	# The QUEUED watch's ghosted mark joins the armed ones on their own layer (#591) — same channel on
	# purpose, it being the same mark saying "not yet", exactly as the ghosted Guard shield does above.
	# Read off the SPRITES here rather than a cell store, because the ghost alpha is derived at draw
	# time and copying that derivation is how the two views come to disagree about how faint it is.
	for sprite in om.watch_preview_sprites:
		if is_instance_valid(sprite) and sprite.texture != null:
			watched.append(_marker(_anchor_px(sprite.global_position), sprite.texture, sprite.modulate))
	_markers(BoardOverlays.Layer.WATCH_ICONS, watched)


# The drawn zones (#955), off OverlayManager.drawn_zones -- the one answer to what a player may see,
# the hidden list already applied (so a DEPLOYMENT zone goes the moment turn 1 begins). Each zone
# cell wears the rim for the sides it faces out of, plus one emblem per zone and the wall. The tint
# is the kind's LIVE layer colour, so dragging a zone colour on the Game tab moves the marks.
func _zones(om: OverlayManager) -> void:
	var marks: Array[Dictionary] = []
	var emblems: Array[Dictionary] = []
	for zone in om.drawn_zones:
		var kind: ZoneManager.Kind = zone["kind"]
		var cells: Array[Vector2i] = []
		cells.assign(zone["cells"])
		var tint := overlays.layer_modulate(ZoneMarks.LAYER_OF_KIND[kind])
		tint.a = 1.0
		emblems.append(_marker(_anchor(ZoneMarks.emblem_cell(cells)), ZoneMarks.emblem_of(kind), tint))
		var masks := ZoneMarks.cell_masks(cells)
		var lit := om.is_lit(zone)
		for cell: Vector2i in masks:
			marks.append(_marker(_anchor(cell), ZoneMarks.texture(masks[cell], lit), tint))
	_markers(BoardOverlays.Layer.ZONE_MARKS, marks)
	_markers(BoardOverlays.Layer.ZONE_EMBLEMS, emblems)
	_zone_wall_sync(om)


# The zones' wall, standing just inside each zone (ZoneMarks.wall_outline). It rides a tear-out
# (#1118): every frame a staging is up, and once more as it ends, each cell's strips are PLACED at
# that cell's staged offset -- a position write, never the rebuild below (#893's place-don't-rebuild).
func _zone_wall_sync(om: OverlayManager) -> void:
	var wanted := not om.drawn_zones.is_empty()

	if _zone_walls == null:
		if not wanted:
			return
		_zone_walls = ZoneWalls.new()
		add_child(_zone_walls)
	_zone_walls.visible = wanted
	if not wanted:
		return
	var staged := BoardSpace.staging_active()
	if staged or _walls_staged:
		_zone_walls.place()
	_walls_staged = staged
	var key: Array = [om.drawn_zones_version, ZoneMarks.art_version]
	for layer: BoardOverlays.Layer in ZoneMarks.LAYER_OF_KIND.values():
		key.append(overlays.layer_modulate(layer))   # a zone colour dragged on the Game tab
	if key == _last_wall_key and not _heights_moved:
		return
	_last_wall_key = key
	var board: BoardContext = null
	if game != null and game.squad_manager.board_source.is_valid():
		board = game.squad_manager.board_source.call()
	var lift := Vector3.UP * overlays.marker_lift(BoardOverlays.Layer.ZONE_MARKS)
	var strips: Array[Dictionary] = []
	for zone in om.drawn_zones:
		var kind: ZoneManager.Kind = zone["kind"]
		var cells: Array[Vector2i] = []
		cells.assign(zone["cells"])
		var colour := overlays.layer_modulate(ZoneMarks.LAYER_OF_KIND[kind])
		# A lit zone (#955 part 3) stands taller and stronger; its strength rides the vertex alpha.
		var lit := om.is_lit(zone)
		colour.a = ZoneMarks.ZONE_LIT_WALL_ALPHA if lit else ZoneMarks.ZONE_WALL_ALPHA
		var height := (ZoneMarks.ZONE_LIT_WALL_HEIGHT if lit else ZoneMarks.ZONE_WALL_HEIGHT) * BoardSpace.CELL_SIZE
		for strip in ZoneMarks.wall_outline(cells, board):
			var points: PackedVector3Array = strip["points"]
			strips.append({"cell": strip["cell"], "from": BoardSpace.trace_point(points[0]) + lift,
					"to": BoardSpace.trace_point(points[1]) + lift, "colour": colour, "height": height})
	_zone_walls.build(strips, ZoneMarks.ZONE_SHIMMER_SPEED)


# Where a leader's crown STANDS (#1070): its cell's ground, as every marker here, lifted by the
# unit's own head -- the art's top, or its health readout's top while one is up -- so the readout can
# grow a row or a status and lift the crown instead of running through it. The billboard's clearance
# goes on top of this, in BoardOverlays.billboard_point. The crown still does not follow a walk; only
# its height moved off the tile.
func _crown_base(unit: Unit, cell: Vector2i) -> Vector3:
	var base: Vector3 = (_anchor(cell)["surface"] as Transform3D).origin
	if unit_mirror == null:
		return base
	return base + Vector3.UP * unit_mirror.head_height(unit)


# Squad Up's count (#1070), beside the crown -- at the crown's own point even before the first join,
# when there is no crown yet, so the number never jumps as the crown arrives. OverlayManager says what
# it reads and how faded it is; UnitMirror draws it in the HP digits' own style.
func _squad_count(om: OverlayManager) -> void:
	if unit_mirror == null:
		return
	var leader := om.squad_count_leader()
	if leader == null or om.squad_count_alpha <= 0.0:
		unit_mirror.clear_squad_count()
		return
	var crown: Texture2D = OverlayManager.ICON_TEXTURES[OverlayIcon.IconType.CROWN]
	var cell := leader.get_projected_destination()
	var centre := overlays.billboard_point(_crown_base(leader, cell))
	var gap := OverlayManager.SQUAD_COUNT_GAP * BoardSpace.CELL_SIZE
	var side := crown.get_width() * 0.5 * overlays.billboard_pixel_size + gap
	unit_mirror.set_squad_count(centre, side, om.squad_count_text(), om.squad_count_alpha)


# The armed-Guard links (#450): the blocker->ward arrows OverlayManager drew beside the ward
# shields _icons pushed just above. Their own layer, never PATH_ARROWS, because those two trails
# can cover the same cell -- a queued move that crosses between a warded pair -- and a layer is a
# plane. Copied like every other sprite channel: texture and tint arrive already picked.
func _guard_links(om: OverlayManager) -> void:
	var entries: Array[Dictionary] = []
	for sprite in om.guard_link_sprites + om.guard_preview_links:
		if not is_instance_valid(sprite) or sprite.texture == null:
			continue
		entries.append(_marker(_anchor_px(sprite.global_position), sprite.texture, sprite.modulate))
	_markers(BoardOverlays.Layer.GUARD_LINK, entries)


# Terrain live icons (scorch, the time marks) + plan-time preview ghosts. A state BoardMirror draws a
# 3D form of is skipped on the LIVE channel: the flame + light IS fire (one texture, and since #890
# one fire state), the mud bumps ARE cover (#326), and the ice IS frozen (#1630). Fire and cover are
# kept on the PREVIEW channel, where no 3D preview exists and the ghosted icon is the only warning a
# queued Burrow or ignite gets; a queued freeze has one, so its cells go to the ice instead.
const STANDING_STATES: Array[Terrain.TileState] = [
	Terrain.TileState.BURNING, Terrain.TileState.COVER, Terrain.TileState.FROZEN,
]


func _terrain(om: OverlayManager) -> void:
	var standing: Array[Texture2D] = []
	for state in STANDING_STATES:
		standing.append(OverlayManager.TERRAIN_STATE_ICONS[state])
	var live: Array[Dictionary] = []
	for sprite in om.terrain_live_sprites:
		if not is_instance_valid(sprite) or standing.has(sprite.texture):
			continue
		live.append(_marker(_anchor_px(sprite.global_position), sprite.texture, sprite.modulate))
	_markers(BoardOverlays.Layer.TERRAIN, live)
	var preview: Array[Dictionary] = []
	var ice: Texture2D = OverlayManager.TERRAIN_STATE_ICONS[Terrain.TileState.FROZEN]
	_queued_ice.clear()
	for sprite in om.terrain_preview_sprites:
		if not is_instance_valid(sprite):
			continue
		if sprite.texture == ice:
			_queued_ice.append(_cell_of_px(sprite.global_position))
			continue
		preview.append(_marker(_anchor_px(sprite.global_position), sprite.texture, sprite.modulate))
	_markers(BoardOverlays.Layer.TERRAIN_PREVIEW, preview)


# Move-projection ghosts + move-HOVER stand-ins + knockback landing ghosts -> UnitMirror's pool.
func _ghost_sync(om: OverlayManager, kb_ghosts: Array[Dictionary]) -> void:
	var entries: Array[Dictionary] = []
	for subject: Variant in om.projected_unit_sprites.keys():
		var sprite: Variant = om.projected_unit_sprites[subject]
		if not is_instance_valid(sprite):
			continue
		var ghost := sprite as Sprite2D
		if ghost == null or ghost.texture == null:
			continue
		entries.append(_stands_for(
				_marker(_anchor_px(ghost.global_position), ghost.texture, ghost.modulate), subject,
				ghost.global_position))
	# ...and the MOVE-HOVER stand-ins (#1069), which are their own store because they mean a move
	# nobody has made. They have to be walked HERE or they are 2D-only -- this loop is the whole of
	# how a ghost reaches the diorama, and the flat view is the dev-only one.
	for sprite: Sprite2D in om.hover_ghost_sprites:
		if is_instance_valid(sprite) and sprite.texture != null:
			entries.append(_marker(_anchor_px(sprite.global_position), sprite.texture, sprite.modulate))
	entries.append_array(kb_ghosts)
	if _last_ghosts == entries:
		return
	_last_ghosts = entries
	unit_mirror.set_ghosts(entries)


# A ghost entry that STANDS FOR a unit carries its id (#358), so the pool can dress it in that unit's
# element states. Inside the entry, so `_last_ghosts` sees a change of who a ghost is (#308). The
# move-hover stand-ins never get one: they mean a move nobody has made.
func _stands_for(entry: Dictionary, subject: Variant, px: Vector2) -> Dictionary:
	var unit: Unit = (subject as Unit) if is_instance_valid(subject) else null
	if unit != null:
		entry["unit_id"] = unit.get_instance_id()
		# A ghost of a unit that would stand IN the water wades the way the unit will (#654). Inside the
		# entry, so `_last_ghosts` sees it change.
		if unit_mirror != null:
			entry["pos"] = (entry["pos"] as Vector3) - Vector3(0.0, unit_mirror.wade_at(unit, _cell_of_px(px)), 0.0)
	return entry


# --- Shared ------------------------------------------------------------------------

func _markers(layer: BoardOverlays.Layer, entries: Array[Dictionary]) -> void:
	if _last_markers.get(layer, Array()) == entries:
		return
	_last_markers[layer] = entries
	overlays.set_markers(layer, entries)


# Both halves of a marker come off ONE surface_transform, so where it sits and how it lies can
# never disagree. A BILLBOARD ignores the basis and stays upright; the ghost channel likewise.
#
# It takes an ANCHOR rather than a bare transform since #427 slice 4 follow-up, because a transform
# is no longer the whole of "how this lies": a corner cell's surface is not a plane, so the tilt is
# identity there and the FOLD has to reach the renderer as the cell's corner shape, for the marker's
# mesh to carry. Threading it through the anchor rather than through every call site is what keeps
# the eight producers below unchanged -- a per-site parameter is eight chances to forget one, and a
# forgotten one silently draws flat, which is the bug this fixes.
func _marker(anchor: Dictionary, texture: Texture2D, tint: Color) -> Dictionary:
	var surface: Transform3D = anchor["surface"]
	return {"pos": surface.origin, "texture": texture, "modulate": tint,
			"basis": surface.basis, "corners": anchor["corners"]}


# How markup LIES on a cell — the marker anchor convention, on the cell's own SURFACE since #273 so
# a marker on a terrace rides the terrace, and tilted with that surface since #281 so one on a ramp
# lies flat against the slope. BoardSpace.surface_transform is the one answer.
func _anchor(cell: Vector2i) -> Dictionary:
	var heights := _heights()
	# The tear-out rides here too (#521): markup belongs to the cell it marks, so it goes wherever
	# that cell went. One line, because this is the one answer for every marker in the file.
	var surface := BoardSpace.surface_transform(cell, heights)
	surface.origin += BoardSpace.staged_offset(cell)
	# ...and down to the water, where the basin has dropped it (#654). Markup lies ON the
	# drawn surface; the knockback drop pointer reads the rules height itself and never comes here.
	surface.origin.y -= BoardSpace.basin_drop(cell)
	return {"surface": surface,
			"corners": Vector4i.ZERO if heights == null else heights.corners_at(cell)}


# The same, for a 2D world position (sprites sit at cell centers). The LEVEL and the SLOPE both come
# from the cell those pixels fall in, so a ghost or arrow over a terrace lifts and tilts with it.
func _anchor_px(px: Vector2) -> Dictionary:
	var cell := _cell_of_px(px)
	var anchor := _anchor(cell)
	var surface: Transform3D = anchor["surface"]
	# Only the HORIZONTAL half of the tear-out offset (#521): the vertical already arrived through
	# _anchor's surface origin, and of_pixels is what replaces x and z.
	var staged := BoardSpace.staged_offset(cell)
	anchor["surface"] = Transform3D(surface.basis,
			BoardSpace.of_pixels(px, surface.origin.y) + Vector3(staged.x, 0.0, staged.z))
	return anchor


# Which 2D CELL a sprite's pixels fall in. Split out of _anchor_px because the drop pointer needs
# the cell itself (to reach the neighbour across the edge it was entered by) rather than the
# transform -- and two spellings of pixels-to-cell is the drift Law #4 names.
func _cell_of_px(px: Vector2) -> Vector2i:
	return Vector2i(floori(px.x / float(GridUtils.TILE_SIZE)), floori(px.y / float(GridUtils.TILE_SIZE)))


# The stroke round the hovered enemy's footprint (slice 4). _reach_lines' shape exactly, one
# difference: an intent hangs at Reach.EYE_HEIGHT and carries its own altitude, while this LIES on
# the ground and takes the LAYER's lift -- which for a LINE is the one thing set_lines does not add.
func _focus_outline(om: OverlayManager) -> void:
	if om.focus_outline_version == _last_outline_version:
		return
	_last_outline_version = om.focus_outline_version
	var lift := Vector3.UP * overlays.marker_lift(BoardOverlays.Layer.ENEMY_FOCUS_EDGE)
	var segments: Array[PackedVector3Array] = []
	for segment in om.focus_outline:
		var points := PackedVector3Array()
		for p: Vector3 in segment:
			points.append(BoardSpace.trace_point(p) + lift)
		segments.append(points)
	overlays.set_lines(BoardOverlays.Layer.ENEMY_FOCUS_EDGE, segments, OverlayManager.FOCUS_OUTLINE_COLOR)


# The aimed carving's source outline (#699): _focus_outline's lift, one mark per segment, each tinted in
# its element's ElementPalette colour -- the colour SourceEdges2D draws it in. The vertex colour reaches
# the beam shader raw while a source_color uniform is linearized, so the tint is linearized here to match.
func _source_edges(om: OverlayManager) -> void:
	if om.source_edges_version == _last_source_edges_version:
		return
	_last_source_edges_version = om.source_edges_version
	var lift := Vector3.UP * overlays.marker_lift(BoardOverlays.Layer.SOURCE_EDGE)
	var marks: Array[Array] = []
	var tints: Array[Color] = []
	for group: Dictionary in om.source_edges:
		var tint := ElementPalette.color_for_element(group["element"]).srgb_to_linear()
		for segment: PackedVector3Array in group["segments"]:
			var points := PackedVector3Array()
			for p: Vector3 in segment:
				points.append(BoardSpace.trace_point(p) + lift)
			marks.append([points])
			tints.append(tint)
	overlays.set_marks(BoardOverlays.Layer.SOURCE_EDGE, marks, Color.WHITE, [], [], tints)


# The aimed carving's reach (#1319): the store's cells as brackets, re-placed when the store moves, and
# their colour every frame -- the element's, at the flat view's level. No clock here: SourceReach2D
# holds it, under Game, so a modal freezes both views together. set_layer_modulate skips an equal colour.
func _source_reach(om: OverlayManager) -> void:
	if om.source_reach_version != _last_source_reach_version:
		_last_source_reach_version = om.source_reach_version
		var cells: Array[Vector3i] = []
		for cell: Vector2i in om.source_reach:
			cells.append(BoardSpace.of_cell(cell, _row_of(cell)))
		overlays.set_cells(BoardOverlays.Layer.SOURCE_REACH, cells, _heights())
	if om.source_reach.is_empty():
		return
	var tint := ElementPalette.color_for_element(om.source_reach_element)
	tint.a *= om.source_reach_level()
	overlays.set_layer_modulate(BoardOverlays.Layer.SOURCE_REACH, tint)


# The squad's lines (#1070): the range's stroke lies on the ground as the focus edge does, and each
# tether hangs where its chord put it -- the middles of the two bodies -- with the cone at the
# leader's end built exactly as a reach mark's is. The three tether STATES go to three layers,
# because the pluck is a material uniform and only a strained tether may shake. An enemy squad's lines
# wear the enemy colour on the same layers (#1109), and one draw can hold both sides (#1710), so the
# colour rides each mark's vertex tint over a WHITE material, linearized as the element tints are.
#
# The pluck is pushed every frame it rings and never otherwise: the store holds a start stamp, and
# the envelope is SquadLines2D's, so the flat line and the ribbon swing as one.
func _squad_lines(om: OverlayManager) -> void:
	_push_tether_shake(om)
	if om.squad_lines_version == _last_squad_lines_version:
		return
	_last_squad_lines_version = om.squad_lines_version
	var lift := Vector3.UP * overlays.marker_lift(BoardOverlays.Layer.COHESION_EDGE)
	var segments: Array[Array] = []
	var segment_tints: Array[Color] = []
	for i in om.squad_outline.size():
		var points := PackedVector3Array()
		for p: Vector3 in om.squad_outline[i]:
			points.append(BoardSpace.trace_point(p) + lift)
		segments.append([points])
		var side: bool = om.squad_outline_hostile[i] if i < om.squad_outline_hostile.size() \
				else om.squad_lines_hostile
		segment_tints.append(SquadLines2D.tether_color(side).srgb_to_linear())
	overlays.set_marks(BoardOverlays.Layer.COHESION_EDGE, segments, Color.WHITE, [], [], segment_tints)
	for state: int in SquadLines2D.Strain.values():
		var marks: Array[Array] = []
		var widths: Array[Array] = []
		var cones: Array[Dictionary] = []
		var tints: Array[Color] = []
		# The DRAWN set, not the truth: a tether a draw-in moment stands in for waits for it (#367).
		for entry: Dictionary in om.drawn_squad_tethers:
			if entry["state"] != state:
				continue
			var tint := SquadLines2D.color_of(state,
					bool(entry.get("hostile", om.squad_lines_hostile))).srgb_to_linear()
			tints.append(tint)
			var flat: Array[PackedVector3Array] = []
			flat.assign(entry["strokes"])
			var strokes: Array[PackedVector3Array] = []
			for stroke: PackedVector3Array in flat:
				var points := PackedVector3Array()
				for p: Vector3 in stroke:
					points.append(BoardSpace.trace_point(p))
				strokes.append(points)
			marks.append(strokes)
			widths.append(ThreatLines2D.mark_widths(flat, SquadLines2D.ARROW_WIDTH_SCALE))
			var cone := ThreatLines2D.cone_of(flat, SquadLines2D.ARROW_WIDTH_SCALE)
			if cone.is_empty():
				cones.append({})
			else:
				cones.append({
					"base": BoardSpace.trace_point(cone["base"]),
					"tip": BoardSpace.trace_point(cone["tip"]),
					"radius": overlays.squad_line_width * float(cone["scale"]) * 0.5,
					"tint": tint,
				})
		overlays.set_marks(TETHER_LAYERS[state], marks, Color.WHITE, widths, cones, tints)


# The membership moments (#367), rebuilt EVERY frame one is in the air -- the growth, the pop and the
# reel are geometry, not a uniform -- and cleared once when the last one ends, so an idle board pays
# nothing. SquadLines2D.moment_drawing is the one answer both views read; this only lifts it. Each
# moment's colour and fade ride its vertex tint, and `starts` keeps its dashes where the standing
# tether's would be, so a draw-in hands over to one without a jump. A break's shiver is baked into
# the shaft (the pluck's uniform is one per layer, and moments of every age share this one), and its
# falling pieces and sparks ride TETHER_SHARDS, which does not march dashes.
func _tether_moments(om: OverlayManager) -> void:
	if om.squad_tether_moments.is_empty():
		if _moments_drawn:
			overlays.clear(BoardOverlays.Layer.TETHER_MOMENT)
			overlays.clear(BoardOverlays.Layer.TETHER_SHARDS)
			overlays.clear(BoardOverlays.Layer.TETHER_GLOW)
			_moments_drawn = false
		return
	var now := Time.get_ticks_msec()
	var flash := BoardOverlays.beams_animating()
	var marks: Array[Array] = []
	var cones: Array[Dictionary] = []
	var tints: Array[Color] = []
	var starts := PackedFloat32Array()
	var shards: Array[Array] = []
	var shard_tints: Array[Color] = []
	var glows: Array[Array] = []
	var glow_widths: Array[Array] = []
	var glow_tints: Array[Color] = []
	for entry: Dictionary in om.squad_tether_moments:
		var drawing := SquadLines2D.moment_drawing(entry, now, flash)
		var trace_shaft := SquadLines2D.bent(drawing["shaft"], float(drawing["bend"]))
		var shaft := PackedVector3Array()
		for p: Vector3 in trace_shaft:
			shaft.append(_moment_point(entry, p))
		var strokes: Array[PackedVector3Array] = [shaft]
		var cone: Dictionary = drawing["cone"]
		if cone.is_empty():
			cones.append({})
		else:
			var base := _moment_point(entry, cone["base"])
			var tip := _moment_point(entry, cone["tip"])
			strokes.append(PackedVector3Array([base, tip]))
			cones.append({"base": base, "tip": tip,
					"radius": overlays.squad_line_width * float(cone["scale"]) * 0.5, "tint": cone["tint"]})
		marks.append(strokes)
		tints.append(drawing["tint"])
		var origin := _moment_point(entry, drawing["origin"])
		starts.append(origin.distance_to(shaft[0]) if not shaft.is_empty() else 0.0)
		for piece: Dictionary in drawing["pieces"]:
			var points: PackedVector3Array = piece["points"]
			var stroke: Array[PackedVector3Array] = [PackedVector3Array([_moment_point(entry, points[0]),
					_moment_point(entry, points[1])])]
			shards.append(stroke)
			shard_tints.append(piece["tint"])
		var glow: Dictionary = drawing["glow"]
		if not glow.is_empty():
			var ends: PackedVector3Array = glow["points"]
			glows.append([_glow_stroke(entry, ends)])
			glow_widths.append([PackedFloat32Array(GLOW_TAPER)])
			glow_tints.append(glow["tint"])
	overlays.set_marks(BoardOverlays.Layer.TETHER_MOMENT, marks, Color.WHITE, [], cones, tints, starts)
	if shards.is_empty():
		overlays.clear(BoardOverlays.Layer.TETHER_SHARDS)
	else:
		overlays.set_marks(BoardOverlays.Layer.TETHER_SHARDS, shards, Color.WHITE, [], [], shard_tints)
	if glows.is_empty():
		overlays.clear(BoardOverlays.Layer.TETHER_GLOW)
	else:
		overlays.set_marks(BoardOverlays.Layer.TETHER_GLOW, glows, Color.WHITE, glow_widths, [], glow_tints)
	_moments_drawn = true


# A death's PULSE light as the stroke that draws it (#1104): sampled between its two ends so GLOW_TAPER
# can narrow it to nothing at both -- a solid-ended ribbon read as a lit dash in the probe, not a light.
func _glow_stroke(entry: Dictionary, ends: PackedVector3Array) -> PackedVector3Array:
	var stroke := PackedVector3Array()
	var count := GLOW_TAPER.size()
	for i in count:
		stroke.append(_moment_point(entry, ends[0].lerp(ends[1], float(i) / float(count - 1))))
	return stroke


# Where a moment's trace-space point draws: lifted with the fight when its ends are on stage (#367's
# Z2 -- the zoom lifts the far end of a breaking tether with the fight). Each end's staged offset,
# blended along the chord, so a moment with one end left on the board still draws joined.
func _moment_point(entry: Dictionary, p: Vector3) -> Vector3:
	var from: Vector2i = entry["from"]
	var to: Vector2i = entry["to"]
	var near := BoardSpace.staged_offset(from)
	var far := BoardSpace.staged_offset(to)
	if near == far:
		return BoardSpace.trace_point(p) + near
	var chord: PackedVector3Array = entry["chord"]
	var span := chord[1] - chord[0]
	var t := clampf((p - chord[0]).dot(span) / span.length_squared(), 0.0, 1.0)
	return BoardSpace.trace_point(p) + near.lerp(far, t)


# Which diorama layer draws each tether state.
const TETHER_LAYERS := {
	SquadLines2D.Strain.SOLID: BoardOverlays.Layer.TETHERS,
	SquadLines2D.Strain.GHOST: BoardOverlays.Layer.TETHER_GHOST,
	SquadLines2D.Strain.STRAIN: BoardOverlays.Layer.TETHER_STRAIN,
}


func _push_tether_shake(om: OverlayManager) -> void:
	var amount := SquadLines2D.shake_now(om.tether_shake_msec) * BoardSpace.CELL_SIZE
	if is_equal_approx(amount, _shake_pushed):
		return
	_shake_pushed = amount
	overlays.set_tether_shake(amount)
