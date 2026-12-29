// A HAND COPY OF HOW THE ENGINE LIGHTS A SPRITE (#1758): light_compute in Godot 4.7.1's
// scene_forward_lights_inc.glsl, for diffuse_burley + specular_schlick_ggx, a light of no size and a
// surface as rough as sprite_material's. A material that writes light() loses the engine's own lighting,
// so one that only wants to ADD to it has to restate the rest first.
//
// The engine stays authoritative: tools/sprite_parity/ measures this copy pixel for pixel, a sprite
// under several lights included. Re-run it after an engine upgrade and after any edit here.

float sprite_fresnel(float u) {
	float m = 1.0 - u;
	float m2 = m * m;
	return m2 * m2 * m;
}

// How much a fully rough surface gives back, against how squarely it faces the camera. The engine reads
// it from a 128 x 128 table it fills at start-up (integrate_dfg.glsl), which light() cannot reach. This is
// that table's row for roughness 1, read back from the engine's own sum run on a GPU. The rounding below
// is a texture read's: measured, and without it a few pixels land one step off. Asked once a pixel, in
// fragment().
const float ROUGH_REFLECTANCE[128] = {
		0.61181641, 0.60791016, 0.60400391, 0.59960938, 0.59570313, 0.59130859, 0.58691406, 0.58300781,
		0.57861328, 0.57421875, 0.56982422, 0.56591797, 0.56152344, 0.55712891, 0.55322266, 0.54882813,
		0.54541016, 0.54199219, 0.53808594, 0.53466797, 0.53125000, 0.52783203, 0.52441406, 0.52050781,
		0.51708984, 0.51367188, 0.51025391, 0.50732422, 0.50390625, 0.50097656, 0.49780273, 0.49487305,
		0.49169922, 0.48876953, 0.48559570, 0.48266602, 0.47998047, 0.47729492, 0.47436523, 0.47167969,
		0.46875000, 0.46582031, 0.46313477, 0.46044922, 0.45776367, 0.45507813, 0.45239258, 0.44970703,
		0.44726563, 0.44482422, 0.44238281, 0.44018555, 0.43774414, 0.43554688, 0.43334961, 0.43115234,
		0.42895508, 0.42675781, 0.42431641, 0.42211914, 0.41967773, 0.41723633, 0.41479492, 0.41259766,
		0.41040039, 0.40844727, 0.40625000, 0.40429688, 0.40234375, 0.40039063, 0.39843750, 0.39648438,
		0.39453125, 0.39282227, 0.39086914, 0.38891602, 0.38720703, 0.38525391, 0.38354492, 0.38159180,
		0.37988281, 0.37817383, 0.37622070, 0.37426758, 0.37255859, 0.37109375, 0.36938477, 0.36791992,
		0.36621094, 0.36450195, 0.36303711, 0.36132813, 0.35961914, 0.35791016, 0.35644531, 0.35473633,
		0.35327148, 0.35156250, 0.35009766, 0.34863281, 0.34716797, 0.34570313, 0.34423828, 0.34301758,
		0.34155273, 0.34008789, 0.33862305, 0.33715820, 0.33569336, 0.33422852, 0.33276367, 0.33154297,
		0.33032227, 0.32885742, 0.32763672, 0.32641602, 0.32519531, 0.32373047, 0.32250977, 0.32104492,
		0.31982422, 0.31860352, 0.31738281, 0.31616211, 0.31494141, 0.31372070, 0.31274414, 0.31152344
};

float sprite_rough_reflectance(float n_dot_v) {
	float at = clamp(n_dot_v * 128.0 - 0.5, 0.0, 127.0);
	int low = int(at);
	float between = mix(ROUGH_REFLECTANCE[low], ROUGH_REFLECTANCE[min(low + 1, 127)], at - float(low));
	return floor(between * 4096.0 + 0.5) / 4096.0;
}

void sprite_light(vec3 n, vec3 l, vec3 v, vec3 light_color, bool is_directional, float attenuation,
		float specular_amount, vec3 surface, float rough, float metal, float spec,
		float reflectance, inout vec3 diffuse_light, inout vec3 specular_light) {
	if (!is_directional && attenuation <= 0.0) {
		return;
	}
	const float INV_PI = 1.0 / 3.14159265359;
	float n_dot_l = min(dot(n, l), 1.0);
	float c_n_dot_v = max(dot(n, v), 0.0001);
	float c_n_dot_l = max(n_dot_l, 0.0);
	vec3 h = normalize(v + l);
	float c_l_dot_h = clamp(dot(l, h), 0.0, 1.0);
	if (metal < 1.0) {
		float fd90_minus_1 = 2.0 * c_l_dot_h * c_l_dot_h * rough - 0.5;
		float fd_v = 1.0 + fd90_minus_1 * sprite_fresnel(c_n_dot_v);
		float fd_l = 1.0 + fd90_minus_1 * sprite_fresnel(c_n_dot_l);
		float diffuse_brdf_nl = INV_PI * fd_v * fd_l * c_n_dot_l;
		diffuse_light += light_color * diffuse_brdf_nl * attenuation;
	}
	if (rough > 0.0) {
		vec3 f0 = mix(vec3(0.16 * spec * spec), surface, vec3(metal));
		float c_n_dot_h = clamp(dot(n, h), 0.0, 1.0);
		float alpha = rough * rough;
		float a = c_n_dot_h * alpha;
		float k = alpha / (1.0 - c_n_dot_h * c_n_dot_h + a * a);
		float d = k * k * INV_PI;
		float g = 0.5 / mix(2.0 * c_n_dot_l * c_n_dot_v, c_n_dot_l + c_n_dot_v, alpha);
		float f90 = clamp(dot(f0, vec3(50.0 * 0.33)), metal, 1.0);
		vec3 f = f0 + (f90 - f0) * sprite_fresnel(c_l_dot_h);
		vec3 compensation = 1.0 + f0 * (1.0 / reflectance - 1.0);
		vec3 specular_brdf_nl = compensation * c_n_dot_l * d * f * g;
		specular_light += specular_brdf_nl * light_color * attenuation * specular_amount;
	}
}
