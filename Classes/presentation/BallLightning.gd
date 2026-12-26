extends Node3D
class_name BallLightning

# Ball lightning (#1308): a few glowing globes loose over a storm's board, built and driven by
# WeatherMirror beside StormBolts, on the weather's own clock. Any look that draws the STORM part may
# carry them (WeatherLook.orbs, 0 is none); only the Aetheric Storm does. Looks only: no rule reads an
# orb, and every pick (where one is born, which way it turns, how long it lives) comes from a generator
# of its own, seeded by its number -- never the global one.
#
# A globe floats above head height on a share of the board's wind and a slow wander of its own, then
# POPs or FADEs. It is a camera-facing quad (one MultiMesh, ball_lightning.gdshader, at the sprites' art
# density) in the effect band, so a unit always draws over it; one small shadowless OmniLight3D each
# carries its glow, and a pop's threads are the bolts' own ribbons.
#
# FLASH LIMIT (#217): a pop never touches the screen's white-out and pops come BURST_GAP apart over the
# whole board. Under the photosensitivity setting a globe only ever fades, its threads held still.

enum End { FADE, POP }

const MAX_ORBS := 16
const BURST_GAP := 1.0          # seconds between any two bursts, board-wide
const FADE_IN := 0.9
const FADE_OUT := 1.1
const SWELL := 0.35             # a burst's wind-up
const BURST := 0.55             # and the burst itself
const RESPAWN_MIN := 1.0
const RESPAWN_MAX := 4.0
const QUAD_PIXELS := 56.0       # the shader's own canvas, in art pixels
const BODY_PIXELS := 5.0        # a globe's radius at size 1, in art pixels
const POP_THREADS := 9
const BOB := 0.12               # world units it rises and dips by
const CLIMB := 3.0              # world units a second an orb takes a step in the ground at

class Orb:
	var key := 0
	var at := Vector2.ZERO
	var y := 0.0
	var heading := 0.0
	var age := 0.0
	var life := 10.0
	var wait := 0.0             # seconds before it is born
	var ending := -1.0          # seconds into its end, or -1
	var end := End.FADE         # how it is going, once it is
	var rng := RandomNumberGenerator.new()

var weather: WeatherMirror

var _look: WeatherLook = null
var _orbs: Array[Orb] = []
var _lights: Array[OmniLight3D] = []
var _bodies: MultiMeshInstance3D
var _material: ShaderMaterial
var _core: MeshInstance3D
var _corona: MeshInstance3D
var _fade := 0.0
var _clock := 0.0
var _born := 0
var _last_burst := -INF


func _ready() -> void:
	_material = WeatherMirror.draw_material("res://Classes/presentation/ball_lightning.gdshader")
	_material.set_shader_parameter("quad_pixels", QUAD_PIXELS)
	_material.set_shader_parameter("texel", 1.0 / UnitSprite3D.texels_per_unit)
	var quad := QuadMesh.new()
	quad.material = _material
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = MAX_ORBS
	many.visible_instance_count = 0
	_bodies = MultiMeshInstance3D.new()
	_bodies.multimesh = many
	_bodies.layers = BoardOverlays.WORLD_RENDER_LAYER
	_bodies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bodies.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	add_child(_bodies)
	_core = BoardOverlays.make_ribbon(self, 4.0)
	_corona = BoardOverlays.make_ribbon(self, 4.0)


# Every frame, with the look the board wears when it has orbs, or null: eases out from the last one it
# had, as the aurora does.
func drive(look: WeatherLook, delta: float) -> void:
	if look != null:
		_look = look
	if _look == null:
		return
	var span := maxf(_look.grade_fade, 0.01)
	_fade = move_toward(_fade, 1.0 if look != null else 0.0, delta / span)
	if _fade <= 0.0001 and look == null:
		_clear()
		return
	_clock += delta
	_match_count(count_for(_look.orbs, weather.board_rect().get_area()))
	for orb in _orbs:
		_advance(orb, delta)
	_draw()


func _clear() -> void:
	_look = null
	_orbs.clear()
	for light in _lights:
		light.queue_free()
	_lights.clear()
	_bodies.multimesh.visible_instance_count = 0
	_core.visible = false
	_corona.visible = false


# How many orbs a board of this many cells carries, at `per_hundred` to a hundred cells: at least one
# where there are any. By the board and never the view, the motes' rule (#1301). Pure.
static func count_for(per_hundred: float, cells: int) -> int:
	return 0 if per_hundred <= 0.0 or cells <= 0 else clampi(roundi(per_hundred * float(cells) / 100.0), 1, MAX_ORBS)


func _match_count(count: int) -> void:
	while _orbs.size() > count:
		_orbs.pop_back()
		(_lights.pop_back() as OmniLight3D).queue_free()
	while _orbs.size() < count:
		var orb := Orb.new()
		_orbs.append(orb)
		_birth(orb)
		orb.age = orb.rng.randf_range(FADE_IN, orb.life * 0.7)   # a storm starts with its orbs mid-life
		var light := OmniLight3D.new()
		light.shadow_enabled = false
		light.light_volumetric_fog_energy = 0.0
		light.light_specular = 0.0
		add_child(light)
		_lights.append(light)


func _birth(orb: Orb) -> void:
	_born += 1
	orb.key = _born
	orb.rng.seed = hash([orb.key, "ball-lightning"])
	orb.age = 0.0
	orb.ending = -1.0
	orb.life = maxf(_look.orb_life, 1.0) * orb.rng.randf_range(0.7, 1.3)
	orb.heading = orb.rng.randf() * TAU
	var rect := weather.board_rect()
	for tries in 24:
		var cell := rect.position + Vector2i(orb.rng.randi_range(0, maxi(rect.size.x - 1, 0)),
				orb.rng.randi_range(0, maxi(rect.size.y - 1, 0)))
		if not _solid(cell) or _crowded(orb, cell):
			continue
		orb.at = (Vector2(cell) + Vector2.ONE * 0.5) * BoardSpace.CELL_SIZE
		orb.y = _ground(orb.at, 0.0) + _look.orb_height
		return
	orb.wait = RESPAWN_MAX   # nowhere to put it this time


# Two orbs are never born on top of each other: a share of the board apart.
func _crowded(orb: Orb, cell: Vector2i) -> bool:
	for other in _orbs:
		if other != orb and other.wait <= 0.0 and other.at.distance_to(Vector2(cell) + Vector2.ONE * 0.5) < 3.0:
			return true
	return false


func _solid(cell: Vector2i) -> bool:
	return weather.grid != null and GridUtils.has_surface(weather.grid, cell)


# The ground under a point where it RESTS, never the tear-out's stage; over a hole, `otherwise`.
func _ground(at: Vector2, otherwise: float) -> float:
	var cell := Vector2i((at / BoardSpace.CELL_SIZE).floor())
	return BoardSpace.surface_height_at(cell, at.x, at.y, weather.heights) if _solid(cell) else otherwise


func _advance(orb: Orb, delta: float) -> void:
	if orb.wait > 0.0:
		orb.wait -= delta
		if orb.wait <= 0.0:
			_birth(orb)
		return
	orb.age += delta
	if orb.ending >= 0.0:
		orb.ending += delta
		if orb.ending >= _end_time(orb):
			orb.wait = orb.rng.randf_range(RESPAWN_MIN, RESPAWN_MAX)
			return
	elif orb.age >= orb.life:
		_finish(orb, _look.orb_end as End)
	# A pop holds still; a fade keeps moving.
	if orb.ending < 0.0 or orb.end == End.FADE:
		_drift(orb, delta)


func _finish(orb: Orb, how: End) -> void:
	if PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY):
		how = End.FADE
	if how != End.FADE:
		if _clock - _last_burst < BURST_GAP:
			return   # it lives a little longer
		_last_burst = _clock
	orb.end = how
	orb.ending = 0.0


static func _end_time(orb: Orb) -> float:
	return FADE_OUT if orb.end == End.FADE else SWELL + BURST


func _drift(orb: Orb, delta: float) -> void:
	orb.heading += sin(orb.age * 0.4 + float(orb.key)) * 0.25 * delta
	var own := Vector2.from_angle(orb.heading) * _look.orb_speed
	orb.at += (weather.board_wind() * _look.orb_wind + own) * delta
	orb.y = move_toward(orb.y, _ground(orb.at, orb.y - _look.orb_height) + _look.orb_height, CLIMB * delta)
	var rect := Rect2(weather.board_rect()).grow(-0.4)
	if orb.ending < 0.0 and not rect.has_point(orb.at / BoardSpace.CELL_SIZE):
		_finish(orb, End.FADE)   # blown off the board, never a burst over the void


# ---- Drawing -----------------------------------------------------------------------------------

func _draw() -> void:
	var many := _bodies.multimesh
	var tint := ElementPalette.color_for_element(_look.bolt_element)
	var threads: Array[PackedVector3Array] = []
	var thread_alphas := PackedFloat32Array()
	var shown := 0
	_material.set_shader_parameter("radius", BODY_PIXELS * _look.orb_size)
	_material.set_shader_parameter("still", 1.0 if PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY) else 0.0)
	_material.set_shader_parameter("clock", _clock)
	for slot in _orbs.size():
		var orb := _orbs[slot]
		var light := _lights[slot]
		light.visible = orb.wait <= 0.0 and _look.orb_light > 0.0
		if orb.wait > 0.0:
			continue
		var live := smoothstep(0.0, FADE_IN, orb.age) * _fade
		var burst := 0.0         # 0 whole, 0..1 the swell, 1..2 the pop
		if orb.ending >= 0.0:
			if orb.end == End.FADE:
				live *= 1.0 - smoothstep(0.0, FADE_OUT, orb.ending)
			elif orb.ending < SWELL:
				burst = orb.ending / SWELL
			else:
				burst = 1.0 + clampf((orb.ending - SWELL) / BURST, 0.0, 1.0)
		var bob := sin(orb.age * 1.1 + float(orb.key)) * BOB
		var where := Vector3(orb.at.x, orb.y + bob, orb.at.y)
		many.set_instance_transform(shown, Transform3D(Basis.IDENTITY, where))
		many.set_instance_color(shown, Color(tint.r, tint.g, tint.b, live))
		many.set_instance_custom_data(shown, Color(float(orb.key % 64), burst, 0.0, 0.0))
		shown += 1
		light.position = where + Vector3.UP * 0.15
		light.light_color = _rich(tint)
		light.omni_range = _look.orb_light_range
		var glow := live * (1.0 + 0.8 * minf(burst, 1.0))
		if burst > 1.0:
			glow = live * 1.8 * pow(2.0 - burst, 2.0)
			for thread in _threads(orb, where, burst - 1.0):
				threads.append(thread)
				thread_alphas.append(_fade * pow(2.0 - burst, 1.5))
		light.light_energy = _look.orb_light * glow
	many.visible_instance_count = shown
	_draw_threads(threads, thread_alphas, _rich(tint))


# The short threads a pop throws outward, `t` 0..1 through it.
func _threads(orb: Orb, where: Vector3, t: float) -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([orb.key, "burst"])
	for i in POP_THREADS:
		var turn := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / float(POP_THREADS)
		var way := Vector3(cos(turn), rng.randf_range(-0.15, 0.7), sin(turn)).normalized()
		var reach := rng.randf_range(0.6, 1.0) * _look.orb_size
		var outer := lerpf(0.25, 1.0, 1.0 - pow(1.0 - t, 3.0)) * reach
		var inner := outer * lerpf(0.1, 0.75, t)
		lines.append(ArcLightning.jagged(PackedVector3Array([where + way * inner, where + way * outer]),
				orb.key * 31 + i, 4, 0.14))
	return lines


# Every thread of every pop in ONE surface a layer: a surface each cost about twice as much.
func _draw_threads(lines: Array[PackedVector3Array], alphas: PackedFloat32Array, rich: Color) -> void:
	if lines.is_empty() and not _core.visible:
		return
	var cores: Array[Color] = []
	var coronas: Array[Color] = []
	for alpha in alphas:
		cores.append(Color(1.0, 0.97, 0.95, alpha))
		coronas.append(Color(rich, alpha * 0.8))
	for layer: Array in [[_core, cores], [_corona, coronas]]:
		var ribbon: MeshInstance3D = layer[0]
		var mesh := ribbon.mesh as ImmediateMesh
		mesh.clear_surfaces()
		ribbon.visible = BoardOverlays.add_beam_strips(mesh, lines, layer[1])
	_shade(_core, 0.026 * _look.orb_size, 2.2, 0.012, Color(rich.r * 0.22, rich.g * 0.12, rich.b * 0.34, 0.5))
	_shade(_corona, 0.15 * _look.orb_size, 1.6)


# The storm's colour deepened, as the shader deepens it, so it holds against the storm's own light.
static func _rich(tint: Color) -> Color:
	return Color(pow(tint.r, 1.8), pow(tint.g, 1.8), pow(tint.b, 1.8), tint.a)


func _shade(node: MeshInstance3D, width: float, intensity: float, casing := 0.0, edge := Color.BLACK) -> void:
	var material := node.material_override as ShaderMaterial
	material.set_shader_parameter("beam_color", Color.WHITE)
	material.set_shader_parameter("beam_width", width)
	material.set_shader_parameter("beam_intensity", intensity)
	material.set_shader_parameter("beam_softness", ArcLightning.bolt_softness)
	material.set_shader_parameter("casing_width", casing)
	material.set_shader_parameter("casing_color", edge)
