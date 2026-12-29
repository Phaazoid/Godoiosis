extends Sprite3D
class_name UnitSprite3D

# The 3D presentation stack's unit visual (#210 / #176 stage 2): one Sprite3D driven
# by a UnitData's sprite triple (map / move / downed), standing on BoardSpace cells,
# walking per-cell tweens that mirror MovementComponent's pattern (authoritative
# `cell`, teleport vs walk verbs, a finished signal). The HD-2D sprite settings live
# in _init as their ONE home — scenes stop authoring them per-node.
#
# Facing seam v1 (#176 seam 3): _facing_flip_for judges each step against the LIVE
# camera's right vector and mirrors the sprite when travelling screen-left. When
# multi-facing art exists this function becomes frame_for(unit_facing, camera_yaw);
# ART_FACES_SCREEN_RIGHT is the one const to invert if the art reads the other way.
#
# Since #358 it also WEARS a unit's element states, and since #965 the Wounded condition: show_status is the one door, and the material it
# swaps in is StatusArt + unit_status.gdshaderinc. Every sprite UnitMirror pushes to wears that material,
# state or none, for the light that keeps it readable in the dark (#1758, show_light). texel_to_world
# is where on the art the world half's effects leave the body from (StatusWorld).
#
# `material_overlay` is a second slot with TWO tenants, the outline every unit wears (#1758,
# show_outline) and a Crisis's veins (#1094), and one writer, _sync_overlay.

signal walk_finished

# A FACT ABOUT THE ART PACK, not a tuning value: re-check it whenever the MapSprites are replaced
# (#986). true since #937 swapped the Fire Emblem rips for Zerie's pack, which draws its characters
# facing screen-RIGHT where the old set faced LEFT. The const outlived its subject by two days and
# every unit walked backwards, which is the same "moonwalking" the dev's 2026-08-12 feel-check named
# when this read the other way against the other art.
const ART_FACES_SCREEN_RIGHT := true
const FALLBACK_SPRITE := "res://Art/Units/MapSprites/Knight Templar.png"

# Where an authored STILL hangs from, in texture pixels. `Sprite3D` puts the origin at row
# `height / 2 + offset.y` from the texture's TOP, so half the sheet lands it on the bottom row --
# which is where every map sprite's ink ends (MapSpriteInk), i.e. on the feet. Derived from SHEET
# rather than typed, so re-cutting the art at another size cannot leave this behind (#937). A frame
# animation overrides it per frame and _apply_state_texture puts it back (#634).
#
# NOT to be confused with `art_offset` below. This is `Sprite3D.offset`: a Vector2 in TEXTURE PIXELS
# that moves the picture against its own origin. `art_offset` is a Vector3 in WORLD UNITS that moves
# the whole sprite against the board. Same word, two channels, and only one of them is a pivot.
const STILL_PIVOT := Vector2(0, MapSpriteInk.SHEET / 2)

# Matches the 2D game's cadence: 120 px/s over 32 px cells = 3.75 cells per second.
@export var move_speed := 3.75

# Where a cell's stand-point is. Defaults to the flat convention; a board-aware
# owner injects its own (the walk demo lowers ramp cells to the slope midpoint,
# dev feel-check 2026-08-12: units floated over slopes). Passing beats looking up:
# the component never reads a GridMap.
var stand_at: Callable = BoardSpace.standing_point

var cell := BoardSpace.NO_CELL
var display_name := "Unit"
# The last direction this sprite travelled. Facing is camera-relative, so a sprite that
# has stopped still needs its step remembered — otherwise an ORBIT leaves it facing the
# way it faced under the old camera angle (#176 stage 4d).
var last_step := Vector3.ZERO
# The effect displacement riding on top of this sprite's board point (#321): position is
# always `board point + art_offset`, one writer. Declared here rather than folded into
# position because the mirror's step, facing and cell derivations all read the board point
# alone — a lunge is art moving, not a unit moving.
var art_offset := Vector3.ZERO

# Texels per world unit — #176's "one pixel density, everywhere" convention, as a number
# rather than a comment. STATIC, not @export: pixel_size is a Sprite3D property and cannot be
# shadowed by one, and every sprite must move together anyway (knockback ghosts included) or
# the density stops being one. battle3d.gd owns the inspector-facing knob that writes it.
#
# It became a dial at #250, when the ground started wearing the real 16px tile art: at 32 the
# ground's pixels are twice the size of a unit's. Which reads better is an eye call, not a guess.
#
# #937 did NOT move it, and that is worth saying because the sheet doubled to 64. What decides a
# unit's apparent size is its INK, not its canvas, and the ink barely moved -- the Fire Emblem art
# drew 19 rows and the Zerie art draws 20, the rest of the bigger cell being the lunge room its
# attack frames need. So a value tuned against the old art is still tuned against the new one; what
# changed is only that the transparent quad around the character is now two cells tall instead of
# one, which nothing reads (art_top_height measures opaque rows).
static var texels_per_unit := 32.0


# How far above its feet the MIDDLE of a body stands, in world units (#1070): half the ink every map
# sprite shares (MapSpriteInk.INK_RECT, the median across the cast) at the one density above. It is
# what a squad tether hangs at (dev: "connect the middle of the sprites"), derived rather than tuned
# so it follows texels_per_unit if that dial ever moves. ThreatLines2D.MARK_HEIGHT was measured to
# the same number and stays a knob of its own: a reach mark may hang elsewhere for a look, and a line
# that joins two bodies may not.
static func body_middle() -> float:
	return float(MapSpriteInk.INK_RECT.size.y) * 0.5 / texels_per_unit

var _map_texture: Texture2D
var _move_texture: Texture2D
var _downed_texture: Texture2D
var _walk_path: Array[Vector3i] = []
var _walking := false
var _downed := false
var _in_ice := false   # #1506: set_in_ice
# Which authored still to show, as against `_walking` -- which means "my own tween is running" and
# is what is_walking() reports. #215's mirror drives the visual from outside without a tween, so one
# flag cannot answer both.
var _walk_art := false
# Set while a frame animation BORROWS `texture` (#629). CameraRig3D's `_view_borrowed` shape: the
# gate, not the assignment, is what makes a borrow safe -- without it the walk swap and the swing
# would fight over one property every frame.
var _animator := SpriteAnimator.new()
# Where the playing set says its character stands inside a card, in card-local texels (#634).
# Vector2(-1, -1) = the set does not say, and the still pivot is used unchanged.
var _animation_ground := Vector2(-1, -1)
# The unit material (#358, #1758), built the first time this sprite needs it and kept. Worn as
# material_override from the first show_light on; a sprite nobody pushes to wears it only while a state,
# a tint brighter than its art (#1251) or snow does, and the engine's own sprite material otherwise.
var _status_material: ShaderMaterial
var _status_bound: Texture2D   # which texture the material draws
var _status_mapped: Texture2D  # ...and which one its effect map is of, bound only once a state needs it
var _states_worn := false      # whether the material was last told of any state
# What show_status was last handed, so either door can re-decide the material on its own.
var _wet := 0.0
var _chill := 0.0
var _icicles := 0.0
var _wounded := 0.0   # #965
# The light this sprite is kept at (#1758): what it fills up to, and the colour a weather's greying is
# answered with. `_lit` is whether anybody pushes it at all.
var _lit := false
var _fill := 0.0
var _colour_back := 1.0
# The outline every unit wears (#1758): how strong it is now, 0 = none.
var _outline := 0.0
var _outline_band := StatusLook.NO_BAND
var _outline_material: ShaderMaterial
var _outline_bound: Texture2D   # which texture that material was last given
# Crisis (#1094): how much of it shows, and whose veins.
var _crisis := 0.0
var _veins: CrisisVeins
var _crisis_material: ShaderMaterial
var _vein_picture: ImageTexture   # the one the material was last given
var _clock := 0.0
var _seed := 0.0
# The part of the tint ABOVE 1.0, per channel (#1251). The engine sprite carries its tint as a
# vertex colour, which clamps at 1.0, so a white flash rendered exactly like the resting art.
var _overbright := Vector3.ONE
# The weather's snow on this unit's head and shoulders (#1269), 0..1, and its colour.
var _cap := 0.0
var _cap_color := Color.WHITE

const STATUS_SHADER := preload("res://Classes/presentation/unit_status.gdshader")
const CRISIS_SHADER := preload("res://Classes/presentation/unit_crisis.gdshader")
const OUTLINE_SHADER := preload("res://Classes/presentation/unit_outline.gdshader")
const STATUS_GHOST_SHADER := preload("res://Classes/presentation/unit_status_ghost.gdshader")


func _init() -> void:
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	shaded = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pixel_size = 1.0 / texels_per_unit  # the one-density convention; see the static above
	offset = STILL_PIVOT
	layers = BoardOverlays.UNIT_RENDER_LAYER  # overlay fills never paint sprites (#213 mask contract)
	# Board markup never draws OVER a unit — the mask above stops fills painting onto the
	# sprite, this stops them sorting in front of it. An OPAQUE sprite is actually held there by
	# the prepass depth above; the priority is what carries a TRANSLUCENT one, which writes no
	# depth — see UnitMirror.set_ghosts (#317).
	render_priority = BoardOverlays.UNIT_RENDER_PRIORITY
	# Only a sprite mid-animation needs a frame clock; a board of standing units should cost nothing.
	set_process(false)


# How high this sprite's VISIBLE art reaches above its stand point, in world units (#229). Not the
# texture's top edge: the map sprites carry transparent padding, which is what #279 finally pinned a
# floating lamp on, so "one cell up" is wrong by a different amount for every piece of art. Anything
# hung over a unit's head has to measure instead of assume, or it sits at a different apparent
# height per unit.
#
# Cached per texture — get_image() on an imported texture is real work, and this is asked once per
# frame for whichever unit is hovered.
static var _art_top_cache: Dictionary[String, float] = {}


func art_top_height() -> float:
	if texture == null:
		return 1.0
	var key := texture.resource_path
	if key.is_empty():
		key = str(texture.get_instance_id())
	if not _art_top_cache.has(key):
		_art_top_cache[key] = _measure_art_top(texture, offset.y)
	return _art_top_cache[key] * pixel_size


# Texels from the sprite's ORIGIN to the topmost opaque row. The sprite is centred on `offset`, so
# its top edge sits at offset.y + height/2, and the padding the art carries above its own content
# walks that down.
#
# Where the visible art starts is BoardMirror.opaque_bounds' question, not a new one — it is what
# plants a billboard prop and what sizes a block mesh, and presentation-effects.md calls it one rule
# read by both stacks. Asking it here rather than re-scanning also means one alpha threshold: a
# second scan with its own cutoff would put a unit's head and a prop's base on subtly different
# rules for no reason anyone could later reconstruct.
static func _measure_art_top(art: Texture2D, offset_y: float) -> float:
	var image := art.get_image()
	if image == null:
		return offset_y + float(art.get_height()) * 0.5
	if image.is_compressed():
		image = image.duplicate()
		image.decompress()
	var bounds := BoardMirror.opaque_bounds(image, Rect2i(Vector2i.ZERO, image.get_size()))
	return offset_y + float(image.get_height()) * 0.5 - float(bounds.position.y)


static func for_unit_data(data: UnitData) -> UnitSprite3D:
	var sprite := UnitSprite3D.new()
	sprite.display_name = data.display_name
	sprite._map_texture = data.map_sprite
	sprite._move_texture = data.move_sprite
	sprite._downed_texture = data.downed_sprite
	if sprite._map_texture == null:
		push_warning("UnitSprite3D: '%s' has no map_sprite authored; using the fallback." % data.display_name)
		sprite._map_texture = load(FALLBACK_SPRITE) as Texture2D
	sprite._apply_state_texture()
	sprite.name = data.display_name
	return sprite


# Teleport: spawn/reset placement, no animation (MovementComponent.set_cell's twin).
func place_at(new_cell: Vector3i) -> void:
	cell = new_cell
	position = stand_at.call(new_cell)


# Walk the path one cell-tween at a time; `cell` is assigned as each step BEGINS,
# mirroring MovementComponent's in-flight semantics. Always emits walk_finished.
func walk_path(cells: Array[Vector3i]) -> void:
	if cells.size() <= 1:
		walk_finished.emit()
		return
	_walk_path = cells.duplicate()
	_walk_path.pop_front()
	_walking = true
	_walk_art = true
	_apply_state_texture()
	_step_to_next_cell()


func is_walking() -> bool:
	return _walking


func set_downed(down: bool) -> void:
	_downed = down
	# Going down INTERRUPTS a swing. The borrow gate below would otherwise hold the animation's
	# frame until it ran out, so a unit killed mid-gesture would finish the gesture before falling.
	if down:
		stop_animation()
	_apply_state_texture()


func is_downed() -> bool:
	return _downed


# A downed body the ice holds (#1506) is drawn STANDING, frozen mid-pose inside FrozenInIce's ring.
# Pushed by UnitMirror, the one asker of RulesService.held_by_ice; only swaps on change.
func set_in_ice(in_ice: bool) -> void:
	if in_ice == _in_ice:
		return
	_in_ice = in_ice
	_apply_state_texture()


func is_in_ice() -> bool:
	return _in_ice


# Externally driven walking visual (#215's mirror: the 2D game owns the animation,
# the mirror just reports the state). No-op while downed; only swaps on change.
func set_walking_visual(walking: bool) -> void:
	if _downed:
		return
	_walk_art = walking
	_apply_state_texture()


# --- element states (#358) ---------------------------------------------------------------------


# THE one door to what this sprite shows of a unit's element states and its conditions, Wounded and
# Crisis: fade levels 0..1 and the status clock, pushed every frame by UnitMirror. It READS `texture`
# and never writes it, so _apply_state_texture stays the one writer.
func show_status(wet: float, chill: float, icicles: float, clock: float, seed: float,
		wounded := 0.0, crisis := 0.0, veins: CrisisVeins = null) -> void:
	_wet = wet
	_chill = chill
	_icicles = icicles
	_wounded = wounded
	_clock = clock
	_seed = seed
	_crisis = crisis
	_veins = veins
	_sync_material()
	_sync_overlay()


# THE one door to the line round this sprite (#1758): how strong it is, and where the dark band climbing
# it is now (StatusLook.outline_band), pushed every frame by UnitMirror. A sprite nobody pushes to (a
# demo's, a probe's) wears none.
func show_outline(strength: float, band: float) -> void:
	_outline = strength
	_outline_band = band
	_sync_overlay()


# THE one door to how bright this sprite is kept (#1758): the light its shader fills up to (0 = leave it to
# the board's own) and how far its colour is pushed out ahead of a weather that greys the picture (1 =
# not), both UnitBrightness's. Pushed every frame by UnitMirror, to ghosts too.
func show_light(fill: float, colour_back: float) -> void:
	if _lit and is_equal_approx(fill, _fill) and is_equal_approx(colour_back, _colour_back):
		return
	_lit = true
	_fill = fill
	_colour_back = colour_back
	_sync_material()


# The same light as another sprite, for a copy of it (FrozenInIce's).
func share_light_of(other: UnitSprite3D) -> void:
	show_light(other._fill, other._colour_back)


# THE one door to the snow settled on this sprite (#1269): a weather look rather than a state, pushed
# by UnitMirror off the board's snow. It shares the status material, so a capped unit wears it.
func show_cap(level: float, color: Color) -> void:
	if is_equal_approx(level, _cap) and color == _cap_color:
		return
	_cap = level
	_cap_color = color
	_sync_material()
	_sync_overlay()   # the outline gives way to the snow


func cap_level() -> float:
	return _cap


# THE one door to this sprite's tint (#1251): what 2D's modulate is, brighter-than-white included.
# The vertex colour takes the part it can hold and the status material carries the rest, so a tint
# of 2.4 renders the way the flat view renders it rather than as the plain art.
func set_tint(color: Color) -> void:
	modulate = Color(minf(color.r, 1.0), minf(color.g, 1.0), minf(color.b, 1.0), color.a)
	var over := Vector3(maxf(color.r, 1.0), maxf(color.g, 1.0), maxf(color.b, 1.0))
	if over != _overbright:
		_overbright = over
		_sync_material()


# The whole tint this sprite wears, the inverse of set_tint.
func tint() -> Color:
	return Color(modulate.r * _overbright.x, modulate.g * _overbright.y, modulate.b * _overbright.z,
			modulate.a)


# The one writer of material_override: the unit material once this sprite is pushed a light, and before
# that only while a state shows, the tint is brighter than the art or snow has settled.
func _sync_material() -> void:
	var states := _wet > 0.0 or _chill > 0.0 or _icicles > 0.0 or _wounded > 0.0
	if texture == null or not (_lit or states or _cap > 0.0 or _overbright != Vector3.ONE):
		if material_override != null:
			material_override = null
		return
	if _status_material == null:
		_status_material = ShaderMaterial.new()
		# A ghost runs ALPHA_CUT_DISABLED, the one mode the engine applies render_priority in, and
		# only to its OWN material -- so an override has to carry it itself (#317).
		if alpha_cut == SpriteBase3D.ALPHA_CUT_DISABLED:
			_status_material.shader = STATUS_GHOST_SHADER
			_status_material.render_priority = render_priority
		else:
			_status_material.shader = STATUS_SHADER
	if texture != _status_bound:
		_status_bound = texture
		_status_material.set_shader_parameter("texture_albedo", texture)
		_status_material.set_shader_parameter("frame_origin", StatusArt.frame_of(texture).position)
	# The map is a scan of the art, so only a sprite with a state to draw pays for it, not every frame of
	# every walk and swing.
	if states and texture != _status_mapped:
		var map := StatusArt.map_for(texture)
		if map != null:
			_status_mapped = texture
			_status_material.set_shader_parameter("status_map", map.texture)
	if material_override != _status_material:
		material_override = _status_material
	if states or _states_worn:   # once more after the last state ends, to take it off
		StatusLook.push(_status_material, _wet, _chill, _icicles, _clock, _seed, _wounded)
		_states_worn = states
	_status_material.set_shader_parameter("fill_to", _fill)
	_status_material.set_shader_parameter("colour_back", _colour_back)
	_status_material.set_shader_parameter("overbright", _overbright)
	_status_material.set_shader_parameter("snow_cap", _cap)
	_status_material.set_shader_parameter("snow_cap_hue", _cap_color)


# The one writer of material_overlay, and the one place that says which of its two tenants lies on
# which: the outline first, the Crisis veins chained after it, so where both light the ring round the
# body the flash wins. Either stands alone when the other is absent.
func _sync_overlay() -> void:
	var outline := _dress_outline()
	var crisis := _dress_crisis()
	if outline != null and outline.next_pass != crisis:
		outline.next_pass = crisis
	var first := outline if outline != null else crisis
	if material_overlay != first:
		material_overlay = first


# The outline as this sprite wears it now, or null while it wears none. It follows `texture` as the
# status map does, so a walk or an animation frame is picked up on the next push.
func _dress_outline() -> ShaderMaterial:
	if _outline <= 0.0 or texture == null:
		return null
	if _outline_material == null:
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = OUTLINE_SHADER
		_outline_material.render_priority = render_priority
	if texture != _outline_bound:
		_outline_bound = texture
		var frame := StatusArt.frame_of(texture)
		_outline_material.set_shader_parameter("texture_albedo", StatusArt.sampled_texture(texture))
		_outline_material.set_shader_parameter("frame_origin", frame.position)
		_outline_material.set_shader_parameter("frame_size", frame.size)
		var body := MapSpriteInk.ink_of(texture)   # the band climbs what is drawn, not the canvas
		_outline_material.set_shader_parameter("body_rows",
				Vector2(frame.position.y + body.position.y, body.size.y))
	_outline_material.set_shader_parameter("snow_cap", _cap)
	StatusLook.push_outline(_outline_material, _outline, _outline_band)
	return _outline_material


# The Crisis veins as this sprite wears them now, or null while none show. The picture follows
# `texture` too.
func _dress_crisis() -> ShaderMaterial:
	if _crisis <= 0.0 or _veins == null or texture == null:
		return null
	if _crisis_material == null:
		_crisis_material = ShaderMaterial.new()
		_crisis_material.shader = CRISIS_SHADER
		# One above the sprite's own: both tenants are drawn at one depth, where only the priority says
		# which comes last.
		_crisis_material.render_priority = render_priority + 1
	var picture := _veins.picture(texture)
	if picture == null:
		return null
	if picture != _vein_picture:   # one picture per art and Crisis, so a new one means either changed
		_vein_picture = picture
		_crisis_material.set_shader_parameter("texture_albedo", StatusArt.sampled_texture(texture))
		_crisis_material.set_shader_parameter("vein_picture", picture)
		_crisis_material.set_shader_parameter("frame_origin", StatusArt.frame_of(texture).position)
	StatusLook.push_crisis(_crisis_material, _crisis, _clock, _seed, _veins.element, _veins.steady)
	return _crisis_material


# What the overlay slot holds now, read back off the slot itself: the outline, or null.
func outline_material() -> ShaderMaterial:
	return _worn_overlay(OUTLINE_SHADER)


# ...and the Crisis veins, or null.
func crisis_material() -> ShaderMaterial:
	return _worn_overlay(CRISIS_SHADER)


func _worn_overlay(shader: Shader) -> ShaderMaterial:
	var worn := material_overlay as ShaderMaterial
	while worn != null and worn.shader != shader:
		worn = worn.next_pass as ShaderMaterial
	return worn


# The unit material this sprite is being drawn with, or null while it wears the engine's own. Every pushed
# sprite wears one, so whether a STATE shows is that material's `wet`, `chill` and the rest, never this.
func status_material() -> ShaderMaterial:
	return material_override as ShaderMaterial


# Where a point of this sprite's art is in the world (#358 slice 2): what a drip, a puff of mist
# and a breath leave the body from. `texel` is in the SAMPLED sheet's pixels -- StatusArt's space,
# y down, a texel's centre at +0.5 -- and `right` is the billboard's horizontal axis, which the
# caller asks the camera for once a frame. The engine's own sprite math (Sprite3D::_draw,
# SpriteBase3D::draw_texture_rect): the quad is centred on `offset` with y UP, and flip_h mirrors
# the art inside the quad without moving it.
func texel_to_world(texel: Vector2, right: Vector3) -> Vector3:
	if texture == null:
		return global_position
	var frame := StatusArt.frame_of(texture)
	var local := texel - frame.position
	if flip_h:
		local.x = frame.size.x - local.x
	var across := (offset.x - frame.size.x * 0.5 + local.x) * pixel_size * scale.x
	var up := (offset.y + frame.size.y * 0.5 - local.y) * pixel_size * scale.y
	return global_position + right * across + Vector3.UP * up


# --- frame animation (#629) --------------------------------------------------------------------


# Play a frame animation over this unit's authored still. Returns false and changes nothing if the
# set does not carry that animation -- a gesture that silently played the wrong thing would be worse
# than one that visibly did not play.
func play_animation(sheet: SpriteFrames, anim: StringName) -> bool:
	if not _animator.play(sheet, anim):
		return false
	_animation_ground = _ground_point_of(sheet)
	set_process(true)
	_show_animation_frame()
	return true


func stop_animation() -> void:
	if not _animator.is_playing():
		return
	_animator.stop()
	set_process(false)
	_apply_state_texture()


func is_animating() -> bool:
	return _animator.is_playing()


# The delta arrives already scaled by Engine.time_scale, so #520's hitstop freezes the swing with
# the world rather than needing to be told about it.
func _process(delta: float) -> void:
	# Hand `texture` back only if this clock BORROWED it. `set_process(false)` in _init does not
	# survive entering the tree, so a fresh node ticks once with nothing playing -- and restoring
	# state there wiped a pooled ghost's art on the frame it was built (#747).
	if not _animator.is_playing():
		set_process(false)
		return
	_animator.advance(delta)
	if _animator.is_playing():
		_show_animation_frame()
		return
	set_process(false)
	_apply_state_texture()   # ran off the end: hand `texture` back to the unit's own state


func _show_animation_frame() -> void:
	var frame := _animator.texture_now()
	if frame == null:
		return
	texture = frame
	_sync_material()   # the unit material draws its own copy: a push later is a frame of the old art
	# Re-derived per frame rather than set once at play(): `flip_h` is written from OUTSIDE this
	# class -- by the walk below and by UnitMirror re-facing every sprite on a camera turn -- so a
	# pivot cached at play time is a diff key that goes stale silently the moment a unit turns.
	var wanted := _pivot_for(frame)
	if offset != wanted:
		offset = wanted


# Where THIS frame hangs from. The card is a fixed viewport, so the character's own place inside it
# is the animation's footwork and must survive untouched; only the reference point moves.
#
# Both signs measured against the engine rather than reasoned about (Godot 4.7.1, a sprite in the
# tree -- get_aabb() reports nothing until it is): the origin sits at column `w/2 - offset.x` from
# the texture's left and row `h/2 + offset.y` from its top. Inverting those gives the two lines below.
#
# THE FLIP IS THE PART THAT IS NOT OBVIOUS: `flip_h` leaves the QUAD exactly where it is and mirrors
# only the UVs, so the ink that sat at column `ground.x` now sits at `w - ground.x` and the
# correction has to invert with it. Measured, because an engine that mirrored the quad instead would
# make this line double-negate and hang a left-facing unit a full cell out.
func _pivot_for(frame: Texture2D) -> Vector2:
	if _animation_ground.x < 0.0:
		return STILL_PIVOT
	var size := frame.get_size()
	var from_centre := size.x / 2.0 - _animation_ground.x
	return Vector2(-from_centre if flip_h else from_centre, _animation_ground.y - size.y / 2.0)


# One warning per set, not one per gesture: #603 fires these off beats, and a set missing its
# measurement would otherwise say so on every blow of every battle.
static var _warned_sets: Dictionary[String, bool] = {}


# A set that carries no measurement hangs from the still pivot and SAYS SO. Silently falling back is
# what this ticket exists to fix -- a 66x42 card on a pivot cut for 32x32 art is exactly the bug.
static func _ground_point_of(sheet: SpriteFrames) -> Vector2:
	# has_meta first, and never get_meta(name, null): the default argument is ignored and the call
	# raises instead of returning it.
	if sheet.has_meta(&"ground_point"):
		return sheet.get_meta(&"ground_point")
	var key := sheet.resource_path if not sheet.resource_path.is_empty() else str(sheet.get_instance_id())
	if not _warned_sets.has(key):
		_warned_sets[key] = true
		push_warning("UnitSprite3D: '%s' carries no ground_point; frames will hang from the still pivot (#634). Author one on the set (#635)." % key)
	return Vector2(-1, -1)


# Which authored still this unit shows: in the ice beats downed beats walking beats standing.
func _state_texture() -> Texture2D:
	if _in_ice and _map_texture != null:
		return _map_texture
	if _downed:
		# An unauthored downed sprite leaves whatever was showing, which is exactly what set_downed
		# did before this consolidated it. Faithful rather than improved -- a refactor that quietly
		# changes one case is the kind that gets blamed for something else later.
		return _downed_texture if _downed_texture != null else texture
	if _walk_art and _move_texture != null:
		return _move_texture
	return _map_texture


# The unit's standing and walking stills, whatever it is showing now: its Crisis veins are traced on
# the first and moved to the second (#1094).
func standing_art() -> Texture2D:
	return _map_texture


func walking_art() -> Texture2D:
	return _move_texture


# THE one door to `texture`. Five places spelled this decision before #629, which is what made an
# animator a sixth writer with nothing to arbitrate between them.
func _apply_state_texture() -> void:
	if _animator.is_playing():
		return   # borrowed; stop_animation() or running out is what gives it back
	# The pivot comes back HERE rather than beside each caller, so all three ways an animation ends
	# -- stop_animation(), running off the last frame, and set_downed() interrupting a swing --
	# inherit it, and so does any fourth. A restore per call site is the five-writers shape this
	# function was written to cure.
	if offset != STILL_PIVOT:
		offset = STILL_PIVOT
	var wanted := _state_texture()
	if texture != wanted:
		texture = wanted
		_sync_material()


# A pooled planning ghost (UnitMirror.set_ghosts) shows ONE authored still and has no unit behind
# it, so the state door has to answer with that still. Driving `texture` from outside instead left
# `_state_texture()` answering null, and anything that re-applied state wiped the ghost (#747).
func show_still(still: Texture2D) -> void:
	_map_texture = still
	_apply_state_texture()


func _step_to_next_cell() -> void:
	if _walk_path.is_empty():
		_walking = false
		_walk_art = false
		_apply_state_texture()
		walk_finished.emit()
		return
	var next_cell: Vector3i = _walk_path.pop_front()
	var target: Vector3 = stand_at.call(next_cell)
	flip_h = facing_flip_for(target - position)
	var duration := position.distance_to(target) / maxf(move_speed, 0.01)
	cell = next_cell
	var tween := create_tween()
	tween.tween_property(self, "position", target, duration)
	tween.finished.connect(_step_to_next_cell)


# Facing seam v1: mirror when the step travels screen-left, judged against the live
# camera. No camera (headless unit tests) = no flip, deterministically. Public since
# #215 — the mirror derives steps externally and asks the same one function.
func facing_flip_for(step_direction: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return false
	var screen_right := camera.global_transform.basis.x
	var travels_right := step_direction.dot(screen_right) >= 0.0
	return travels_right != ART_FACES_SCREEN_RIGHT
