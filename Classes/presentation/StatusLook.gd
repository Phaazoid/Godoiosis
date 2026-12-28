extends Object
class_name StatusLook

# What an element state, the Wounded condition (#965) or a Crisis (#1094) LOOKS like worn on a unit's
# sprite (#358), and the outline every sprite wears (#1758): every value those shaders are told, as a
# `static var` with a Game-tab row on the Elemental page (the outline's are on Unit HUD). Nobody should disagree about a status read between boards, so these are
# game constants rather than a look preset.
#
# The HUES are deliberately absent. `ElementPalette.color_for_state` is already the answer to what
# colour a state is, so tuning Water or Ice under Element colours moves this too. Blood's is here,
# because Wounded is no element and nothing else answers for it.
#
# `push` is the one door from these values to a material. UnitMirror calls it every frame for every
# sprite wearing a state, which is why no knob here needs a sweep: there is no stale copy to reach.
# The world half's values (slice 2) are read the same way, by StatusWorld and StatusParticles.

static var status_fade_time := 0.5        # seconds a state takes to fade in or out
static var icicle_grow_time := 1.0        # seconds an icicle takes to grow to full length
static var icicle_min_texels := 2.0
static var icicle_max_texels := 4.0

static var wet_tint := 0.35               # how far the body takes the water hue
static var wet_streak_speed := 0.7        # rows per second a drip streak runs down, over 8-row runs
static var wet_streak_density := 0.5      # the share of the art's columns that carry a streak
static var wet_streak_glow := 0.6

static var chill_tint := 0.55             # how far the body takes the ice hue, desaturated
static var chill_sheen_period := 3.3      # seconds between one sheen pass and the next
static var chill_sheen_width := 0.045     # band thickness, as a fraction of the body's height
static var chill_sheen_glow := 0.6
static var chill_rime_glow := 0.5
static var chill_glint_rate := 0.1        # the share of body texels that ever twinkle
static var chill_glint_glow := 1.0

# The world half (slice 2): what a worn state throws off the body, and the damp patch a Wet unit
# leaves under it (a ground-only Decal; UnitMirror spreads and dries it). Read by StatusWorld and
# StatusParticles every frame, so these need no sweep either.
static var wet_drip_rate := 1.2           # drips a second from a fully Wet unit
static var wet_drip_fall_time := 0.36     # seconds from the overhang to the ground
static var wet_drip_length := 3.0         # texels
static var wet_drip_alpha := 0.81
static var wet_drip_whiten := 0.0        # how far a drip is lifted from the Water hue toward white
static var wet_splash_count := 11
static var wet_splash_speed := 1.25
static var wet_splash_rise := 0.45         # how much of the splash's speed goes up rather than out
static var wet_splash_gravity := 6.5
static var wet_splash_time := 0.25
static var wet_blot_size := 0.95           # the damp patch across, as a share of a cell, fully spread
static var wet_blot_darkness := 0.93      # how much of the ground's own colour the patch replaces
static var wet_blot_tint := 0.97           # how far the patch leans from black to the Water hue
static var wet_blot_spread_time := 1.8    # seconds to spread once the unit is wet
static var wet_blot_dry_time := 7.1       # seconds to dry once it is not
static var wet_ripple_time := 0.6         # seconds a ring takes to spread through the patch from a landed drip
static var wet_ripple_reach := 3.0        # the ring's widest radius, in the patch's own texels
static var wet_ripple_light := 0.8        # how far a new ring is lifted from the patch's colour toward white

static var chill_mist_rate := 4.0         # puffs a second from a fully Chilled unit
static var chill_mist_life := 1.6         # seconds a puff takes to sink from the body to the ground
static var chill_mist_drift := 0.18       # world units a puff wanders out from the body as it sinks
static var chill_mist_size := 3.0         # texels
static var chill_mist_alpha := 0.35
static var chill_whiten := 0.6            # how far mist and breath are lifted from the Ice hue
static var chill_breath_period := 2.6
static var chill_breath_count := 4
static var chill_breath_speed := 0.35
static var chill_breath_life := 1.0
static var chill_breath_size := 2.0       # texels
static var chill_breath_alpha := 0.6
static var chill_breath_x := 0.7          # the anchor, as a share of the ink box across the UNFLIPPED art
static var chill_breath_y := 0.2          # ...and down from the top of the ink

# A unit that went down this battle and stands again (#965): red streaks down the body, drops falling
# off the same overhangs Wet drips from, and a spatter fixed on the ground under it. It fades on
# status_fade_time like a state.
static var blood_hue := Color(0.6, 0.05, 0.07)
static var blood_streak_share := 0.22     # the share of the art's columns that bleed
static var blood_streak_start := 0.36     # where a streak begins, as a share of the body's height down
static var blood_streak_min := 0.22       # how far a streak runs from there, as the same share
static var blood_streak_max := 0.54
static var blood_drop_rate := 1.2         # drops a second
static var blood_drop_fall_time := 0.36   # seconds from the overhang to the ground
static var blood_drop_length := 2.0       # texels
static var blood_spatter_size := 0.62     # the ground mark across, as a share of a cell
static var blood_spatter_darkness := 0.95 # how much of the ground's own colour it replaces
static var blood_spatter_shade := 0.68    # how bright its blood is beside the blood on the body

# A unit in Crisis (#1094): veins of light on the body that beat like a heart. CrisisVeins traces them
# and unit_crisis.gdshader draws them. The three colour sets go by the unit's main element.
static var crisis_rate := 52.0            # heartbeats a minute
static var crisis_second := 0.75          # how strong the second half of the thump-thump is
static var crisis_flash := 0.85           # how strongly the outline lights on a beat
static var crisis_count := 9
static var crisis_reach := 13             # texels from where they start
static var crisis_wander := 1.7           # how crooked, in radians
static var crisis_rest := 0.62            # how much of a vein shows between beats
static var crisis_speed := 26.0           # texels a second the light runs down them
static var crisis_length := 4.0           # texels of a vein lit at once
static var crisis_heart := 0.45           # the glow where they start
static var crisis_dim := 0.22             # how far the body darkens under them
static var crisis_violet := Color(0.7294, 0.3843, 1.0, 1.0)
static var crisis_violet_pulse := Color(0.949, 0.8706, 1.0, 1.0)
static var crisis_blue := Color(0.4941, 0.8706, 1.0, 1.0)
static var crisis_blue_pulse := Color(1.0, 1.0, 1.0, 1.0)
static var crisis_crimson := Color(1.0, 0.2039, 0.2745, 1.0)
static var crisis_crimson_pulse := Color(1.0, 0.8863, 0.8392, 1.0)

# The pale line round every unit (#1758), so a body stands out from the board. It holds one strength while
# a dark band climbs it from feet to head, then rests; every unit's band climbs together, so the board
# stays calm. The band is what shows on snow, where a pale line has nothing to stand out from.
static var outline_color := Color(0.94, 0.91, 0.8, 1.0)
static var outline_strength := 0.9
static var outline_climb := 1.2           # seconds the band takes from the feet to the head
static var outline_rest := 1.0            # seconds before the next one
static var outline_band_height := 0.6     # the band's soft edges included, as a share of the body's height
static var outline_band_darkness := 1.0   # 1 = near black
const NO_BAND := -1000.0

# A downed body the ice holds (#1506): FrozenInIce's ring of glass crystals and the faint copy of the
# body drawn over it. Read every frame by FrozenInIce.advance, so no sweep. The face hue is Ice's.
static var in_ice_grow_time := 0.6        # seconds the crystals take to grow in, and to shrink back out
static var in_ice_size := 1.0             # the ring's scale; 1 reaches about a third of a cell out
static var in_ice_face_alpha := 0.16      # a crystal face turned to the camera
static var in_ice_edge_alpha := 0.95      # ...and its edge, seen side-on
static var in_ice_edge_sharpness := 1.4   # how quickly a face turns to edge as it turns away
static var in_ice_edge_color := Color(0.12, 0.28, 0.5)
static var in_ice_glow := 0.12            # the Ice hue, glowing, so the ring reads on a night board
static var in_ice_body_alpha := 0.5       # the copy of the body drawn over the ice
static var in_ice_body_tint := 0.3        # how far that copy leans from white to the Ice hue


static func push(material: ShaderMaterial, wet: float, chill: float, icicles: float, clock: float,
		seed: float, wounded := 0.0) -> void:
	material.set_shader_parameter("wet", wet)
	material.set_shader_parameter("chill", chill)
	material.set_shader_parameter("icicles", icicles)
	material.set_shader_parameter("status_time", clock)
	material.set_shader_parameter("status_seed", seed)
	material.set_shader_parameter("wet_hue", ElementPalette.color_for_state(Elemental.State.WET))
	material.set_shader_parameter("chill_hue", ElementPalette.color_for_state(Elemental.State.CHILLED))
	material.set_shader_parameter("wet_tint", wet_tint)
	material.set_shader_parameter("wet_streak_speed", wet_streak_speed)
	material.set_shader_parameter("wet_streak_density", wet_streak_density)
	material.set_shader_parameter("wet_streak_glow", wet_streak_glow)
	material.set_shader_parameter("chill_tint", chill_tint)
	material.set_shader_parameter("chill_sheen_period", chill_sheen_period)
	material.set_shader_parameter("chill_sheen_width", chill_sheen_width)
	material.set_shader_parameter("chill_sheen_glow", chill_sheen_glow)
	material.set_shader_parameter("chill_rime_glow", chill_rime_glow)
	material.set_shader_parameter("chill_glint_rate", chill_glint_rate)
	material.set_shader_parameter("chill_glint_glow", chill_glint_glow)
	material.set_shader_parameter("icicle_min_texels", icicle_min_texels)
	material.set_shader_parameter("icicle_max_texels", icicle_max_texels)
	material.set_shader_parameter("wounded", wounded)
	material.set_shader_parameter("blood_hue", blood_hue)
	material.set_shader_parameter("blood_streak_share", blood_streak_share)
	material.set_shader_parameter("blood_streak_start", blood_streak_start)
	material.set_shader_parameter("blood_streak_min", blood_streak_min)
	material.set_shader_parameter("blood_streak_max", blood_streak_max)


# Where the band on every unit's outline is at this moment of the status clock: its middle as a share of
# the body's height, 0 the feet and 1 the head, or NO_BAND while it rests. It starts and ends just clear of
# the body, so it never pops in or out. `steady` is the player's no-flashing setting: no band at all.
static func outline_band(clock: float, steady: bool) -> float:
	if steady or outline_climb <= 0.0:
		return NO_BAND
	var at := fposmod(clock, outline_climb + maxf(outline_rest, 0.0))
	if at >= outline_climb:
		return NO_BAND
	var clear := outline_band_height * 0.5
	return lerpf(-clear, 1.0 + clear, at / outline_climb)


static func push_outline(material: ShaderMaterial, strength: float, band: float) -> void:
	material.set_shader_parameter("outline_hue", outline_color)
	material.set_shader_parameter("outline_strength", strength)
	material.set_shader_parameter("band_at", band)
	material.set_shader_parameter("band_height", outline_band_height)
	material.set_shader_parameter("band_darkness", outline_band_darkness)


# The two colours of a Crisis, by the unit's main element: the vein, then the light that runs down it.
# Shock and Corrosion are never a character's own element (Elemental.SIGIL_ELEMENTS), so they fall in
# with Aether and no element at all.
static func crisis_hues(element: Elemental.Element) -> PackedColorArray:
	match element:
		Elemental.Element.WATER, Elemental.Element.AIR, Elemental.Element.ICE:
			return [crisis_blue, crisis_blue_pulse]
		Elemental.Element.FIRE, Elemental.Element.EARTH, Elemental.Element.HEAT:
			return [crisis_crimson, crisis_crimson_pulse]
	return [crisis_violet, crisis_violet_pulse]


# Seconds into this unit's heartbeat (x) and how strong the thump is (y). `seed` sets each unit on its
# own beat, so a line of them never flashes together. `steady` is the player's no-flashing setting:
# resting veins, no running light, and an outline that stays on.
static func crisis_beat(clock: float, seed: float, steady: bool) -> Vector2:
	if steady:
		return Vector2(-1000.0, 0.5)
	var every := 60.0 / maxf(crisis_rate, 1.0)
	var at := fposmod(clock + seed * every, every)
	var first := (at - 0.1) / 0.07
	var after := (at - 0.1 - crisis_gap()) / 0.08
	return Vector2(at, maxf(exp(-first * first), crisis_second * exp(-after * after)))


static func crisis_gap() -> float:
	return minf(0.26, 60.0 / maxf(crisis_rate, 1.0) * 0.3)


static func push_crisis(material: ShaderMaterial, level: float, clock: float, seed: float,
		element: Elemental.Element, steady: bool) -> void:
	var hues := crisis_hues(element)
	var beat := crisis_beat(clock, seed, steady)
	material.set_shader_parameter("crisis", level)
	material.set_shader_parameter("steady", 1.0 if steady else 0.0)
	material.set_shader_parameter("beat_at", beat.x)
	material.set_shader_parameter("beat", beat.y)
	material.set_shader_parameter("beat_gap", crisis_gap())
	material.set_shader_parameter("vein_hue", hues[0])
	material.set_shader_parameter("pulse_hue", hues[1])
	material.set_shader_parameter("vein_rest", crisis_rest)
	material.set_shader_parameter("vein_speed", crisis_speed)
	material.set_shader_parameter("vein_length", crisis_length)
	material.set_shader_parameter("vein_second", crisis_second)
	material.set_shader_parameter("vein_heart", crisis_heart)
	material.set_shader_parameter("vein_flash", crisis_flash)
	material.set_shader_parameter("body_dim", crisis_dim)
