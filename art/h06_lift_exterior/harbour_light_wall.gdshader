shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D opaque_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 half_size;
uniform vec4 ground_light : source_color;
uniform vec4 upper_light : source_color;
uniform float extinction;
varying vec3 wall_surface;
varying flat vec3 eye;

void vertex() {
	wall_surface = VERTEX;
	eye = (inverse(MODELVIEW_MATRIX) * vec4(0., 0., 0., 1.)).xyz;
}

// Light from the lower storeys collects in broad, shallow bands. Their
// movement follows the length of the street in local metres.
vec4 air_at(vec3 point, float wind) {
	vec3 uv = point / (2.0 * half_size) + 0.5;
	vec3 edge = min(uv, 1.0 - uv);
	float street = smoothstep(0.0, 0.16, edge.x) * smoothstep(0.0, 0.22, edge.z);
	float eddy = sin((point.x - wind) * 0.043 + sin(point.z * 0.17) * 0.77);
	float veil = uv.y + 0.033 * eddy;
	float height = smoothstep(0.0, 0.17, uv.y) * (1.0 - smoothstep(0.48, 1.0, uv.y));
	float gallery = 1.0 - smoothstep(0.022, 0.125, abs(veil - 0.39));
	float pavement = 1.0 - smoothstep(0.018, 0.094, abs(veil - 0.19));
	float frontage = mix(0.70, 1.0, smoothstep(0.12, 0.72, uv.x));
	float density = street * height * frontage * (0.45 + 0.49 * gallery + 0.28 * pavement);
	vec3 spill = mix(ground_light.rgb, upper_light.rgb, smoothstep(0.22, 0.81, veil));
	return vec4(spill, density * (0.94 + 0.13 * eddy));
}

void fragment() {
	// Render the entry surface only. Its front-to-back path ends on the first
	// opaque facade inside the wall, or on the far side of the volume.
	vec3 ray = normalize(wall_surface - eye);
	vec3 inverse_ray = mix(vec3(-1.0), vec3(1.0), step(vec3(0.), ray)) / max(abs(ray), vec3(0.00001));
	vec3 exits = max((-half_size - eye) * inverse_ray, (half_size - eye) * inverse_ray);
	float leave = min(min(exits.x, exits.y), exits.z);
	vec4 hit = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(opaque_depth, SCREEN_UV, 0.0).r, 1.0);
	float enter = length(wall_surface - eye);
	float span = max(0.0, min(leave, length(hit.xyz) / max(hit.w, 0.000001)) - enter);
	const int SAMPLES = 6;
	float wind = 13.0 * sin(TIME * TAU / 225.0);
	float step_length = span / float(SAMPLES);
	float transmission = 1.0;
	vec3 total_light = vec3(0.0);
	for (int i = 0; i < SAMPLES; i++) {
		vec4 air = air_at(wall_surface + ray * ((float(i) + 0.5) * step_length), wind);
		float absorbed = 1.0 - exp(-extinction * step_length * air.a);
		total_light += air.rgb * absorbed * transmission;
		transmission *= 1.0 - absorbed;
	}
	ALPHA = 1.0 - transmission;
	ALBEDO = total_light / max(ALPHA, 0.0001);
}
