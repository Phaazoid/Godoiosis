extends Node3D
class_name RisingMotes

# Motes over the board: an aurora's (#1298) and an ashfall's embers (#1302), which rise, and the dust
# hanging in clear air (#551, DustMotes), which does not -- one of these each. One particle system on
# aurora_mote.gdshader, drawn by aurora_mote_draw.gdshader as dots or streaks unless the holder names
# another draw, born anywhere over the board on the weather's ground mask and drifting with the wind.
# What colour they take, and when they are out, is the holder's.
#
# Born over the whole BOARD, never the view: setting a system's amount restarts it, so an amount sized
# off the camera re-dealt every mote on each zoom (#1301, the fog cards' #1289 lesson). The board is
# the box, so the count moves only when the board or a mote dial does.

const MAX_MOTES := 20000
# A mote's sideways wander, as a share of its rise: a dot drifts, a streak rises nearly straight.
const DOT_WANDER := 0.3
const STREAK_WANDER := 0.07
# The share of the board's wind a mote drifts with.
const MOTE_WIND := 0.5

# The holder's own draw and its place in the sort, set before this enters the tree.
var draw_shader := "res://Classes/presentation/aurora_mote_draw.gdshader"
var draw_priority := BoardOverlays.MOTE_RENDER_PRIORITY

var system: GPUParticles3D
var process: ShaderMaterial
var draw: ShaderMaterial


func _ready() -> void:
	process = WeatherMirror.process_material("res://Classes/presentation/aurora_mote.gdshader")
	draw = WeatherMirror.draw_material(draw_shader)
	draw.render_priority = draw_priority
	system = WeatherMirror.particles(self, process, draw, PlaneMesh.FACE_Z)


# How they are drawn: `tint`'s alpha fades them, and the look picks their shape and size.
func style(look: WeatherLook, tint: Color) -> void:
	draw.set_shader_parameter("tint", tint)
	draw.set_shader_parameter("texel", maxf(look.mote_size, 0.01) / UnitSprite3D.texels_per_unit)
	draw.set_shader_parameter("shape", 1.0 if look.mote_shape == WeatherLook.MoteShape.STREAKS else 0.0)


# Where and how fast they rise: over the weather's board rect, at the look's rate, rise, life and
# height, drifting with a share of the board's wind.
func place(look: WeatherLook, weather: WeatherMirror) -> void:
	var streaks := look.mote_shape == WeatherLook.MoteShape.STREAKS
	process.set_shader_parameter("rise", look.mote_rise)
	process.set_shader_parameter("wander", STREAK_WANDER if streaks else DOT_WANDER)
	spread(weather, look.mote_rate, maxf(look.mote_life, 0.2), look.mote_height, MOTE_WIND, MAX_MOTES)


# The same in plain numbers, for a holder with no weather look: `per_area` births a second on each
# square unit of the board, each living `life` seconds and born up to `height` over the ground, carried
# by `wind_share` of the board's wind.
func spread(weather: WeatherMirror, per_area: float, life: float, height: float, wind_share: float, cap: int) -> void:
	var rect := weather.board_rect()
	if not rect.has_area():
		return
	var lo := Vector2(rect.position) * BoardSpace.CELL_SIZE
	var hi := Vector2(rect.end) * BoardSpace.CELL_SIZE
	process.set_shader_parameter("box_min", Vector3(lo.x, 0.0, lo.y))
	process.set_shader_parameter("box_max", Vector3(hi.x, 0.0, hi.y))
	process.set_shader_parameter("wind", weather.board_wind() * wind_share)
	process.set_shader_parameter("height", height)
	WeatherMirror.size_emitter(system, process, per_area * (hi.x - lo.x) * (hi.y - lo.y), life, cap)
