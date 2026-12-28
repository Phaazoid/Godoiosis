// The pale line round every unit (#1758), one texel wide on the art's own grid, so a body stands out
// from the board whatever the light. Laid over the sprite as its material_overlay, with the Crisis
// veins chained on top where a unit wears both (UnitSprite3D._sync_overlay is the slot's one writer).
//
// Unshaded and past the fog, so a dark board or bad weather cannot dim it. It draws on OPEN texels only
// and never on the art, so the sprite under it is untouched. A dark band climbs it from the feet to the
// head and then rests, so it moves on pale ground as well as dark; where the band is at this moment is
// StatusLook.outline_band's answer.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled, shadows_disabled;

#include "res://Classes/presentation/sprite_material.gdshaderinc"
#include "res://Classes/presentation/snow_cap.gdshaderinc"

uniform vec4 outline_hue : source_color = vec4(0.94, 0.91, 0.8, 1.0);
uniform float outline_strength = 0.0;
// The band's middle as a share of the body's height, 0 the feet and 1 the head; far outside it, no band.
uniform float band_at = -1000.0;
uniform float band_height = 0.6;
uniform float band_darkness = 1.0;
// The body's own rows in the sampled sheet: its top row, then how many. The canvas round it is mostly air.
uniform vec2 body_rows = vec2(0.0, 1.0);
// The shown frame, in the sampled sheet's texels: frames sit side by side on a sheet, so a neighbour
// past the edge is another frame's body and counts as open air.
uniform vec2 frame_origin = vec2(0.0);
uniform vec2 frame_size = vec2(0.0);
uniform float snow_cap = 0.0;   // how much snow lies on this unit; the line gives way to it

const vec3 BAND_HUE = vec3(0.004, 0.003, 0.009);   // near black, linear
const float BAND_SOLID = 0.55;                      // how much of the band is fully dark; the rest fades

bool ink(vec2 texel) {
	vec2 at = texel - frame_origin;
	if (any(lessThan(at, vec2(0.0))) || any(greaterThanEqual(at, frame_size))) {
		return false;
	}
	return texelFetch(texture_albedo, ivec2(texel), 0).a >= 0.5;
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * sprite_billboard(MAIN_CAM_INV_VIEW_MATRIX, MODEL_MATRIX);
}

void fragment() {
	vec2 size = vec2(textureSize(texture_albedo, 0));
	vec2 texel = floor(UV * size);
	float a = 0.0;
	// An open texel with the body on one of its four sides. This is the rule for the LINE; the rule for the
	// Crisis FLASH is CrisisVeins._find_rim, which bakes the same ring into its picture's B. Two spellings
	// because only a unit in Crisis has that picture. Keep them one ring, so the flash lands on the line.
	if (!ink(texel) && (ink(texel + vec2(1.0, 0.0)) || ink(texel - vec2(1.0, 0.0))
			|| ink(texel + vec2(0.0, 1.0)) || ink(texel - vec2(0.0, 1.0)))) {
		a = outline_strength;
		if (snow_cap > 0.0 && snow_settles(texel, size, frame_origin.y)) {
			a *= 1.0 - snow_cap;
		}
	}
	float up = (body_rows.x + body_rows.y - texel.y - 0.5) / body_rows.y;
	float reach = max(band_height * 0.5, 0.001);
	float band = 1.0 - smoothstep(reach * BAND_SOLID, reach, abs(up - band_at));
	ALBEDO = mix(outline_hue.rgb, BAND_HUE, band * band_darkness);
	ALPHA = a * COLOR.a;
}
