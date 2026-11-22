shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float phase : hint_range(0.0, 1.0) = 1.0;
uniform bool continuous = false;
uniform sampler2D smoke_sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D billow_noise : filter_linear_mipmap, repeat_enable;

void vertex() {
	float a = TAU * UV.x;
	float across = UV.y;
	float push = 1.0 - pow(1.0 - phase, 1.85);
	float waviness = 0.07 * sin(5.0 * a + 0.7) + 0.04 * sin(8.0 * a - phase * 2.0);
	float width = mix(0.29, 1.20, push) * (1.0 + 0.17 * sin(7.0 * a + 1.0));
	float radius = mix(0.44, 2.03, push) + push * waviness - width * (1.0 - across);
	float roll = max(0.0, sin(PI * across));
	float lift = (0.08 + 0.07 * sin(5.0 * a + 0.4) + 0.035 * cos(9.0 * a)) * push;
	float height = 0.035 + (0.10 + lift) * roll + 0.08 * phase * (1.0 - across);
	VERTEX = vec3(cos(a) * radius, height, sin(a) * radius);
}

// Adjacent rolls overlap across their UV boundary, including the last and first rolls.
float billow(float index, float dx, float across) {
	float id = mod(index, 11.0);
	float seed = fract(sin((id + 1.0) * 43.71) * 437.17);
	float breakup = smoothstep(0.14, 0.82, phase);
	float x = dx * mix(0.39, 0.58 + seed * 0.10, breakup);
	float center = 0.48 + 0.15 * sin(seed * TAU + dx * 2.9 + phase * 2.3);
	float y = (across - center) * (0.74 + seed * 0.17);
	vec2 uv = vec2(0.5 + (mod(id, 2.0) < 0.5 ? x : -x), 0.5 + y);
	uv.y += 0.042 * sin(uv.x * 8.0 + seed * TAU - phase * 3.0);
	vec2 tile = vec2(mod(id, 2.0), mod(floor(id * 0.5), 2.0));
	vec4 puff = textureLod(smoke_sheet, (tile + clamp(uv, vec2(0.006), vec2(0.994))) * 0.5, 2.0);
	float fade = 1.0 - smoothstep(0.35 + seed * 0.12, 0.77 + seed * 0.20, phase);
	return puff.a * (0.65 + 0.35 * puff.r) * mix(0.72, 1.0, seed) * fade;
}

void fragment() {
	float u = continuous ? UV.x : (floor(UV.x * 480.0) + 0.5) / 480.0;
	float across = continuous ? UV.y : (floor(UV.y * 40.0) + 0.5) / 40.0;
	float a = TAU * u;
	float strip = fract(u + 0.015 * sin(3.0 * a) + 0.009 * cos(5.0 * a)) * 11.0;
	float id = floor(strip), offset = fract(strip);
	// A seamless field rolls through the pressure front as it spreads across the floor.
	float turbulence = textureLod(billow_noise, vec2(3.0 * u + 0.041 * sin(a), across * 0.63 - phase * 0.36), 1.0).r;
	float rolled = across + (turbulence - 0.5) * 0.37;
	float left = billow(id, offset, rolled);
	float right = billow(id + 1.0, offset - 1.0, rolled);
	float density = 1.0 - (1.0 - left) * (1.0 - right);
	float breakup = smoothstep(0.18, 0.73, phase);
	float clumps = smoothstep(0.20 + 0.15 * breakup, 0.71, turbulence);
	density *= mix(0.12, 1.0, clumps);
	float rim = 0.65 + 0.065 * cos(5.0 * a - phase);
	float veil = exp(-45.0 * (across - rim) * (across - rim)) * (1.0 - smoothstep(0.20, 0.50, phase));
	float feather = smoothstep(0.02, 0.21, across) * (1.0 - smoothstep(0.83, 0.99, across));
	float opacity = (0.78 * density + 0.18 * veil * (1.0 - density)) * feather * smoothstep(0.0, 0.085, phase);
	if (opacity < 0.012) {
		discard;
	}
	float lit = clamp(0.66 * density + 0.28 * clumps + 0.17 * smoothstep(0.24, 0.70, across), 0.0, 1.0);
	vec3 pearl = mix(vec3(1.0, 0.82, 0.68), vec3(0.85, 0.86, 0.87), smoothstep(0.25, 0.75, phase));
	ALBEDO = mix(vec3(0.29, 0.28, 0.29), pearl, lit);
	ALPHA = opacity;
}
