class_name IceSurface
extends Node3D

# The ice on every FROZEN cell of the 3D board (#1630, #584): clear and cracked over water, frost over
# ground, drawn by ice_surface.gdshader as one sheet across however many cells are frozen. A child of
# BoardMirror, which hands it the cells and paints the mask the shader reads; the flat view keeps the
# icon (OverlayManager.TERRAIN_STATE_ICONS). FROZEN stays FLAT (#326's ruling): four corners laid on the
# cell's drawn surface, no geometry of its own.
#
# Two sheets: STANDING is the ice that is there, PLANNED the one a queued freeze would leave, fainter and
# at the markup's height so it reads over the aim's fill (#894).
#
# A cell a tear-out has staged gets a node of its own, because it moves every frame of the flight and a
# rebuild per frame is what #521 rejected: `follow` places it, and nothing is rebuilt until it lands.

const SHADER := preload("res://Classes/presentation/ice_surface.gdshader")
# How far the standing ice lies over its surface: enough to clear it, and under every markup layer.
const LIFT := 0.006

# The looks: GameKnobs rows, read every frame by `follow`.
static var ice_tint := Color(0.52, 0.76, 0.88)
static var ice_white := Color(0.87, 0.95, 0.99)
static var ice_dark := Color(0.23, 0.45, 0.63)
static var ice_clarity := 0.58
static var ice_cloudiness := 0.5
static var ice_cracks := 0.6
static var ice_frost := 0.55
static var ice_rim_width := 2.5
static var ice_roughness := 0.22
static var ice_shine := 0.6
static var ice_glow := 0.4
static var ice_queued := 0.7     # how solid a queued freeze is drawn, beside 1 for the ice it becomes


class Sheet:
	var rest := MeshInstance3D.new()   # every cell that is not staged, in one mesh
	var staged: Dictionary[Vector2i, MeshInstance3D] = {}
	var material := ShaderMaterial.new()
	var cells: Array[Vector2i] = []


var standing := Sheet.new()
var planned := Sheet.new()
var _look: Array = []


func _ready() -> void:
	_dress(standing, BoardOverlays.ICE_RENDER_PRIORITY)
	_dress(planned, BoardOverlays.LAYERS[BoardOverlays.Layer.TERRAIN_PREVIEW]["sort"])
	planned.material.set_shader_parameter("queued", true)
	follow()


func _dress(sheet: Sheet, priority: int) -> void:
	sheet.material.shader = SHADER
	sheet.material.render_priority = priority
	add_child(sheet.rest)
	_clothe(sheet, sheet.rest)


func _clothe(sheet: Sheet, node: MeshInstance3D) -> void:
	node.material_override = sheet.material
	node.layers = BoardOverlays.WORLD_RENDER_LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Rebuild one sheet over `cells`, `lift` over the surface each is drawn at.
func lay(sheet: Sheet, cells: Array[Vector2i], lift: float, heights: BoardHeights) -> void:
	sheet.cells = cells.duplicate()
	for node: MeshInstance3D in sheet.staged.values():
		node.queue_free()
	sheet.staged.clear()
	var ground: Array[Vector2i] = []
	for cell in cells:
		if not BoardSpace.is_staged(cell):
			ground.append(cell)
			continue
		var node := MeshInstance3D.new()
		_clothe(sheet, node)
		node.mesh = _mesh_over([cell], lift, heights)
		add_child(node)
		sheet.staged[cell] = node
	sheet.rest.mesh = _mesh_over(ground, lift, heights)
	follow()


# Every frame: put the staged cells where their tiles are, and hand over the looks when one has moved.
func follow() -> void:
	for sheet: Sheet in [standing, planned]:
		for cell in sheet.staged:
			sheet.staged[cell].position = BoardSpace.staged_offset(cell)
	var look := [ice_tint, ice_white, ice_dark, ice_clarity, ice_cloudiness, ice_cracks, ice_frost,
			ice_rim_width, ice_roughness, ice_shine, ice_glow, ice_queued]
	if look == _look:
		return
	_look = look
	planned.material.set_shader_parameter("presence", ice_queued)
	for sheet: Sheet in [standing, planned]:
		sheet.material.set_shader_parameter("ice_tint", ice_tint)
		sheet.material.set_shader_parameter("ice_white", ice_white)
		sheet.material.set_shader_parameter("ice_dark", ice_dark)
		sheet.material.set_shader_parameter("ice_clarity", ice_clarity)
		sheet.material.set_shader_parameter("ice_cloudiness", ice_cloudiness)
		sheet.material.set_shader_parameter("ice_cracks", ice_cracks)
		sheet.material.set_shader_parameter("ice_frost", ice_frost)
		sheet.material.set_shader_parameter("ice_rim_width", ice_rim_width)
		sheet.material.set_shader_parameter("ice_roughness", ice_roughness)
		sheet.material.set_shader_parameter("ice_shine", ice_shine)
		sheet.material.set_shader_parameter("ice_glow", ice_glow)


# One quad a cell on its four corner heights, folded along the diagonal the ground itself folds on. The
# UV is the point's place on the BOARD, in cells, which is what the shader draws off.
func _mesh_over(cells: Array[Vector2i], lift: float, heights: BoardHeights) -> ArrayMesh:
	if cells.is_empty():
		return null
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	for cell in cells:
		var corners := heights.corners_at(cell) if heights != null else Vector4i.ZERO
		var from := verts.size()
		var up := lift - BoardSpace.basin_drop(cell)
		var slope := Terrain.gradient_of_corners(corners) * BoardSpace.ROW_HEIGHT / BoardSpace.CELL_SIZE
		var normal := Vector3(-slope.x, 1.0, -slope.y).normalized()
		for uv in BoardOverlays.QUAD_UVS:
			var at := Vector2(cell) + uv
			verts.append(Vector3(at.x * BoardSpace.CELL_SIZE,
					BoardSpace.world_y_of_height(Terrain.height_at_uv(corners, uv.x, uv.y)) + up,
					at.y * BoardSpace.CELL_SIZE))
			uvs.append(at)
			normals.append(normal)
		for i in BoardOverlays.fold_index(corners):
			index.append(from + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
