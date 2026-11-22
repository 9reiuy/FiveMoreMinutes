shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene_color : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D paper_texture : filter_linear, repeat_disable;
uniform sampler2D glyph_masks : filter_linear, repeat_disable;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float red_slant : hint_range(-0.20, 0.20) = 0.058;
uniform float red_opacity_over_white : hint_range(0.0, 1.0) = 0.70;
uniform float ink_warp : hint_range(0.0, 1.5) = 1.0;
uniform float rgb_spread : hint_range(0.0, 8.0) = 3.8;

vec2 contour_corner(vec2 cell) {
	vec2 point = fract(cell * vec2(0.1031, 0.11369));
	point += dot(point, point.yx + 19.19);
	return fract(vec2(point.x * point.y, (point.x + point.y) * point.x));
}

vec2 contour_wear(vec2 position) {
	vec2 cell = floor(position);
	vec2 at = smoothstep(vec2(0.0), vec2(1.0), fract(position));
	vec2 top = mix(contour_corner(cell), contour_corner(cell + vec2(1.0, 0.0)), at.x);
	vec2 bottom = mix(contour_corner(cell + vec2(0.0, 1.0)), contour_corner(cell + vec2(1.0)), at.x);
	return mix(top, bottom, at.y) - 0.5;
}

vec2 warp_ink(vec2 position, float amount) {
	vec2 xy = position * 2.0;
	float x = xy.x;
	float y = xy.y;
	// Give different parts of the line their own lean and a curved baseline.
	vec2 bend = vec2(
		0.029 * (y * y - 0.22) * sin(2.8 * x + 0.5) + 0.024 * y * sin(5.0 * x + 0.9),
		0.016 * sin(5.7 * x + 0.8) + 0.013 * x * y
	);
	// Local contour variation stays with the lettering as it scales.
	vec2 edge = contour_wear(xy * vec2(9.0, 11.0) + vec2(19.7, 27.9)) * vec2(0.0052, 0.0080);
	return position + (bend + edge) * amount;
}

float ink_mask(vec2 uv, float row) {
	vec2 sample_uv = clamp(uv, vec2(0.0008), vec2(0.9992));
	sample_uv.y = (sample_uv.y + row) * 0.5;
	return texture(glyph_masks, sample_uv).a;
}

vec3 ink_channels(vec2 uv, float row, vec2 offset_px) {
	vec2 offset = dFdx(uv) * offset_px.x + dFdy(uv) * offset_px.y;
	return vec3(ink_mask(uv + offset, row), ink_mask(uv, row), ink_mask(uv - offset, row));
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float plate_aspect = 16.0 / 9.0;
	vec2 fit = vec2(max(1.0, aspect / plate_aspect), max(1.0, plate_aspect / aspect));
	vec2 center = (UV - 0.5) * fit;
	vec2 red_position = center / (1.0 + flash * 0.038);
	red_position.x -= red_position.y * red_slant;
	vec2 red_uv = warp_ink(red_position, ink_warp) + 0.5;
	vec2 white_uv = warp_ink(center / (1.0 + flash * 0.092), ink_warp * 0.24) + 0.5;

	// The camera finish's opposing red/blue offsets, applied to the ink masks.
	vec2 screen_center = UV * 2.0 - 1.0;
	float radius_squared = dot(screen_center, screen_center);
	float radial_gain = mix(1.0 / 3.0, 1.0, smoothstep(0.20, 1.35, radius_squared));
	float outer_ink = smoothstep(0.06, 0.37, radius_squared);
	vec2 offset_px = normalize(screen_center + vec2(0.001)) * rgb_spread * (1.0 + flash * 0.5) * radial_gain * outer_ink;

	float paper = texture(paper_texture, UV).r;
	vec3 red = ink_channels(red_uv, 0.0, offset_px);
	vec3 white = pow(ink_channels(white_uv, 1.0, offset_px), vec3(0.83));
	float edge = smoothstep(0.30, 0.70, length(UV - 0.5));
	vec3 scene = texture(scene_color, SCREEN_UV).rgb;
	vec3 backing = mix(scene, vec3(paper), mix(0.25, 0.56, edge));
	vec3 behind = mix(backing, vec3(1.0), white);
	vec3 vermilion = mix(vec3(0.435, 0.020, 0.019), vec3(0.674, 0.045, 0.037),
		smoothstep(0.08, 0.95, UV.y));
	vermilion *= 0.90 + min(paper, 0.14) * 1.5;

	// The red lettering is a foreground ink. It transmits more light where the white text is strongest.
	vec3 transmission = smoothstep(0.08, 0.94, white);
	vec3 opacity = red * mix(vec3(1.0), vec3(red_opacity_over_white), transmission);
	vec3 printing = mix(behind, vermilion, opacity);
	COLOR = vec4(printing, strength);
}
