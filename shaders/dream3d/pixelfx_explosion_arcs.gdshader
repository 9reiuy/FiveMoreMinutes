shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float phase : hint_range(0.0, 1.0) = 1.0;
uniform bool continuous = false;

void vertex() {
	float reach = 0.54 + 1.58 * (1.0 - pow(1.0 - phase, 3.4));
	VERTEX = continuous ? VERTEX * reach : floor(VERTEX * reach / 0.029 + 0.5) * 0.029;
}

void fragment() {
	float lane = UV2.x;
	float u = continuous ? UV.x : floor(UV.x * 72.0) / 72.0;
	float wave = cos(u * (16.0 + lane * 2.0) + lane * 3.0);
	float expiry = 0.69 + 0.19 * wave + 0.10 * sin(u * 31.0 + lane);
	float life = 1.0 - smoothstep(expiry - 0.15, expiry, phase);
	if (life <= 0.01) {
		discard;
	}
	float across = floor(clamp(UV.y, 0.0, 0.99) * 4.0);
	vec3 orange = vec3(1.54, 0.16, 0.018);
	vec3 gold = vec3(2.35, 0.88, 0.20);
	if (continuous) {
		float profile = max(0.0, 1.0 - abs(UV.y * 2.0 - 1.0));
		ALBEDO = mix(orange, gold, profile) * (1.0 + 1.15 * profile);
		ALPHA = life * smoothstep(0.0, 0.66, profile) * (1.0 - lane * 0.10);
	} else {
		ALBEDO = mix(orange, gold, step(2.0, across));
		ALPHA = life * (0.62 + 0.30 * step(0.5, across)) * (1.0 - lane * 0.10);
	}
}
