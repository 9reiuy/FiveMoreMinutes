shader_type spatial;
// Purely lit, slow-rising wispy steam plume (zero constant emission).
// Catches real neon/street/overhead lighting naturally and disappears in darkness.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert;

uniform vec4 steam_tint : source_color = vec4(0.88, 0.94, 0.98, 0.20);
uniform float rise_height = 2.4;
uniform float rise_speed = 0.24;
uniform float puff_size = 0.68;
uniform float curl_strength = 0.22;

varying float v_life;
varying float v_seed;
varying vec2 v_uv;

float steam_hash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_seed = INSTANCE_CUSTOM.x * 6.2831853;
	float spd = mix(0.75, 1.25, INSTANCE_CUSTOM.y) * rise_speed;
	v_life = fract(TIME * spd + INSTANCE_CUSTOM.x);
	float scale_var = mix(0.75, 1.30, INSTANCE_CUSTOM.z);
	float rot = (INSTANCE_CUSTOM.w - 0.5) * 3.14 + v_life * (INSTANCE_CUSTOM.w > 0.5 ? 0.55 : -0.55);

	float h = v_life * rise_height;
	float curl_x = sin(v_life * 4.2 + v_seed) * curl_strength * v_life;
	float curl_z = cos(v_life * 3.6 + v_seed * 1.3) * curl_strength * v_life;

	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	facing[3].xyz += vec3(curl_x, h, curl_z);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);

	float c = cos(rot);
	float s = sin(rot);
	vec2 rv = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
	float grow = mix(0.55, 1.45, v_life) * puff_size * scale_var;
	VERTEX.xy = rv * grow;
	NORMAL = vec3(0.0, 0.65, 0.76);
	v_uv = UV;
}

void fragment() {
	vec2 centered = v_uv - vec2(0.5);
	float r = clamp(length(centered) * 2.0, 0.0, 1.0);
	float radial = pow(1.0 - r * r, 2.2);
	float n1 = steam_hash(v_uv * 3.1 + vec2(v_seed, -v_life * 1.4));
	float n2 = steam_hash(v_uv * 6.4 + vec2(v_seed * 1.7, -v_life * 2.1));
	float wisp = smoothstep(0.18, 0.88, n1 * 0.56 + n2 * 0.44);
	float life_fade = smoothstep(0.0, 0.24, v_life) * pow(1.0 - smoothstep(0.32, 1.0, v_life), 1.45);
	float alpha = steam_tint.a * radial * wisp * life_fade;
	if (alpha < 0.004) discard;
	ALBEDO = steam_tint.rgb;
	ALPHA = alpha;
	ROUGHNESS = 0.96;
	SPECULAR = 0.04;
	EMISSION = vec3(0.0);
}
