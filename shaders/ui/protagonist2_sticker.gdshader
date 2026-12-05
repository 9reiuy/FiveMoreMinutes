shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/ui/phone_environment_sampling.gdshaderinc"

uniform sampler2D sticker_print : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D sticker_finish : filter_linear_mipmap, repeat_disable;
uniform float foil_strength : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 sticker_rect = vec4(0.0, 0.0, 1.0, 1.0);
instance uniform vec2 foil_cells = vec2(28.0);

const vec3 BAND_CENTRES_UM = vec3(0.618, 0.541, 0.459);
const vec3 BAND_WIDTHS_UM = vec3(0.085, 0.066, 0.062);
const float FILM_IOR = 1.52;
const float CARRIER_IOR = 2.46;

varying vec3 grating_axis;
varying float groove_pitch_um;
varying float grating_weight;
varying float film_thickness_um;
varying float film_coverage;

float flake_hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

vec3 wavelength_response(float wavelength_um) {
	vec3 difference = (wavelength_um - BAND_CENTRES_UM) / BAND_WIDTHS_UM;
	vec3 response = max(vec3(0.0), 1.0 - difference * difference);
	return response * response;
}

vec3 airy_reflectance(float air_to_film, float film_to_carrier, vec3 phase_cosine) {
	float product = air_to_film * film_to_carrier;
	vec3 interference = 2.0 * product * phase_cosine;
	return (air_to_film * air_to_film + film_to_carrier * film_to_carrier + interference)
		/ max(vec3(0.0001), 1.0 + product * product + interference);
}

vec3 film_fresnel(float incidence, float thickness_um) {
	float cosine_air = clamp(incidence, 0.001, 1.0);
	float sine_air_squared = 1.0 - cosine_air * cosine_air;
	float cosine_film = sqrt(1.0 - sine_air_squared / (FILM_IOR * FILM_IOR));
	float cosine_carrier = sqrt(1.0 - sine_air_squared / (CARRIER_IOR * CARRIER_IOR));
	float s_air = (cosine_air - FILM_IOR * cosine_film) / (cosine_air + FILM_IOR * cosine_film);
	float s_carrier = (FILM_IOR * cosine_film - CARRIER_IOR * cosine_carrier)
		/ (FILM_IOR * cosine_film + CARRIER_IOR * cosine_carrier);
	float p_air = (FILM_IOR * cosine_air - cosine_film) / (FILM_IOR * cosine_air + cosine_film);
	float p_carrier = (CARRIER_IOR * cosine_film - FILM_IOR * cosine_carrier)
		/ (CARRIER_IOR * cosine_film + FILM_IOR * cosine_carrier);
	// Phase from the round trip inside the film. Average over a finite RGB bandwidth.
	float phase_um = 4.0 * PI * FILM_IOR * thickness_um * cosine_film;
	vec3 phase_cosine = 0.5 * cos(phase_um / BAND_CENTRES_UM)
		+ 0.25 * cos(phase_um / (BAND_CENTRES_UM - 0.016))
		+ 0.25 * cos(phase_um / (BAND_CENTRES_UM + 0.016));
	return 0.5 * (airy_reflectance(s_air, s_carrier, phase_cosine)
		+ airy_reflectance(p_air, p_carrier, phase_cosine));
}

vec3 substrate_fresnel(vec3 albedo, float metalness, float incidence) {
	vec3 base_reflectance = mix(vec3(0.04), albedo, metalness);
	return mix(base_reflectance, vec3(1.0), pow(1.0 - clamp(incidence, 0.0, 1.0), 5.0));
}

vec3 coated_fresnel(vec3 substrate, float incidence, float thickness_um, float coverage) {
	vec3 film = film_fresnel(incidence, thickness_um);
	vec3 transmission = 1.0 - film;
	return mix(substrate, film + substrate * transmission * transmission, coverage);
}

float microfacet_specular(float ndotl, float ndotv, float ndoth, float roughness) {
	float alpha = roughness * roughness;
	float alpha_squared = alpha * alpha;
	float denominator = ndoth * ndoth * (alpha_squared - 1.0) + 1.0;
	float distribution = alpha_squared / (PI * denominator * denominator);
	float smith = ndotl * sqrt(alpha_squared + (1.0 - alpha_squared) * ndotv * ndotv)
		+ ndotv * sqrt(alpha_squared + (1.0 - alpha_squared) * ndotl * ndotl);
	return distribution * 0.5 * ndotl / max(smith, 0.0001);
}

void fragment() {
	vec4 print_ink = texture(sticker_print, UV);
	vec2 finish = texture(sticker_finish, UV).rg;
	ALPHA = print_ink.a;
	ALPHA_SCISSOR_THRESHOLD = 0.48;

	vec2 sticker_uv = (UV - sticker_rect.xy) / sticker_rect.zw;
	vec2 grid = sticker_uv * foil_cells;
	vec2 cell = floor(grid) + sticker_rect.xy * 119.0;
	float seed = flake_hash(cell);
	vec2 facets = vec2(flake_hash(cell + 17.0), flake_hash(cell - 23.0)) - 0.5;
	vec2 offset = fract(grid) - 0.5 - facets * 0.43;
	float shape_angle = seed * 6.283185;
	vec2 axes = vec2(cos(shape_angle), sin(shape_angle));
	vec2 rotated = vec2(dot(offset, axes), dot(offset, vec2(-axes.y, axes.x)));
	float distance_to_flake = max(abs(rotated.x) + abs(rotated.y) * 0.30, abs(rotated.y) * 1.25);
	float antialias = min(length(fwidth(grid)) * 0.31, 0.23);
	float flake = 1.0 - smoothstep(0.071 + seed * 0.081, 0.23 + antialias, distance_to_flake);
	flake *= smoothstep(0.07, 0.27, seed) * (1.0 - finish.g * 0.72);

	float foil_edge = finish.r * foil_strength;
	float coating = foil_strength * (1.0 - finish.g * 0.73);
	// A shallow, smoothly rolled laminate. The die-cut glitter keeps finer facets.
	vec2 laminate_slope = (sticker_uv - 0.5) * vec2(0.37, 0.25);
	laminate_slope.x += 0.027 * sin(TAU * (sticker_uv.y * 0.83 + sticker_uv.x * 0.19));
	laminate_slope.y += 0.022 * sin(TAU * (sticker_uv.x * 0.72 + sticker_uv.y * 0.21));
	vec2 slope = laminate_slope * coating + facets * foil_edge * flake * 0.27;
	vec3 normal = normalize(NORMAL + TANGENT * slope.x + BINORMAL * slope.y);
	float thickness = 0.245 + sticker_uv.x * 0.237 + sticker_uv.y * 0.060;
	thickness += 0.036 * sin(PI * (sticker_uv.x * 0.46 + sticker_uv.y * 0.79 + 0.11));
	float groove_angle = flake_hash(cell + vec2(31.0, 8.0)) * PI;
	vec3 axis = cos(groove_angle) * TANGENT + sin(groove_angle) * BINORMAL;
	axis = normalize(axis - dot(axis, normal) * normal);
	float pitch_um = mix(0.96, 1.36, flake_hash(cell + vec2(5.0, 51.0)));
	grating_axis = axis;
	groove_pitch_um = pitch_um;
	grating_weight = foil_edge * (0.12 + flake * 0.45) * (1.0 - finish.g * 0.80);
	film_thickness_um = thickness;
	film_coverage = coating;

	vec3 ink = mix(print_ink.rgb, print_ink.rgb * 0.83 + vec3(0.05, 0.041, 0.055), finish.g);
	float silver_albedo = mix(0.30, 0.42, flake) * (1.0 - finish.g * 0.20);
	vec3 base_albedo = mix(ink, vec3(silver_albedo), foil_edge);
	ALBEDO = base_albedo;
	NORMAL = normal;
	float roughness = clamp(mix(0.53, 0.34, coating) - foil_edge * flake * 0.065 + finish.g * 0.21, 0.27, 0.85);
	float metalness = 0.01 + coating * 0.095 + foil_edge * 0.39;
	ROUGHNESS = roughness;
	METALLIC = metalness;
	SPECULAR = 0.5;
	RADIANCE = vec4(0.0);
	if (environment_ready && coating > 0.005) {
		vec3 view = normalize(VIEW);
		float incidence = max(dot(normal, view), 0.0);
		vec3 room_reflection = phone_environment(mat3(INV_VIEW_MATRIX) * reflect(-view, normal), roughness);
		vec3 substrate = substrate_fresnel(base_albedo, metalness, incidence);
		vec3 layered = coated_fresnel(substrate, incidence, thickness, 1.0);
		// Godot applies its own substrate Fresnel to RADIANCE after sampling.
		RADIANCE = vec4(room_reflection * layered / max(substrate, vec3(0.025)), coating);
	}
}

void light() {
	vec3 incident = normalize(LIGHT);
	vec3 outgoing = normalize(VIEW);
	float normal_incidence = max(dot(NORMAL, incident), 0.0);
	vec3 wave_change = incident + outgoing;
	vec3 half_vector = wave_change * inversesqrt(max(dot(wave_change, wave_change), 0.0001));
	float grazing = clamp(dot(outgoing, half_vector), 0.0, 1.0);
	vec3 substrate = substrate_fresnel(ALBEDO, METALLIC, grazing);
	vec3 reflectance = coated_fresnel(substrate, grazing, film_thickness_um, film_coverage);
	vec3 flux = LIGHT_COLOR * ATTENUATION;
	vec3 irradiance = flux * (normal_incidence / PI);
	vec3 mirror_highlight;
	if (LIGHT_IS_AREA) {
		irradiance = flux * LIGHT_AREA_DIFFUSE_MULTIPLIER;
		mirror_highlight = flux * LIGHT_AREA_SPECULAR_MULTIPLIER
			* reflectance / max(substrate, vec3(0.025));
	} else {
		float ndotv = max(dot(NORMAL, outgoing), 0.001);
		float ndoth = max(dot(NORMAL, half_vector), 0.0);
		mirror_highlight = flux * reflectance * microfacet_specular(normal_incidence, ndotv, ndoth, ROUGHNESS);
	}
	float film_loss = dot(reflectance - substrate, vec3(0.2126, 0.7152, 0.0722));
	DIFFUSE_LIGHT += irradiance * (1.0 - clamp(film_loss, 0.0, 1.0));

	vec3 diffraction = vec3(0.0);
	if (grating_weight > 0.005 && normal_incidence > 0.0) {
		// L and V point away from the foil. Their tangent sum is the wave-vector change.
		// The zero order is the mirror highlight above. The next two orders split the light.
		float wavelength_um = groove_pitch_um * abs(dot(wave_change, grating_axis));
		float across = dot(wave_change, cross(NORMAL, grating_axis));
		float width = LIGHT_IS_AREA ? 0.24 : 0.14;
		float transverse_lobe = exp2(-1.7 * across * across / (width * width));
		vec3 orders = wavelength_response(wavelength_um) + 0.19 * wavelength_response(wavelength_um * 0.5);
		diffraction = irradiance * orders * transverse_lobe * grating_weight * 0.73;
	}
	SPECULAR_LIGHT += (mirror_highlight + diffraction) * SPECULAR_AMOUNT;
}
