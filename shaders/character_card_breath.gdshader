shader_type canvas_item;

// Shift the composited upper body in display pixels after the UI's canvas snap.
uniform sampler2D upper_body : hint_screen_texture, repeat_disable, filter_linear;
uniform float lift = 0.0;

void fragment() {
	vec4 ink = textureLod(upper_body, SCREEN_UV + vec2(0.0, lift * SCREEN_PIXEL_SIZE.y), 0.0);
	if (ink.a > 0.0001) {
		ink.rgb /= ink.a;
	}
	COLOR *= ink;
}
