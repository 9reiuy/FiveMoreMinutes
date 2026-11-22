shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D brushed_steel : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D worn_surface : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec2 plate_span = vec2(2.715, 7.388);
instance uniform float wear_offset = 0.0;
varying vec2 shaft_position;

void vertex() {
	shaft_position = VERTEX.xz;
}

void fragment() {
	vec2 p = shaft_position;
	vec2 seam_pos = p + plate_span * .5;
	vec2 distance_to_joint = abs(fract(seam_pos / plate_span + .5) - .5) * plate_span;
	float aa = clamp(max(fwidth(p.x), fwidth(p.y)), .008, .11);
	float joint = 1. - smoothstep(.034, .034 + aa, min(distance_to_joint.x, distance_to_joint.y * .72));
	float grime = 1. - smoothstep(.06, .27, min(distance_to_joint.x, distance_to_joint.y));
	float bolt = 1. - smoothstep(.045, .050 + aa, length(distance_to_joint - vec2(.138, .205)));

	vec2 scale = vec2(.23, .34);
	vec2 uv = (floor(p * 32.) + .5) * scale / 32. + vec2(wear_offset, wear_offset * .6);
	vec2 dx = dFdx(p) * scale;
	vec2 dy = dFdy(p) * scale;
	float grain = dot(textureGrad(brushed_steel, uv, dx, dy).rgb, vec3(.27, .55, .18));
	vec2 wear_scale = vec2(.32, .094);
	float wear = texture(worn_surface, p * wear_scale + vec2(wear_offset, .31)).r;
	float scuff = smoothstep(.044, .24, wear);
	float grain_contrast = clamp((grain - .55) * 3.1, -.29, .24);
	float channel = 1. - smoothstep(5.30, 6.60, abs(p.x));
	float conduit_banks = smoothstep(6.70, 7.30, abs(p.x)) * (1. - smoothstep(12.45, 13.40, abs(p.x)));
	vec3 steel = mix(vec3(.153, .161, .163), vec3(.090, .164, .178), conduit_banks);
	steel *= (.84 + grain_contrast + .54 * scuff) * (1. - .42 * joint - .14 * grime - .31 * bolt);
	steel *= 1. - .30 * channel - .28 * smoothstep(14.4, 16.0, abs(p.x));

	ALBEDO = steel;
	NORMAL_MAP = textureGrad(steel_normal, uv, dx, dy).rgb;
	NORMAL_MAP_DEPTH = .29;
	ROUGHNESS = clamp(.82 + .09 * grime - .15 * scuff, .69, .93);
	METALLIC = .16;
	SPECULAR = .23;
	// Keep the recessed plates readable between the existing pools of work light.
	EMISSION = steel * .086;
}
