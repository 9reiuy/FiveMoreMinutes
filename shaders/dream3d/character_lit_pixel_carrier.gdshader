shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_lambert, specular_disabled;
#include "res://shaders/dream3d/character_reference_depth.gdshaderinc"
#include "res://shaders/dream3d/character_pixel_carrier.gdshaderinc"

void fragment() {
	#include "res://shaders/dream3d/character_pixel_fragment.gdshaderinc"
	if (reference_depth_enabled) { LIGHT_VERTEX = spatial_position; }
	ALPHA_SCISSOR_THRESHOLD = 0.05;
}
