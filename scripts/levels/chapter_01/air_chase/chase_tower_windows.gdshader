shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "chase_tenant_interior.gdshaderinc"

uniform vec4 glass_tint : source_color = vec4(.38, .65, .58, 1.0);
uniform int tenant_family = 0;
uniform float story_height = 4.35;
uniform float occupancy = .30;
uniform int sash_count = 2;
uniform bool tall_windows = true;
uniform bool shared_floors = false;
uniform float floor_origin = 0.0;
uniform float circuit_length = 1008.0;

varying vec2 panel_size;
varying flat float address;
varying float window_elevation;
varying vec3 pane_ray;

float noise_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(63.39, 21.53))) * 4793.18);
}

void vertex() {
	panel_size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 at = MODEL_MATRIX[3].xyz;
	address = floor(at.x * 2.1) + floor(mod(at.z, circuit_length) * .74) * 1.79;
	window_elevation = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	pane_ray = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float floors = max(1.0, round(panel_size.y / story_height));
	float vertical = shared_floors ? (window_elevation - floor_origin) / story_height : (1.0 - UV.y) * floors;
	vec2 bay = vec2(UV.x, vertical);
	vec2 cell = fract(bay);
	vec2 aa = max(fwidth(bay), vec2(.001));
	float low = tall_windows ? .13 : .37;
	float high = tall_windows ? .86 : .83;
	float aperture = smoothstep(low - aa.y, low + aa.y, cell.y) *
		(1.0 - smoothstep(high - aa.y, high + aa.y, cell.y));
	float edge = min(cell.x, 1.0 - cell.x);
	aperture *= smoothstep(.054 - aa.x, .090 + aa.x, edge);
	float sash = abs(fract(cell.x * float(sash_count) + .5) - .5);
	float frame = smoothstep(.023, .023 + aa.x * float(sash_count), sash);
	float glass = aperture * mix(.22, 1.0, frame);
	float floor_id = floor(bay.y);
	float random = noise_cell(vec2(address, floor_id));
	float treatment = noise_cell(vec2(address + 7.2, floor_id + 13.0));
	float bulb = noise_cell(vec2(address - 19.3, floor_id));
	float occupied = smoothstep(1.0 - occupancy, 1.04 - occupancy, random);
	float ceiling = smoothstep(low, high, cell.y);
	float shade = smoothstep(.27, .40, cell.x + cell.y * .055);
	vec3 lit = mix(glass_tint.rgb, vec3(.94, .57, .25), smoothstep(.51, .94, bulb) * .75);
	float blind_edge = fract(cell.y * 9.0);
	float blind_visibility = 1.0 - smoothstep(.035, .093, aa.y);
	float shutter = mix(.81, .42 + .55 * smoothstep(.19, .37, blind_edge), blind_visibility);
	float curtain_edge = .38 + treatment * .27;
	float curtain = mix(.19, 1.0, smoothstep(curtain_edge-aa.x, curtain_edge+aa.x, cell.x));
	float coverage = treatment < .31 ? shutter : (treatment < .68 ? curtain : mix(.59, 1.0, shade));
	vec3 inside = lit * (.37 + .63 * ceiling) * coverage;
	vec2 opening_size = vec2(.88, high - low);
	vec2 footprint = aa / opening_size;
	float resolved = 1.0 - smoothstep(.068, .20, max(footprint.x, footprint.y));
	if (occupied > .005 && resolved > .001) {
		vec2 aperture_uv = clamp((cell - vec2(.06, low)) / opening_size, vec2(0.0), vec2(1.0));
		float rows = shared_floors ? panel_size.y / story_height : floors;
		vec2 slope = pane_ray.xy / max(-pane_ray.z, .001) * vec2(1.0, rows) / opening_size;
		float design = float(tenant_family * 2) + step(.5, bulb);
		vec3 furnished = tenant_room(aperture_uv, slope, footprint, design, random);
		float textile = treatment < .23 ? shutter : (treatment < .43 ? curtain : 1.0);
		inside = mix(inside, furnished * 1.62 * textile, resolved);
	}
	vec3 obscured = mix(vec3(.019, .021, .024), glass_tint.rgb * .104, occupied);
	ALBEDO = mix(vec3(.029, .031, .035), obscured, glass);
	float lamp_strength = mix(.30, .54, smoothstep(.82, .99, random));
	lamp_strength *= shared_floors ? 1.37 : 1.0;
	lamp_strength *= mix(1.0, .58, smoothstep(8.0, 27.0, window_elevation));
	EMISSION = glass * (inside * occupied * lamp_strength + glass_tint.rgb * .011);
	ROUGHNESS = mix(.91, .43, glass);
	SPECULAR = .19;
}
