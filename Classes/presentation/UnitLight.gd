extends DirectionalLight3D
class_name UnitLight

# The one light aimed at units alone (#1758). It carries no light worth seeing: it is the SIGNAL that
# makes a unit's own shader top itself up to the minimum (light() in unit_status.gdshaderinc, the amount
# from UnitBrightness). Being negative is how the shader knows it, so no other light may be.
#
# WHERE IT STANDS IN THE LINE IS THE WHOLE JOB. The engine hands a sprite the directional lights in the
# order they entered the world, then every lamp, fire and beam. This one must come after the sun and an
# aurora, or a unit is topped up before it has been given what it already gets; and before a lightning
# strike's side light, which is meant to add on top. Hiding and showing a light does not move it (read in
# the engine's source and measured, 4.7.1), only leaving the world does: so whenever a directional light
# joins, this one leaves and comes straight back, and the ones that add on top follow it.

# The directional lights that add on top of the minimum. Join the group BEFORE entering the tree.
const ADDS_ON_TOP := &"adds_on_top_of_the_unit_light"

# The lights the engine now hands over after this one, in turn: what the order has come to, for a reader.
var after: Array[DirectionalLight3D] = []


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var light := node as DirectionalLight3D
	if light == null or light == self or light.get_world_3d() != get_world_3d():
		return
	after.append(light)
	_take_the_last_place()


func _take_the_last_place() -> void:
	_rejoin(self)
	after.clear()
	for node in get_tree().get_nodes_in_group(ADDS_ON_TOP):
		var light := node as DirectionalLight3D
		if light != null and light.get_world_3d() == get_world_3d():
			_rejoin(light)
			after.append(light)


static func _rejoin(light: DirectionalLight3D) -> void:
	RenderingServer.instance_set_scenario(light.get_instance(), RID())
	RenderingServer.instance_set_scenario(light.get_instance(), light.get_world_3d().scenario)
