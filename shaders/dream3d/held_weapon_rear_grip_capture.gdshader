shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D weapon_capture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D gun_texture : repeat_disable, filter_nearest;
uniform vec2 grip_offset;
uniform bool gun_flipped = false;
varying vec2 gun_uv;

void vertex() {
	float mirror = gun_flipped ? -1.0 : 1.0;
	vec2 gun_pixel = vec2(VERTEX.x + grip_offset.x, VERTEX.y * mirror + grip_offset.y);
	gun_uv = vec2(0.5) + gun_pixel / vec2(textureSize(gun_texture, 0));
}

void fragment() {
	if (COLOR.a < 0.05) { discard; }
	// Only the rear gun has drawn in this capture. Blend the glove over it
	// before encoding alpha, just as the original transparent hand did.
	vec4 gun = texture(weapon_capture, SCREEN_UV);
	// The canvas screen copy carries RGB. Read coverage from the own gun art.
	float gun_alpha = 0.0;
	if (all(greaterThanEqual(gun_uv, vec2(0.0))) && all(lessThan(gun_uv, vec2(1.0)))) {
		gun_alpha = texture(gun_texture, gun_uv).a;
	}
	float combined_alpha = COLOR.a + gun_alpha * (1.0 - COLOR.a);
	COLOR.rgb = COLOR.rgb * COLOR.a + gun.rgb * (1.0 - COLOR.a);
	COLOR.a = 0.25 + 0.375 * combined_alpha;
}
