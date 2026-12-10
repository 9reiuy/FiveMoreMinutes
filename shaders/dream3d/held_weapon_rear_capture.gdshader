shader_type canvas_item;
render_mode unshaded, blend_disabled;

void fragment() {
	if (COLOR.a < 0.05) { discard; }
	// Keep the capture's premultiplied RGB. Encode source alpha in a separate
	// interval below the ordinary Boss glove and gun texel alpha (>= 178/255).
	COLOR.rgb *= COLOR.a;
	COLOR.a = 0.25 + 0.375 * COLOR.a;
}
