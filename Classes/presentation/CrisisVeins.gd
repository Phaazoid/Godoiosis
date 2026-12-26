extends RefCounted
class_name CrisisVeins

# ONE Crisis on ONE unit, as veins on its art (#1094): where they start, the way each one runs, and
# the picture of them the crisis shader reads. UnitMirror makes one when a unit enters Crisis and
# drops it when that Crisis ends, so the spot holds still for exactly that long.
#
# The veins are traced ONCE, on the unit's standing art. Every other picture of it (the walk art, an
# animation frame) wears the same veins MOVED to where its body sits in that picture and clipped to
# it, so a vein stays on the part of the body it started on. Turning needs nothing here: a flipped
# sprite mirrors its UVs, and the veins mirror with them.
#
# Reading a picture's pixels is the slow part, so UnitMirror has it done the moment it meets a unit
# (`prepare`), and a Crisis never waits for it. Moving a tuning slider retraces the veins of a Crisis
# already under way, from the spot they already start on.
#
# Looks only. `roll` comes from UnitMirror's own generator and nothing here is read by a rule.
#
# The picture is as big as the texture it is for, one texel to a texel:
#   R  how far along its vein a body texel lies, d / DEPTH_SCALE; 0 = no vein here
#   G  1 on the texels of the spot they start from
#   B  1 on the open texels touching the body, where the outline flashes

const DEPTH_SCALE := 32.0
const OPAQUE := 128                # StatusArt.OPAQUE, on a byte
const SPREAD_SHARE := 0.6          # a start is taken only if its veins reach this share of the best start's
const DEEP := 2                    # how many texels in from the edge a start must sit, where the art has any
const SAMPLE := 3                  # every how many inner texels are asked, where all of them would say the same
const ROUND := 5                   # how far round a start the body is counted...
const ROUND_SHARE := 0.88          # ...and how much of the most-surrounded start's count it needs
const SLIDE := 4                   # how far a body may sit from its standing place in another picture
const NEAR := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


# What the tracer needs to know about one picture, read off its pixels once.
class Body extends RefCounted:
	var size := Vector2i.ZERO
	var ink := Rect2i()
	var pixels := PackedByteArray()   # RGBA8
	var deep: Array[Vector2i] = []    # every texel well inside the body's own bulk
	var starts: Array[Vector2i] = []  # the ones a Crisis may start from
	var rim: Array[Vector2i] = []     # every open texel touching the body
	var shifts: Dictionary[Body, Vector2i] = {}   # another picture of this unit -> shift_between
	var studied := false
	var most := 0                     # the most texels a start's veins reach...
	var most_shape := Vector3.ZERO    # ...for veins of this shape

	func inside(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < size.x and y < size.y \
				and pixels[(y * size.x + x) * 4 + 3] >= OPAQUE


static var _bodies: Dictionary[String, Body] = {}

var roll := 0
var start := Vector2i.ZERO
var element := Elemental.Element.NONE        # whose colours these wear; UnitMirror keeps it current
var steady := false                          # the player asked for no flashing; UnitMirror keeps it current
var _home_body: Body
var _shape := Vector3.ZERO                   # what `_trace` was traced with
var _trace: Dictionary[Vector2i, int] = {}   # body texel -> how far along its vein
var _pictures: Dictionary[Texture2D, ImageTexture] = {}


func _init(home: Texture2D, seeded: int) -> void:
	roll = seeded
	_home_body = body_of(home)
	if _home_body == null:
		return
	_study(_home_body)
	if not _home_body.starts.is_empty():
		start = _pick_start()
		_retrace()


# Reads a unit's art ahead of any Crisis: where one may start on it, and how far its walk art sits
# from it. Done once per picture for the whole game.
static func prepare(standing: Texture2D, walking: Texture2D) -> void:
	var home := body_of(standing)
	if home == null:
		return
	_study(home)
	var other := body_of(walking)
	if other != null:
		shift_between(home, other)


# The tuning values the veins are TRACED with. The rest of StatusLook's are read by the shader.
static func shape() -> Vector3:
	return Vector3(StatusLook.crisis_count, StatusLook.crisis_reach, StatusLook.crisis_wander)


func _retrace() -> void:
	_shape = shape()
	_trace = trace(_home_body, start, paths_of(roll))
	_pictures.clear()


# The picture to draw over `art`, built the first time this Crisis is seen in it.
func picture(art: Texture2D) -> ImageTexture:
	if not _trace.is_empty() and _shape != shape():
		_retrace()
	if not _pictures.has(art):
		_pictures[art] = _paint(art)
	return _pictures[art]


# The veins from one start: body texel -> steps from the start. Each walks out along its own path and
# stops where it leaves the body.
static func trace(body: Body, from: Vector2i, paths: Array[PackedVector2Array]) -> Dictionary[Vector2i, int]:
	var out: Dictionary[Vector2i, int] = {}
	for path in paths:
		for step in path.size():
			var texel := Vector2i((Vector2(from) + path[step]).round())
			if not body.inside(texel.x, texel.y):
				break
			if not out.has(texel):
				out[texel] = step + 1
	return out


# The way every vein of one Crisis runs, step by step from wherever it starts: out at its own angle,
# wandering.
static func paths_of(seeded: int) -> Array[PackedVector2Array]:
	var dice := RandomNumberGenerator.new()
	dice.seed = seeded
	var paths: Array[PackedVector2Array] = []
	for vein in StatusLook.crisis_count:
		var at := Vector2.ZERO
		var path := PackedVector2Array()
		for step in StatusLook.crisis_reach:
			at += Vector2.from_angle(TAU * vein / StatusLook.crisis_count
					+ (dice.randf() - 0.5) * StatusLook.crisis_wander)
			path.append(at)
		paths.append(path)
	return paths


# A random start in the body's bulk whose veins spread well, so the body is never left bare. Starts are
# tried in this Crisis's own order until one passes; the best start always would.
func _pick_start() -> Vector2i:
	var dice := RandomNumberGenerator.new()
	dice.seed = roll + 1
	var paths := paths_of(roll)
	var left: Array[Vector2i] = _home_body.starts.duplicate()
	var best := left[0]
	var most := -1
	while not left.is_empty():
		var i := dice.randi_range(0, left.size() - 1)
		var from := left[i]
		left.remove_at(i)
		var spread := trace(_home_body, from, paths).size()
		if spread >= SPREAD_SHARE * _home_body.most:
			return from
		if spread > most:
			most = spread
			best = from
	return best


# One picture's pixels and the open texels round its body, read once.
static func body_of(art: Texture2D) -> Body:
	if art == null:
		return null
	var key := art.resource_path if not art.resource_path.is_empty() else str(art.get_instance_id())
	if _bodies.has(key):
		return _bodies[key]
	var image := art.get_image()   # an atlas frame answers with its own region
	if image == null:
		return null
	if image.is_compressed() or image.get_format() != Image.FORMAT_RGBA8:
		image = image.duplicate()
		image.decompress()
		image.convert(Image.FORMAT_RGBA8)
	var body := Body.new()
	body.size = image.get_size()
	body.pixels = image.get_data()
	body.ink = image.get_used_rect()
	_find_rim(body)
	_bodies[key] = body
	return body


# Where a Crisis may start on this picture: asked of standing art only, and once.
static func _study(body: Body) -> void:
	if not body.studied:
		_find_starts(body)
	if body.most_shape != shape():
		body.most_shape = shape()
		body.most = 0
		var paths := paths_of(0)
		for i in range(0, body.starts.size(), SAMPLE):
			body.most = maxi(body.most, trace(body, body.starts[i], paths).size())


static func _find_starts(body: Body) -> void:
	body.studied = true
	# A thin body has no texel two in from its edge, so the bar drops until it has some.
	for depth in range(DEEP, -1, -1):
		body.deep = _deep_texels(body, depth)
		if not body.deep.is_empty():
			break
	body.deep = _largest_patch(body.deep)
	body.starts = _well_surrounded(body)


# Every body texel at least `depth` steps in from open air: the outer ones peeled off, that many times.
static func _deep_texels(body: Body, depth: int) -> Array[Vector2i]:
	var left: Dictionary[Vector2i, bool] = {}
	for y in range(body.ink.position.y, body.ink.end.y):
		for x in range(body.ink.position.x, body.ink.end.x):
			if body.inside(x, y):
				left[Vector2i(x, y)] = true
	for peel in depth:
		var kept: Dictionary[Vector2i, bool] = {}
		for at: Vector2i in left:
			if left.has(at + NEAR[0]) and left.has(at + NEAR[1]) and left.has(at + NEAR[2]) and left.has(at + NEAR[3]):
				kept[at] = true
		left = kept
	return left.keys()


# The biggest joined-up piece of these texels: the body's own bulk. An axe or hammer head is solid
# enough to have an inside too, but only a thin handle joins it to the body, so it is a piece apart.
static func _largest_patch(texels: Array[Vector2i]) -> Array[Vector2i]:
	var left: Dictionary[Vector2i, bool] = {}
	for at in texels:
		left[at] = true
	var largest: Array[Vector2i] = []
	for at in texels:
		if not left.erase(at):
			continue
		var patch: Array[Vector2i] = [at]
		var next := 0
		while next < patch.size():
			for n: Vector2i in NEAR:
				if left.erase(patch[next] + n):
					patch.append(patch[next] + n)
			next += 1
		if patch.size() > largest.size():
			largest = patch
	return largest


# The texels with nearly as much body round them as any has. It catches the axe head _largest_patch
# cannot, one drawn against the shoulder that holds it: air still lies on most sides of it.
static func _well_surrounded(body: Body) -> Array[Vector2i]:
	# Body texels in each row to the left of each column, so a row of the disc is one subtraction.
	var wide := body.size.x + 1
	var before := PackedInt32Array()
	before.resize(wide * body.size.y)
	for y in range(body.ink.position.y, body.ink.end.y):
		for x in body.size.x:
			before[y * wide + x + 1] = before[y * wide + x] + int(body.inside(x, y))
	var counts: Array[int] = []
	var most := 0
	for at in body.deep:
		var count := 0
		for dy in range(-ROUND, ROUND + 1):
			var y := at.y + dy
			if y < 0 or y >= body.size.y:
				continue
			var half := int(sqrt(ROUND * ROUND + 1 - dy * dy))
			count += before[y * wide + mini(at.x + half + 1, body.size.x)] - before[y * wide + maxi(at.x - half, 0)]
		counts.append(count)
		most = maxi(most, count)
	var found: Array[Vector2i] = []
	for i in body.deep.size():
		if counts[i] >= ROUND_SHARE * most:
			found.append(body.deep[i])
	return found


static func _find_rim(body: Body) -> void:
	var round_ink := body.ink.grow(1).intersection(Rect2i(Vector2i.ZERO, body.size))
	for y in range(round_ink.position.y, round_ink.end.y):
		for x in range(round_ink.position.x, round_ink.end.x):
			if not body.inside(x, y) and (body.inside(x + 1, y) or body.inside(x - 1, y)
					or body.inside(x, y + 1) or body.inside(x, y - 1)):
				body.rim.append(Vector2i(x, y))


# How far the body sits from its standing place in another picture of the unit: the shift that lays
# the most of its inside on the same colours, the smallest one on a tie.
static func shift_between(home: Body, other: Body) -> Vector2i:
	if home == other:
		return Vector2i.ZERO
	if not home.shifts.has(other):
		home.shifts[other] = _find_shift(home, other)
	return home.shifts[other]


static func _find_shift(home: Body, other: Body) -> Vector2i:
	# Two canvases of different sizes are laid middle to middle and foot to foot first.
	@warning_ignore("integer_division")
	var base := Vector2i((other.size.x - home.size.x) / 2, other.size.y - home.size.y)
	var tries: Array[Vector2i] = []
	for dy in range(-SLIDE, SLIDE + 1):
		for dx in range(-SLIDE, SLIDE + 1):
			tries.append(Vector2i(dx, dy))
	tries.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector3i(a.length_squared(), a.y, a.x) < Vector3i(b.length_squared(), b.y, b.x))
	var best := base
	var fewest := home.deep.size() + 1   # how many texels miss their colour; the nearest shift wins a tie
	for by in tries:
		var missed := 0
		for i in range(0, home.deep.size(), SAMPLE):
			if not _same_colour(home, home.deep[i], other, home.deep[i] + base + by):
				missed += 1
				if missed >= fewest:
					break
		if missed < fewest:
			fewest = missed
			best = base + by
	return best


static func _same_colour(a: Body, at: Vector2i, b: Body, to: Vector2i) -> bool:
	if not b.inside(to.x, to.y):
		return false
	var i := (at.y * a.size.x + at.x) * 4
	var j := (to.y * b.size.x + to.x) * 4
	return absi(a.pixels[i] - b.pixels[j]) + absi(a.pixels[i + 1] - b.pixels[j + 1]) \
			+ absi(a.pixels[i + 2] - b.pixels[j + 2]) < 24


func _paint(art: Texture2D) -> ImageTexture:
	var body := body_of(art)
	if body == null or _home_body == null:
		return null
	var by := shift_between(_home_body, body)
	var image := Image.create(body.size.x, body.size.y, false, Image.FORMAT_RGBA8)
	for at: Vector2i in body.rim:
		image.set_pixelv(at, Color(0.0, 0.0, 1.0, 0.0))
	for at: Vector2i in _trace:
		var to := at + by
		if body.inside(to.x, to.y):
			image.set_pixelv(to, Color(float(_trace[at]) / DEPTH_SCALE, 0.0, 0.0, 0.0))
	for n: Vector2i in [Vector2i.ZERO] + NEAR:
		var to := start + by + n
		if body.inside(to.x, to.y):
			var had := image.get_pixelv(to)
			image.set_pixelv(to, Color(had.r, 1.0, 0.0, 0.0))
	return ImageTexture.create_from_image(image)
