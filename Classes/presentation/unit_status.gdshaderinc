// Every unit's own material: the light that keeps it readable in the dark (#1758), and the element state
// (#358) or Wounded condition (#965) it wears. Included by unit_status.gdshader (real sprites) and
// unit_status_ghost.gdshader (planning ghosts), which differ only in render_mode.
//
// THE FIRST HALF IS THE HAND COPY OF THE ENGINE'S OWN Sprite3D MATERIAL, sprite_material.gdshaderinc
// (shared with the wind's plant sway, #1286), and light() at the foot rests on a second copy, of how the
// engine lights it (sprite_light.gdshaderinc). Only a sprite nobody pushes to keeps the engine's own.
//
// The second half draws the state from StatusArt's effect map. Tint goes to ALBEDO, so it is lit
// with the sprite; the bright marks go to EMISSION, so they still read on a dark board. Every mark
// sits on the art's own texel grid, and time is status_time, never TIME, so a hitstop freezes it.

#include "res://Classes/presentation/sprite_material.gdshaderinc"
#include "res://Classes/presentation/sprite_light.gdshaderinc"
#include "res://Classes/presentation/snow_cap.gdshaderinc"

uniform sampler2D status_map : filter_nearest, repeat_enable;
uniform float wet = 0.0;
uniform float chill = 0.0;
uniform float icicles = 0.0;
uniform float status_time = 0.0;
uniform float status_seed = 0.0;
uniform vec4 wet_hue : source_color = vec4(0.353, 0.682, 0.91, 1.0);
uniform vec4 chill_hue : source_color = vec4(0.557, 0.827, 0.918, 1.0);
uniform float wet_tint = 0.35;
uniform float wet_streak_speed = 0.7;
uniform float wet_streak_density = 0.5;
uniform float wet_streak_glow = 0.6;
uniform float chill_tint = 0.55;
uniform float chill_sheen_period = 3.3;
uniform float chill_sheen_width = 0.045;
uniform float chill_sheen_glow = 0.6;
uniform float chill_rime_glow = 0.5;
uniform float chill_glint_rate = 0.1;
uniform float chill_glint_glow = 1.0;
uniform float icicle_min_texels = 2.0;
uniform float icicle_max_texels = 4.0;
// Wounded (#965): blood running down the body from below the face. LIT like the art, never glowing, and
// it REPLACES the colour under it rather than tinting it, so it reads on an enemy's red tint and over
// Wet's or Chilled's.
uniform float wounded = 0.0;
uniform vec4 blood_hue : source_color = vec4(0.6, 0.05, 0.07, 1.0);
uniform float blood_streak_share = 0.22;
uniform float blood_streak_start = 0.36;
uniform float blood_streak_min = 0.22;
uniform float blood_streak_max = 0.54;
// The tint's part above 1.0 (#1251), which the vertex colour cannot carry. (1, 1, 1) = none.
uniform vec3 overbright = vec3(1.0);
// The least light this sprite is lit with, less what the sky gives it (UnitBrightness, #1758). 0 = off.
uniform float fill_to = 0.0;
// How far the art's own colour is pushed out ahead of a weather that greys the picture (#1758). 1 = not.
uniform float colour_back = 1.0;
// Snow settled on the head and shoulders (#1269): a WEATHER look, not a state, so it has no glow and
// no clock. Where it lies is snow_cap.gdshaderinc's rule. frame_origin is the shown frame's top-left in
// the sampled sheet.
uniform float snow_cap = 0.0;
uniform vec4 snow_cap_hue : source_color = vec4(1.0);
uniform vec2 frame_origin = vec2(0.0);

// What the engine's reflection table says for this pixel, handed from fragment() to light().
varying float reflectance;

// StatusArt stores icicle depth as k / ICICLE_SCALE.
const float ICICLE_SCALE = 8.0;

float status_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Whether column `x` bleeds. One column in every 1 / share of them, at a place in its run picked by
// the unit's seed -- never a coin per column, which left some units with no streak at all.
bool status_bleeds(float x) {
	float first = floor(x * blood_streak_share);
	for (int k = 0; k <= 1; k++) {
		float run = first + float(k);
		float at = (run + status_hash(vec2(run, status_seed + 5.0))) / max(blood_streak_share, 0.001);
		if (floor(at) == x) {
			return true;
		}
	}
	return false;
}

// The two TINTS are mixed in display space, as the approved mockup mixed them. The same formulas run
// on linear albedo come out far stronger on dark texels -- measured, they turned the art's black
// outline mid-blue -- and an outline is what makes the silhouette read.
vec3 status_to_display(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

vec3 status_to_linear(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * sprite_billboard(MAIN_CAM_INV_VIEW_MATRIX, MODEL_MATRIX);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 tint = sprite_tint(COLOR, OUTPUT_IS_SRGB);
	vec4 art = texture(texture_albedo, UV);
	vec4 albedo_tex = art * tint;
	vec3 rgb = albedo.rgb * albedo_tex.rgb;
	// A tint brighter than the art, applied where the flat view applies it: multiplied in display
	// space and clipped at white. Skipped at (1, 1, 1), so the replica half above is untouched.
	if (any(greaterThan(overbright, vec3(1.0)))) {
		rgb = status_to_linear(min(status_to_display(rgb) * overbright, vec3(1.0)));
	}
	if (colour_back > 1.0) {
		vec3 shown = status_to_display(rgb);
		rgb = status_to_linear(clamp(mix(vec3(dot(shown, vec3(0.299, 0.587, 0.114))), shown, colour_back), 0.0, 1.0));
	}
	float alpha = albedo.a * albedo_tex.a;
	vec3 glow = vec3(0.0);

	vec2 size = vec2(textureSize(texture_albedo, 0));
	vec2 texel = floor(UV * size);
	vec4 fx = texture(status_map, (texel + 0.5) / size);
	bool body = art.a >= 0.5;
	float column = status_hash(vec2(texel.x, status_seed));

	if (body && wet > 0.0) {
		vec3 shown = status_to_display(rgb);
		vec3 hue = status_to_display(wet_hue.rgb);
		rgb = status_to_linear(mix(shown, (shown * 0.45 + hue * 0.55) * 0.9, wet_tint * wet));
		if (column < wet_streak_density) {
			float run = fract(texel.y / 8.0 - status_time * wet_streak_speed * (0.5 + 0.5 * column) + column * 7.0);
			if (run < 0.2) {
				glow += mix(wet_hue.rgb, vec3(1.0), 0.5) * (1.0 - run * 5.0) * wet_streak_glow * wet;
			}
		}
	}

	if (body && chill > 0.0) {
		vec3 frost = mix(chill_hue.rgb, vec3(1.0), 0.75);
		vec3 shown = status_to_display(rgb);
		float lum = dot(shown, vec3(0.3, 0.59, 0.11));
		rgb = status_to_linear(mix(shown, lum * status_to_display(chill_hue.rgb) * 1.28, chill_tint * chill));
		glow += frost * fx.r * chill_rime_glow * chill;
		float band = fract(status_time / max(chill_sheen_period, 0.01) + status_seed) * 1.7 - 0.35;
		if (abs(fx.b - band - fx.a * 0.3) < chill_sheen_width) {
			glow += frost * chill_sheen_glow * chill;
		}
		float glint = status_hash(texel + vec2(status_seed * 3.1, 0.0));
		if (glint < chill_glint_rate) {
			float phase = fract(status_time * 0.5 + glint * 170.0);
			if (phase < 0.08) {
				glow += vec3(1.0) * (1.0 - phase / 0.08) * chill_glint_glow * chill;
			}
		}
	}

	if (body && wounded > 0.0 && status_bleeds(texel.x)) {
		float reach = mix(blood_streak_min, blood_streak_max, status_hash(vec2(texel.x, status_seed + 9.0)));
		if (fx.b >= blood_streak_start && fx.b <= blood_streak_start + reach) {
			rgb = mix(rgb, blood_hue.rgb, wounded);
		}
	}

	if (!body && snow_cap > 0.0 && snow_settles(texel, size, frame_origin.y)) {
		rgb = snow_cap_hue.rgb;
		alpha = albedo.a * tint.a * snow_cap;
	}

	if (!body && icicles > 0.0 && fx.g > 0.0) {
		float k = floor(fx.g * ICICLE_SCALE + 0.5);
		float reach = floor(mix(icicle_min_texels, icicle_max_texels + 0.999, column) * icicles);
		if (k <= reach) {
			vec3 ice = mix(chill_hue.rgb, vec3(1.0), 0.55);
			rgb = ice;
			alpha = albedo.a * tint.a;
			glow += (k >= reach ? vec3(1.0) : ice) * 0.4 * icicles;
		}
	}

	ALBEDO = rgb;
	EMISSION = glow;
	METALLIC = metallic;
	SPECULAR = specular;
	ROUGHNESS = roughness;
	ALPHA *= alpha;
	reflectance = sprite_rough_reflectance(clamp(dot(NORMAL, VIEW), 0.0001, 1.0));
}

// Lit as the engine lights it, until the light aimed at units alone (UnitLight) comes round: the one
// NEGATIVE light in the game, so nothing else can be taken for it. By then the sun and an aurora are in
// DIFFUSE_LIGHT, shadow included, and what they fell short of is made up. Fire, lamps and a strike come
// after it (UnitLight keeps that order), so they still add on top.
void light() {
	if (LIGHT_COLOR.r < 0.0) {
		if (fill_to > 0.0) {
			DIFFUSE_LIGHT += vec3(max(fill_to - dot(DIFFUSE_LIGHT, vec3(0.2126, 0.7152, 0.0722)), 0.0));
		}
	} else {
		sprite_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, LIGHT_IS_DIRECTIONAL, ATTENUATION, SPECULAR_AMOUNT,
				ALBEDO, ROUGHNESS, METALLIC, specular, reflectance, DIFFUSE_LIGHT, SPECULAR_LIGHT);
	}
}
