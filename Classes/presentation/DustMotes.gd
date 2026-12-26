extends Node3D
class_name DustMotes

# The dust hanging in a clear board's air (#551), resident under battle3d beside WeatherMirror and
# WindMirror: small specks lit by the scene's own lights, so they glint in the sun and go dark in shadow.
# One RisingMotes with a lit draw (dust_mote_draw.gdshader), so where they are born, the ground mask
# under them and their count are the aurora's motes' own, and a zoom never re-deals them.
#
# HOW MUCH dust is a board's own (density, brightness and tint are LookKnobs rows, so a Mood carries them,
# and density 0 is off); WHAT a mote is, is the game's (the GameKnobs rows). All eight are read every frame.
#
# A clear sky only, as the wind's specks are, and the 3D view only (#292). The specks are its neighbours,
# declared: they are what the wind blows about, these are what hangs in still air, so these take only a
# little of the wind.
#
# THE FREE SEED POLICY's first user (docs/design/presentation-effects.md): every deal draws a new seed from
# a generator of this node's own, never the global one, which GPUParticles3D.restart() would draw on.

const MAX_MOTES := 30000
const SHORTEST_LIFE := 0.5
# The share of the board's wind a mote takes: past a crawl the upwind side of the board would empty.
const WIND_SHARE := 0.1

@export_group("Mood")
@export var density := 0.0                       # motes in the air over each cell; 0 is off
@export var brightness := 0.5
@export var tint := Color(1.0, 0.9, 0.72)

@export_group("Game")
@export var mote_size := 2.0
@export var forward_glow := 0.5
@export var mote_height := 2.0
@export var drift := 0.05
@export var mote_life := 10.0

var weather: WeatherMirror            # the ground mask, the board rect, the wind and the sky
var stands_down: Callable             # () -> bool: the flat view is up, draw nothing

var _motes: RisingMotes
var _mask: ImageTexture = null
var _seeds := RandomNumberGenerator.new()
var _undealt := true
var _volume := AABB()


func _ready() -> void:
	_seeds.randomize()
	_motes = RisingMotes.new()
	_motes.draw_shader = "res://Classes/presentation/dust_mote_draw.gdshader"
	_motes.draw_priority = BoardOverlays.DUST_RENDER_PRIORITY
	add_child(_motes)
	_motes.system.use_fixed_seed = true   # ours, drawn in _deal
	_motes.process.set_shader_parameter("hangs", true)
	_motes.process.set_shader_parameter("rise", 0.0)
	if _volume.has_volume():
		cover_volume(_volume)


# The cull box (#656), swept by battle3d._cover_effects: an emitter that forgets to subscribe draws NOTHING.
func cover(board: AABB) -> void:
	cover_volume(BoardSpace.effect_volume(board, WeatherMirror.COVER_MARGIN))


func cover_volume(volume: AABB) -> void:
	_volume = volume
	if _motes != null:
		_motes.system.visibility_aabb = volume


# A new board: its air starts full of its own dust, never the last board's.
func redeal() -> void:
	_undealt = true


func _process(_delta: float) -> void:
	var system := _motes.system
	var out := _out()
	system.emitting = out
	system.visible = out
	if not out:
		_undealt = true   # stopped motes stand still, so coming back starts over
		return
	_sync_mask()
	_style()
	_place()
	if _undealt:
		_deal()


func _out() -> bool:
	if density <= 0.0 or weather == null or weather.kind() != Weather.Kind.CLEAR:
		return false
	if stands_down.is_valid() and stands_down.call():
		return false
	return weather.board_rect().has_area()


# After the box, the mask and the amount are this board's: the restart replays a lifetime through them,
# so the air is full from the first frame.
func _deal() -> void:
	_undealt = false
	_motes.system.seed = _seeds.randi()
	_motes.system.restart()


# The weather's ground mask, handed on whenever it is rebuilt.
func _sync_mask() -> void:
	var texture := weather.mask()
	if texture == _mask:
		return
	_mask = texture
	_motes.process.set_shader_parameter("mask", texture)
	_motes.process.set_shader_parameter("mask_origin", weather.mask_origin())
	_motes.process.set_shader_parameter("cell_size", BoardSpace.CELL_SIZE)


func _style() -> void:
	var m := _motes.draw
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("glow", brightness)
	m.set_shader_parameter("forward", forward_glow)
	m.set_shader_parameter("size", mote_size)
	m.set_shader_parameter("texel", 1.0 / UnitSprite3D.texels_per_unit)


func _place() -> void:
	_motes.process.set_shader_parameter("drift", drift)
	var life := maxf(mote_life, SHORTEST_LIFE)
	# Here and not only in size_emitter, which leaves a lifetime longer than asked alone: the count of motes
	# in the air does not move with their life, so nothing else would shorten it.
	_motes.system.lifetime = life * WeatherMirror.LIFE_PAD
	_motes.system.preprocess = _motes.system.lifetime
	var cell_area := BoardSpace.CELL_SIZE * BoardSpace.CELL_SIZE
	_motes.spread(weather, density / cell_area / life, life, mote_height, WIND_SHARE, MAX_MOTES)
