// One ball of lightning (#1308), a camera-facing quad at the sprites' art density: a globe with a bright
// rim, three slow threads turning in a dim inside, a dark skin and a stepped halo, all snapped to whole art
// pixels. INSTANCE_CUSTOM is (its own number, pop, unused, unused): pop runs 0..1 as it swells and 1..2 as
// it goes. COLOR is its tint, the alpha its fade.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform float quad_pixels = 56.0;
uniform float texel = 0.03125;       // one art pixel, in world units
uniform float radius = 5.0;          // the body's radius, in art pixels
uniform float still = 0.0;           // 1 holds every flicker: the photosensitivity setting
uniform float clock = 0.0;           // the weather's own clock
uniform float pull = 0.35;           // world units toward the lens its depth is read at, so a slope it drifts over does not cut it

varying flat vec4 mine;

void vertex() {
	mine = INSTANCE_CUSTOM;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = origin + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * quad_pixels * texel;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	vec3 near = origin + normalize(CAMERA_POSITION_WORLD - origin) * pull;
	vec4 held = PROJECTION_MATRIX * VIEW_MATRIX * vec4(near, 1.0);
	POSITION.z = held.z / held.w * POSITION.w;
}

void fragment() {
	vec2 p = floor(UV * quad_pixels) + 0.5 - quad_pixels * 0.5;
	p.y = -p.y;
	float burst = mine.y;
	float t = still > 0.5 ? 0.0 : clock;
	float size = radius * (1.0 + 0.3 * min(burst, 1.0));
	float r = length(p);
	float a = atan(p.y, p.x);
	// The heart, the rim and the threads.
	float heart = step(r, size * 0.32);
	float rim = step(size - 1.1, r) * step(r, size + 0.1);
	float threads = 0.0;
	for (int i = 0; i < 3; i++) {
		float at = t * (0.7 + 0.35 * float(i)) + float(i) * 2.1 + mine.x + 0.5 * sin(r * 0.8 + t * 3.0);
		float gap = abs(atan(sin(a - at), cos(a - at))) * r;
		threads = max(threads, step(gap, 0.75) * step(r, size));
	}
	heart = max(heart, threads * 0.85);
	float body = max(rim, 0.45 * step(r, size));   // under a half is flesh drawn dark
	float halo = clamp(1.0 - r / (size * 2.6), 0.0, 1.0);
	halo = floor(halo * halo * 5.0 + 0.35) / 5.0 * 0.5;
	// A dark skin one art pixel wide, the sprites' own trick: on a bright board under the storm's grade
	// nothing can be drawn brighter than the ground, so the edge is what makes it read.
	float skin = step(size + 0.1, r) * step(r, size + 1.3);
	float gone = 0.0;
	if (burst > 1.0) {
		// The burst: the body is gone at once and one thin ring runs out and thins away.
		float b = burst - 1.0;
		float ring = mix(size, quad_pixels * 0.44, 1.0 - pow(1.0 - b, 2.5));
		gone = step(abs(r - ring), mix(1.2, 0.5, b)) * (1.0 - b);
		float ember = 1.0 - smoothstep(0.0, 0.35, b);
		heart *= ember;
		skin *= ember;
		body *= ember;
		halo *= pow(1.0 - b, 2.0);
	}
	vec3 white = vec3(1.0, 0.97, 0.95) * 1.9;
	vec3 rich = pow(COLOR.rgb, vec3(1.8));       // the storm's colour, deep enough to hold against its own light
	vec3 dark = rich * vec3(0.22, 0.12, 0.34);
	float lit = step(0.5, body);
	float solid = max(heart, max(skin, step(0.01, body)));
	vec3 colour = mix(rich * 1.5, mix(dark * 1.6, rich * 1.9, lit), step(0.01, body));
	colour = mix(colour, dark, skin);
	ALBEDO = mix(colour, white, clamp(heart + gone * 0.5, 0.0, 1.0));
	float cover = max(max(heart, solid * 0.9 * (burst > 1.0 ? 1.0 - smoothstep(0.0, 0.35, burst - 1.0) : 1.0)), max(halo, gone * 0.9));
	ALPHA = clamp(cover, 0.0, 1.0) * COLOR.a;
}
