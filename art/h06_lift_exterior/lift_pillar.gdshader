shader_type canvas_item;
render_mode unshaded;

uniform sampler2D steel : repeat_enable, filter_linear_mipmap;
uniform float travel = -1.0;
uniform float shadow : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float x = (SCREEN_UV.x - 0.5) * aspect;
	float y = SCREEN_UV.y - (0.5 + 1.33 * travel + (SCREEN_UV.x - 0.5) * 0.073);
	// At this distance from the lens, only the soft silhouette of the unlit plate reads.
	float joint = 1.0 - smoothstep(0.10, 0.17, abs(x + 0.27));
	float edge = 0.665 + 0.012 * joint;
	// Splice plates and the heel of a brace break the silhouette as the city is revealed.
	float splice = (1.0 - smoothstep(0.040, 0.058, abs(x + 0.41))) * 0.060;
	float heel = clamp(1.0 - abs(x - 0.28) / 0.14, 0.0, 1.0) * 0.082;
	float inside = min(edge - y, y + edge + max(splice, heel));
	float coverage = smoothstep(-0.068, 0.060, inside);
	float steel_tone = textureLod(steel, vec2(x, y) * 0.55, 6.0).r;
	float flange = 1.0 - smoothstep(0.0, 0.065, abs(abs(y) - 0.575));
	float value = (0.0025 + 0.003 * steel_tone + 0.008 * flange) * (1.0 - shadow);
	COLOR = vec4(vec3(value), coverage);
}
