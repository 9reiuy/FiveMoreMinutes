shader_type canvas_item;
#include "res://shaders/ui/crt_fault_lines.gdshaderinc"

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float elapsed_seconds = 0.0;
uniform float fault_burst : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float burst_in = 1.0 - smoothstep(0.33, 0.395, progress);
	vec2 uv = UV;
	if (fault_burst > 0.0) {
		uv.x += crt_tracking_shift(uv.y, floor(elapsed_seconds * 25.0), fault_burst);
	}
	// Keep the colour fringes close to each glyph so they follow the wrapped rows.
	vec2 shift = vec2(1.0 + 2.5 * burst_in + 3.0 * fault_burst, 0.0) * TEXTURE_PIXEL_SIZE;
	vec4 base = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	vec4 red = texture(TEXTURE, clamp(uv + shift, vec2(0.0), vec2(1.0)));
	vec4 blue = texture(TEXTURE, clamp(uv - shift, vec2(0.0), vec2(1.0)));
	vec4 ghost = texture(TEXTURE, clamp(uv - vec2(3.0, 2.0) * TEXTURE_PIXEL_SIZE, vec2(0.0), vec2(1.0)));
	vec3 rgb = vec3(max(base.r, red.r * 0.72), base.g, max(base.b, blue.b * 0.82));
	float alpha = max(base.a, max(max(red.a * 0.45, blue.a * 0.56), ghost.a * 0.14));
	COLOR = vec4(max(rgb, ghost.rgb * vec3(0.38, 0.58, 0.98)), alpha);
}
