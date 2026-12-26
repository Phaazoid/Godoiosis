// The pixel puffs (#508): one MultiMesh, every quad a Y-billboard standing on its feet, animated here
// from GasMirror's pushed clock -- the boil, the bob, the wander and each gas's moving extra -- so
// nothing is moved by script per frame. Ported from round 4's probe, which moved 700 sprites by hand.
//
// INSTANCE_CUSTOM: x = kind, y = role (0 puff, 1 wisp, 2 soot, 3 bubble, 4 snow, 5 arc, 6 curl, 7 heat, 8 mote),
// z = phase, w = a puff's size * 3 + variant. COLOR: rgb = the light at the instance, a = how lit
// its strike is right now (GasMirror's flash schedule); a mote's is the seconds since that strike.
uniform sampler2DArray art : source_color, filter_nearest;
uniform float gas_time = 0.0;
uniform float pixel_size = 0.03125;
uniform float canvas_height = 32.0;   // art pixels, GasPuffArt.LAYER_SIZE.y
uniform float stride = 16.0;
uniform float extra_base = 9.0;
// One entry per Gas.Kind, sized to the cap (eight: GasMirror's cells texture packs kinds in a byte).
uniform float boil_seconds[8];
uniform vec2 bob[8];                   // art pixels of bob, rate
uniform float sway[8];                 // art pixels of side-to-side drift
uniform float drift = 0.0;             // world units a puff wanders around its spot (the mix's)
uniform vec4 curl[8];                  // a heat curl's height and sway in art pixels, its lives a second, 0
uniform float mote_idle[8];            // the share of motes that wink between strikes
uniform float arc_frames = 4.0;        // GasPuffArt.ARC_FRAMES; a mote's drawings follow an arc's
uniform float arc_threshold = 0.35;    // how lit a strike must be before its arcs show

const float MOTE_LIFE = 0.5;           // seconds a mote flies
const float CURL_WAVE = 0.3;           // radians of bow an art pixel: one slow S up a curl

varying flat float layer;
varying vec4 tint;
varying flat vec4 strand;              // a heat curl: height, sway, how far through its life, phase; height 0 = not one

// The roles gas_spark draws; gas_puff draws the rest.
bool is_spark(int role) {
	return role == 5 || role == 7 || role == 8;
}

float hash1(float n) {
	return fract(sin(n) * 43758.5453);
}

float bayer4(ivec2 p) {
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[(p.y & 3) * 4 + (p.x & 3)]) + 0.5) / 16.0;
}

float snap(float art_pixels) {
	return round(art_pixels) * pixel_size;
}

void vertex() {
	int kind = int(INSTANCE_CUSTOM.x + 0.5);
	int role = int(INSTANCE_CUSTOM.y + 0.5);
	float ph = INSTANCE_CUSTOM.z;
	float t = gas_time;
	float base = float(kind) * stride;
	vec3 offset = vec3(0.0);
	bool shown = true;
	float lit = COLOR.a;
	strand = vec4(0.0);
	// Every extra is drawn bottom-centred like a puff, so lifting it by half its own height puts its
	// middle where the probe put it.
	float half_height = 0.0;
	if (role == 0) {
		float slot = INSTANCE_CUSTOM.w;
		float size = floor(slot / 3.0 + 0.01);
		float variant = slot - size * 3.0;
		float boil = mod(floor(t / max(boil_seconds[kind], 0.05) + ph), 3.0);
		layer = base + size * 3.0 + mod(variant + boil, 3.0);
		offset.y = snap(sin(t * bob[kind].y + ph) * bob[kind].x);
		float wander = drift / pixel_size;
		offset.x = snap(sin(t * 0.5 + ph) * sway[kind] + sin(t * 0.43 + ph * 3.0) * wander);
		offset.z = snap(sin(t * 0.31 + ph * 5.0) * wander);
	} else if (role == 1) {
		float u = fract(t / 1.8 + ph);
		layer = base + extra_base + (u < 0.55 ? 0.0 : 1.0);
		shown = u < 0.9;
		half_height = u < 0.55 ? 5.0 : 3.5;
		offset.y = 0.55 + u * 0.9;
	} else if (role == 2) {
		float u = fract(t / 3.0 + ph);
		layer = base + extra_base;
		half_height = 1.5;
		offset = vec3(snap(sin(u * TAU) * 3.0), 0.5 + u * 1.3, 0.0);
	} else if (role == 3) {
		float u = fract(t / 1.9 + ph);
		layer = base + extra_base + (u < 0.68 ? 0.0 : 1.0);
		shown = u < 0.76;
		half_height = 3.5;
		offset.y = u < 0.68 ? 0.08 + u / 0.68 * 0.4 : 0.5;
	} else if (role == 4) {
		float u = fract(t / 2.2 + ph);
		layer = base + extra_base;
		half_height = 2.5;
		offset = vec3(snap(sin(u * 9.0 + ph * 6.0) * 2.0), 0.95 - u * 0.9, 0.0);
	} else if (role == 5) {
		// An arc along the ground: its drawings cycle while the strike is lit, each arc of it a beat behind.
		layer = base + extra_base + mod(floor(t * 14.0 + ph * 7.0), arc_frames);
		shown = COLOR.a > arc_threshold * (0.6 + ph * 0.6);
	} else if (role == 7) {
		// Hot air: a strand that rises a little and fades; the fragment bows it.
		float life = t * curl[kind].z + ph;
		layer = base + extra_base;
		lit = 0.0;
		strand = vec4(curl[kind].xy, fract(life), ph * TAU);
		offset.y = snap(fract(life) * 7.0);
	} else if (role == 8) {
		// A spark thrown off an arc: up and out, then down. Between strikes a few wink where they lie.
		float age = COLOR.a;
		float flight = age / (MOTE_LIFE * (0.6 + 0.4 * hash1(ph * 91.7)));
		float out_way = ph * TAU * 5.0;
		float along = (hash1(ph * 17.9) - 0.5) * 20.0;   // where on its arc it jumped from
		half_height = 2.5;
		lit = 0.0;
		if (age >= 0.0 && flight < 1.0) {
			float reach = (4.0 + 7.0 * hash1(ph * 37.3)) * flight;
			float rise = (10.0 + 9.0 * hash1(ph * 53.9)) * flight * (1.0 - flight) * 2.2;
			offset = vec3(snap(along + cos(out_way) * reach), snap(3.0 + rise), snap(sin(out_way) * reach));
			layer = base + extra_base + arc_frames + min(floor(flight * 3.0), 2.0);
			lit = 1.0 - flight;
		} else {
			float turn = t / 0.9 + ph * 7.0;
			shown = age > -1.5 && hash1(floor(turn) * 3.7 + ph * 78.2) < mote_idle[kind];
			offset = vec3(snap(along), snap(3.0 + fract(turn) * 4.0), snap(sin(out_way) * 5.0));
			layer = base + extra_base + arc_frames + (abs(fract(turn) - 0.5) < 0.25 ? 1.0 : 2.0);
		}
	} else {
		float u = fract(t / 2.4 + ph);
		layer = base + extra_base + mod(floor(t / 0.2 + ph * 4.0), 4.0);
		shown = u < 0.85;
		half_height = 4.5;
		offset = vec3(snap(sin(u * 6.0) * 2.0), 0.45 + u * 0.9, 0.0);
	}
	offset.y -= half_height * pixel_size;
	tint = vec4(COLOR.rgb, lit);
#ifdef SPARKS
	shown = shown && is_spark(role);
#else
	shown = shown && !is_spark(role);
#endif
	if (!shown) {
		VERTEX = vec3(0.0);
	}
	// A Y-billboard at the instance's own origin, the engine's BILLBOARD_FIXED_Y spelled out.
	vec4 origin = MODEL_MATRIX[3] + vec4(offset, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		origin);
}

void fragment() {
	vec2 uv = UV;
	bool keep = true;
	if (strand.x > 0.0) {
		vec2 canvas = vec2(textureSize(art, 0).xy);
		ivec2 px = ivec2(floor(UV * canvas));
		float row = canvas.y - 1.0 - float(px.y);
		float bow = sin(row * CURL_WAVE - floor(gas_time * 12.0) / 12.0 * 2.2 + strand.w) * strand.y;
		uv.x -= round(bow * smoothstep(0.0, 9.0, row)) / canvas.x;
		// Thins out toward its tip and at both ends of its life, by dropping pixels rather than by alpha.
		float body = sin(strand.z * PI) * 1.7 * (1.0 - 0.75 * row / strand.x);
		keep = row < strand.x && body > bayer4(px) && uv.x > 0.0 && uv.x < 1.0;
	}
	vec4 texel = texture(art, vec3(uv, layer));
	ALBEDO = texel.rgb * tint.rgb * (1.0 + tint.a * 1.3);
	ALPHA = keep ? texel.a : 0.0;
#ifndef SPARKS
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
}
