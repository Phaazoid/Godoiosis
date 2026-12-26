extends CompositorEffect
class_name GasShimmerEffect

# The shimmer's compositor half (#1460): where a gas's look bends the view, bends the picture. GasMirror owns
# two on the Battle3D camera, one per Stage, because what must stay readable is drawn between them: GROUND
# bends the bare board before the transparent pass, then the engine draws the gas's film, the tile markings
# and the sprites straight, then STANDING bends what stands up, by the offsets GROUND left in the scene
# buffers, and passes over the health readouts.
#
# Fed like GasVolumeEffect: one Snapshot, swapped in whole, null when no gas here bends anything, so such a
# board pays nothing. frame_bytes is the one place this side spells gas_shimmer.glsl's Frame block. Disabled
# where there is no RenderingDevice (headless).

enum Stage { GROUND, STANDING }

const SHADER := "res://Classes/presentation/gas_shimmer.glsl"
const CONTEXT := &"gas_shimmer"
const MAX_KINDS := 8
const MAX_REGIONS := 16
const MAX_READOUTS := 24
const FRAME_FLOATS := 32 + 5 * 4 + (MAX_KINDS * 2 + MAX_REGIONS * 2 + MAX_READOUTS * 2) * 4


# One frame's worth of what both stages read. GasMirror fills it; the effects never write it.
class Snapshot:
	extends RefCounted
	# cells, amounts, masks, ground corners, ground centre, shape noise
	var textures: Array[Texture] = []
	var screen_rect := Rect2()   # the shimmering gas's projection, as fractions of the viewport
	var board_rect := Vector4()
	var stage := Vector4()       # the diorama's offset, w = 1 while a fight is staged
	var time := 0.0
	var thin_floor := 0.0
	var strength := 1.0
	var bends: Array[Vector4] = []      # per kind: world units, ripples a unit, climb a second, thin's share
	var columns: Array[Vector4] = []    # per kind: base height, column height
	var regions: Array[Vector4] = []    # pairs: (min xyz, lifted 0/1), (max xyz, 0)
	var readouts: Array[Vector4] = []   # pairs: (centre xyz, half width), (right x, right z, half height, 0)


var stage: Stage
var _rd: RenderingDevice
var _shader := RID()
var _pipeline := RID()
var _lay_shader := RID()
var _lay_pipeline := RID()
var _nearest := RID()
var _linear := RID()
var _repeat := RID()
var _frame_ubo := RID()
var _mutex := Mutex.new()
var _snapshot: Snapshot = null


func _init(which := Stage.GROUND) -> void:
	stage = which
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT if stage == Stage.GROUND \
		else EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		enabled = false
		return
	RenderingServer.call_on_render_thread(_build)


# The main thread's one door. Null bends nothing.
func submit(snapshot: Snapshot) -> void:
	_mutex.lock()
	_snapshot = snapshot
	_mutex.unlock()


# What was last submitted -- the readable half of the contract when no device runs it (headless).
func current() -> Snapshot:
	_mutex.lock()
	var snap := _snapshot
	_mutex.unlock()
	return snap


func _build() -> void:
	var file := load(SHADER) as RDShaderFile
	if file == null:
		push_error("GasShimmerEffect: cannot load %s" % SHADER)
		return
	var main := file.get_spirv(&"ground" if stage == Stage.GROUND else &"standing")
	var lay := file.get_spirv(&"lay")
	for spirv: RDShaderSPIRV in [main, lay]:
		if spirv.compile_error_compute != "":
			push_error("GasShimmerEffect: %s" % spirv.compile_error_compute)
			return
	_shader = _rd.shader_create_from_spirv(main)
	_lay_shader = _rd.shader_create_from_spirv(lay)
	_nearest = _sampler(RenderingDevice.SAMPLER_FILTER_NEAREST, RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE)
	_linear = _sampler(RenderingDevice.SAMPLER_FILTER_LINEAR, RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE)
	_repeat = _sampler(RenderingDevice.SAMPLER_FILTER_LINEAR, RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT)
	_frame_ubo = _rd.uniform_buffer_create(FRAME_FLOATS * 4)
	_lay_pipeline = _rd.compute_pipeline_create(_lay_shader)
	_pipeline = _rd.compute_pipeline_create(_shader)


func _sampler(filter: RenderingDevice.SamplerFilter, repeat: RenderingDevice.SamplerRepeatMode) -> RID:
	var state := RDSamplerState.new()
	state.min_filter = filter
	state.mag_filter = filter
	state.repeat_u = repeat
	state.repeat_v = repeat
	state.repeat_w = repeat
	return _rd.sampler_create(state)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		for rid: RID in [_pipeline, _shader, _lay_pipeline, _lay_shader, _nearest, _linear, _repeat, _frame_ubo]:
			if rid.is_valid():
				_rd.free_rid(rid)


# The Frame block, whole. Static so its layout can be pinned without a device.
static func frame_bytes(inv_projection: Projection, camera: Transform3D, full: Vector2i, origin: Vector2i,
		snap: Snapshot) -> PackedByteArray:
	var f: Array[Vector4] = [inv_projection.x, inv_projection.y, inv_projection.z, inv_projection.w]
	for axis: Vector3 in [camera.basis.x, camera.basis.y, camera.basis.z]:
		f.append(Vector4(axis.x, axis.y, axis.z, 0.0))
	f.append(Vector4(camera.origin.x, camera.origin.y, camera.origin.z, 1.0))
	var kinds := mini(snap.bends.size(), MAX_KINDS)
	f.append(Vector4(full.x, full.y, mini(snap.regions.size() / 2, MAX_REGIONS),
		mini(snap.readouts.size() / 2, MAX_READOUTS)))
	f.append(Vector4(origin.x, origin.y, kinds, snap.strength))
	f.append(snap.board_rect)
	f.append(snap.stage)
	f.append(Vector4(snap.time, snap.thin_floor, 0.0, 0.0))
	for pair: Array in [[snap.bends, MAX_KINDS], [snap.columns, MAX_KINDS], [snap.regions, MAX_REGIONS * 2],
			[snap.readouts, MAX_READOUTS * 2]]:
		var list: Array[Vector4] = pair[0]
		for i: int in pair[1]:
			f.append(list[i] if i < list.size() else Vector4.ZERO)
	return PackedVector4Array(f).to_byte_array()


func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if callback_type != effect_callback_type or not _pipeline.is_valid():
		return
	var snap := current()
	if snap == null or snap.textures.size() < 6:
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	var scene := render_data.get_render_scene_data() as RenderSceneDataRD
	if buffers == null or scene == null:
		return
	var full := buffers.get_internal_size()
	var rects := GasVolumeEffect.dispatch_rects(snap.screen_rect, full, 1)
	if rects.is_empty():
		return
	if stage == Stage.STANDING and not buffers.has_texture(CONTEXT, &"bend"):
		return
	var textures: Array[RID] = []
	for texture: Texture in snap.textures:
		var rid := RenderingServer.texture_get_rd_texture(texture.get_rid()) if texture != null else RID()
		if not rid.is_valid():
			return
		textures.append(rid)
	var bent := _target(buffers, &"bent", full)
	var bend := _target(buffers, &"bend", full)
	var bytes := frame_bytes(scene.get_cam_projection().inverse(), scene.get_cam_transform(), full,
		rects[0].position, snap)
	_rd.buffer_update(_frame_ubo, 0, bytes.size(), bytes)
	for view in buffers.get_view_count():
		var color := buffers.get_color_layer(view)
		var frame := _uniform(4, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_frame_ubo])
		var uniforms: Array[RDUniform] = [
			_sampled(0, _nearest, buffers.get_depth_layer(view)),
			_sampled(1, _linear, color),
			_uniform(2, RenderingDevice.UNIFORM_TYPE_IMAGE, [bent]),
			_uniform(3, RenderingDevice.UNIFORM_TYPE_IMAGE, [bend]) if stage == Stage.GROUND else _sampled(3, _nearest, bend),
			frame,
			_sampled(5, _nearest, textures[0]), _sampled(6, _linear, textures[1]), _sampled(7, _linear, textures[2]),
			_sampled(8, _nearest, textures[3]), _sampled(9, _nearest, textures[4]), _sampled(10, _repeat, textures[5]),
		]
		_dispatch(_pipeline, _shader, uniforms, rects[0].size)
		# Every binding the file declares must be supplied, used or not, so LAY takes the board's too.
		var lay: Array[RDUniform] = [uniforms[0], _sampled(1, _nearest, bent),
			_uniform(2, RenderingDevice.UNIFORM_TYPE_IMAGE, [color])]
		lay.append_array(uniforms.slice(4))
		_dispatch(_lay_pipeline, _lay_shader, lay, rects[0].size)


# A full-size scratch texture in the scene buffers, which drop it when the viewport changes size.
func _target(buffers: RenderSceneBuffersRD, target: StringName, size: Vector2i) -> RID:
	if not buffers.has_texture(CONTEXT, target):
		buffers.create_texture(CONTEXT, target, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,
			RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	return buffers.get_texture(CONTEXT, target)


func _dispatch(pipeline: RID, shader: RID, uniforms: Array[RDUniform], size: Vector2i) -> void:
	var uniform_set := UniformSetCacheRD.get_cache(shader, 0, uniforms)
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, pipeline)
	_rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	_rd.compute_list_end()


static func _sampled(binding: int, sampler: RID, texture: RID) -> RDUniform:
	return _uniform(binding, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [sampler, texture])


static func _uniform(binding: int, type: RenderingDevice.UniformType, ids: Array[RID]) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = type
	u.binding = binding
	for id in ids:
		u.add_id(id)
	return u
