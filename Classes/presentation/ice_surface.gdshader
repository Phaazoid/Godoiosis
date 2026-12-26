shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Frozen cells (#1630, #584): clear cracked ice over water that holds still, and frost over the tile's
// own art on ground. IceSurface builds the mesh and pushes the looks; BoardMirror paints water_ice_mask,
// which the water shader reads too, so the ice and the water it holds are one set of cells.
//
// Everything is quantised to the art pixel off the BOARD's own plan (the mesh's UV), never a cell's: a
// frozen lake is one sheet, no two cells match, and a cell a tear-out lifts keeps the ice it had.
// Nothing here reads TIME. It is see-through, so it writes no depth and sorts under every piece of markup.

const float PIXELS_PER_CELL = 32.0;   // water.gdshader's, the sheet's own resolution

// RED frozen, GREEN about to be (a queued freeze). One texel a cell, over water_board_mask's own rect.
global uniform sampler2D water_ice_mask : filter_nearest, repeat_disable;
global uniform sampler2D water_board_mask : filter_linear, repeat_disable;
global uniform vec4 water_board_mask_rect;

// This sheet draws the queued freeze, and how solid it is: 1 for ice that is there.
uniform bool queued = false;
uniform float presence = 1.0;

// The looks, each an IceSurface static.
uniform vec4 ice_tint : source_color;
uniform vec4 ice_white : source_color;
uniform vec4 ice_dark : source_color;
uniform float ice_clarity;
uniform float ice_cloudiness;
uniform float ice_cracks;
uniform float ice_frost;
uniform float ice_rim_width;
uniform float ice_roughness;
uniform float ice_shine;
uniform float ice_glow;


float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}


float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}


// Two octaves, 0..1.
float cloud(vec2 px, float size) {
	return vnoise(px / size) * 0.68 + vnoise(px / size * 2.3 + 17.0) * 0.32;
}


float bayer(vec2 px) {
	ivec2 b = ivec2(mod(px, 4.0));
	const int m[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
	return (float(m[b.y * 4 + b.x]) + 0.5) / 16.0;
}


// The mask texel under a board cell, and whether it is on the board at all.
ivec2 texel_of(vec2 cell) {
	return ivec2(cell - water_board_mask_rect.xy);
}


bool on_board(ivec2 texel) {
	ivec2 size = textureSize(water_ice_mask, 0);
	return texel.x >= 0 && texel.y >= 0 && texel.x < size.x && texel.y < size.y;
}


// Iced, as this sheet sees it: the queued sheet runs on into the ice already standing, so the two
// meet without a rim; the standing one ignores what is only queued.
bool iced(ivec2 texel) {
	vec2 at = texelFetch(water_ice_mask, texel, 0).rg;
	return at.r > 0.5 || (queued && at.g > 0.5);
}


// The board mask's RED is over a half on every water cell and under it on every other (BoardMirror).
bool is_water(ivec2 texel) {
	return texelFetch(water_board_mask, texel, 0).r > 0.5;
}


// How far this point is, in art pixels, from the nearest cell that is not iced: x open water, y ground.
// 99 when there is none beside it. Off the board counts as neither, so ice runs whole to its edge.
vec2 edges(vec2 q) {
	vec2 c = floor(q);
	vec2 f = q - c;
	vec2 found = vec2(99.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			if (x == 0 && y == 0) {
				continue;
			}
			ivec2 near = texel_of(c + vec2(float(x), float(y)));
			if (!on_board(near) || iced(near)) {
				continue;
			}
			vec2 d = vec2(x == 0 ? 0.0 : (x > 0 ? 1.0 - f.x : f.x), y == 0 ? 0.0 : (y > 0 ? 1.0 - f.y : f.y));
			float away = length(d) * PIXELS_PER_CELL;
			if (is_water(near)) {
				found.x = min(found.x, away);
			} else {
				found.y = min(found.y, away);
			}
		}
	}
	return found;
}


// 1 on a crack. The borders of a Voronoi field, wobbled, with some of them left out so a crack ends.
float crack(vec2 px, float size, float keep) {
	vec2 p = px / size + (vec2(vnoise(px / 7.0), vnoise(px / 7.0 + 31.0)) - 0.5) * 0.22;
	vec2 ip = floor(p);
	vec2 fp = p - ip;
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + vec2(hash12(ip + g), hash12(ip + g + 71.0)) - fp;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	float best = 8.0;
	vec2 other = vec2(0.0);
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 g = mg + vec2(float(x), float(y));
			vec2 r = g + vec2(hash12(ip + g), hash12(ip + g + 71.0)) - fp;
			vec2 apart = r - mr;
			if (dot(apart, apart) > 0.00001) {
				float d = dot(0.5 * (mr + r), normalize(apart));
				if (d < best) {
					best = d;
					other = ip + g;
				}
			}
		}
	}
	vec2 pair = (ip + mg) + other;
	return (best * size < 0.62 && hash12(pair + 5.0) < keep) ? 1.0 : 0.0;
}


// The short diagonal glints pixel ice wears: one in some 16-pixel blocks.
float glint(vec2 px, float keep) {
	vec2 block = floor(px / 16.0);
	vec2 local = px - block * 16.0;
	float h = hash12(block + 9.0);
	if (h > keep) {
		return 0.0;
	}
	float start = 3.0 + floor(hash12(block + 3.0) * 4.0);
	float reach = 4.0 + floor(hash12(block + 13.0) * 4.0);
	float slant = local.x + local.y;
	float at = 13.0 + floor(hash12(block + 23.0) * 5.0);
	float on = (abs(slant - at) < 0.5 && local.x >= start && local.x < start + reach) ? 1.0 : 0.0;
	float twin = (abs(slant - at - 3.0) < 0.5 && local.x >= start + 2.0 && local.x < start + reach) ? 1.0 : 0.0;
	return max(on, twin);
}


// ON WATER: ice you see the held water through, clouded in patches, cracked, with a white broken rim
// where it meets open water.
vec4 pane(vec2 px, vec2 near, float grit) {
	float cut = 0.6 + 2.6 * grit;
	if (near.x < cut) {
		return vec4(0.0);
	}
	float fog = cloud(px, 15.0);
	float level = step(1.0 - ice_cloudiness, fog) + step(1.16 - ice_cloudiness * 0.9, fog);
	vec3 col = mix(ice_tint.rgb, ice_white.rgb, level * 0.34);
	float a = (1.0 - ice_clarity) * (0.72 + 0.42 * level);
	if (hash12(px + 40.0) > 0.9955) {
		col = ice_white.rgb;   // a trapped bubble
		a = 0.6;
	}
	if (crack(px - vec2(0.0, 1.0), 40.0, ice_cracks) > 0.5) {
		col = ice_dark.rgb;
		a = 0.5;
	}
	if (crack(px, 40.0, ice_cracks) > 0.5) {
		col = ice_white.rgb;
		a = 0.85;
	}
	if (glint(px, 0.22) > 0.5) {
		col = ice_white.rgb;
		a = 0.9;
	}
	if (near.x < cut + ice_rim_width * 2.4) {
		a = max(a, 0.72);
		col = mix(col, ice_white.rgb, 0.45);
	}
	if (near.x < cut + ice_rim_width) {
		col = ice_white.rgb;
		a = 0.97;
	}
	if (near.y < 0.5 + 2.2 * grit) {
		col = ice_white.rgb;
		a = 0.8;
	}
	return vec4(col, a);
}


// ON GROUND: a blue wash that keeps the tile's art, rime thickening toward a broken white edge, and
// dithered crystals between.
vec4 frost(vec2 px, vec2 near, float grit) {
	float away = min(near.x, near.y);
	float cut = 0.4 + 2.4 * grit;
	if (away < cut) {
		return vec4(0.0);
	}
	float fern = cloud(px, 10.0);
	vec3 col = mix(ice_tint.rgb, ice_dark.rgb, 0.12);
	float a = 0.26 + 0.42 * ice_frost;
	float thick = fern + (ice_frost - 0.5) * 0.6 + (bayer(px) - 0.5) * 0.14;
	thick += 0.3 * (1.0 - smoothstep(0.0, 7.0, away - cut));
	if (thick > 0.6) {
		col = mix(ice_tint.rgb, ice_white.rgb, 0.7);
		a = 0.66;
	}
	if (thick > 0.74) {
		col = ice_white.rgb;
		a = 0.86;
	}
	if (hash12(px + 11.0) > 0.988 || away < cut + ice_rim_width * 0.6) {
		col = ice_white.rgb;
		a = 0.95;
	}
	return vec4(col, a);
}


void fragment() {
	vec2 px = floor(UV * PIXELS_PER_CELL);
	vec2 at = (px + 0.5) / PIXELS_PER_CELL;
	vec2 near = edges(at);
	float grit = vnoise(px / 3.0);
	vec4 ice = is_water(texel_of(floor(at))) ? pane(px, near, grit) : frost(px, near, grit);
	ALBEDO = ice.rgb;
	EMISSION = ice.rgb * ice_glow;
	ALPHA = ice.a * presence;
	ROUGHNESS = ice_roughness;
	SPECULAR = ice_shine;
}
