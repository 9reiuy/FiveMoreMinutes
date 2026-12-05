shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, diffuse_lambert, specular_disabled;
#define CHARACTER_PIXEL_EDGE_PASS
#include "res://shaders/dream3d/character_reference_depth.gdshaderinc"
#include "res://shaders/dream3d/character_pixel_carrier.gdshaderinc"

void fragment() {
	#include "res://shaders/dream3d/character_pixel_fragment.gdshaderinc"
	if (reference_depth_enabled) { LIGHT_VERTEX = spatial_position; }
}
