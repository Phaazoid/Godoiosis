// The clouds' pixel puffs and their moving extras (#508), as solid cut-out art: a volume laid over them veils
// them and the shimmer bends them. gas_puff.gdshaderinc draws them; gas_spark.gdshader is the other half.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;

#include "res://Classes/presentation/gas_puff.gdshaderinc"
