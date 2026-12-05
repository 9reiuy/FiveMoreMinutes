shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D letters : filter_nearest_mipmap_anisotropic, repeat_disable;
uniform sampler2D brushed : hint_normal, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform int fitting = 0;
uniform float divisions = 12.;

void fragment() {
	vec3 mask = texture(letters, UV).rgb;
	if (fitting == 0) {
		// Unpowered enamel sign with lettering still stamped into the panel.
		ALBEDO = mix(vec3(.021,.037,.041), vec3(.083,.099,.098), mask.r);
	} else if (fitting == 1) {
		vec3 paint = vec3(.21,.24,.24)*mask.r + vec3(.16,.07,.053)*mask.g + vec3(.06,.14,.146)*mask.b;
		ALBEDO = vec3(.024,.042,.055) + paint;
	} else {
		// Closed walkway. Leave a few emergency fittings on along the rail.
		float bay = UV.x * divisions;
		float slot = floor(bay);
		float seed = fract(slot * .618 + dot(NODE_POSITION_WORLD.xz, vec2(.011, .028)));
		float housing = smoothstep(.10,.19,UV.y) * (1.0-smoothstep(.56,.78,UV.y));
		float glass = housing * (1.0-smoothstep(.12,.26,abs(fract(bay)-.5)));
		float lit = step(.88,seed) * glass;
		ALBEDO = mix(vec3(.028,.038,.048), vec3(.064,.091,.112), glass);
		EMISSION = vec3(.15,.37,.53)*lit*.48;
	}
	NORMAL_MAP = texture(brushed, UV*vec2(1.,4.)).rgb;
	NORMAL_MAP_DEPTH = .17;
	ROUGHNESS = .66;
	SPECULAR = .14;
}
