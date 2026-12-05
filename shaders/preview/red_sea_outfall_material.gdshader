shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D grooves : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_map : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(.36, .40, .39, 1.);
uniform vec3 barrel_origin = vec3(0.0);
uniform vec3 barrel_face = vec3(0.0, 0.0, 1.0);
uniform float seepage : hint_range(0.0, 1.0) = 0.4;
uniform float rust : hint_range(0.0, 1.0) = 0.0;
varying vec3 position_world;
varying vec3 normal_world;

void vertex() {
	position_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float mineral_hash(vec2 p) {
	vec3 salt = fract(p.xyx * vec3(.1031, .11369, .13787));
	salt += dot(salt, salt.yzx + 37.1);
	return fract((salt.x + salt.y) * salt.z);
}

float grain_variation(vec2 p) {
	vec2 cell = floor(p), f = fract(p);
	f *= f * (3.0 - 2.0*f);
	return mix(mix(mineral_hash(cell), mineral_hash(cell + vec2(1., 0.)), f.x),
		mix(mineral_hash(cell + vec2(0., 1.)), mineral_hash(cell + vec2(1.)), f.x), f.y);
}

void fragment() {
	vec3 n = normalize(normal_world);
	vec3 weights = pow(abs(n), vec3(4.0));
	weights /= dot(weights, vec3(1.0));
	vec3 offset = position_world - barrel_origin;
	vec3 p = offset * .46;
	vec2 uvx = vec2(-sign(n.x)*p.z, p.y);
	vec2 uvy = vec2(p.x, -sign(n.y)*p.z);
	vec2 uvz = vec2(sign(n.z)*p.x, p.y);
	vec3 stone = texture(grain, uvx).rgb*weights.x + texture(grain, uvy).rgb*weights.y +
		texture(grain, uvz).rgb*weights.z;
	float rough_scan = texture(roughness_map,uvx).r*weights.x + texture(roughness_map,uvy).r*weights.y +
		texture(roughness_map,uvz).r*weights.z;
	vec2 nx = texture(grooves, uvx).xy*2.0 - 1.0;
	vec2 ny = texture(grooves, uvy).xy*2.0 - 1.0;
	vec2 nz = texture(grooves, uvz).xy*2.0 - 1.0;
	vec3 bump = vec3(0.0,nx.y,-sign(n.x)*nx.x)*weights.x +
		vec3(ny.x,0.0,-sign(n.y)*ny.y)*weights.y + vec3(sign(n.z)*nz.x,nz.y,0.0)*weights.z;

	// Rain runs down the end of the pipe. Dampness inside follows the invert.
	vec3 cross_barrel = cross(vec3(0.,1.,0.), barrel_face);
	float station = dot(offset, cross_barrel);
	float bore_depth = -dot(offset, barrel_face);
	vec2 drip_uv = vec2(station + bore_depth*.43, offset.y + .1*bore_depth);
	float membrane = .62*grain_variation(drip_uv * vec2(1.57,.30)) +
		.38*grain_variation(drip_uv * vec2(3.4,.46) + vec2(7.1,3.6));
	float runoff = smoothstep(.49,.77,membrane) * (1.0 - smoothstep(.68,.98,abs(n.y)));
	float silt = 1.0 - smoothstep(-4.30,-1.30,offset.y + .8*(membrane-.52));
	float saturation = clamp(seepage*(.43+.49*silt) + .50*runoff + .14*silt, 0.0, .83);
	float crust = smoothstep(.53,.78,membrane) * (1.0 - saturation) *
		(1.0 - smoothstep(.36,1.06,abs(offset.y + 3.2 + 1.1*membrane)));
	float chipped = smoothstep(.35,.68,grain_variation(drip_uv * vec2(1.7,1.36)));
	float aggregate = dot(stone,vec3(.30,.59,.11));
	vec3 concrete = tint.rgb * (.42+1.24*aggregate) * mix(.68,1.20,chipped);
	concrete *= mix(vec3(1.0),vec3(.51,.61,.62),saturation);
	concrete += crust * vec3(.044,.041,.033);

	// The collar has dark remains of the protective coating and rust spreading
	// from exposed areas. The relief scan follows through both finishes.
	float oxidation = smoothstep(.34,.73,chipped*.43+membrane*.32+rough_scan*.25);
	vec3 old_iron = vec3(.088,.096,.098) * (.72+1.2*aggregate);
	vec3 oxide_scale = tint.rgb * (.60+1.21*stone) * mix(vec3(.71,.53,.40),vec3(1.43,1.08,.72),chipped);
	vec3 oxide = mix(old_iron,oxide_scale,oxidation);
	ALBEDO = mix(concrete, oxide, rust);
	ROUGHNESS = mix(mix(.80+.14*rough_scan,.30+.16*rough_scan,saturation),
		mix(.40+.15*rough_scan,.86,oxidation),rust);
	METALLIC = .38*rust*(1.-oxidation);
	SPECULAR = mix(mix(.18,.48,saturation),mix(.52,.22,oxidation),rust);

	bump -= n*dot(bump,n);
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(n + bump*mix(.79+.44*chipped,.56+.51*oxidation,rust)));
}
