shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;
#include "res://shaders/dream3d/occlusion_cutout.gdshaderinc"

// Eight small screen-space offsets expand the silhouette of the complete truck.
// Its unshifted stencil excludes the paint, glazing and joins between parts.
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float angle = float(INSTANCE_ID) * (TAU / 8.0);
	float width = max(1.0, VIEWPORT_SIZE.y / 360.0);
	clip.xy += vec2(cos(angle), sin(angle)) * width * (2.0 / VIEWPORT_SIZE) * clip.w;
	POSITION = clip;
}

void fragment() {
	if (main_camera_cutout(SCREEN_UV, 1.0)) {
		discard;
	}
	ALBEDO = vec3(1.0);
	ALPHA = 1.0;
}
