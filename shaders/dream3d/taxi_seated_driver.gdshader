shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/dream3d/taxi_cabin_clip.gdshaderinc"

uniform sampler2D player_atlas : source_color, filter_nearest, repeat_disable;

void fragment() {
	if (taxi_cabin_hides(VERTEX, INV_VIEW_MATRIX)) {
		discard;
	}
	vec4 pixel = texture(player_atlas, UV) * COLOR;
	ALBEDO = pixel.rgb;
	ALPHA = pixel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
