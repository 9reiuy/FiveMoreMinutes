shader_type canvas_item;
render_mode unshaded;

// This back buffer belongs to the small, opaque terminal SubViewport.
uniform sampler2D letters : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	vec3 ink = textureLod(letters, SCREEN_UV, 0.0).rgb;
	vec3 halo = 0.23 * textureLod(letters, SCREEN_UV, 1.8).rgb
		+ 0.46 * textureLod(letters, SCREEN_UV, 3.6).rgb
		+ 0.23 * textureLod(letters, SCREEN_UV, 5.1).rgb;
	COLOR = vec4(ink + halo * vec3(0.64, 0.92, 0.76), 1.0);
}
