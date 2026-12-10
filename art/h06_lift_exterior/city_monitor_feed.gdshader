shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D city_image : hint_screen_texture, repeat_disable, filter_linear;
uniform float ride_seconds = 0.0;

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

float video_noise(vec2 cell) {
	vec3 p = fract(cell.xyx * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 centered = SCREEN_UV * 2.0 - 1.0;
	vec2 glass = centered * (0.994 + 0.023 * centered.yx * centered.yx);
	vec2 uv = glass * 0.5 + 0.5;
	float rows = min(224.0, 1.0 / (3.0 * SCREEN_PIXEL_SIZE.y));
	float field = floor(ride_seconds * 18.0);
	float band_distance = abs(fract(uv.y - ride_seconds * 0.14 + 0.24) - 0.5);
	float hum_bar = 1.0 - smoothstep(0.012, 0.092, band_distance);
	float line_noise = video_noise(vec2(floor(uv.y * rows), field));
	uv.x += (line_noise - 0.5) * hum_bar * SCREEN_PIXEL_SIZE.x * 0.8;

	// Keep luminance detail sharp. On an analogue cable the colour signal trails
	// a bright window slightly, without splitting it into three light sources.
	float dx = max(SCREEN_PIXEL_SIZE.x, SCREEN_PIXEL_SIZE.x / (SCREEN_PIXEL_SIZE.y * 720.0));
	vec3 source = texture(city_image, uv).rgb;
	vec3 trailing = texture(city_image, uv - vec2(1.55 * dx, 0.0)).rgb;
	float y = dot(source, LUMA);
	float trailing_y = dot(trailing, LUMA);
	vec3 chroma = mix(source - y, trailing - trailing_y, 0.34);
	float beam = y * 1.08 + 0.08 * max(trailing_y - y, 0.0);
	vec3 signal = vec3(0.80, 1.045, 1.055) * beam + 0.32 * chroma;

	// Anchor the raster to the glass; only the sync band and grain move.
	float scan = cos(TAU * uv.y * rows);
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 cell = floor(uv * vec2(aspect, 1.0) * (2.0 * rows));
	float grain = video_noise(cell + vec2(field * 11.0, field * 3.0)) - 0.5;
	signal += vec3(0.008, 0.014, 0.015) + grain * mix(0.035, 0.014, smoothstep(0.05, 0.65, y));
	signal *= (0.987 + 0.105 * scan) * (1.0 - 0.095 * hum_bar);
	signal += vec3(0.005, 0.008, 0.008) * hum_bar;

	float vignette = 1.0 - 0.18 * smoothstep(0.55, 1.35, dot(centered, centered));
	vec2 edge_pixels = (1.0 - abs(glass)) * 0.5 / SCREEN_PIXEL_SIZE;
	float aperture = smoothstep(-0.5, 1.5, min(edge_pixels.x, edge_pixels.y));
	COLOR = vec4(max(signal, vec3(0.0)) * vignette * aperture, 1.0);
}
