shader_type spatial;
render_mode depth_draw_never;

uniform sampler2DArray scans : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 ground_metres;

void vertex() {
	ground_metres = VERTEX.xz;
}

void fragment() {
	float grain = texture(scans, vec3(ground_metres / vec2(18.0, 26.0), 0.0)).r;
	ALBEDO = vec3(.050, .058, .068) * (.67 + .46 * grain);
	ROUGHNESS = .94;
	SPECULAR = .08;
	ALPHA = 1.0 - smoothstep(3150.0, 6850.0, length(VERTEX));
}
