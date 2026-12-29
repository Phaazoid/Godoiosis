extends Node3D
class_name WeatherMirror

# What the board's weather LOOKS like (#1260), resident under battle3d like GasMirror and ArcLightning.
# It reads the weather the host hands it each frame (ScenarioManager.current_weather, the RULE store,
# so the board can never look like one weather and soak like another) and that kind's WeatherLook,
# and the board's wind (#1286, WindLook.vector), which every fall drifts with -- a weather has no wind
# of its own, so a calm board's rain falls straight:
#
#   - RAIN: one GPUParticles3D on rain.gdshader. Drops are born in a box fitted to the camera's own
#     frustum every frame, so the rain fills the view at any zoom, and die on the surface under them
#     (WeatherMask) or below the frame -- never in mid-air on screen (dev, 2026-10-08).
#   - SPLASHES: a second system on splash.gdshader, rings born on the ground in the same box at their
#     own rate, lying on the slope.
#   - THE GROUND: two board-sized decals painted by WetGround -- darkened and glossy, and puddles.
#   - THE STORM: bolts beyond the board (StormBolts), a screen flash this node only REPORTS (battle3d's
#     white-out composes it with the others), a light from the strike's side, and the sky's glow.
#   - SNOW (#1269): flakes on snow.gdshader, born in the rain's box (but no higher than the look's ceiling
#     above the ground in view, living only to land and fading in and out by age, #1305), wandering as they fall
#     and lying a moment where they land, and a third ground decal painted by SnowGround. A blizzard adds DRIFT,
#     loose snow streaming along the ground (snow_drift.gdshader, drawn as rain's streak). Snow that
#     settles on props: a decal masked to PROP_RENDER_LAYER caps the block props' upward faces, and
#     snow_on_props tells BoardMirror to cap the billboards and bury the tufts. Which of the two a look draws
#     is its FALL; every rain path is gated on it.
#   - FOG (#1285): drifting pixel CARDS (fog_card.gdshader) over a thin fog PASS (fog_pass.gdshader), a
#     full-screen quad marching each view ray through the fog. Both read fog_field.gdshaderinc, the one
#     answer to how thick the fog is at a point, over the rain's mask and FogGround's field (where fog
#     thins at an edge, and how deep it pools over its own ground). Both sort under every piece of markup.
#   - AURORA (#1298): AuroraLights, a child this node builds and drives -- glowing curtains on the
#     ground, the aurora's own light and rising motes, easing in and out with the weather. An Aetheric
#     Storm's discharges are THE STORM above, its corona in the look's bolt_element.
#   - BALL LIGHTNING (#1308): BallLightning, a child this node builds and drives -- a few loose globes over
#     the board, for any look that draws THE STORM and asks for some.
#   - SAND and ASH (#1302) draw no part of their own but the grit: sand is the snow's flakes (as specks),
#     cover and drift in sand, the fog's pass and cards as dust, and GRIT (sand_grit.gdshader), streaks
#     flying along the wind over the board; ash is the flakes, a soot cover and caps, and embers -- a
#     RisingMotes of this node's, the aurora's motes in the look's mote colour. Which falls draw which
#     part is WeatherLook's part lists, and every path below is gated on them.
#   - THE GRADE (#1269): WeatherGrade, the weather's own grade and whiteout over the finished 3D frame,
#     easing between weathers. Any fall may author one; every shipped rain leaves it at identity.
#
# Every system born in the camera's box (rain, splashes, flakes, drift, the wind's specks) is HELD at its
# cap and never re-sized by the camera (#1304): see hold_emitter.
#
# 3D only, declared on #292: the flat view's WET icons are its readout of the rule.

# How far past the board the particles may be drawn and still not be culled (#656's trap: a
# GPUParticles3D culls its WHOLE system to its own visibility_aabb). The rain box follows the camera
# off the board's edge and falls well below it, so this is generous on purpose; a big box costs nothing.
const COVER_MARGIN := 120.0
# A board-sized system takes a fresh amount only when the wanted one strays this far: setting amount
# restarts a particle system (setting lifetime does not -- measured, #1304).
const AMOUNT_SLACK := 0.35
# A lifetime's headroom over the longest life a particle is given.
const LIFE_PAD := 1.15
const MAX_DROPS := 60000
const MAX_SPLASHES := 12000
const MAX_FLAKES := 200000
const MAX_DRIFT := 20000
const MAX_FOG_CARDS := 20000
const MAX_GRIT := 30000
# How far above the camera drops are born, so none ever appears inside the frame.
const SPAWN_ABOVE := 2.0
# The decals' height: from well under the board to well over the tear-out's stage, which shares the
# board's x and z, so one projection wets both.
const DECAL_BELOW := 40.0
const DECAL_ABOVE := 40.0
# How far below where the camera looks a sky bolt reaches: past the bottom of any frame.
const BOLT_BELOW := 80.0
# The snow cover is painted per art pixel, a fraction of a second on a big board, so once it is up a
# change waits until it has held this long: a slider drag repaints once, when it stops.
const COVER_SETTLE := 0.15
# How far a decal fades off a tilted surface. Godot remaps the surface-to-decal angle to 0..1 before
# fading, so a WALL sits at 0.5 and anything below it paints walls -- 0.35 put 13% of the snow on
# every cliff (measured, #1278). Above 0.5 a wall takes none and a 45-degree ramp keeps about 79%.
const WALL_FADE := 0.55

var weather_source: Callable          # () -> Weather.Kind
var wind_source: Callable             # () -> Vector2: the board's wind, world units a second on x / z
var grid: BoardGrid
var heights: BoardHeights
var camera: Camera3D
var aim_source: Callable              # () -> Vector3, where the camera is looking
var sky: ProceduralSkyMaterial
var stands_down: Callable             # () -> bool: the flat view is up, draw nothing
var snow_on_props: Callable           # (caps: bool, cap_color: Color, buries_tufts: bool) -> void: BoardMirror.set_snow

var _kind := Weather.Kind.CLEAR
var _look: WeatherLook = null
var _fall := -1   # the fall _switch last drew the look as: the Weather page's Draws as moves it live (#1369)
var _rain: GPUParticles3D
var _rain_process: ShaderMaterial
var _rain_draw: ShaderMaterial
var _splash: GPUParticles3D
var _splash_process: ShaderMaterial
var _splash_draw: ShaderMaterial
var _snow: GPUParticles3D
var _snow_process: ShaderMaterial
var _snow_draw: ShaderMaterial
var _drift: GPUParticles3D
var _drift_process: ShaderMaterial
var _drift_draw: ShaderMaterial
var _fog_pass: MeshInstance3D
var _fog_pass_material: ShaderMaterial
var _fog_cards: GPUParticles3D
var _fog_process: ShaderMaterial
var _fog_draw: ShaderMaterial
var _grit: GPUParticles3D
var _grit_process: ShaderMaterial
var _grit_draw: ShaderMaterial
var _embers: RisingMotes
var _wet: Decal
var _puddles: Decal
var _snow_cover: Decal
var _caps: Decal
var _bolts: StormBolts
var _orbs: BallLightning
var _aurora: AuroraLights
var _grade: WeatherGrade
var _side: DirectionalLight3D

var _rect := Rect2i()
var _mask_versions := []
var _mask: ImageTexture = null
var _mask_image: Image = null
# The cells last written at their staged offset, and the staging and flight they were written for:
# what a placement re-writes rather than rebuilding the board (#1562).
var _placed: Dictionary[Vector2i, bool] = {}
var _placed_key := []
var _rest_span := Vector2(INF, -INF)   # the unstaged cells' span, gathered when the staged set changes
var _ground_key := 0
var _streak_texels := -1
var _strip_built := false
var _flakes_built := false
var _drift_texels := -1
var _grit_texels := -1
var _wet_roughness := -1.0
var _puddle_roughness := -1.0
var _snow_key := 0
var _snow_wanted := 0
var _snow_wanted_at := 0.0
var _snow_roughness := -1.0
var _fog_key := 0
var _fog_drift := Vector2.ZERO
var _span := Vector2.ZERO
var _wisps_built := false
var _volume := AABB()

var _clock := 0.0
var _strikes := 0
var _next_strike := -1.0
var _strike_at := -INF
var _bearing := Vector3.RIGHT
var _level := 0.0
var _sky_base := -1.0


func _ready() -> void:
	_rain_process = process_material("res://Classes/presentation/rain.gdshader")
	_rain_draw = draw_material("res://Classes/presentation/rain_drop.gdshader")
	_rain = particles(self, _rain_process, _rain_draw, PlaneMesh.FACE_Z)
	_splash_process = process_material("res://Classes/presentation/splash.gdshader")
	_splash_draw = draw_material("res://Classes/presentation/splash_draw.gdshader")
	_splash_draw.set_shader_parameter("frames", float(WeatherArt.SPLASH_FRAMES))
	_splash = particles(self, _splash_process, _splash_draw, PlaneMesh.FACE_Y)
	_snow_process = process_material("res://Classes/presentation/snow.gdshader")
	_snow_draw = draw_material("res://Classes/presentation/snow_flake.gdshader")
	_snow = particles(self, _snow_process, _snow_draw, PlaneMesh.FACE_Z)
	_drift_process = process_material("res://Classes/presentation/snow_drift.gdshader")
	_drift_draw = draw_material("res://Classes/presentation/rain_drop.gdshader")
	_drift_draw.set_shader_parameter("age_fade", 1.0)
	_drift = particles(self, _drift_process, _drift_draw, PlaneMesh.FACE_Z)
	_fog_process = process_material("res://Classes/presentation/fog_card.gdshader")
	_fog_draw = draw_material("res://Classes/presentation/fog_card_draw.gdshader")
	_fog_draw.render_priority = BoardOverlays.FOG_CARD_RENDER_PRIORITY
	_fog_cards = particles(self, _fog_process, _fog_draw, PlaneMesh.FACE_Z)
	_fog_pass_material = draw_material("res://Classes/presentation/fog_pass.gdshader")
	_fog_pass_material.render_priority = BoardOverlays.FOG_RENDER_PRIORITY
	_fog_pass = BoardOverlays.make_screen_pass(self, _fog_pass_material)
	_grit_process = process_material("res://Classes/presentation/sand_grit.gdshader")
	_grit_draw = draw_material("res://Classes/presentation/rain_drop.gdshader")
	_grit_draw.set_shader_parameter("age_fade", 1.0)
	_grit = particles(self, _grit_process, _grit_draw, PlaneMesh.FACE_Z)
	_embers = RisingMotes.new()
	add_child(_embers)
	_aurora = AuroraLights.new()
	_aurora.weather = self
	add_child(_aurora)
	_wet = _decal()
	_puddles = _decal()
	_snow_cover = _decal()
	_caps = _decal()
	_caps.cull_mask = BoardOverlays.PROP_RENDER_LAYER   # the block props' own bit, and nothing else
	var white := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	white.set_pixel(0, 0, Color.WHITE)
	_caps.texture_albedo = ImageTexture.create_from_image(white)
	_caps.albedo_mix = 1.0
	_bolts = StormBolts.new()
	add_child(_bolts)
	_orbs = BallLightning.new()
	_orbs.weather = self
	add_child(_orbs)
	_grade = WeatherGrade.new()
	add_child(_grade)
	_side = DirectionalLight3D.new()
	_side.shadow_enabled = true
	_side.visible = false
	_side.add_to_group(UnitLight.ADDS_ON_TOP)   # a strike lights units over their minimum (#1758)
	add_child(_side)
	if _volume.has_volume():
		cover_volume(_volume)


# The cull box (#656): every emitter's, swept by battle3d._cover_effects whenever the board's extent
# moves -- an emitter that forgets to subscribe draws NOTHING.
func cover(board: AABB) -> void:
	cover_volume(BoardSpace.effect_volume(board, COVER_MARGIN))


# Kept as well as applied: battle3d can sweep before this node has built its emitters.
func cover_volume(volume: AABB) -> void:
	_volume = volume
	if _rain != null:
		for system: GPUParticles3D in emitters():
			system.visibility_aabb = volume


# Every particle system this node draws: the one list the cull sweep walks, so a new one cannot be
# left out of it.
func emitters() -> Array[GPUParticles3D]:
	var systems: Array[GPUParticles3D] = [_rain, _splash, _snow, _drift, _fog_cards, _grit, _embers.system]
	systems.append_array(_aurora.emitters())
	return systems


# The colour of the units' caps (#1269; their own since #1278, not the ground's), its alpha 1 while
# this weather caps them and 0 otherwise -- UnitMirror.snow_source. Read off the look the mirror is
# drawing, so a flat view caps nobody.
func unit_snow() -> Color:
	if not _draws(WeatherLook.CAPS) or not _look.caps_units:
		return Color(1.0, 1.0, 1.0, 0.0)
	return Color(_look.unit_cap_color.r, _look.unit_cap_color.g, _look.unit_cap_color.b, 1.0)


# The grade drawn over the board right now (#1269).
# The sky's energy with no strike in it, which _glow raises: what units are kept bright against (#1758).
func resting_sky() -> float:
	if _sky_base >= 0.0:
		return _sky_base
	return sky.energy_multiplier if sky != null else 0.0


func grade() -> WeatherGrade:
	return _grade


# The aurora drawn over the board right now (#1298).
func aurora() -> AuroraLights:
	return _aurora


# Whether every standing unit's breath fogs (#1269) -- UnitMirror.breath_source.
func breathes() -> bool:
	return _snowing() and _look.breath


# The storm's screen flash, 0..1, for battle3d's white-out -- a DRIVER, never a writer (#887's rule).
func flash_level() -> float:
	return _level * _look.flash_peak if _storming() else 0.0


func _process(delta: float) -> void:
	_clock += delta
	var kind: Weather.Kind = weather_source.call() if weather_source.is_valid() else Weather.Kind.CLEAR
	var down: bool = stands_down.is_valid() and stands_down.call()
	var look := WeatherLook.for_kind(kind) if kind != Weather.Kind.CLEAR and not down else null
	# A fall moved on the drawn look is a different weather: only a switch turns its parts on and off.
	if look != _look or kind != _kind or (look != null and look.fall != _fall):
		_switch(kind, look)
	# Every frame, the clear ones too: a grade and an aurora ease OUT as well as in.
	_grade.drive(_look, _wind(), delta)
	# Every look's falls draw off the mask. Under a clear sky its readers pull it themselves (#1562): the
	# wind's specks through mask() (#1286), a fading aurora through board_rect().
	if _look != null:
		_sync_mask()
	_aurora.drive(_look if _auroring() else null, delta)
	_orbs.drive(_look if _draws(WeatherLook.STORM) and _look.orbs > 0.0 else null, delta)
	if _look == null:
		return
	if _raining():
		_sync_ground()
		_place_rain()
		_style()
	if _draws(WeatherLook.COVER):
		_sync_snow_ground()
	if _draws(WeatherLook.FLAKES):
		_place_snow()
	_style_snow()
	if _draws(WeatherLook.HAZE):
		_sync_fog()
		_place_fog(delta)
		_style_fog()
	if _draws(WeatherLook.GRIT):
		_place_grit()
		_style_grit()
	if _embering():
		# Every frame, as the drift and the grit: a rate raised from 0 starts them.
		var embers := _look.mote_rate > 0.0
		_embers.system.emitting = embers
		_embers.system.visible = embers
		_embers.style(_look, _look.mote_color)
		_embers.place(_look, self)
	_storm()


# The board's wind (#1286), or still air with no source.
func _wind() -> Vector2:
	return wind_source.call() if wind_source.is_valid() else Vector2.ZERO


func _raining() -> bool:
	return _look != null and _look.fall == WeatherLook.Fall.RAIN


func _snowing() -> bool:
	return _look != null and _look.fall == WeatherLook.Fall.SNOW


func _auroring() -> bool:
	return _look != null and _look.fall == WeatherLook.Fall.AURORA


# Whether the look draws a part: one of WeatherLook's part lists, the same the Weather page's rows read.
func _draws(part: Array) -> bool:
	return _look != null and part.has(_look.fall)


# Motes that are not an aurora's: an ashfall's embers. An aurora's are AuroraLights'.
func _embering() -> bool:
	return _draws(WeatherLook.MOTES) and not _auroring()


# The strikes: a look that draws the STORM part with its lightning on. A look whose fall moved off it
# keeps its lightning flag but has no row left to turn it off, so the part list gates it (#1373).
func _storming() -> bool:
	return _draws(WeatherLook.STORM) and _look.lightning


func _switch(kind: Weather.Kind, look: WeatherLook) -> void:
	_kind = kind
	_look = look
	_fall = look.fall if look != null else -1
	var rain := _raining()
	_rain.emitting = rain
	_rain.visible = rain
	_splash.emitting = rain and look.splashes
	_splash.visible = rain and look.splashes
	_wet.visible = rain
	_puddles.visible = rain and look.puddles
	var flakes := _draws(WeatherLook.FLAKES)
	_snow.emitting = flakes
	_snow.visible = flakes
	_snow_cover.visible = _draws(WeatherLook.COVER)
	var caps := _draws(WeatherLook.CAPS)
	_caps.visible = caps and look.caps_props
	if snow_on_props.is_valid():
		snow_on_props.call(caps and look.caps_props, look.snow_color if caps else Color.WHITE, caps)
	_drift.emitting = _draws(WeatherLook.DRIFT) and look.drift_rate > 0.0
	_drift.visible = _drift.emitting
	var haze := _draws(WeatherLook.HAZE)
	_fog_pass.visible = haze
	_fog_cards.emitting = haze
	_fog_cards.visible = haze
	_grit.emitting = _draws(WeatherLook.GRIT) and look.grit_rate > 0.0
	_grit.visible = _grit.emitting
	var embers := _embering() and look.mote_rate > 0.0
	_embers.system.emitting = embers
	_embers.system.visible = embers
	# A held system keeps its amount across a switch, so it is restarted: the new weather starts already
	# falling rather than the old one's flakes taking the new look in mid-air (#1304).
	for system: GPUParticles3D in [_rain, _splash, _snow, _drift]:
		if system.emitting:
			system.restart()
	_fog_key = 0
	_drift_texels = -1
	_grit_texels = -1
	_snow_key = 0
	_snow_roughness = -1.0
	_mask_versions = []
	_ground_key = 0
	_streak_texels = -1
	_wet_roughness = -1.0
	_puddle_roughness = -1.0
	_next_strike = -1.0
	_strike_at = -INF
	_level = 0.0
	_side.visible = false
	_bolts.clear()
	_glow(0.0)


# ---- Where drops land --------------------------------------------------------------------------

# Two prices (#1562, the #893 rule): the board, its heights or its basins moving REBUILDS the mask;
# the tear-out moving only re-PLACES its own cells, every frame of a flight, in the kept image.
func _sync_mask() -> void:
	if grid == null:
		return
	var rect := grid.get_used_rect()
	var versions := [rect, grid.dirty.version, heights.dirty.version if heights != null else 0,
			BoardSpace.basin_version]
	if versions != _mask_versions:
		_build_mask(rect, versions)
	elif [BoardSpace.staging_version, BoardSpace.flight_elapsed()] != _placed_key:
		_place_staged()


func _build_mask(rect: Rect2i, versions: Array) -> void:
	_mask_versions = versions
	_rect = rect
	_mask_image = WeatherMask.build(grid, heights, rect, BoardSpace.drawn_offset)
	_placed.clear()
	for cell in BoardSpace.staged_cells():
		_placed[cell] = true
	_placed_key = [BoardSpace.staging_version, BoardSpace.flight_elapsed()]
	_rest_span = WeatherMask.gather(_mask_image, rect, _placed)
	_span = _staged_span()
	var texture := ImageTexture.create_from_image(_mask_image)
	_mask = texture
	var masked: Array[ShaderMaterial] = [_rain_process, _splash_process, _snow_process, _drift_process,
			_fog_process, _fog_pass_material, _grit_process, _embers.process]
	masked.append_array(_aurora.masked())
	for material: ShaderMaterial in masked:
		material.set_shader_parameter("mask", texture)
		material.set_shader_parameter("mask_origin", Vector2(rect.position))
		material.set_shader_parameter("cell_size", BoardSpace.CELL_SIZE)


# Re-write the staged cells where they are drawn now, and the ones that just left the stage where
# they are home, into the same texture: every reader keeps its binding. The rest of the board's span
# is re-gathered only when the staged SET changes -- a tear-out and its put-back, never a frame.
func _place_staged() -> void:
	_placed_key = [BoardSpace.staging_version, BoardSpace.flight_elapsed()]
	var now: Dictionary[Vector2i, bool] = {}
	for cell in BoardSpace.staged_cells():
		now[cell] = true
	var moved := now.size() != _placed.size()
	for cell: Vector2i in _placed:
		if not now.has(cell):
			moved = true
			WeatherMask.write(_mask_image, grid, heights, _rect, BoardSpace.drawn_offset, cell)
	for cell: Vector2i in now:
		WeatherMask.write(_mask_image, grid, heights, _rect, BoardSpace.drawn_offset, cell)
	_placed = now
	if moved:
		_rest_span = WeatherMask.gather(_mask_image, _rect, _placed)
	_span = _staged_span()
	_mask.update(_mask_image)


func _staged_span() -> Vector2:
	var span := _rest_span
	for cell: Vector2i in _placed:
		span = WeatherMask.fold(_mask_image, _rect, cell, span)
	return WeatherMask.settled(span)


# The board's surface mask and its first cell, as every weather shader reads it -- the ONE build of it,
# which the wind's specks (#1286) read through here. Each read brings it up to date first, which is
# what builds it under a clear sky, where nothing else reads it (#1562). Null with no board.
func mask() -> ImageTexture:
	_sync_mask()
	return _mask


func mask_origin() -> Vector2:
	_sync_mask()
	return Vector2(_rect.position)


# The weather being drawn, as the board names it: the wind's specks (#1286) blow under a clear sky only.
func kind() -> Weather.Kind:
	return _kind


# The board's rect, in cells, as the mask is built over it.
func board_rect() -> Rect2i:
	_sync_mask()
	return _rect


# The board's wind (#1286), world units a second on x / z: still air with no source.
func board_wind() -> Vector2:
	return _wind()


# The two ground decals, rebuilt when the board or the look they paint changes. A decal's texture is
# REASSIGNED, never update()d: the renderer's decal atlas copies it once, on assignment (#358).
func _sync_ground() -> void:
	var key := hash([_mask_versions.slice(0, 3), _look.wet_tint, _look.puddles, _look.puddle_coverage,
			_look.puddle_color])
	if key == _ground_key:
		return
	_ground_key = key
	_fit(_wet)
	_fit(_puddles)
	_wet.texture_albedo = ImageTexture.create_from_image(WetGround.paint_wet(grid, _rect, _look.wet_tint))
	_puddles.visible = _look.puddles
	if _look.puddles:
		_puddles.texture_albedo = ImageTexture.create_from_image(
				WetGround.paint_puddles(grid, heights, _rect, _look.puddle_coverage, _look.puddle_color))


# The snow's own ground decal, on the same rule: rebuilt when the board or the cover it paints changes.
# Its relief rides the same decal as a normal map, and none at all at relief 0.
func _sync_snow_ground() -> void:
	if grid == null:
		return
	var key := hash([_mask_versions.slice(0, 3), _look.snow_cover, _look.slope_cover, _look.snow_frost,
			_look.snow_flecks, _look.snow_color, _look.snow_relief, _look.relief_softness, _look.snow_bumps,
			_look.bump_size])
	if key == _snow_key:
		return
	if _snow_key != 0:
		if key != _snow_wanted:
			_snow_wanted = key
			_snow_wanted_at = _clock
		if _clock - _snow_wanted_at < COVER_SETTLE:
			return
	_snow_key = key
	_fit(_snow_cover)
	_fit(_caps)
	var cover := SnowGround.paint_cover(grid, heights, _rect, _look.snow_cover, _look.slope_cover,
			_look.snow_frost, _look.snow_flecks, _look.snow_color)
	_snow_cover.texture_albedo = ImageTexture.create_from_image(cover)
	_snow_cover.texture_normal = null
	if _look.snow_relief > 0.0:
		_snow_cover.texture_normal = ImageTexture.create_from_image(SnowGround.relief(cover,
				_rect.position * SnowGround.PX, _look.snow_relief, _look.relief_softness, _look.snow_bumps,
				_look.bump_size))


# Where fog may stand (#1285): FogGround's field, repainted when the board or the three values it
# paints change. One texel a cell, so it is cheap enough to follow a slider live.
func _sync_fog() -> void:
	if grid == null:
		return
	var key := hash([_mask_versions.slice(0, 3), BoardSpace.basin_version, _look.pool_share, _look.pool_depth,
			_look.edge_fade, _look.water_haze])
	if key == _fog_key:
		return
	_fog_key = key
	var texture := ImageTexture.create_from_image(FogGround.field(grid, heights, _rect, _look.pool_share,
			_look.pool_depth, _look.edge_fade, _look.water_haze))
	for material: ShaderMaterial in [_fog_process, _fog_pass_material]:
		material.set_shader_parameter("fog_field", texture)


# A ground decal spans the board's rect, from well under the board to well over the tear-out's stage.
func _fit(decal: Decal) -> void:
	var size := Vector3(_rect.size.x * BoardSpace.CELL_SIZE, DECAL_BELOW + DECAL_ABOVE + BoardSpace.lift_offset().y,
			_rect.size.y * BoardSpace.CELL_SIZE)
	decal.size = size
	decal.position = Vector3(_rect.position.x * BoardSpace.CELL_SIZE + size.x * 0.5,
			-DECAL_BELOW + size.y * 0.5, _rect.position.y * BoardSpace.CELL_SIZE + size.z * 0.5)


# ---- The birth box -----------------------------------------------------------------------------

# Fit the birth box to what the camera can see, every frame: the four frustum corners on the plane
# the camera looks at, plus the camera's own column, grown by how far the wind carries a particle on
# its way down and by `wander` either way. The floor is below where the LOWEST frame edge leaves the
# farthest particle's fall, so one over the void leaves the screen before it dies. Empty with no camera.
# Keys: lo, hi (Vector2, x/z), top, floor_y, fall (seconds from top to floor), area. Public because the
# wind's specks (#1286) are born in the same box.
#
# A finite `ceiling` (#1305) births no higher than that far above the ground the camera looks at, and the
# fall (the life and the wind's pad) runs only down to that ground: zoomed out, a flake born above the
# camera spent most of the budget where nobody sees it. Anything still falling past it fades instead.
func view_box(speed: float, wind: Vector2, wander: float, ceiling := INF) -> Dictionary:
	if camera == null or not camera.is_inside_tree():
		return {}
	var eye := camera.global_position
	var aim := _aim()
	var rise := maxf(eye.y - aim.y, 2.0)
	var view := camera.get_viewport().get_visible_rect().size
	var lo := Vector2(eye.x, eye.z)
	var hi := lo
	var far := 0.0
	var slope := INF
	for corner: Vector2 in [Vector2.ZERO, Vector2(view.x, 0.0), Vector2(0.0, view.y), view]:
		var ray := camera.project_ray_normal(corner)
		var reach := rise * 6.0 if ray.y > -0.05 else (aim.y - eye.y) / ray.y
		var at := eye + ray * minf(reach, rise * 6.0)
		lo = lo.min(Vector2(at.x, at.z))
		hi = hi.max(Vector2(at.x, at.z))
		far = maxf(far, Vector2(at.x - eye.x, at.z - eye.z).length())
		if corner.y > 0.0:
			var flat := Vector2(ray.x, ray.z).length()
			if ray.y < 0.0 and flat > 0.0001:
				slope = minf(slope, -ray.y / flat)
	var top := eye.y + SPAWN_ABOVE
	var floor_y := aim.y - rise * 4.0 if slope == INF else eye.y - far * slope - 1.0
	var fall := (top - floor_y) / maxf(speed, 0.5)
	if ceiling < INF:
		top = minf(top, aim.y + ceiling)
		fall = minf(fall, maxf(top - aim.y, 0.5) / maxf(speed, 0.5))
	var drift := wind * fall
	var pad := Vector2.ONE * (1.0 + maxf(wander, 0.0))
	lo = lo.min(lo - drift) - pad
	hi = hi.max(hi - drift) + pad
	return {"lo": lo, "hi": hi, "top": top, "floor_y": floor_y, "fall": fall,
			"area": (hi.x - lo.x) * (hi.y - lo.y)}


func _place_rain() -> void:
	var speed := maxf(_look.fall_speed, 0.5)
	var wind := _wind()
	var box := view_box(speed, wind, 0.0)
	if box.is_empty():
		return
	var lo: Vector2 = box["lo"]
	var hi: Vector2 = box["hi"]
	var top: float = box["top"]
	var area: float = box["area"]
	_rain_process.set_shader_parameter("box_min", Vector3(lo.x, top - 0.5, lo.y))
	_rain_process.set_shader_parameter("box_max", Vector3(hi.x, top, hi.y))
	_rain_process.set_shader_parameter("floor_y", box["floor_y"])
	_rain_process.set_shader_parameter("velocity", Vector3(wind.x, -speed, wind.y))
	hold_emitter(_rain, _rain_process, _look.density * area, float(box["fall"]) + 0.25, MAX_DROPS)
	_splash_process.set_shader_parameter("box_min", Vector3(lo.x, 0.0, lo.y))
	_splash_process.set_shader_parameter("box_max", Vector3(hi.x, 0.0, hi.y))
	_splash_process.set_shader_parameter("floor_y", box["floor_y"])
	if _look.splashes:
		hold_emitter(_splash, _splash_process, _look.splash_rate * area, maxf(_look.splash_life, 0.02), MAX_SPLASHES)


# Flakes fall slowly and wander, so they get a longer life than their fall -- an eddy can hold one up --
# and the settle on top. The box is padded by an eddy's width either way.
func _place_snow() -> void:
	var speed := maxf(_look.fall_speed, 0.5)
	var wind := _wind() * _look.flake_wind
	var box := view_box(speed, wind, _look.swirl_scale + _look.flake_sway, maxf(_look.flake_ceiling, 0.5))
	if box.is_empty():
		return
	var lo: Vector2 = box["lo"]
	var hi: Vector2 = box["hi"]
	var top: float = box["top"]
	_snow_process.set_shader_parameter("box_min", Vector3(lo.x, top - 0.5, lo.y))
	_snow_process.set_shader_parameter("box_max", Vector3(hi.x, top, hi.y))
	_snow_process.set_shader_parameter("floor_y", box["floor_y"])
	_snow_process.set_shader_parameter("velocity", Vector3(wind.x, -speed, wind.y))
	_snow_process.set_shader_parameter("sway", _look.flake_sway)
	_snow_process.set_shader_parameter("swirl", _look.flake_swirl)
	_snow_process.set_shader_parameter("swirl_scale", _look.swirl_scale)
	_snow_process.set_shader_parameter("settle", _look.flake_settle)
	_snow_process.set_shader_parameter("big", _look.big_flakes)
	_snow_process.set_shader_parameter("lift", 1.5 / UnitSprite3D.texels_per_unit)
	var life := float(box["fall"]) * 1.3 + maxf(_look.flake_settle, 0.0) + 0.25
	hold_emitter(_snow, _snow_process, _look.density * float(box["area"]), life, MAX_FLAKES)
	_place_drift(lo, hi, box["floor_y"], _wind())


# The ground drift streams along the wind, born on the ground over the same box at its own rate. On a
# calm board there is nothing for it to stream along, so it stops (#1286).
func _place_drift(lo: Vector2, hi: Vector2, floor_y: float, wind: Vector2) -> void:
	var on := _draws(WeatherLook.DRIFT) and _look.drift_rate > 0.0 and wind.length() > 0.001
	_drift.emitting = on
	_drift.visible = on
	if not on:
		return
	var along := wind.normalized()
	_drift_process.set_shader_parameter("box_min", Vector3(lo.x, 0.0, lo.y))
	_drift_process.set_shader_parameter("box_max", Vector3(hi.x, 0.0, hi.y))
	_drift_process.set_shader_parameter("floor_y", floor_y)
	_drift_process.set_shader_parameter("velocity", Vector3(along.x, 0.0, along.y) * _look.drift_speed)
	_drift_process.set_shader_parameter("hover", 1.0 / UnitSprite3D.texels_per_unit)
	hold_emitter(_drift, _drift_process, _look.drift_rate * (hi.x - lo.x) * (hi.y - lo.y), maxf(_look.drift_life, 0.05),
			MAX_DRIFT)


# The fog's cards are born over the whole BOARD and drift with the wind; the fog's noise drifts with
# them, on this node's scaled clock, so a hitstop holds the fog with the world. Never over the view, as
# rain is: setting a system's amount restarts it, and an amount sized off the camera re-dealt every card
# on every zoom -- big slow wisps jumping to new shapes (dev report). Fog only stands on the board, so
# the board is its box, and the count moves only when the board or a card dial does.
func _place_fog(delta: float) -> void:
	var wind := _wind() * _look.fog_speed
	_fog_drift += wind * delta
	if not _rect.has_area():
		return
	var lo := Vector2(_rect.position) * BoardSpace.CELL_SIZE
	var hi := Vector2(_rect.end) * BoardSpace.CELL_SIZE
	var life := maxf(_look.card_life, 0.5)
	_fog_process.set_shader_parameter("box_min", Vector3(lo.x, 0.0, lo.y))
	_fog_process.set_shader_parameter("box_max", Vector3(hi.x, 0.0, hi.y))
	_fog_process.set_shader_parameter("velocity", Vector3(wind.x, 0.0, wind.y))
	_fog_process.set_shader_parameter("lift", _look.card_lift)
	_fog_process.set_shader_parameter("sink", _look.card_sink)
	_fog_process.set_shader_parameter("dissolve", _look.card_dissolve)
	size_emitter(_fog_cards, _fog_process, _look.card_amount * (hi.x - lo.x) * (hi.y - lo.y) / life, life, MAX_FOG_CARDS)


# A sandstorm's grit flies along the wind at a share of it, born over the whole BOARD -- sand flies only
# over the board, and a count sized off the view would re-deal it on every zoom (#1301's rule). A calm
# board has nothing for it to fly along, so it stops and the specks swirl alone.
func _place_grit() -> void:
	var wind := _wind() * _look.grit_share
	var on := _look.grit_rate > 0.0 and wind.length() > 0.001 and _rect.has_area()
	_grit.emitting = on
	_grit.visible = on
	if not on:
		return
	var lo := Vector2(_rect.position) * BoardSpace.CELL_SIZE
	var hi := Vector2(_rect.end) * BoardSpace.CELL_SIZE
	_grit_process.set_shader_parameter("box_min", Vector3(lo.x, 0.0, lo.y))
	_grit_process.set_shader_parameter("box_max", Vector3(hi.x, 0.0, hi.y))
	_grit_process.set_shader_parameter("velocity", Vector3(wind.x, 0.0, wind.y))
	_grit_process.set_shader_parameter("hover", 1.0 / UnitSprite3D.texels_per_unit)
	_grit_process.set_shader_parameter("rise", maxf(_look.grit_height, 0.0))
	size_emitter(_grit, _grit_process, _look.grit_rate * (hi.x - lo.x) * (hi.y - lo.y), maxf(_look.grit_life, 0.05),
			MAX_GRIT)


# A card's world size: a wisp at the ground art's pixel size, times the look's card size.
func _card_size() -> Vector2:
	return Vector2(WeatherArt.WISP_SIZE) / BoardOverlays.ART_PIXELS_PER_CELL * maxf(_look.card_size, 0.01)


# The fog's colour: its own, taken toward the sky's horizon by the look's sky tint. The sky is read and
# never written, so a night or dusk look darkens or warms the fog without the two fighting.
static func fog_tint(look: WeatherLook, horizon: Color) -> Color:
	var color := look.fog_color.lerp(horizon, clampf(look.sky_tint, 0.0, 1.0))
	return Color(color.r, color.g, color.b, 1.0)


# A system born over the BOARD: births per second -> an amount and a lifetime, with slack. Setting the
# amount restarts the system, so it moves only when the wanted value strays far (a board or a dial, never
# the camera), and `keep` trims the births in between so the density on screen is the authored one.
# PURE in its arithmetic -- see amount_for -- so a case can pin it with no renderer.
static func size_emitter(system: GPUParticles3D, material: ShaderMaterial, per_second: float, life: float,
		cap: int) -> void:
	var wanted := amount_for(per_second, life)
	var stale := system.lifetime < life or wanted > system.amount \
			or float(wanted) < float(system.amount) * (1.0 - AMOUNT_SLACK)
	if stale and wanted > 0:
		system.lifetime = life * LIFE_PAD
		system.amount = mini(int(ceil(float(wanted) * 1.2)), cap)
		system.preprocess = system.lifetime
	material.set_shader_parameter("keep", keep_for(per_second, system.lifetime, system.amount))


# A system born in the CAMERA's box is held at its cap and never re-sized (#1304): a restart replays its
# whole lifetime in one frame, and a zoom re-sized 200k flakes living a minute -- frames of up to 1.4 s
# (measured). Only the lifetime follows the view, which restarts nothing (measured), and `keep` trims
# births to the authored density; past the cap the density thins. The one restart, here or a weather
# switch's, replays a lifetime so the sky starts full.
static func hold_emitter(system: GPUParticles3D, material: ShaderMaterial, per_second: float, life: float,
		cap: int) -> void:
	if system.amount != cap:
		system.amount = cap
	var lifetime := maxf(life, 0.01) * LIFE_PAD
	if not is_equal_approx(system.lifetime, lifetime):
		system.lifetime = lifetime
		system.preprocess = lifetime
	material.set_shader_parameter("keep", keep_for(per_second, system.lifetime, system.amount))


# How many particles a system needs to carry `per_second` births that each live `life` seconds.
static func amount_for(per_second: float, life: float) -> int:
	return maxi(int(ceil(maxf(per_second, 0.0) * maxf(life, 0.0))), 1)


# The share of a system's births to keep so it carries `per_second`: it births amount/lifetime a second.
static func keep_for(per_second: float, lifetime: float, amount: int) -> float:
	if amount <= 0 or lifetime <= 0.0:
		return 0.0
	return clampf(per_second * lifetime / float(amount), 0.0, 1.0)


# ---- The look, every frame (so the Weather page's sliders show at once) ---------------------------

func _style() -> void:
	var texel := 1.0 / UnitSprite3D.texels_per_unit
	if _look.streak_texels != _streak_texels:
		_streak_texels = _look.streak_texels
		_rain_draw.set_shader_parameter("streak", ImageTexture.create_from_image(
				WeatherArt.streak(_streak_texels, Color.WHITE)))
	_rain_draw.set_shader_parameter("size", Vector2(texel, texel * float(_streak_texels)))
	_rain_draw.set_shader_parameter("tint", _look.drop_color)
	if not _strip_built:
		_strip_built = true
		_splash_draw.set_shader_parameter("strip", ImageTexture.create_from_image(
				WeatherArt.splash_strip(Color.WHITE)))
	_splash_draw.set_shader_parameter("tint", _look.splash_color)
	var ring := (_splash.draw_pass_1 as QuadMesh)
	ring.size = Vector2.ONE * texel * float(WeatherArt.SPLASH_SIDE)
	_splash.emitting = _look.splashes
	_splash.visible = _look.splashes
	_wet.albedo_mix = _look.wet_darkness
	_puddles.albedo_mix = 1.0
	# Assigned only when it moves: a decal texture assignment re-copies it into the atlas.
	if not is_equal_approx(_look.wet_roughness, _wet_roughness):
		_wet_roughness = _look.wet_roughness
		_wet.texture_orm = _orm(_wet_roughness)
	if not is_equal_approx(_look.puddle_roughness, _puddle_roughness):
		_puddle_roughness = _look.puddle_roughness
		_puddles.texture_orm = _orm(_puddle_roughness)


# The flakes, the drift, the cover and the caps, each where its part is drawn.
func _style_snow() -> void:
	if _draws(WeatherLook.FLAKES):
		if not _flakes_built:
			_flakes_built = true
			_snow_draw.set_shader_parameter("flakes", ImageTexture.create_from_image(WeatherArt.flakes(Color.WHITE)))
		_snow_draw.set_shader_parameter("size", float(WeatherArt.FLAKE_SIDE) / UnitSprite3D.texels_per_unit)
		_snow_draw.set_shader_parameter("tint", _look.flake_color)
		_snow_draw.set_shader_parameter("fade_in", _look.flake_fade_in)
		_snow_draw.set_shader_parameter("fade_out", _look.flake_fade_out)
	if _draws(WeatherLook.DRIFT):
		if _look.drift_texels != _drift_texels:
			_drift_texels = _look.drift_texels
			_drift_draw.set_shader_parameter("streak", ImageTexture.create_from_image(
					WeatherArt.streak(_drift_texels, Color.WHITE)))
		var texel := 1.0 / UnitSprite3D.texels_per_unit
		_drift_draw.set_shader_parameter("size", Vector2(texel, texel * float(maxi(_drift_texels, 1))))
		_drift_draw.set_shader_parameter("tint", _look.drift_color)
	if _draws(WeatherLook.COVER):
		_snow_cover.albedo_mix = 1.0
		if not is_equal_approx(_look.snow_roughness, _snow_roughness):
			_snow_roughness = _look.snow_roughness
			_snow_cover.texture_orm = _orm(_snow_roughness)
			_caps.texture_orm = _snow_cover.texture_orm
	var caps := _draws(WeatherLook.CAPS)
	_caps.visible = caps and _look.caps_props
	_caps.modulate = _look.snow_color
	if snow_on_props.is_valid():   # returns at once when nothing moved
		snow_on_props.call(caps and _look.caps_props, _look.snow_color if caps else Color.WHITE, caps)


func _style_grit() -> void:
	if _look.grit_texels != _grit_texels:
		_grit_texels = _look.grit_texels
		_grit_draw.set_shader_parameter("streak", ImageTexture.create_from_image(
				WeatherArt.streak(_grit_texels, Color.WHITE)))
	var texel := 1.0 / UnitSprite3D.texels_per_unit
	_grit_draw.set_shader_parameter("size", Vector2(texel, texel * float(maxi(_grit_texels, 1))))
	_grit_draw.set_shader_parameter("tint", _look.grit_color)


func _style_fog() -> void:
	if not _wisps_built:
		_wisps_built = true
		_fog_draw.set_shader_parameter("wisps", ImageTexture.create_from_image(WeatherArt.fog_wisps()))
		_fog_draw.set_shader_parameter("frames", float(WeatherArt.WISP_FRAMES))
		_fog_process.set_shader_parameter("frames", float(WeatherArt.WISP_FRAMES))
	var color := fog_tint(_look, sky.sky_horizon_color if sky != null else _look.fog_color)
	_fog_draw.set_shader_parameter("tint", Color(color.r, color.g, color.b, _look.card_opacity))
	_fog_draw.set_shader_parameter("size", _card_size())
	_fog_pass_material.set_shader_parameter("tint", color)
	_fog_pass_material.set_shader_parameter("strength", _look.fog_strength)
	_fog_pass_material.set_shader_parameter("pixel_steps", 1.0 if _look.pixel_steps else 0.0)
	_fog_pass_material.set_shader_parameter("art_pixels", BoardOverlays.ART_PIXELS_PER_CELL)
	var reach := maxf(maxf(_look.layer_depth, _look.pool_depth + 0.2), _look.bank_height)
	_fog_pass_material.set_shader_parameter("slab_low", _span.x - 0.2)
	_fog_pass_material.set_shader_parameter("slab_high", _span.y + reach + 0.3)
	for material: ShaderMaterial in [_fog_pass_material, _fog_process]:
		material.set_shader_parameter("fog_noise", WeatherArt.fog_noise())
		material.set_shader_parameter("layer_amount", _look.layer_amount)
		material.set_shader_parameter("layer_depth", maxf(_look.layer_depth, 0.01))
		material.set_shader_parameter("pool_amount", _look.pool_amount)
		material.set_shader_parameter("bank_amount", _look.bank_amount)
		material.set_shader_parameter("bank_height", maxf(_look.bank_height, 0.01))
		material.set_shader_parameter("bank_size", maxf(_look.bank_size, 0.5))
		material.set_shader_parameter("breakup", _look.fog_breakup)
		material.set_shader_parameter("fog_drift", _fog_drift)


# A one-texel ORM: occlusion 1, the roughness, no metal. It is masked in by the albedo's alpha, so one
# value covers the whole decal.
var _orm_cache := {}
func _orm(roughness: float) -> ImageTexture:
	var key := snappedf(roughness, 0.001)
	if not _orm_cache.has(key):
		var image := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		image.set_pixel(0, 0, Color(1.0, key, 0.0, 1.0))
		_orm_cache[key] = ImageTexture.create_from_image(image)
	return _orm_cache[key]


# ---- The storm ---------------------------------------------------------------------------------

# Where the camera is looking, or the origin with no source.
func _aim() -> Vector3:
	return aim_source.call() if aim_source.is_valid() else Vector3.ZERO


func _storm() -> void:
	if not _storming():
		if _level > 0.0 or _side.visible:
			_level = 0.0
			_side.visible = false
			_glow(0.0)
		return
	if _next_strike < 0.0:
		_next_strike = _clock + _wait(_strikes)
	if _clock >= _next_strike:
		_strike()
	var safe: bool = PlayerSettings.is_on(PlayerSettings.Setting.PHOTOSENSITIVITY)
	_level = strike_level(_clock - _strike_at, safe)
	_side.visible = _level > 0.001
	_side.light_energy = _level * _look.side_light_energy * (0.5 if safe else 1.0)
	_side.light_color = _look.side_light_color
	_glow(_level)


# Seconds until strike number `count`: seeded by the strike's own number (an OCCURRENCE seed), so a
# storm is reproducible and never re-rolled by a frame.
func _wait(count: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([count, "storm-wait"])
	var shortest := maxf(_look.strike_every_min, 0.1)
	return rng.randf_range(shortest, maxf(_look.strike_every_max, shortest))


func _strike() -> void:
	_strikes += 1
	_strike_at = _clock
	_next_strike = _clock + _wait(_strikes)
	# Measured from where the camera looks, so a bolt over the tear-out's stage falls past the stage
	# rather than from under it -- asked here, never left over from a fall's birth box (an aurora has none).
	var aim_y := _aim().y
	var plan := StormBolts.plan_strike(_rect, _strikes, _look.bolt_distance, _look.bolt_height, aim_y,
			aim_y - BOLT_BELOW)
	_bearing = plan["bearing"]
	_bolts.strike(plan["path"], _rect, _strikes, _look.bolt_life, _look.bolt_width_scale, _look.bolt_element)
	# The strike's own light comes in from its side, low, toward the board's centre.
	var tilt := deg_to_rad(clampf(_look.side_light_elevation, 1.0, 85.0))
	var travel := -_bearing * cos(tilt) + Vector3.DOWN * sin(tilt)
	_side.basis = Basis.looking_at(travel, Vector3.UP)


# The strike's brightness `age` seconds after it, 0..1: a hard flash and a second, smaller one (a
# lightning stroke's re-strike), or under #217's setting one soft swell with no flicker.
static func strike_level(age: float, safe: bool) -> float:
	if age < 0.0 or age > 0.8:
		return 0.0
	if safe:
		return 0.5 * sin(clampf(age / 0.6, 0.0, 1.0) * PI)
	var first := exp(-age / 0.06)
	var second := 0.75 * exp(-(age - 0.14) / 0.08) if age >= 0.14 else 0.0
	return clampf(maxf(first, second), 0.0, 1.0)


# The sky's own brightness at a strike. ProceduralSkyMaterial.energy_multiplier is a property no Look
# knob names (tests/presentation/test_weather_mirror.gd keeps it that way), so a preset can never
# fight this; when #278's stack exists the glow becomes one of its interrupts. Written only on change.
func _glow(level: float) -> void:
	if sky == null:
		return
	if _sky_base < 0.0:
		_sky_base = sky.energy_multiplier
	var cloud := _look.cloud_glow if _look != null else 0.0
	var energy := _sky_base * (1.0 + cloud * level)
	if not is_equal_approx(sky.energy_multiplier, energy):
		sky.energy_multiplier = energy


# ---- Construction ------------------------------------------------------------------------------
# Static, so every weather-shaped emitter is built one way: the wind's (#1286) and the aurora's (#1298) too.

static func process_material(path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(path) as Shader
	return material


static func draw_material(path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(path) as Shader
	material.render_priority = BoardOverlays.EFFECT_RENDER_PRIORITY
	return material


# A particle system under the parent, idle and hidden until its owner starts it.
static func particles(parent: Node, process: ShaderMaterial, draw: ShaderMaterial,
		facing: PlaneMesh.Orientation) -> GPUParticles3D:
	var system := GPUParticles3D.new()
	system.process_material = process
	system.local_coords = false
	system.amount = 1
	system.lifetime = 1.0
	system.emitting = false
	system.visible = false
	system.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	system.layers = BoardOverlays.WORLD_RENDER_LAYER   # the wet decal must never paint a drop
	var quad := QuadMesh.new()
	quad.orientation = facing
	quad.material = draw
	system.draw_pass_1 = quad
	parent.add_child(system)
	return system


func _decal() -> Decal:
	var decal := Decal.new()
	decal.cull_mask = BoardOverlays.GROUND_RENDER_LAYER
	decal.upper_fade = 0.0
	decal.lower_fade = 0.0
	decal.normal_fade = WALL_FADE   # a cliff's side stays dry rather than wearing a smear of the top
	decal.visible = false
	add_child(decal)
	return decal
