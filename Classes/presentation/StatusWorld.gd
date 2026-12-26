class_name StatusWorld
extends Node3D

# What a worn element state throws into the WORLD around a unit (#358 slice 2): a Wet unit's drips
# and their splashes, a Chilled unit's cold mist and frost breath, and since #965 a Wounded unit's
# falling blood and the spatter under it. Slice 1 drew the state ON the
# sprite; this is everything that leaves it. A child of UnitMirror, which reports every unit wearing
# a state once a frame (`wear`) and then lets this node act (`advance`) -- HealthBlockDebris' shape.
#
# CONTINUOUS EFFECTS ON #656's RULES. One resident emitter per kind (StatusParticles), and the
# schedule is CPU-side: each wearer carries an accumulator (`owed += rate x level x delta`, one
# emission per whole unit) on the mirror's own scaled delta, so a hitstop stops new emissions with
# the world and a fading state thins out rather than cutting off. Which overhang, which edge, which
# jitter comes off a hash of the unit and a counter -- slice 1's per-unit seed policy -- so the
# scatter is derived, never rolled.
#
# WHERE ON THE ART is StatusArt's answer and UnitSprite3D.texel_to_world's arithmetic, never a
# second scan: drips fall from exactly the overhangs icicles hang from.
#
# A DRIP LANDS EXACTLY, with no collision node: it falls at the constant speed that ends its fixed
# lifetime on the surface below it, and its splash is queued for that instant at that point. The
# trade is that a drip does not accelerate; at a third of a second it is hard to see, and it buys a
# landing a headless case can state.
#
# THE DAMP BLOT is a Decal per Wet unit, and the one piece that is LIT rather than glowing: it is the
# ground getting darker, so it paints the ground's own material. Its cull mask is the ground ALONE
# (BoardOverlays.GROUND_RENDER_LAYER), which is what keeps it off the squad ring, the move grid and
# every prop on the tile. It spreads and dries on its own clock (UnitMirror's w level), so it
# outlives the drips while the ground dries. It lies where the unit STANDS, fixed to the floor --
# never where the billboard draws its feet, which circle the cell as the camera turns.
#
# A DRIP THAT LANDS IN THE PATCH RIPPLES IT, and the ring is baked into the patch's own texture,
# stepped like a sprite animation: one decal draws both, so no question of which of two overlapping
# decals draws on top ever arises. The texture is re-painted only when a ring steps.
#
# THE SPATTER (#965) is the blot's sibling: ground-only, at the board point, held off water. It never
# moves or ripples, so its four textures are shared and only a new hue re-paints them. A Wet unit that
# is Wounded lies on BOTH decals, and the engine orders overlapping decals by distance to the camera,
# so the spatter carries a sorting_offset to stay on top from every side.
#
# Per-unit state is RETIRED when a unit stops being reported, so it needs no hook in the mirror's
# removal loop. A splash already queued still lands after its unit has gone -- the drip is in the air.

const BLOT_VARIANTS := 4
const BLOT_TEXELS := 10    # across, at the ground's own 16 texels a cell, for the default size
const BLOT_UPSCALE := 8    # nearest, so the decal's filter blurs a fraction of a texel, not a texel
const BLOT_DEPTH_CELLS := 3.0
const SPATTER_VARIANTS := 4
const SPATTER_TEXELS := 10   # across, at the ground's 16 texels a cell, for the default size
const SPATTER_ON_TOP := 1.0  # sorting_offset: over a damp blot in the same place
const RIPPLE_STEPS := 4
const RIPPLE_MAX := 2      # rings going at once in one patch; a drip landing past that rings nothing

var _drip: StatusParticles
var _splash: StatusParticles
var _mist: StatusParticles
var _breath: StatusParticles
var _blood: StatusParticles

var _wearers: Dictionary[int, Wearer] = {}
# Splashes owed by drips still falling: {"due": clock time, "at": landing point, "key": seed,
# "id": the unit it fell from}.
var _splashes: Array[Dictionary] = []
var _blots: Dictionary[int, Decal] = {}
var _blot_shapes: Array[Image] = []
var _spatters: Dictionary[int, Decal] = {}
var _spatter_art: Array[ImageTexture] = []   # one per variant, in _spatter_ink
var _spatter_ink := Color.TRANSPARENT


class Wearer extends RefCounted:
	var sprite: UnitSprite3D
	var cell := Vector2i.ZERO
	var level := Vector4.ZERO
	var condition := Vector4.ZERO   # UnitMirror._condition's lanes
	var seed := 0.0
	var reported := false
	var drips_owed := 0.0
	var drips := 0
	var blood_owed := 0.0
	var blood_drops := 0
	var mist_owed := 0.0
	var mists := 0
	var next_breath := -1.0   # the status clock's time of the next puff; -1 until one is scheduled
	var breaths := 0
	var breath := 0.0   # breath fog with no state behind it: the weather's cold (#1269)
	var ripples: Array[Vector3] = []   # a ring's centre in the patch's texels (x, y), and when it began (z)
	var painted := ""                  # what the patch's texture last showed; a re-paint only on change


func _ready() -> void:
	_drip = _emitter(StatusParticles.Kind.DRIP)
	_splash = _emitter(StatusParticles.Kind.SPLASH)
	_mist = _emitter(StatusParticles.Kind.MIST)
	_breath = _emitter(StatusParticles.Kind.BREATH)
	_blood = _emitter(StatusParticles.Kind.BLOOD)
	for variant in BLOT_VARIANTS:
		_blot_shapes.append(blot_image(variant))


func _emitter(of: StatusParticles.Kind) -> StatusParticles:
	var emitter := StatusParticles.make(of)
	add_child(emitter)
	return emitter


func cover(board: AABB) -> void:
	for emitter in emitters():
		emitter.cover(board)


func emitters() -> Array[StatusParticles]:
	var all: Array[StatusParticles] = [_drip, _splash, _mist, _breath, _blood]
	return all


func emitter(of: StatusParticles.Kind) -> StatusParticles:
	return emitters()[of]


# One unit wearing a state or a condition this frame. `sprite` is whichever sprite STANDS for it -- the real one,
# or the planning ghost that replaced it -- and `cell` the board cell under that sprite, whose
# surface its drips land on.
# `breath` fogs the unit's breath with no state behind it -- a blizzard's cold (#1269) -- and only that.
# `condition` is what the unit IS rather than what lies on it (#965): UnitMirror._condition's lanes.
func wear(id: int, sprite: UnitSprite3D, cell: Vector2i, level: Vector4, seed: float, breath := 0.0,
		condition := Vector4.ZERO) -> void:
	var wearer: Wearer = _wearers.get(id)
	if wearer == null:
		wearer = Wearer.new()
		_wearers[id] = wearer
	wearer.sprite = sprite
	wearer.cell = cell
	wearer.level = level
	wearer.condition = condition
	wearer.seed = seed
	wearer.breath = breath
	wearer.reported = true


func pending_splashes() -> int:
	return _splashes.size()


func advance(delta: float, clock: float, heights: BoardHeights) -> void:
	for emitter in emitters():
		emitter.apply()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var right := Vector3.RIGHT
	var toward := Vector3.BACK
	if camera != null:
		toward = camera.global_transform.basis.z
		right = Vector3.UP.cross(toward).normalized()
	for id: int in _wearers.keys():
		var wearer: Wearer = _wearers[id]
		if not wearer.reported or not is_instance_valid(wearer.sprite):
			_wearers.erase(id)
			_dress_blot(id, null, clock)
			_dress_spatter(id, null)
			continue
		wearer.reported = false
		_dress_blot(id, wearer, clock)
		_dress_spatter(id, wearer)
		if wearer.sprite.texture == null:
			continue
		var map := StatusArt.map_for(wearer.sprite.texture)
		if map == null:
			continue
		var frame := StatusArt.frame_of(wearer.sprite.texture)
		_drip_from(id, wearer, map, frame, delta, clock, heights, right, toward)
		_bleed_from(id, wearer, map, frame, delta, heights, right, toward)
		_mist_from(id, wearer, map, frame, delta, heights, right, toward)
		_breathe(id, wearer, map, frame, clock, right, toward)
	_land_splashes(clock)


func _drip_from(id: int, wearer: Wearer, map: StatusArt.Map, frame: Rect2, delta: float,
		clock: float, heights: BoardHeights, right: Vector3, toward: Vector3) -> void:
	wearer.drips_owed += StatusLook.wet_drip_rate * wearer.level.x * delta
	if wearer.drips_owed < 1.0:
		return
	var hangs := in_frame(map.overhangs, frame)
	var fall := maxf(StatusLook.wet_drip_fall_time, 0.05)
	while wearer.drips_owed >= 1.0:
		wearer.drips_owed -= 1.0
		wearer.drips += 1
		if hangs.is_empty():
			continue   # art with nothing overhanging drips only in its streaks
		var hang := hangs[pick(hangs.size(), id, wearer.drips)]
		var landing := _let_fall(_drip, wearer, hang, fall, heights, right, toward)
		_splashes.append({"due": clock + fall, "at": landing, "key": hash([id, wearer.drips, 1]), "id": id})


# One drop let go of an overhang, falling so it ends exactly on the surface below. Returns where that is.
func _let_fall(emitter: StatusParticles, wearer: Wearer, hang: Vector2i, fall: float,
		heights: BoardHeights, right: Vector3, toward: Vector3) -> Vector3:
	# Off the overhang's BOTTOM edge, a texel toward the camera so it draws in front of the body it runs
	# past on the way down.
	var start := wearer.sprite.texel_to_world(Vector2(hang.x + 0.5, hang.y + 1.0), right) \
			+ toward * wearer.sprite.pixel_size
	var ground := ground_under(wearer.cell, start, heights)
	emitter.throw(start, drip_velocity(start, ground, fall))
	return Vector3(start.x, ground, start.z)


# Blood off the same overhangs (#965). It makes no splash: the spatter already on the ground is where
# it went.
func _bleed_from(id: int, wearer: Wearer, map: StatusArt.Map, frame: Rect2, delta: float,
		heights: BoardHeights, right: Vector3, toward: Vector3) -> void:
	wearer.blood_owed += StatusLook.blood_drop_rate * wearer.condition.x * delta
	if wearer.blood_owed < 1.0:
		return
	var hangs := in_frame(map.overhangs, frame)
	var fall := maxf(StatusLook.blood_drop_fall_time, 0.05)
	while wearer.blood_owed >= 1.0:
		wearer.blood_owed -= 1.0
		wearer.blood_drops += 1
		if hangs.is_empty():
			continue   # art with nothing overhanging bleeds only in its streaks
		# Its own draw of the overhangs, so a unit that is also Wet does not drip both from one.
		var hang := hangs[pick(hangs.size(), hash([id, "blood"]), wearer.blood_drops)]
		_let_fall(_blood, wearer, hang, fall, heights, right, toward)


func _land_splashes(clock: float) -> void:
	var texel := 1.0 / UnitSprite3D.texels_per_unit
	var still: Array[Dictionary] = []
	for splash in _splashes:
		if clock < float(splash["due"]):
			still.append(splash)
			continue
		_ripple(int(splash["id"]), splash["at"], float(splash["due"]))
		if StatusLook.wet_splash_count <= 0:
			continue   # ParticleFan throws at least one; zero here means no splash at all
		# Half a texel of lift, so a droplet born ON the ground does not share its plane (#656).
		for drop in ParticleFan.scatter(splash["at"], int(splash["key"]), StatusLook.wet_splash_count,
				texel, StatusLook.wet_splash_speed, StatusLook.wet_splash_rise, texel * 0.5):
			_splash.throw(drop["position"], drop["velocity"])
	_splashes = still


# The damp blot under one unit, or none: built the frame its blot level leaves 0, dressed every
# frame after, and freed when it has dried or the unit has gone (`wearer` null).
func _dress_blot(id: int, wearer: Wearer, clock: float) -> void:
	var decal: Decal = _blots.get(id)
	var level: float = wearer.level.w if wearer != null else 0.0
	if level <= 0.0:
		if decal != null:
			decal.queue_free()
			_blots.erase(id)
		if wearer != null:
			wearer.ripples.clear()
			wearer.painted = ""
		return
	if decal == null:
		decal = _ground_decal()
		_blots[id] = decal
		wearer.painted = ""
	_lay_under(decal, wearer, StatusLook.wet_blot_size * BoardSpace.CELL_SIZE * (0.5 + 0.5 * level))
	decal.albedo_mix = StatusLook.wet_blot_darkness * level
	_paint_blot(decal, wearer, clock)


# A mark that belongs to the ground: it paints the ground alone.
func _ground_decal() -> Decal:
	var decal := Decal.new()
	decal.cull_mask = BoardOverlays.GROUND_RENDER_LAYER
	decal.normal_fade = 0.5    # off a vertical face, so a step splits it onto both tops
	decal.upper_fade = 0.3
	decal.lower_fade = 0.3
	add_child(decal)
	return decal


func _lay_under(decal: Decal, wearer: Wearer, across: float) -> void:
	# Three cells deep: a unit mid-step over a one-level drop darkens both tops, and the fades take
	# anything further off. Only the unit's own footprint is ever under it.
	decal.size = Vector3(across, BoardSpace.CELL_SIZE * BLOT_DEPTH_CELLS, across)
	# The board point: where the unit stands, and without the lunge.
	decal.global_position = wearer.sprite.global_position - wearer.sprite.art_offset
	decal.rotation = Vector3(0.0, wearer.seed * TAU, 0.0)


# The spatter under one Wounded unit, or none: _dress_blot's life, without the spread.
func _dress_spatter(id: int, wearer: Wearer) -> void:
	var decal: Decal = _spatters.get(id)
	var level: float = wearer.condition.y if wearer != null else 0.0
	if level <= 0.0:
		if decal != null:
			decal.queue_free()
			_spatters.erase(id)
		return
	if decal == null:
		decal = _ground_decal()
		decal.sorting_offset = SPATTER_ON_TOP
		_spatters[id] = decal
	_lay_under(decal, wearer, StatusLook.blood_spatter_size * BoardSpace.CELL_SIZE)
	decal.albedo_mix = StatusLook.blood_spatter_darkness * level
	var shade := StatusLook.blood_spatter_shade
	decal.modulate = Color(shade, shade, shade)
	var art := _spatter_texture(int(wearer.seed * 997.0) % SPATTER_VARIANTS)
	if decal.texture_albedo != art:
		decal.texture_albedo = art


# A new hue makes NEW textures, for paint_blot's reason: the decal atlas never re-reads one.
func _spatter_texture(variant: int) -> ImageTexture:
	if _spatter_art.is_empty() or _spatter_ink != StatusLook.blood_hue:
		_spatter_ink = StatusLook.blood_hue
		_spatter_art.clear()
		var no_rings: Array[Vector4] = []
		for each in SPATTER_VARIANTS:
			_spatter_art.append(ImageTexture.create_from_image(paint_blot(spatter_image(each), _spatter_ink, no_rings)))
	return _spatter_art[variant]


# The patch's texture this frame: its colour, and every ring at the step it has reached. Rings that
# have run their course are dropped here.
func _paint_blot(decal: Decal, wearer: Wearer, clock: float) -> void:
	var life := maxf(StatusLook.wet_ripple_time, 0.05)
	var reach := maxf(StatusLook.wet_ripple_reach, 1.0)
	var going: Array[Vector3] = []
	var rings: Array[Vector4] = []
	for ripple in wearer.ripples:
		var step := floori((clock - ripple.z) / life * RIPPLE_STEPS)
		if step >= RIPPLE_STEPS:
			continue
		going.append(ripple)
		var out := float(maxi(step, 0)) / float(RIPPLE_STEPS - 1)
		var fade := 1.0 - float(maxi(step, 0)) / float(RIPPLE_STEPS)
		rings.append(Vector4(ripple.x, ripple.y, lerpf(1.0, reach, out), StatusLook.wet_ripple_light * fade))
	wearer.ripples = going
	var body := Color.BLACK.lerp(ElementPalette.color_for_state(Elemental.State.WET), StatusLook.wet_blot_tint)
	var variant := int(wearer.seed * 997.0) % BLOT_VARIANTS
	var key := str([variant, body, rings])
	if key == wearer.painted:
		return
	wearer.painted = key
	# A NEW texture every paint, never ImageTexture.update(): a decal draws from the renderer's decal
	# atlas, which copies a texture when it is assigned and never again (measured, 4.7.1 -- the probe).
	decal.texture_albedo = ImageTexture.create_from_image(paint_blot(_blot_shapes[variant], body, rings))


# A drip landed at `at`. If it fell inside this unit's patch, a ring starts there.
func _ripple(id: int, at: Vector3, began: float) -> void:
	var decal: Decal = _blots.get(id)
	var wearer: Wearer = _wearers.get(id)
	if decal == null or wearer == null or wearer.ripples.size() >= RIPPLE_MAX:
		return
	var texel := patch_texel(decal.global_transform, decal.size, at)
	if not Rect2(0.0, 0.0, BLOT_TEXELS, BLOT_TEXELS).has_point(texel):
		return
	wearer.ripples.append(Vector3(texel.x, texel.y, began))


func blot_for(id: int) -> Decal:
	return _blots.get(id)


func spatter_for(id: int) -> Decal:
	return _spatters.get(id)


func ripples_for(id: int) -> Array[Vector3]:
	var going: Array[Vector3] = []
	var wearer: Wearer = _wearers.get(id)
	if wearer != null:
		going.assign(wearer.ripples)
	return going


func _mist_from(id: int, wearer: Wearer, map: StatusArt.Map, frame: Rect2, delta: float,
		heights: BoardHeights, right: Vector3, toward: Vector3) -> void:
	wearer.mist_owed += StatusLook.chill_mist_rate * wearer.level.y * delta
	if wearer.mist_owed < 1.0:
		return
	var edges := in_frame(map.edges, frame)
	var life := maxf(StatusLook.chill_mist_life, 0.05)
	var texel := wearer.sprite.pixel_size
	var axis := wearer.sprite.global_position
	while wearer.mist_owed >= 1.0:
		wearer.mist_owed -= 1.0
		wearer.mists += 1
		if edges.is_empty():
			continue
		var edge := edges[pick(edges.size(), id, wearer.mists)]
		var start := wearer.sprite.texel_to_world(Vector2(edge.x + 0.5, edge.y + 0.5), right)
		var out := right * signf((start - axis).dot(right))
		var wander := StatusLook.chill_mist_drift * (0.5 + 0.5 * unit_hash(id, wearer.mists, 2))
		var depth := StatusLook.chill_mist_drift * (unit_hash(id, wearer.mists, 3) * 2.0 - 1.0)
		var end := start + out * wander + toward * depth
		end.y = ground_under(wearer.cell, end, heights) + texel * 0.5
		_mist.throw(start, travel(start, end, life))


func _breathe(id: int, wearer: Wearer, map: StatusArt.Map, frame: Rect2, clock: float,
		right: Vector3, toward: Vector3) -> void:
	var cold := maxf(wearer.level.y, wearer.breath)
	if cold <= 0.0:
		wearer.next_breath = -1.0
		return
	var period := maxf(StatusLook.chill_breath_period, 0.05)
	if wearer.next_breath < 0.0:
		# Phased by the unit's seed, so a frozen squad does not breathe in unison.
		wearer.next_breath = clock + period * wearer.seed
	if clock < wearer.next_breath:
		return
	while wearer.next_breath <= clock:
		wearer.next_breath += period
	wearer.breaths += 1
	var mouth := wearer.sprite.texel_to_world(breath_anchor(map, frame), right) \
			+ toward * wearer.sprite.pixel_size
	var ahead := right * (1.0 if faces_right(wearer.sprite.flip_h) else -1.0)
	var speed := StatusLook.chill_breath_speed
	var puffs := ceili(float(StatusLook.chill_breath_count) * cold)
	for i in puffs:
		var n := wearer.breaths * 16 + i
		var velocity := ahead * speed * (0.8 + 0.4 * unit_hash(id, n, 4)) \
				+ Vector3.UP * speed * (0.15 + 0.2 * unit_hash(id, n, 5)) \
				+ toward * speed * 0.2 * (unit_hash(id, n, 6) - 0.5)
		_breath.throw(mouth, velocity)


# --- the rules, pure -----------------------------------------------------------------------------


# The constant fall that puts a drip on the ground exactly as its life ends.
static func drip_velocity(start: Vector3, ground_y: float, fall_time: float) -> Vector3:
	return Vector3(0.0, -maxf(start.y - ground_y, 0.0) / maxf(fall_time, 0.05), 0.0)


# The constant velocity that carries a particle from `from` to `to` over its life.
static func travel(from: Vector3, to: Vector3, life: float) -> Vector3:
	return (to - from) / maxf(life, 0.05)


# The surface under a world point, on the board and wherever a tear-out has carried that cell.
static func ground_under(cell: Vector2i, at: Vector3, heights: BoardHeights) -> float:
	var lifted := BoardSpace.staged_offset(cell)
	# Less the water basin's drop (#654): a drip off a wading unit lands on the water, not in mid-air.
	return BoardSpace.surface_height_at(cell, at.x - lifted.x, at.z - lifted.z, heights) + lifted.y \
			- BoardSpace.basin_drop(cell)


# The mouth: the one constant anchor every sprite shares for now (dev, #358 grill), in the UNFLIPPED
# art. Down is a share of the ink's height; ACROSS is a share of the ink in THAT ROW, not of the whole
# box -- a sword held out widens the box, and a share of it put the breath halfway down the blade
# (measured on the probe). An atlas frame falls back to its own box, since the scan is the whole
# sheet's.
static func breath_anchor(map: StatusArt.Map, frame: Rect2) -> Vector2:
	var box := Rect2(map.ink)
	var y := box.position.y + StatusLook.chill_breath_y * box.size.y
	var row := floori(y) - map.ink.position.y
	if not frame.encloses(box) or row < 0 or row >= map.rows.size() or map.rows[row].x > map.rows[row].y:
		if not frame.encloses(box):
			box = frame
		return box.position + Vector2(StatusLook.chill_breath_x * box.size.x,
				StatusLook.chill_breath_y * box.size.y)
	var span := map.rows[row]
	return Vector2(span.x + StatusLook.chill_breath_x * float(span.y + 1 - span.x), y)


# Which way the unit faces on screen. flip_h mirrors the art, and the art's own way is a fact about
# the pack (UnitSprite3D.ART_FACES_SCREEN_RIGHT).
static func faces_right(flip_h: bool) -> bool:
	return flip_h != UnitSprite3D.ART_FACES_SCREEN_RIGHT


# One damp patch's SHAPE, on the ground's own texel grid: a core disc and a few lobes at hashed
# angles. Irregular, always one connected patch, and the same for a variant every time.
static func blot_image(variant: int) -> Image:
	var grid := Image.create(BLOT_TEXELS, BLOT_TEXELS, false, Image.FORMAT_RGBA8)
	grid.fill(Color(1.0, 1.0, 1.0, 0.0))
	var half := float(BLOT_TEXELS) * 0.5
	var discs: Array[Vector3] = [Vector3(half, half, BLOT_TEXELS * 0.3)]
	for i in 5:
		var angle := unit_hash(variant, i, 1) * TAU
		var reach := BLOT_TEXELS * (0.12 + 0.12 * unit_hash(variant, i, 2))
		var radius := BLOT_TEXELS * (0.12 + 0.1 * unit_hash(variant, i, 3))
		discs.append(Vector3(half + cos(angle) * reach, half + sin(angle) * reach, radius))
	for y in BLOT_TEXELS:
		for x in BLOT_TEXELS:
			var at := Vector2(x + 0.5, y + 0.5)
			for disc in discs:
				if at.distance_to(Vector2(disc.x, disc.y)) <= disc.z:
					grid.set_pixel(x, y, Color.WHITE)
					break
	return grid


# One spatter's SHAPE (#965), on the ground's texel grid: a small ragged pool in the middle and a few
# stray drops flung clear of it. The strays are what keep it from reading as a small damp patch.
static func spatter_image(variant: int) -> Image:
	var grid := Image.create(SPATTER_TEXELS, SPATTER_TEXELS, false, Image.FORMAT_RGBA8)
	grid.fill(Color(1.0, 1.0, 1.0, 0.0))
	var half := float(SPATTER_TEXELS) * 0.5
	for y in SPATTER_TEXELS:
		for x in SPATTER_TEXELS:
			var ragged := 1.3 + 1.0 * unit_hash(variant, y * SPATTER_TEXELS + x, 11)
			if Vector2(x + 0.5 - half, y + 0.5 - half).length() <= ragged:
				grid.set_pixel(x, y, Color.WHITE)
	const STRAYS := 5
	for i in STRAYS:
		var angle := (float(i) + unit_hash(variant, i, 12)) / float(STRAYS) * TAU
		var out := 3.1 + 1.7 * unit_hash(variant, i, 13)
		grid.set_pixel(clampi(floori(half + cos(angle) * out), 0, SPATTER_TEXELS - 1),
				clampi(floori(half + sin(angle) * out), 0, SPATTER_TEXELS - 1), Color.WHITE)
	return grid


# The patch as the decal shows it: `body` on every texel of `shape`, and each ring (x, y centre in
# texels, z radius, w how far toward white) drawn only where the patch is -- past its edge there is
# no water to ripple. Upscaled nearest, so the decal's filter blurs a fraction of a texel, not a
# texel. A clear texel keeps the body's colour so filtering does not pull a dark fringe in.
static func paint_blot(shape: Image, body: Color, rings: Array[Vector4]) -> Image:
	var painted := Image.create(shape.get_width(), shape.get_height(), false, Image.FORMAT_RGBA8)
	painted.fill(Color(body, 0.0))
	for y in shape.get_height():
		for x in shape.get_width():
			if shape.get_pixel(x, y).a <= 0.0:
				continue
			var at := Vector2(x + 0.5, y + 0.5)
			var light := 0.0
			for ring in rings:
				if absf(at.distance_to(Vector2(ring.x, ring.y)) - ring.z) < 0.5:
					light = maxf(light, ring.w)
			painted.set_pixel(x, y, Color(body.lerp(Color.WHITE, light), 1.0))
	painted.resize(shape.get_width() * BLOT_UPSCALE, shape.get_height() * BLOT_UPSCALE,
			Image.INTERPOLATE_NEAREST)
	return painted


# A world point in a patch's texels: the decal's texture runs along its own +X and +Z.
static func patch_texel(xform: Transform3D, size: Vector3, at: Vector3) -> Vector2:
	var local := xform.affine_inverse() * at
	return Vector2(local.x / size.x + 0.5, local.z / size.z + 0.5) * float(BLOT_TEXELS)


static func in_frame(texels: Array[Vector2i], frame: Rect2) -> Array[Vector2i]:
	var inside: Array[Vector2i] = []
	for texel in texels:
		if frame.has_point(Vector2(texel)):
			inside.append(texel)
	return inside


static func pick(count: int, id: int, n: int) -> int:
	return absi(hash([id, n])) % maxi(count, 1)


# 0..1, derived from the unit, a counter and what it is for.
static func unit_hash(id: int, n: int, salt: int) -> float:
	return float(absi(hash([id, n, salt])) % 1000) / 1000.0
