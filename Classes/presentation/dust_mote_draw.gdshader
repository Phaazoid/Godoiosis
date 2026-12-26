// A dust mote hanging in clear air (#551), LIT by the scene's lights and nothing else: it glints where the
// sun reaches the air and goes dark in a shadow, so the motes show where the light falls. Additive, a square
// of `size` art pixels facing the camera at the sprites' density. Forward scatter (`forward`, a
// Henyey-Greenstein g, the gas's own) brightens a mote that stands between the eye and the sun. It fades
// in and out over its life and near the lens, and never twinkles. CUSTOM is aurora_mote.gdshader's:
// y its age (0..1), w how dim this one is.
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, ambient_light_disabled, fog_disabled, specular_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float texel = 0.03125;      // one art pixel, in world units
uniform float size = 2.0;           // art pixels across
uniform float glow = 0.5;
uniform float forward = 0.5;
uniform vec2 near_fade = vec2(2.0, 6.0);

const float SPREAD = 0.65;          // how much dimmer the faintest mote is than the brightest

varying float seen_from;
varying float age;
varying float bright;

void vertex() {
	seen_from = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz);
	age = INSTANCE_CUSTOM.y;
	bright = 1.0 - SPREAD * INSTANCE_CUSTOM.w;
	VERTEX = (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size * texel;
	NORMAL = INV_VIEW_MATRIX[2].xyz;
}

float life_fade(float t) {
	return smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.7, 1.0, t));
}

void fragment() {
	ALBEDO = tint.rgb * bright;
	ALPHA = life_fade(clamp(age, 0.0, 1.0)) * smoothstep(near_fade.x, near_fade.y, seen_from);
}

void light() {
	float g = clamp(forward, 0.0, 0.95);
	float phase = (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * dot(-LIGHT, VIEW), 1.5);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * phase * glow;
}
