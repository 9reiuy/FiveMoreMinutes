shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 night_glass : source_color;
uniform vec4 interior_light : source_color;
uniform sampler2D district_light : filter_linear, repeat_enable;
uniform vec4 floor_layout; // Storey height, sill, head, window half-width.
uniform float bay_width;
uniform float occupancy;
uniform float circuit_length;
uniform bool mechanical = false;

varying flat float facade_address;
varying flat float panel_width;
varying flat vec4 district_window;
varying float elevation;

float window_hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(.1031, .11369, .13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float filtered_box(float distance, float radius, float footprint) {
	float half_pixel = max(.001, footprint * .5);
	return clamp((radius - distance + half_pixel) / (2.0 * half_pixel), 0.0, 1.0);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	panel_width = length(MODEL_MATRIX[0].xyz);
	vec2 address = floor(vec2(at.x, mod(at.z + .01, circuit_length)) * 2.0);
	facade_address = window_hash(address) * 91.0;
	district_window = textureLod(district_light, vec2(fract(-at.z / circuit_length), .75), 0.0);
	elevation = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec2 grid = vec2(UV.x * max(1.0, round(panel_width / bay_width)), elevation / floor_layout.x);
	vec2 pixel = fwidth(grid);
	vec2 cell = fract(grid);
	vec2 index = floor(grid);
	float half_height = (floor_layout.z - floor_layout.y) * .5;
	float mid_height = floor_layout.y + half_height;
	float aperture = filtered_box(abs(cell.y - mid_height), half_height, pixel.y);
	aperture *= filtered_box(abs(cell.x - .5), floor_layout.w, pixel.x);
	float floor_power = window_hash(vec2(floor(index.y / 3.0), floor(facade_address / 7.0)));
	float tenant = window_hash(vec2(index.x + facade_address, index.y));
	float lit = smoothstep(1.0 - occupancy, 1.13 - occupancy, tenant * .71 + floor_power * .29);
	if (mechanical) {
		lit *= 1.0 - step(1.0, mod(index.y + floor(facade_address / 12.0), 3.0));
	}
	float room = smoothstep(floor_layout.y, floor_layout.z, cell.y);
	float light_detail = 1.0 - smoothstep(.18, .72, max(pixel.x, pixel.y));
	float average_open = 4.0 * half_height * floor_layout.w;
	aperture = mix(average_open, aperture, light_detail);
	lit = mix(occupancy * (mechanical ? .21 : .62), lit, light_detail);
	vec3 glass = night_glass.rgb * (.77 + room * .23);
	ALBEDO = mix(night_glass.rgb * .50, glass, aperture);
	vec3 room_light = mix(interior_light.rgb, district_window.rgb, .48) * district_window.a;
	float night_power = mix(1.0, .58, smoothstep(11.0, 29.0, elevation));
	EMISSION = aperture * (glass * .035 + room_light * (.34 + room * .54) * lit * night_power);
	ROUGHNESS = mix(.88, .47, aperture);
	SPECULAR = .23;
}
