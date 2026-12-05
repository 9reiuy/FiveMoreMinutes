shader_type spatial;
render_mode cull_back, shadows_disabled, specular_disabled;

uniform sampler2D sign_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 region_rect = vec4(0.0, 0.0, 0.25, 0.25);
uniform float backlight : hint_range(0.0, 3.0) = 1.25;
uniform float phase_offset = 0.0;
uniform float tube_bands = 2.0;
uniform bool vertical_tubes = false;

void fragment() {
	vec2 texel = 1.0 / vec2(textureSize(sign_atlas, 0));
	vec2 fw = fwidth(UV);
	vec2 pad = clamp(fw * region_rect.zw * 0.5, texel * 1.5, region_rect.zw * 0.015);
	vec2 cuv = clamp(UV, vec2(0.0), vec2(1.0));
	vec4 tex = texture(sign_atlas, region_rect.xy + mix(pad, region_rect.zw - pad, cuv));

	float coord = vertical_tubes ? cuv.x : cuv.y;
	float tube = 0.90 + 0.10 * cos((coord * tube_bands - 0.5) * 6.2831853);
	vec2 edge = min(cuv, 1.0 - cuv);
	float bezel = smoothstep(0.0, 0.045, min(edge.x, edge.y));
	float vig = mix(0.76, 1.0, bezel);
	float hum = 0.985 + 0.015 * sin(TIME * 19.0 + phase_offset * 4.3);

	vec3 col = tex.rgb * tube * vig;
	ALBEDO = col * 0.40;
	EMISSION = col * backlight * hum;
	ROUGHNESS = 0.34;
}
