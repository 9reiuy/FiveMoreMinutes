shader_type spatial;
render_mode cull_back, shadows_disabled, specular_disabled;

uniform sampler2D poster_atlas : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D alternate_atlas : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform vec4 poster_region = vec4(0.0, 0.0, 0.5, 0.5);
uniform vec4 alternate_region = vec4(0.0, 0.0, 0.5, 0.5);
uniform vec2 poster_fit = vec2(1.0);
uniform vec2 alternate_fit = vec2(1.0);
uniform float broadcast_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec2 phosphor_grid = vec2(78.0, 52.0);
uniform float backlight = 1.8;

vec3 read_poster(sampler2D atlas, vec2 uv, vec4 region, vec2 fit) {
	vec2 image_uv = (uv - 0.5) * fit + 0.5;
	vec2 pixel = max(fwidth(image_uv), vec2(0.0001));
	vec2 outside = max(-image_uv, image_uv - 1.0);
	vec2 coverage = 1.0 - smoothstep(vec2(0.0), pixel, outside);
	vec2 texel = 1.0 / vec2(textureSize(atlas, 0));
	vec2 padding = clamp(pixel * region.zw * .56, texel * 3.0, region.zw * .12);
	vec2 sample_uv = region.xy + mix(padding, region.zw - padding, image_uv);
	vec3 picture = textureGrad(atlas, clamp(sample_uv, region.xy + padding, region.xy + region.zw - padding),
		dFdx(sample_uv), dFdy(sample_uv)).rgb;
	return mix(vec3(0.005, 0.006, 0.008), picture, coverage.x * coverage.y);
}

void fragment() {
	vec3 picture = read_poster(poster_atlas, UV, poster_region, poster_fit);
	if (broadcast_mix > 0.001) {
		picture = mix(picture, read_poster(alternate_atlas, UV, alternate_region, alternate_fit), broadcast_mix);
	}
	vec2 tube = UV * phosphor_grid;
	vec2 footprint = fwidth(tube);
	vec2 phase = fract(tube);
	float scan_strength = 1.0 - smoothstep(0.30, 0.66, footprint.y);
	float beam = smoothstep(0.06, 0.23, min(phase.y, 1.0 - phase.y));
	float scan = mix(1.0, 0.51 + 0.68 * beam, scan_strength);
	float refresh = abs(fract(UV.y - TIME * .13 + .5) - .5);
	scan *= 1.0 + (1.0 - smoothstep(.023, .069, refresh)) * scan_strength * .042;
	// Red, green and blue phosphors occupy three distinct columns per slot.
	vec3 separation = abs(fract(phase.x - vec3(0.1667, 0.5, 0.8333) + 0.5) - 0.5);
	vec3 phosphor = mix(vec3(0.67), vec3(1.68), 1.0 - smoothstep(0.07, 0.23, separation));
	float mask_strength = 1.0 - smoothstep(0.10, 0.26, footprint.x);
	float grain = fract(sin(dot(floor(tube), vec2(31.81, 79.16))) * 43758.55);
	float grit = 1.0 + (grain - 0.5) * 0.22 * scan_strength * (1.0 - smoothstep(0.3, 0.7, footprint.x));
	vec2 edge = min(UV, 1.0 - UV);
	float glass = mix(0.54, 1.0, smoothstep(0.004, 0.03, min(edge.x, edge.y)));
	ALBEDO = picture * 0.19;
	EMISSION = picture * backlight * glass * scan * grit * mix(vec3(1.0), phosphor, mask_strength);
	ROUGHNESS = 0.48;
}
