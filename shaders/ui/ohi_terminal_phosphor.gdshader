shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/ui/bios_phosphor_edges.gdshaderinc"

// This back buffer belongs to the small, opaque terminal SubViewport.
uniform sampler2D letters : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool readout = false;
uniform float beam_kick : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 ink = textureLod(letters, SCREEN_UV, 0.0).rgb;
	vec3 halo = 0.23 * textureLod(letters, SCREEN_UV, 1.8).rgb
		+ 0.46 * textureLod(letters, SCREEN_UV, 3.6).rgb
		+ 0.23 * textureLod(letters, SCREEN_UV, 5.1).rgb;
	if (readout) {
		float spread = 1.0 + beam_kick;
		vec3 fringe = bios_rgb_feet(letters, SCREEN_UV, SCREEN_PIXEL_SIZE, spread, 1.0,
			vec3(0.27, 0.61, 0.12));
		vec3 close_glow = textureLod(letters, SCREEN_UV, 1.1).rgb;
		// The halo inherits the actual ink colour, including uncoloured white at startup.
		vec3 light = max(ink, fringe * (0.66 + 0.20 * beam_kick));
		COLOR = vec4(light + 0.46 * close_glow + (1.16 + 0.20 * beam_kick) * halo, 1.0);
	} else {
		COLOR = vec4(ink + halo * vec3(0.64, 0.92, 0.76), 1.0);
	}
}
