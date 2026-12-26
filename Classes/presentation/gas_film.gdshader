// The film a gas lays on its tiles (#1460, #1538): whole cells, exactly, in the gas's own colour, stronger the
// thicker it is, with its own faint marks (the held-Alt floor's) and a line round the outside of the patch only. It lies on the ground under the markings and
// the units, and it is drawn between the shimmer's two halves, so it never wavers. Where two gases share a cell
// their colours blend and their lines take turns in dashes. A gas that strikes lights its own cells.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D cells_tex : filter_nearest;       // R kinds held, A staged (GasMirror)
uniform sampler2DArray amount_tex : filter_nearest; // one layer per kind
uniform vec4 board_rect;                            // x, z, w, h in cells
uniform float art_pixels = 32.0;                    // per cell
uniform float max_level = 3.0;
uniform int kind_count = 0;
// Sized to the kind cap, eight. Colours arrive linear, as the floor's do.
uniform vec4 colors[8];                             // rgb, opacity when thick
uniform vec4 shapes[8];                             // thin's share, the line's opacity, its width in art pixels, the marks' opacity
uniform vec4 palettes[32];                          // kind * 4: light, mid, dark, ink; a mark is light or ink
uniform int patterns[8];                            // GasLook.FloorPattern
uniform vec4 strikes_by_kind[8];                    // how brightly a strike lights it, thin's share of that, 0, 0
uniform vec4 strikes[16];                           // xyz, strength now
uniform int strike_count = 0;
uniform float strike_radius = 1.7;
uniform float steady_glow = 0.0;                    // photosensitivity: this on every striking cell, and no strikes

const float DASH = 4.0;                             // art pixels a shared line gives each gas
const float LINE_LIFT = 0.35;                       // how far toward white the line stands off its film

#include "res://Classes/presentation/gas_pattern.gdshaderinc"

varying vec3 world;
varying vec4 light;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	light = COLOR;
}

uvec4 bits_at(ivec2 cell) {
	if (cell.x < 0 || cell.y < 0 || cell.x >= int(board_rect.z) || cell.y >= int(board_rect.w)) {
		return uvec4(0u);
	}
	return uvec4(round(texelFetch(cells_tex, cell, 0) * 255.0));
}

void fragment() {
	vec2 local = world.xz - board_rect.xy;
	ivec2 cell = ivec2(floor(local));
	uvec4 own = bits_at(cell);
	vec2 at = floor((local - vec2(cell)) * art_pixels) + 0.5;
	ivec2 px = ivec2(floor(local * art_pixels));
	float sides[4] = float[](at.y, at.x, art_pixels - at.x, art_pixels - at.y);
	uvec4 near[4] = uvec4[](bits_at(cell + ivec2(0, -1)), bits_at(cell + ivec2(-1, 0)),
		bits_at(cell + ivec2(1, 0)), bits_at(cell + ivec2(0, 1)));
	int films = 0;
	for (int k = 0; k < kind_count; k++) {
		films += (own.r & (1u << uint(k))) != 0u && colors[k].a > 0.0 ? 1 : 0;
	}
	if (films == 0) {
		discard;
	}
	int turn = int(floor((at.x + at.y) / DASH)) % films;
	float flash = 0.0;
	for (int i = 0; i < strike_count; i++) {
		float reach = clamp(1.0 - length(strikes[i].xz - world.xz) / strike_radius, 0.0, 1.0);
		flash += strikes[i].w * reach * reach;
	}
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	float clear = 1.0;
	int nth = 0;
	for (int k = 0; k < kind_count; k++) {
		uint bit = 1u << uint(k);
		if ((own.r & bit) == 0u || colors[k].a <= 0.0) {
			continue;
		}
		float level = max(round(texelFetch(amount_tex, ivec3(cell, k), 0).r * max_level), 1.0);
		float up = clamp((level - 1.0) / max(max_level - 1.0, 1.0), 0.0, 1.0);
		float a = colors[k].a * mix(shapes[k].x, 1.0, up);
		vec3 rgb = colors[k].rgb;
		float to_edge = 1e3;
		for (int i = 0; i < 4; i++) {
			if ((near[i].r & bit) == 0u || near[i].a != own.a) {
				to_edge = min(to_edge, sides[i]);
			}
		}
		if (to_edge < shapes[k].z && nth == turn) {
			rgb = mix(rgb, vec3(1.0), LINE_LIFT);
			a = 1.0 - (1.0 - a) * (1.0 - shapes[k].y);
		} else {
			int mark = pattern_at(patterns[k], px.x, px.y);
			if (mark != 0) {
				rgb = mix(rgb, palettes[k * 4 + (mark == 1 ? 0 : 3)].rgb, shapes[k].w);
				a = 1.0 - (1.0 - a) * (1.0 - shapes[k].w);
			}
		}
		float glow = (flash + steady_glow) * strikes_by_kind[k].x * mix(strikes_by_kind[k].y, 1.0, up);
		rgb *= light.rgb * (1.0 + 2.0 * glow);
		rgb += colors[k].rgb * glow;
		a = mix(a, 1.0, clamp(glow * 0.5, 0.0, 0.6));
		sum += rgb * a;
		weight += a;
		clear *= 1.0 - a;
		nth++;
	}
	ALBEDO = sum / max(weight, 1e-4);
	ALPHA = 1.0 - clear;
}
