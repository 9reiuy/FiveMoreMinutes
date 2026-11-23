uniform sampler2D mosaic_image : source_color, filter_nearest, repeat_disable;
uniform sampler2D eye_image : source_color, filter_nearest, repeat_disable;
uniform sampler2D eye_mask : source_color, filter_nearest, repeat_disable;
uniform sampler2D option_image : source_color, filter_linear, repeat_disable;
uniform vec4 screen_tint : source_color = vec4(0.40, 0.80, 0.76, 1.0);
uniform vec4 image_crop = vec4(0.225, 0.01, 0.55, 0.55);
uniform vec2 eye_offset_uv = vec2(0.0);
uniform vec2 glass_size = vec2(2.0, 1.5);
uniform vec4 glass_axes_uv = vec4(0.2, 0.0, 0.0, 0.2);
uniform float effect_time = 0.0;
uniform float noise_amount = 0.0;
uniform float option_mix = 0.0;
uniform float press_flash = 0.0;
uniform float channel_seed = 0.0;
uniform float tube_curvature : hint_range(0.0, 0.12) = 0.060;
uniform float power_down : hint_range(0.0, 1.0) = 0.0;
uniform float signal_mix : hint_range(0.0, 1.0) = 0.0;
uniform float signal_pattern = 1.0;
uniform float signal_dimmer : hint_range(0.0, 1.0) = 1.0;

#ifdef CRT_SELECTED_FEED
const bool black_option = true;
#else
const bool black_option = false;
#endif

float random_value(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 color_bars(vec2 uv) {
	float stripe = floor(clamp(uv.x, 0.0, 0.999) * 7.0);
	vec3 color = vec3(0.88);
	if (stripe > 0.5) color = vec3(0.94, 0.86, 0.035);
	if (stripe > 1.5) color = vec3(0.025, 0.85, 0.94);
	if (stripe > 2.5) color = vec3(0.035, 0.86, 0.12);
	if (stripe > 3.5) color = vec3(0.91, 0.035, 0.76);
	if (stripe > 4.5) color = vec3(0.94, 0.045, 0.045);
	if (stripe > 5.5) color = vec3(0.055, 0.12, 0.91);
	if (uv.y > 0.73) color = mix(color.bgr, vec3(0.018), mod(stripe, 2.0));
	if (uv.y > 0.84) {
		color = vec3(0.025);
		if (uv.x < 0.20) color = vec3(0.10, 0.15, 0.31);
		else if (uv.x < 0.40) color = vec3(0.75);
		else if (uv.x < 0.60) color = vec3(0.23, 0.035, 0.28);
		else if (uv.x > 0.84) color = vec3(0.18);
	}
	return color;
}

void fragment() {
#ifdef CRT_SELECTED_FEED
	// The initial compile can draw this material with its default empty feed.
	if (option_mix <= 0.0) discard;
#endif
	vec2 edge = abs((UV - 0.5) * glass_size) - (glass_size * 0.5 - 0.085);
	float rounded = length(max(edge, 0.0)) + min(max(edge.x, edge.y), 0.0) - 0.085;
	if (rounded > 0.0) discard;
	// A curved electron-beam raster inside the existing convex glass mesh.
	// The projected axes preserve the shared portrait on angled televisions.
	vec2 centered = UV * 2.0 - 1.0;
	vec2 curve_offset = centered * dot(centered, centered) * tube_curvature * 0.5;
	vec2 beam_uv = UV + curve_offset;
	// The raster collapses vertically to a line, then horizontally to a dot.
	vec2 beam_scale = vec2(mix(1.0, 0.012, smoothstep(0.58, 0.86, power_down)),
		mix(1.0, 0.008, smoothstep(0.0, 0.58, power_down)));
	vec2 sample_beam_uv = (beam_uv - 0.5) / beam_scale + 0.5;
	vec2 projected_offset = sample_beam_uv - UV;
	vec2 curved_screen_uv = SCREEN_UV + glass_axes_uv.xy * projected_offset.x + glass_axes_uv.zw * projected_offset.y;
	vec2 beam_edge = smoothstep(vec2(0.0), vec2(0.009), sample_beam_uv) * (vec2(1.0) - smoothstep(vec2(0.991), vec2(1.0), sample_beam_uv));
	float tube_mask = beam_edge.x * beam_edge.y;
	float frame = floor(effect_time * 24.0);
	float eye_alpha = 0.0;
	vec3 rgb;
	// Select one video feed before applying the common CRT glass and raster.
	if (signal_mix > 0.5 && signal_pattern > 1.5) {
		float tear = (random_value(vec2(floor(beam_uv.y * 21.0), frame + channel_seed)) - 0.5) * noise_amount;
		rgb = color_bars(vec2(fract(sample_beam_uv.x + tear * 0.055), sample_beam_uv.y));
	} else if (signal_mix > 0.5 || noise_amount > 0.001) {
		float snow = random_value(floor(sample_beam_uv * glass_size * 96.0) + vec2(frame, channel_seed));
		float band = step(0.70, random_value(vec2(floor(sample_beam_uv.y * 16.0), frame + channel_seed)));
		rgb = mix(vec3(snow * 0.75), screen_tint.rgb * snow, 0.40) + band * vec3(0.16, 0.10, 0.16);
	} else if (option_mix > 0.0) {
		vec4 option = texture(option_image, sample_beam_uv);
		float lettering = dot(option.rgb, vec3(0.2126, 0.7152, 0.0722));
		rgb = black_option ? vec3(lettering * option.a * option_mix)
			: mix(screen_tint.rgb * 0.025, option.rgb, option.a * option_mix);
	} else {
		vec2 source_uv = image_crop.xy + curved_screen_uv * image_crop.zw;
		vec4 portrait = texture(mosaic_image, source_uv);
		float luma = dot(portrait.rgb, vec3(0.2126, 0.7152, 0.0722));
		float level = smoothstep(0.018, 0.32, luma);
		vec3 tinted = screen_tint.rgb * mix(0.045, 0.98, level);
		vec3 picture = mix(screen_tint.rgb * 0.15, tinted, portrait.a);
		vec4 eye = texture(eye_image, source_uv - eye_offset_uv);
		eye_alpha = eye.a * texture(eye_mask, source_uv).a;
		rgb = mix(picture, eye.rgb, eye_alpha);
	}
	float raster_phase = beam_uv.y * glass_size.y * 31.0;
	float raster_weight = 1.0 - smoothstep(0.25, 0.50, fwidth(raster_phase));
	float raster = 1.0 - 0.14 * raster_weight * (0.5 + 0.5 * sin(raster_phase * 6.28318));
	float roll = exp(-pow((fract(beam_uv.y - effect_time * 0.075 + channel_seed * 0.12) - 0.5) * 52.0, 2.0));
	rgb *= raster * (0.97 + 0.025 * sin(effect_time * 6.0 + channel_seed));
	// Subtle RGB phosphor columns; the original iris bypasses this tinting.
	float phosphor_phase = beam_uv.x * glass_size.x * 78.0;
	float phosphor_weight = (1.0 - smoothstep(0.22, 0.52, fwidth(phosphor_phase))) * (1.0 - eye_alpha);
	vec3 phosphor = 0.98 + 0.02 * cos(phosphor_phase * 6.28318 + vec3(0.0, 2.0944, 4.1888));
	rgb *= mix(vec3(1.0), phosphor, phosphor_weight);
	vec3 tube_tint = black_option ? vec3(0.0) : screen_tint.rgb;
	rgb += tube_tint * (roll * 0.025 + press_flash * 0.10);
	float glass_glare = pow(max(0.0, 1.0 - length((UV - vec2(0.35, 0.20)) * vec2(1.25, 2.0))), 5.0) * 0.024;
	rgb += vec3(glass_glare * (black_option ? 0.1 : 1.0));
	float collapse_hot = smoothstep(0.08, 0.50, power_down) * (1.0 - smoothstep(0.84, 0.98, power_down));
	rgb += mix(screen_tint.rgb, vec3(1.0), 0.55) * collapse_hot * 0.28;
	rgb = mix(tube_tint * 0.012, rgb, tube_mask);
	float rim = 1.0 - smoothstep(-0.035, -0.012, rounded);
	rgb *= mix(0.60, 1.0, rim);
	rgb *= signal_dimmer;
	rgb *= 1.0 - smoothstep(0.82, 1.0, power_down);
	ALBEDO = max(rgb, vec3(0.0));
	EMISSION = max(rgb, vec3(0.0)) * 0.07;
	ROUGHNESS = 0.85;
}
