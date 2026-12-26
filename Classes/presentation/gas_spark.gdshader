// What a film gas throws over its tiles (#1460, #1538): heat curls, arcs and motes. The puffs' second pass, over
// the same instances. Drawn over the units with no depth of its own, so the shimmer, which moves only what
// has depth, leaves these crisp.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#define SPARKS
#include "res://Classes/presentation/gas_puff.gdshaderinc"
