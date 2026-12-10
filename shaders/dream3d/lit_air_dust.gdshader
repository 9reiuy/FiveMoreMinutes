shader_type spatial;
// Purely lit floating micro-dust motes for light shafts & atmospheric interiors.
// Zero constant emission: motes gleam naturally inside real light beams and
// disappear completely when room lights are off.
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert;

uniform vec4 dust_tint : source_color = vec4(0.92, 0.95, 1.0, 1.0);
uniform float mote_scale = 1.0;
uniform float drift_speed = 0.22;

varying float v_vis;
varying float v_grain;

void vertex() {
	float seed = INSTANCE_CUSTOM.x * 6.2831853;
	float speed = mix(0.65, 1.35, INSTANCE_CUSTOM.y) * drift_speed;
	v_grain = INSTANCE_CUSTOM.z;
	float amp = mix(0.18, 0.42, INSTANCE_CUSTOM.w);

	float t = TIME * speed + seed;
	vec3 drift = vec3(
		sin(t * 0.83 + seed) * amp,
		sin(t * 0.47 + seed * 1.7) * amp * 0.55,
		cos(t * 0.71 + seed * 0.6) * amp
	);
	v_vis = 0.55 + 0.45 * sin(t * 1.15 + seed * 2.3);

	// Camera-facing billboard anchored at instance world origin + drift
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	facing[3].xyz += drift;
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	VERTEX *= mix(0.022, 0.048, v_grain) * mote_scale;
	// Upward-biased normal lets overhead spotlights & window beams catch dust cleanly
	NORMAL = vec3(0.0, 0.75, 0.66);
}

void fragment() {
	// Crisp 3x3 pixel-aligned mote
	vec2 px = floor(UV * 3.0);
	float d = length(px - vec2(1.0));
	if (d > 1.15) discard;
	float core = 1.0 - smoothstep(0.2, 1.15, d);
	if (v_vis * core < 0.16) discard;
	ALBEDO = dust_tint.rgb * mix(0.75, 1.0, v_grain);
	ROUGHNESS = 0.90;
	SPECULAR = 0.18;
	EMISSION = vec3(0.0);
}
