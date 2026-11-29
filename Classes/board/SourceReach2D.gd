class_name SourceReach2D
extends Node2D

# The aimed carving's REACH (#1319 slice 3, the dev's D4): corner brackets on the cell a cast is made
# from and every cell within Materia.REACH of it, in the colour of the element the carving draws on.
# They say WHERE a source counts; SourceEdges2D beside it says where the sources are.
#
# THE 2D IS THE AUTHORITY AND THIS IS ITS CLOCK, AimFlash2D's arrangement: OverlayManager owns the
# store (source_reach), this node draws the flat view and holds the flash's clock, and OverlayMirror
# copies level_now() onto BoardOverlays.Layer.SOURCE_REACH every frame. It lives under Game, so
# ModalLock's freeze holds the flash still in both views.
#
# PHOTOSENSITIVITY (#217) holds the brackets still at full brightness -- AimFlash2D.motion_allowed,
# the one read of that setting for a board flash. It is polled, as there.
#
# The rule is static and pure (level), so a case states a time and reads a brightness.

# Game-tab knobs (GameKnobs.CLASS_KNOBS, Aiming). Feel values: no test pins them.
static var REACH_FLASH_PERIOD := 1.2     # seconds for one swing, bright to dim and back
static var REACH_FLASH_LOW := 0.35       # brightness at the low point; 1 turns the flash off
static var REACH_BRACKET_INSET := 0.08   # how far in from the cell's edge a bracket sits, both views

# The flat view's stroke, in its pixels (a cell is GridUtils.TILE_SIZE), and an arm's share of a cell.
const LINE_WIDTH := 1.5
const ARM := 0.28

var cells: Array[Vector2i] = []
var element: Elemental.Element = Elemental.Element.NONE
var clock := 0.0
var _still := false


# A new reach starts the swing from the top; the SAME one keeps its running clock.
func show_cells(new_cells: Array[Vector2i], new_element: Elemental.Element) -> void:
	if new_cells == cells and new_element == element:
		return
	cells = new_cells.duplicate()
	element = new_element
	clock = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if cells.is_empty():
		return
	var still := not AimFlash2D.motion_allowed()
	if still:
		if not _still:
			queue_redraw()
	else:
		clock += delta
		queue_redraw()
	_still = still


# How bright the brackets are right now, 0 to 1. The one read both views draw from.
func level_now() -> float:
	return level(clock) if AimFlash2D.motion_allowed() else 1.0


# `t` seconds into the swing: full brightness at 0, REACH_FLASH_LOW half a period in.
static func level(t: float) -> float:
	if REACH_FLASH_PERIOD <= 0.0:
		return 1.0
	var swing := 0.5 - 0.5 * cos(TAU * fposmod(t, REACH_FLASH_PERIOD) / REACH_FLASH_PERIOD)
	return lerpf(1.0, clampf(REACH_FLASH_LOW, 0.0, 1.0), swing)


func _draw() -> void:
	if cells.is_empty():
		return
	var tile := float(GridUtils.TILE_SIZE)
	var color := ElementPalette.color_for_element(element)
	color.a *= level_now()
	for cell: Vector2i in cells:
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var inward := Vector2(1.0 if corner.x == 0 else -1.0, 1.0 if corner.y == 0 else -1.0)
			var at := (Vector2(cell + corner) + inward * REACH_BRACKET_INSET) * tile
			draw_polyline(PackedVector2Array([
					at + Vector2(inward.x * ARM * tile, 0.0), at, at + Vector2(0.0, inward.y * ARM * tile)]),
					color, LINE_WIDTH)
