#[versions]

ground = "#define GROUND_PASS";
standing = "#define STANDING_PASS";
lay = "#define LAY_PASS";

#[compute]

#version 450

#VERSION_DEFINES

// The shimmer (#1460): hot air bends what is seen through it. GasShimmerEffect runs it twice a frame, so that
// what must stay readable never moves. GROUND runs BEFORE the transparent pass, on the bare board: it works
// out how far each pixel bends, keeps that, and bends the ground. The engine then draws the gas's film, the
// tile markings and the sprites over it, straight. STANDING runs after them and bends only what stands up (a
// unit, a tree, a cloud's puffs), leaving the ground and the health readouts where they are. LAY copies a
// finished pass back over the picture; an alpha below zero is a pixel the pass did not move.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D depth_tex;
layout(set = 0, binding = 1) uniform sampler2D picture;   // the colour buffer, or LAY's scratch
#ifdef LAY_PASS
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D color_out;
#else
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D bent_out;
#endif
#ifdef GROUND_PASS
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D bend_out;   // pixels x, y, where the gas starts
#endif
#ifdef STANDING_PASS
layout(set = 0, binding = 3) uniform sampler2D bend_in;
#endif

layout(set = 0, binding = 4, std140) uniform Frame {
	mat4 inv_projection;
	mat4 camera_to_world;
	vec4 raster;         // full w, full h, region count, readout count
	vec4 origin;         // the rectangle's first pixel x, y; kind count, strength
	vec4 board_rect;     // x, z, w, h in cells (one cell is one world unit)
	vec4 stage;          // the diorama's offset, w = 1 while a fight is staged
	vec4 clock;          // gas time, thin floor, 0, 0
	vec4 bends[8];       // per kind: world units bent when thick, ripples a unit, climb a second, thin's share
	vec4 columns[8];     // per kind: base height, column height, 0, 0
	vec4 regions[32];    // pairs: (min xyz, lifted 0/1), (max xyz, 0)
	vec4 readouts[48];   // pairs: (centre xyz, half width), (right x, right z, half height, 0)
} frame;

layout(set = 0, binding = 5) uniform sampler2D cells_tex;
layout(set = 0, binding = 6) uniform sampler2DArray amount_tex;
layout(set = 0, binding = 7) uniform sampler2DArray mask_tex;
layout(set = 0, binding = 8) uniform sampler2D ground_tex;
layout(set = 0, binding = 9) uniform sampler2D ground_mid_tex;
layout(set = 0, binding = 10) uniform sampler3D shape_noise;

#ifdef LAY_PASS

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy) + ivec2(frame.origin.xy);
	if (px.x >= int(frame.raster.x) || px.y >= int(frame.raster.y)) {
		return;
	}
	vec4 bent = texelFetch(picture, px, 0);
	if (bent.a >= 0.0) {
		imageStore(color_out, px, bent);
	}
}

#else

#include "gas_board.glslinc"

const float STANDS = 0.07;         // world units over the drawn surface before a pixel counts as standing
const float READOUT_DEPTH = 0.2;   // half a health readout's thickness

float dist_at(ivec2 px) {
	float depth = texelFetch(depth_tex, px, 0).r;
	return depth > 0.0 ? length(unproject((vec2(px) + 0.5) / frame.raster.xy, depth)) : 1e6;
}

vec3 world_at(ivec2 px, float dist) {
	return frame.camera_to_world[3].xyz + view_dir_world((vec2(px) + 0.5) / frame.raster.xy) * dist;
}

// Whether the pixel shows something standing on the board rather than the ground. A cliff's face lies on the
// line between two cells, so the ground a little further along the view is asked too, or a wall would speckle.
bool stands(vec3 p) {
	vec3 q = p;
	if (frame.stage.w > 0.5 && p.y - ground_at(p.xz) > frame.stage.y * 0.5) {
		q = p - frame.stage.xyz;
	}
	vec2 on = q.xz - frame.camera_to_world[2].xz * 0.05;
	return q.y - max(ground_at(q.xz), ground_at(on)) > STANDS;
}

// Never drag something that stands in FRONT of the gas into it.
bool behind(float dist, float entry) {
	return dist > entry - 0.15;
}

#endif

#ifdef GROUND_PASS

const int BEND_STEPS = 6;
const float LEDGE = 0.2;   // never drag ground across a drop this tall: the film over it keeps a straight edge

// Whether all four pixels a filtered read at uv blends have been drawn. A sprite has claimed its depth by now
// but not its colour, so its pixels are still the clear's pure black, down to a tuft too low to stand.
bool drawn(vec2 uv) {
	return all(greaterThan(textureGather(picture, uv, 0) + textureGather(picture, uv, 1)
		+ textureGather(picture, uv, 2), vec4(0.0)));
}

// How strongly the gas at p bends the view: each shimmering kind's own reach, thin to thick, falling off up
// the column.
float bend_at(vec3 p, bool lifted, out int kind) {
	kind = -1;
	vec3 q = lifted ? p - frame.stage.xyz : p;
	uint near = kinds_near(cell_of(q.xz), lifted);
	if (near == 0u) {
		return 0.0;
	}
	float h = q.y - ground_at(q.xz);
	if (h < 0.0) {
		return 0.0;
	}
	float best = 0.0;
	for (int k = 0; k < int(frame.origin.z); k++) {
		if ((near & (1u << uint(k))) == 0u || frame.bends[k].x <= 0.0) {
			continue;
		}
		float m = smoothstep(0.3, 0.7, mask_of(q.xz, k));
		float a = amount_of(q.xz, k);
		float share = mix(frame.bends[k].w, 1.0, clamp((a - 0.333) / 0.667, 0.0, 1.0));
		float column = frame.columns[k].x + frame.columns[k].y * max(a, frame.clock.y);
		float d = m * share * (1.0 - smoothstep(column * 0.35, column, h));
		if (d > best) {
			best = d;
			kind = k;
		}
	}
	return best;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy) + ivec2(frame.origin.xy);
	vec2 full = frame.raster.xy;
	if (px.x >= int(full.x) || px.y >= int(full.y)) {
		return;
	}
	imageStore(bent_out, px, vec4(-1.0));
	imageStore(bend_out, px, vec4(0.0));
	vec3 ro = frame.camera_to_world[3].xyz;
	vec3 rd = view_dir_world((vec2(px) + 0.5) / full);
	float dist = dist_at(px);
	vec3 inv = 1.0 / rd;
	float path = 0.0;      // world units of full-strength gas in front of this pixel
	float entry = 1e6;     // where the first of it stands
	int kind = -1;
	for (int r = 0; r < int(frame.raster.z); r++) {
		vec4 lo = frame.regions[r * 2];
		vec4 hi = frame.regions[r * 2 + 1];
		vec3 t0 = (lo.xyz - ro) * inv;
		vec3 t1 = (hi.xyz - ro) * inv;
		vec3 tlo = min(t0, t1);
		vec3 thi = max(t0, t1);
		float tn = max(max(max(tlo.x, tlo.y), tlo.z), 0.0);
		float tf = min(min(min(thi.x, thi.y), thi.z), dist);
		if (tf <= tn) {
			continue;
		}
		float dt = (tf - tn) / float(BEND_STEPS);
		for (int i = 0; i < BEND_STEPS; i++) {
			float t = tn + dt * (float(i) + 0.5);
			int k;
			float d = bend_at(ro + rd * t, lo.w > 0.5, k);
			if (d > 0.01) {
				path += d * dt;
				if (t < entry) {
					entry = t;
					kind = k;
				}
			}
		}
	}
	if (kind < 0) {
		return;
	}
	vec4 look = frame.bends[kind];
	float amount = (1.0 - exp(-path * 2.2)) * look.x * frame.origin.w;
	// The ripples live on the screen's own right and up, in world units where the gas starts, so they keep
	// their size on the board at any zoom and climb the screen as hot air does.
	vec3 at = ro + rd * entry;
	vec2 plane = vec2(dot(at, frame.camera_to_world[0].xyz), dot(at, frame.camera_to_world[1].xyz));
	float t = frame.clock.x;
	vec3 where = vec3(plane.x * look.y * 0.55, (plane.y - t * look.z) * look.y, t * 0.07);
	vec2 n = vec2(texture(shape_noise, where).r, texture(shape_noise, where + vec3(0.37, 0.61, 0.13)).r) - 0.5;
	vec2 bend = clamp(n * 2.6, -1.0, 1.0) * vec2(1.0, 0.55) * amount;
	float ahead = max(entry * dot(rd, -frame.camera_to_world[2].xyz), 0.1);
	vec2 off = vec2(bend.x, -bend.y) * 0.5 * full.y / (abs(frame.inv_projection[1][1]) * ahead);
	imageStore(bend_out, px, vec4(off, entry, 1.0));
	// The ground only. A standing pixel's own colour is not drawn yet, so it is neither moved nor borrowed.
	vec3 here = ro + rd * dist;
	if (stands(here)) {
		return;
	}
	for (int i = 0; i < 2; i++) {
		vec2 from = clamp(vec2(px) + 0.5 + off, vec2(0.5), full - 0.5);
		float there = dist_at(ivec2(from));
		vec3 p = world_at(ivec2(from), there);
		if (behind(there, entry) && abs(p.y - here.y) < LEDGE && !stands(p) && drawn(from / full)) {
			imageStore(bent_out, px, vec4(textureLod(picture, from / full, 0.0).rgb, 1.0));
			return;
		}
		off *= 0.4;
	}
}

#endif

#ifdef STANDING_PASS

bool on_readout(vec3 p) {
	for (int i = 0; i < int(frame.raster.w); i++) {
		vec3 d = p - frame.readouts[i * 2].xyz;
		vec4 shape = frame.readouts[i * 2 + 1];
		if (abs(d.y) <= shape.z && abs(dot(d.xz, shape.xy)) <= frame.readouts[i * 2].w
				&& abs(dot(d.xz, vec2(-shape.y, shape.x))) <= READOUT_DEPTH) {
			return true;
		}
	}
	return false;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy) + ivec2(frame.origin.xy);
	vec2 full = frame.raster.xy;
	if (px.x >= int(full.x) || px.y >= int(full.y)) {
		return;
	}
	imageStore(bent_out, px, vec4(-1.0));
	vec4 bend = texelFetch(bend_in, px, 0);
	if (bend.w <= 0.0) {
		return;
	}
	vec3 here = world_at(px, dist_at(px));
	if (on_readout(here)) {
		return;
	}
	bool up = stands(here);
	vec2 off = bend.xy;
	for (int i = 0; i < 2; i++) {
		vec2 from = clamp(vec2(px) + 0.5 + off, vec2(0.5), full - 0.5);
		float there = dist_at(ivec2(from));
		vec3 p = world_at(ivec2(from), there);
		if (behind(there, bend.z) && !on_readout(p)) {
			if (up || stands(p)) {
				imageStore(bent_out, px, vec4(textureLod(picture, from / full, 0.0).rgb, 1.0));
			}
			return;
		}
		off *= 0.4;
	}
}

#endif
