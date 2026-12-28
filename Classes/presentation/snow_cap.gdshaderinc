// WHERE snow settles on a unit's art (#1269): one answer, read by the status material that draws the
// cap (unit_status.gdshaderinc) and by the outline that gives way to it (unit_outline.gdshader, #1758).
//
// It piles one texel high on the open air above the silhouette's TOPMOST texel in each column (the
// approved mockup's rule: every top edge read as noise), so the outline under it stays. `frame_top` is
// the shown frame's first row in the sampled sheet, so the scan up stops at its own frame rather than
// reading the next one. Include it after sprite_material.gdshaderinc, whose texture_albedo it reads.

const int SNOW_CAP_SCAN = 96;

// Whether `texel`, an open one, is where the snow lies.
bool snow_settles(vec2 texel, vec2 size, float frame_top) {
	if (texture(texture_albedo, (texel + vec2(0.0, 1.0) + 0.5) / size).a < 0.5) {
		return false;
	}
	for (int k = 1; k <= SNOW_CAP_SCAN; k++) {
		float y = texel.y - float(k);
		if (y < frame_top) {
			break;
		}
		if (texture(texture_albedo, (vec2(texel.x, y) + 0.5) / size).a >= 0.5) {
			return false;
		}
	}
	return true;
}
