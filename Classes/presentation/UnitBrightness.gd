extends RefCounted
class_name UnitBrightness

# How bright units are kept (#1758): one game-wide minimum that holds in every mood and weather, and how
# much light a unit must be given to reach it. battle3d asks once a frame, UnitMirror hands the answer to
# every sprite, and unit_status.gdshaderinc adds what that sprite's own sun and shadow fell short of, so
# nothing here knows which way the camera looks or who stands in the shade.
#
# It is worked out, never read back off the screen: the sum follows a unit's clothes through what Godot
# 4.7.1 does to them -- its procedural sky as ambient light, the haze's absorption, tonemap.glsl's five
# curves, the mood's colour adjustment -- and then the weather's own grade (weather_grade.gdshader).
# HAND COPIES all, so after an engine upgrade re-run tools/unit_brightness/, which measures drawn units
# against this.
#
# TWO THINGS IT LEAVES OUT ON PURPOSE. The haze lying OVER a unit lifts its brightness without making it
# easier to see, so it does not count toward the minimum. And lightning's glow in the sky: the caller
# passes the sky's RESTING energy, or a strike would lower the top-up and cancel its own flash on units.
# A blizzard's white bands are not in the sum either, so units there read a little brighter than asked.

static var minimum_brightness := 60.0   # 0..255, what a unit's clothes average on screen at the least; 0 = off
static var colour_kept := 0.5           # how much of the colour a weather greys away is put back, 0..1

# A unit's clothes: the body pixels of every map sprite a file in Resources/Units names, darkest to
# palest, cut into equal eighths and each averaged, in linear light. MEASURED, by
# tools/unit_brightness/ with `-- only=clothes`, and FIXED rather than read off the board, so the light never
# jumps as units come and go. Re-measure when the cast's art is replaced.
const CLOTHES: Array[Vector3] = [
	Vector3(0.0000, 0.0000, 0.0000),
	Vector3(0.0000, 0.0000, 0.0000),
	Vector3(0.0021, 0.0015, 0.0015),
	Vector3(0.0733, 0.0206, 0.0242),
	Vector3(0.1119, 0.0687, 0.1170),
	Vector3(0.1690, 0.1405, 0.1815),
	Vector3(0.3492, 0.3274, 0.2783),
	Vector3(0.7056, 0.6406, 0.5605),
]
const LUMA := Vector3(0.299, 0.587, 0.114)                # brightness as the weather grade counts it
const LIGHT_LUMA := Vector3(0.2126, 0.7152, 0.0722)       # ...and light, as the shader does
const MOST := 8.0                # no unit is ever lit harder than this, whatever a mood asks
const SKY_BANDS := 32

var _asked: Array = []
var _at_the_eye := 0.0
var _sky := 0.0


# What each unit's shader fills up to now: the light the minimum takes, less the sky's share. Solved again
# only when the mood, the weather's grade or a knob moved; the camera's distance costs one exp().
func fill(environment: Environment, resting_sky: float, distance: float, grade: WeatherGrade) -> float:
	var asked := _asked_of(environment, grade)
	if asked != _asked:
		_asked = asked
		_at_the_eye = light_at_the_eye(environment, grade, minimum_brightness)
		_sky = sky_light(environment)
	return topped_up(_at_the_eye, clear_air(environment, distance), _sky * resting_sky)


# The same in one step and keeping nothing, for a case or a tool.
static func fill_for(environment: Environment, resting_sky: float, distance: float, grade: WeatherGrade,
		least: float) -> float:
	return topped_up(light_at_the_eye(environment, grade, least), clear_air(environment, distance),
			sky_light(environment) * resting_sky)


static func topped_up(at_the_eye: float, through: float, sky: float) -> float:
	return maxf(at_the_eye / maxf(through, 0.01) - sky, 0.0)


# How far the art's colour is pushed out ahead of a weather that greys the picture. The weather's greying
# alone: a mood that is grey is meant to be.
static func colour_back(grade: WeatherGrade) -> float:
	return maxf(1.0 + (1.0 / clampf(grade.saturation, 0.05, 1.0) - 1.0) * colour_kept, 1.0)


# The light that must reach the camera off a unit for its clothes to average `least`.
static func light_at_the_eye(environment: Environment, grade: WeatherGrade, least: float) -> float:
	if least <= 0.0:
		return 0.0
	var low := 0.0
	var high := MOST
	for i in 12:
		var half := (low + high) * 0.5
		if brightness(environment, grade, half) < least:
			low = half
		else:
			high = half
	return high


# What the clothes average on screen, 0..255, under white light of this strength.
static func brightness(environment: Environment, grade: WeatherGrade, light: float) -> float:
	var sum := 0.0
	for cloth in CLOTHES:
		sum += _graded(_developed(cloth * light, environment), grade).dot(LUMA)
	return sum / CLOTHES.size() * 255.0


# The share of a unit's light the mood's haze lets through to a camera this far off. The density is the one
# the rig derives for that distance (#1766).
static func clear_air(environment: Environment, distance: float) -> float:
	return exp(-environment.volumetric_fog_density * distance) if environment.volumetric_fog_enabled else 1.0


# What a sprite standing upright gets from the sky at rest, which is the board's only ambient light: the
# procedural sky averaged over the half it faces, by height alone, since a gradient sky has no sides.
static func sky_light(environment: Environment) -> float:
	var sky := environment.sky.sky_material as ProceduralSkyMaterial if environment.sky != null else null
	if sky == null:
		return 0.0
	var top := _linear(sky.sky_top_color) * sky.sky_energy_multiplier
	var horizon := _linear(sky.sky_horizon_color) * sky.sky_energy_multiplier
	var bottom := _linear(sky.ground_bottom_color) * sky.ground_energy_multiplier
	var ground := _linear(sky.ground_horizon_color) * sky.ground_energy_multiplier
	var sum := Vector3.ZERO
	var weight := 0.0
	for i in SKY_BANDS:
		var up := -1.0 + (i + 0.5) * 2.0 / SKY_BANDS
		var share := sqrt(1.0 - up * up)
		sum += share * (top.lerp(horizon, pow(1.0 - up, 0.6 / sky.sky_curve)) if up >= 0.0
				else bottom.lerp(ground, pow(1.0 + up, 0.6 / sky.ground_curve)))
		weight += share
	return (sum / weight).dot(LIGHT_LUMA)


# Everything the solve reads, the grade in steps too small to see, so a weather's fade settles.
static func _asked_of(environment: Environment, grade: WeatherGrade) -> Array:
	var sky := environment.sky.sky_material as ProceduralSkyMaterial if environment.sky != null else null
	var asked := [minimum_brightness, environment.tonemap_mode, environment.tonemap_exposure, environment.tonemap_white,
			environment.tonemap_agx_contrast, environment.adjustment_enabled, environment.adjustment_brightness,
			environment.adjustment_contrast, environment.adjustment_saturation, grade.shows(),
			snappedf(grade.saturation, 0.004), snappedf(grade.brightness, 0.004),
			grade.tint.to_rgba32()]
	if sky != null:
		asked.append_array([sky.sky_top_color, sky.sky_horizon_color, sky.ground_bottom_color,
				sky.ground_horizon_color, sky.sky_energy_multiplier, sky.ground_energy_multiplier,
				sky.sky_curve, sky.ground_curve])
	return asked


static func _linear(color: Color) -> Vector3:
	var linear := color.srgb_to_linear()
	return Vector3(linear.r, linear.g, linear.b)


# --- Godot's picture settings: tonemap.glsl, and environment_storage.cpp's numbers for it -------------

static func _developed(scene: Vector3, environment: Environment) -> Vector3:
	var c := scene * environment.tonemap_exposure
	var white := maxf(environment.tonemap_white, 1.0)
	match environment.tonemap_mode:
		Environment.TONE_MAPPER_REINHARDT:
			c = _each(c, func(x: float) -> float: return x * (1.0 + x / (white * white)) / (1.0 + x))
		Environment.TONE_MAPPER_FILMIC:
			c = _each(c, _filmic) / _filmic(white)
		Environment.TONE_MAPPER_ACES:
			c = _aces(c) / _aces_curve(white * 1.8)
		Environment.TONE_MAPPER_AGX:
			c = _agx(c, environment.tonemap_agx_contrast, maxf(environment.tonemap_white, 2.0))
	c = _each(c, _to_display)
	if environment.adjustment_enabled:
		c *= environment.adjustment_brightness
		c = Vector3.ONE * 0.5 + (c - Vector3.ONE * 0.5) * environment.adjustment_contrast
		var grey := Vector3.ONE * (c.x + c.y + c.z) / 3.0
		c = grey + (c - grey) * environment.adjustment_saturation
	return c.clampf(0.0, 1.0)


static func _each(c: Vector3, curve: Callable) -> Vector3:
	return Vector3(curve.call(c.x), curve.call(c.y), curve.call(c.z))


static func _to_display(x: float) -> float:
	return 12.92 * x if x < 0.0031308 else 1.055 * pow(x, 1.0 / 2.4) - 0.055


static func _filmic(x: float) -> float:
	return (x * (0.88 * x + 0.06) + 0.002) / (x * (0.88 * x + 0.6) + 0.06) - 0.01 / 0.3


static func _aces_curve(x: float) -> float:
	return (x * (x + 0.0245786) - 0.000090537) / (x * (0.983729 * x + 0.432951) + 0.238081)


static func _aces(c: Vector3) -> Vector3:
	c *= 1.8
	c = _each(Vector3(c.dot(Vector3(0.59719, 0.35458, 0.04823)), c.dot(Vector3(0.07600, 0.90834, 0.01566)),
			c.dot(Vector3(0.02840, 0.13383, 0.83777))), _aces_curve)
	return Vector3(c.dot(Vector3(1.60475, -0.53108, -0.07367)), c.dot(Vector3(-0.10208, 1.10813, -0.00605)),
			c.dot(Vector3(-0.00327, -0.07276, 1.07602)))


static func _agx(c: Vector3, contrast: float, white: float) -> Vector3:
	const GREY := 0.18
	var toe := (1.0 / GREY - 1.0) * pow(GREY, contrast)
	var over := pow(GREY, contrast) + toe
	var slope := contrast * pow(GREY, contrast - 1.0) * toe / (over * over)
	var reach := (white - GREY) * (white - GREY) / (1.0 - GREY) * slope
	var curve := func(x: float) -> float:
		if x < GREY:
			var t := pow(x, contrast)
			return t / (t + toe)
		var s := slope * (x - GREY)
		return s * (1.0 + (x - GREY) / reach) / (1.0 + s / (1.0 - GREY)) + GREY
	c = Vector3(0.544814746488245, 0.140416948464053, 0.0888104196149096) * c.x \
			+ Vector3(0.373787398372697, 0.754137554567394, 0.178871756420858) * c.y \
			+ Vector3(0.0813978551390581, 0.105445496968552, 0.732317823964232) * c.z
	c = _each(c, curve).min(Vector3.ONE)
	return Vector3(1.96488741169489, -0.299313364904742, -0.164352742528393) * c.x \
			+ Vector3(-0.855988495690215, 1.32639796461980, -0.238183969428088) * c.y \
			+ Vector3(-0.108898916004672, -0.0270845997150571, 1.40253671195648) * c.z


# --- The weather's grade, weather_grade.gdshader less its bands ---------------------------------------

static func _graded(c: Vector3, grade: WeatherGrade) -> Vector3:
	if not grade.shows():
		return c
	var level := c.dot(LUMA)
	c = (Vector3.ONE * level).lerp(c, grade.saturation) * grade.brightness
	return c.lerp(Vector3(grade.tint.r, grade.tint.g, grade.tint.b) * level * 1.15, grade.tint.a) \
			.clampf(0.0, 1.0)
