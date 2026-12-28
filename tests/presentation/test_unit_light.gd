# The light only units receive (#1758): UnitLight in Battle3D.tscn, a plain node with no script, whose
# strength is a row of every Mood. What the shipped numbers look like, and whether the ground really
# stays dark, need a window: the dummy renderer lights nothing.
extends GdUnitTestSuite

const SCENE_PATH := "res://Scenes/Battle3D/Battle3D.tscn"

var _board := SharedBoard.new(SCENE_PATH)
var _rig: CameraRig3D
var _light: DirectionalLight3D


func before() -> void:
	await _board.open(self)


func before_test() -> void:
	await _board.reset(self)
	_rig = _board.scene.get_node("CameraRig") as CameraRig3D
	_light = _board.scene.get_node("CameraRig/UnitLight") as DirectionalLight3D


func after_test() -> void:
	await _board.check(self)


func after() -> void:
	_board.close()


func test_it_reaches_units_and_nothing_else_on_the_board() -> void:
	assert_int(_light.light_cull_mask).override_failure_message(
			"the unit light reaches layers %d, not the units' own" % _light.light_cull_mask) \
			.is_equal(BoardOverlays.UNIT_RENDER_LAYER)
	var sprite: UnitSprite3D = auto_free(UnitSprite3D.new())
	assert_int(sprite.layers & _light.light_cull_mask).override_failure_message(
			"a unit's sprite is on no layer the unit light reaches").is_not_equal(0)


func test_it_casts_no_shadow_and_stays_out_of_the_fog_and_the_sky() -> void:
	assert_bool(_light.shadow_enabled).is_false()
	assert_float(_light.light_specular).is_equal(0.0)
	assert_float(_light.light_volumetric_fog_energy).is_equal(0.0)
	assert_int(_light.sky_mode).is_equal(DirectionalLight3D.SKY_MODE_LIGHT_ONLY)


# From the camera's side at every heading, so no side of the board leaves the units dark; level at every
# tilt, so tilting the view does not dim them.
func test_it_turns_with_the_camera_and_ignores_the_tilt() -> void:
	var camera := _board.scene.get_node("CameraRig/Pitch/Camera") as Camera3D
	var seen: Array[Vector3] = []
	for yaw: float in [0.0, 90.0, 215.0]:
		_rig._target_yaw_degrees = yaw
		_rig.rotation_degrees.y = yaw
		for pitch: float in [-25.0, -70.0]:
			_rig.board_pitch_degrees = pitch
			await await_idle_frame()
			var ahead := -camera.global_basis.z
			assert_float(ahead.y).override_failure_message("fixture: the camera never tilted").is_less(-0.3)
			var shines := -_light.global_basis.z
			var level := Vector3(ahead.x, 0.0, ahead.z).normalized()
			assert_float(shines.distance_to(level)).override_failure_message(
					"at yaw %s, tilt %s the light shines %s; the camera looks along %s" % [yaw, pitch, shines, level]) \
					.is_less(0.001)
			seen.append(shines)
	assert_float(seen[0].distance_to(seen[2])).override_failure_message("fixture: the camera never turned").is_greater(0.5)
