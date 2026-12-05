shader_type spatial;
render_mode cull_back;

uniform sampler2D campaign_art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D oxide : filter_linear_mipmap, repeat_enable;
uniform vec2 cell;
uniform vec4 face_tint : source_color = vec4(1.0);
uniform float backlight = 1.0;
uniform float led_pitch = 0.0;
uniform bool full_texture = false;

void fragment() {
	vec2 face_uv = clamp(UV, vec2(0.012), vec2(0.988));
	vec2 tex_uv = full_texture ? face_uv : (cell + face_uv) / vec2(3.0, 2.0);
	vec4 artwork = texture(campaign_art, tex_uv);
	vec2 edge = min(UV, 1.0 - UV);
	float rim = 1.0 - smoothstep(0.015, 0.115, min(edge.x, edge.y));
	float grit = texture(oxide, UV * vec2(2.6, 3.7) + cell * 0.61).r;
	float dirt = rim * smoothstep(0.24, 0.76, grit);
	vec3 ink = artwork.rgb * face_tint.rgb * (1.0 - 0.46 * dirt);

	// Fade the screen's pixel grid before its spacing drops below one screen pixel.
	vec2 pixels = UV * vec2(led_pitch * 0.42, led_pitch);
	vec2 pixel_width = fwidth(pixels);
	float dots_visible = 1.0 - smoothstep(0.21, 0.85, max(pixel_width.x, pixel_width.y));
	vec2 seam = smoothstep(vec2(0.38), vec2(0.50), abs(fract(pixels) - 0.5));
	float matrix = 1.0 - 0.15 * dots_visible * max(seam.x, seam.y) * step(1.0, led_pitch);

	ALBEDO = ink;
	EMISSION = ink * (0.25 + 1.45 * artwork.a) * backlight * matrix;
	ROUGHNESS = 0.75;
	SPECULAR = 0.12;
}
