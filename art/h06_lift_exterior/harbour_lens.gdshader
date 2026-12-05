shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform sampler2DArray cladding : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float address = 0.0;
uniform vec4 finish_tint : source_color = vec4(1.0);
uniform bool enamel = false;
uniform bool front_only = false;
uniform vec4 lamp_colour : source_color = vec4(1.0);
uniform float lamp_power = 0.0;
uniform vec4 muted_colour : source_color = vec4(1.0);
uniform float muted_power = 0.0;
uniform int lens_count = 0;
uniform int bright_count = 0;
uniform int bare_lens_count = 0;
// Lens centre and full dimensions in model metres. Zero width wraps the cornice.
uniform vec4 lenses[25];
varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
}

float lens_area(vec2 sample_lo, vec2 sample_hi, vec2 centre, vec2 half_size) {
	vec2 overlap = clamp(min(sample_hi, centre + half_size) - max(sample_lo, centre - half_size),
			vec2(0.0), sample_hi - sample_lo);
	vec2 fraction = overlap / max(sample_hi - sample_lo, vec2(.0001));
	return fraction.x * fraction.y;
}

vec3 relief_normal(vec3 normal, vec3 position, vec2 uv, vec2 slope) {
	vec3 across = cross(dFdy(position), normal);
	vec3 up = cross(normal, dFdx(position));
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 tangent = across * dx.x + up * dy.x;
	vec3 bitangent = across * dx.y + up * dy.y;
	float scale = inversesqrt(max(max(dot(tangent, tangent), dot(bitangent, bitangent)), 1.0e-12));
	return normalize(normal + scale * (tangent * slope.x + bitangent * slope.y));
}

void fragment() {
	bool horizontal = abs(local_normal.y) > .70;
	vec2 site = horizontal ? local_point.xz : UV;
	vec2 coat_uv = site / (enamel ? vec2(3.1, 5.6) : vec2(12.0, 14.0));
	vec2 offset = vec2(address * .137, address * .211);
	vec4 coat = texture(cladding, vec3(coat_uv + offset, 1.0));
	float drift = texture(cladding, vec3(site / vec2(17.0, 47.0) + offset.yx, 0.0)).r;
	float grain = (.42 + .64 * coat.r + .42 * drift) * mix(.82, 1.10, drift);
	vec3 paint = enamel ? vec3(.035, .045, .050) : vec3(.018, .028, .040);
	if (!enamel) {
		vec2 panels = site / vec2(5.6, 3.65);
		float seam = city_window_coverage(panels.x, .052, .027);
		float course = city_window_coverage(panels.y, .036, .029);
		float runoff = seam * smoothstep(.37, .70, drift) * (1.0 - smoothstep(.13, .94, fract(panels.y)));
		grain *= 1.0 - .27 * (seam + .83 * course + .59 * runoff);
		if (horizontal) {
			paint = vec3(.038, .055, .065);
		}
	}
	paint *= finish_tint.rgb * grain;

	// Integrate irradiance over the pixel footprint on the opaque face. The
	// original light core retains its size and radiance even below one pixel.
	vec2 point = local_point.xy;
	vec2 half_pixel = max(fwidth(point), vec2(.0001)) * .5;
	vec2 sample_lo = point - half_pixel;
	vec2 sample_hi = point + half_pixel;
	float bright_area = 0.0;
	float muted_area = 0.0;
	float channel_area = 0.0;
	if (!front_only || local_normal.z > .9) {
		for (int i = 0; i < lens_count; i++) {
			vec4 lens = lenses[i];
			vec2 half_size = lens.zw * .5;
			if (lens.z == 0.0) {
				half_size.x = abs(point.x - lens.x) + half_pixel.x;
			}
			float area = lens_area(sample_lo, sample_hi, lens.xy, half_size);
			bright_area += i < bright_count ? area : 0.0;
			muted_area += i >= bright_count ? area : 0.0;
			if (enamel && i < lens_count - bare_lens_count) {
				vec2 backing = lens.z > lens.w ? vec2(half_size.x + .095, .25) : half_size + vec2(.095, .08);
				channel_area += lens_area(sample_lo, sample_hi, lens.xy, backing);
			}
		}
	}
	float lens_coverage = clamp(bright_area + muted_area, 0.0, 1.0);
	float dark_channel = clamp(channel_area - lens_coverage, 0.0, 1.0);
	paint *= 1.0 - dark_channel * .26;

	vec2 lens_site = enamel ? point : site;
	vec2 frost_uv = lens_site / vec2(1.6, 2.7);
	vec4 lens_glass = texture(cladding, vec3(frost_uv, 0.0));
	float flutes = city_window_coverage(lens_site.x / .14, .5, .16);
	float frost = .80 + .15 * lens_glass.r + .09 * flutes;
	vec3 lens_albedo = lamp_colour.rgb * bright_area + muted_colour.rgb * muted_area;
	vec3 radiance = lamp_colour.rgb * lamp_power * bright_area + muted_colour.rgb * muted_power * muted_area;
	ALBEDO = paint * (1.0 - lens_coverage) + lens_albedo * (.37 * frost);
	EMISSION = radiance * frost;
	ROUGHNESS = mix((enamel ? .75 : .72) + (coat.a - .45) * .22, .57 + .19 * lens_glass.a, lens_coverage);
	METALLIC = (enamel ? .047 : .064) * (1.0 - lens_coverage);
	SPECULAR = mix(.15, .22, lens_coverage);
	vec3 coat_normal = relief_normal(normalize(NORMAL), VERTEX, coat_uv, (coat.gb * 2.0 - 1.0) * .27);
	vec3 lens_normal = relief_normal(normalize(NORMAL), VERTEX, frost_uv, (lens_glass.gb * 2.0 - 1.0) * .14);
	NORMAL = normalize(mix(coat_normal, lens_normal, lens_coverage));
}
