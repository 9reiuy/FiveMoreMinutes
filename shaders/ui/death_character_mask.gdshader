shader_type canvas_item;
render_mode unshaded;

varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	float cutout = step(0.05, texture(TEXTURE, UV).a);
	COLOR = vec4(1.0, 1.0, 1.0, cutout * opacity);
}
