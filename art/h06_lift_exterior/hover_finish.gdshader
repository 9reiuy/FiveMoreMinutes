shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/dream3d/surface_bevel_wear.gdshaderinc"

uniform sampler2DArray coachwork : source_color, filter_nearest_mipmap_anisotropic;
instance uniform float livery : hint_range(0.0, 1.0) = 0.4;
varying flat vec2 fitting;
varying vec3 local_normal;
varying vec3 local_pos;

void vertex() {
	fitting = UV2;
	local_normal = NORMAL;
	local_pos = VERTEX;
}

void fragment() {
	float panel = dot(texture(coachwork, vec3(UV, round(fitting.y))).rgb, vec3(.26, .58, .16));
	float kind = round(fitting.x);
	vec3 ln = normalize(local_normal);
	float roof = smoothstep(-.22, .88, ln.y);
	float grime = sbw_fbm(local_pos.xz * 2.4 + local_pos.yy * 3.1);
	float panel_seam = smoothstep(0.42, 0.18, panel);
	float edge_rub = smoothstep(0.64, 0.94, panel) * (0.45 + 0.55 * grime);

	vec3 enamel = mix(vec3(.081, .088, .089), vec3(.274, .267, .235), livery);
	if (kind == 8.) { enamel *= .70; }
	if (kind == 9.) { enamel *= .37; }
	vec3 base_albedo = enamel * (.28 + panel * .95) * (0.90 + 0.16 * grime);
	base_albedo = mix(base_albedo, base_albedo * 1.18 + vec3(0.04), edge_rub * 0.35);

	ALBEDO = base_albedo;
	METALLIC = clamp(0.36 + edge_rub * 0.28 - panel_seam * 0.20, 0.14, 0.68);
	ROUGHNESS = sbw_aa_roughness(NORMAL, clamp(0.34 + (1.0 - panel) * 0.20 + panel_seam * 0.22 - edge_rub * 0.08, 0.24, 0.72));
	SPECULAR = 0.56;
	CLEARCOAT = clamp(0.54 * (1.0 - panel_seam * 0.75) * (0.85 + 0.15 * roof), 0.0, 0.60);
	CLEARCOAT_ROUGHNESS = clamp(0.16 + grime * 0.10, 0.12, 0.30);
	EMISSION = enamel * (.12 + .34 * roof) * (.44 + .56 * panel);

	if (kind == 1.) {
		ALBEDO = vec3(.021, .030, .033);
		METALLIC = 0.14;
		ROUGHNESS = sbw_aa_roughness(NORMAL, 0.11);
		SPECULAR = 0.72;
		CLEARCOAT = 0.84;
		CLEARCOAT_ROUGHNESS = 0.06;
		EMISSION = mix(vec3(.009, .015, .016), vec3(.103, .116, .114), roof);
	} else if (kind > 1.5 && kind < 7.5) {
		ALBEDO = vec3(.029, .031, .032);
		METALLIC = 0.42;
		ROUGHNESS = sbw_aa_roughness(NORMAL, 0.48);
		SPECULAR = 0.48;
		CLEARCOAT = 0.0;
		EMISSION = vec3(.007, .009, .010);
		if (kind == 3.) { EMISSION = vec3(1.22, .99, .68); METALLIC = 0.0; ROUGHNESS = 0.18; }
		if (kind == 5.) { EMISSION = vec3(1.31, .29, .059); METALLIC = 0.0; ROUGHNESS = 0.18; }
		if (kind == 6.) { EMISSION = vec3(1.18, .45, .13); METALLIC = 0.0; ROUGHNESS = 0.18; }
	}
}
