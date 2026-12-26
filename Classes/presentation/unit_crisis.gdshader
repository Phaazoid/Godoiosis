// A unit in Crisis (#1094): glowing veins on the body that light up outward with every heartbeat, and
// the body's outline flashing on the beat. Laid over the sprite as its material_overlay, off
// CrisisVeins' picture, on the art's own texel grid.
//
// Unshaded and past the fog, so a dark board or bad weather cannot dim it, and blended OVER the art
// rather than added to it, so pale art cannot wash it out. An overlay also casts no shadow and needs
// no status material, so Crisis stacks with whatever else the unit wears by simply lying on top.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled, shadows_disabled;

#include "res://Classes/presentation/sprite_material.gdshaderinc"

uniform sampler2D vein_picture : filter_nearest, repeat_disable;
uniform vec2 frame_origin = vec2(0.0);   // the shown frame's top-left in the sampled sheet
uniform float crisis = 0.0;
// Seconds since this unit's beat began, how strong the thump is now, and the wait between its two halves.
uniform float beat_at = 0.0;
uniform float beat = 0.0;
uniform float beat_gap = 0.26;
uniform float steady = 0.0;   // 1 = no flashing: the outline stays on instead of beating
uniform vec4 vein_hue : source_color = vec4(0.729, 0.384, 1.0, 1.0);
uniform vec4 pulse_hue : source_color = vec4(0.949, 0.871, 1.0, 1.0);
uniform float vein_rest = 0.62;
uniform float vein_speed = 26.0;
uniform float vein_length = 4.0;
uniform float vein_second = 0.75;
uniform float vein_heart = 0.45;
uniform float vein_flash = 0.85;
uniform float body_dim = 0.22;

// CrisisVeins.DEPTH_SCALE.
const float DEPTH_SCALE = 32.0;

// The mock mixed its colours in display space, and the board blends in linear light, where the same
// share of a bright colour over a dark one comes out far brighter. This is the share that lands close.
float share(float a) {
	return pow(clamp(a, 0.0, 1.0), 1.6);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * sprite_billboard(MAIN_CAM_INV_VIEW_MATRIX, MODEL_MATRIX);
}

void fragment() {
	vec2 texel = floor(UV * vec2(textureSize(texture_albedo, 0)));
	vec4 mark = texelFetch(vein_picture, ivec2(texel - frame_origin), 0);
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (texture(texture_albedo, UV).a >= 0.5) {
		// Darkening in display space by d is this much black in linear light.
		a = 1.0 - pow(1.0 - body_dim, 2.2);
		float d = floor(mark.r * DEPTH_SCALE + 0.5);
		if (d > 0.0) {
			float wide = max(vein_length * vein_length, 0.01);
			float first = d - beat_at * vein_speed;
			float after = d - (beat_at - beat_gap) * vein_speed;
			float w = clamp(exp(-first * first / wide) + 0.8 * vein_second * exp(-after * after / wide), 0.0, 1.0);
			rgb = mix(vein_hue.rgb, pulse_hue.rgb, w);
			a = share(mix(vein_rest, 1.0, w));
		}
		if (mark.g > 0.5) {
			float h = share(vein_heart * (1.0 + 1.2 * beat));
			float both = 1.0 - (1.0 - a) * (1.0 - h);
			rgb = mix(rgb * a, pulse_hue.rgb, h) / max(both, 0.001);
			a = both;
		}
	} else if (mark.b > 0.5 && beat > 0.25) {
		rgb = vein_hue.rgb;
		a = vein_flash * beat;   // no share() here: a thin crimson line over grass turns tan, not red
		if (steady > 0.5) {
			// Softened by dimming the colour, not by thinning it: half-clear crimson over grass is tan.
			rgb *= beat;
			a = vein_flash;
		}
	}
	ALBEDO = rgb;
	ALPHA = a * crisis * COLOR.a;
}
