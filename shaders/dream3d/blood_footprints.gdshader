shader_type spatial;
render_mode fog_disabled, diffuse_lambert, specular_disabled;
#include "res://shaders/dream3d/blood_pigment.gdshaderinc"

// R is the order in which tread pixels wear away. GB encodes raised edges.
uniform sampler2D tread_texture : filter_nearest, repeat_disable;
uniform float track_clock;
uniform float print_lifetime;
varying flat float ink;

void vertex() {
	if (INSTANCE_CUSTOM.z < 0.0) { UV.x = 1.0 - UV.x; }
	float age = (track_clock - INSTANCE_CUSTOM.x) / print_lifetime;
	ink = INSTANCE_CUSTOM.y * (1.0 - smoothstep(0.72, 1.0, age));
}

void fragment() {
	vec3 tread = texture(tread_texture, UV).rgb;
	if (tread.r <= 1.0 - ink) { discard; }
	NORMAL_MAP = vec3(tread.gb, 1.0);
	ALBEDO = blood_albedo.rgb;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	EMISSION = blood_albedo.rgb * dark_glow_strength;
}
