shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D precast_color : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D precast_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D precast_roughness : filter_nearest_mipmap_anisotropic, repeat_enable;
varying vec3 position_on_quay;
varying vec3 slab_normal;

void vertex() {
	position_on_quay = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	slab_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash21(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise2(vec2 p) {
	vec2 id = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(id),hash21(id+vec2(1.,0.)),f.x),
		mix(hash21(id+vec2(0.,1.)),hash21(id+vec2(1.)),f.x),f.y);
}

// Settlement cracks peter out within their plates. Their broken ends do
// not form a painted grid across the poured and chamfered surfaces.
float fissure(vec2 surface) {
	vec2 grid = vec2(surface.x+.46*surface.y, surface.y-.19*surface.x) / vec2(2.85,3.95);
	vec2 id = floor(grid);
	vec2 phase = fract(grid)-.5;
	float seed = hash21(id+vec2(17.2,5.1));
	float run = phase.y;
	float axis = (seed-.5)*.48 + (hash21(id+4.2)-.5)*run*1.37;
	axis += .12*(noise2(vec2(run*13.4,seed*37.1))-.50);
	float dx = abs(phase.x-axis);
	float aa = clamp(fwidth(grid.x)*.65,.003,.070);
	float aperture = .009 + .013*(1.0-smoothstep(.08,.41,abs(run)));
	float trunk = (1.0-smoothstep(aperture-aa,aperture+aa,dx));
	float fork = (1.0-smoothstep(.005-aa,.005+aa,abs(phase.x-axis+(run-.06)*.76)))
		*smoothstep(.06,.12,run)*(1.0-smoothstep(.20,.29,run));
	return max(trunk, .64*fork)*(1.0-smoothstep(.30,.46,abs(run)))
		*smoothstep(.28,.49,seed);
}

void fragment() {
	vec2 scan = UV*.39 + vec2(.19,.27);
	vec3 aggregate = texture(precast_color,scan).rgb;
	const vec3 luma = vec3(.25,.63,.12);
	float shade = dot(aggregate,luma);
	float scan_roughness = texture(precast_roughness,scan).r;
	float upward = smoothstep(.45,.85,slab_normal.y);
	vec2 world = position_on_quay.xz;
	float spread = noise2(world*vec2(.82,.54)+.42);
	float grain = noise2(UV*5.9+vec2(5.5,8.9));
	float weathering = noise2(UV*1.63+vec2(12.4,6.2));
	float ponding = spread*.67 + weathering*.23 + shade*.10;
	float damp = smoothstep(.44,.72,ponding) * upward;
	float film = smoothstep(.60,.79,ponding + .08*grain) * upward;
	float crack = fissure(UV) * upward;
	float dry_value = .196 + shade*.50 + weathering*.078;
	vec3 cement = mix(vec3(.96,.94,.89)*dry_value,aggregate*.55+vec3(.179,.175,.168),.52);
	cement *= mix(.46,1.0,upward) * (.88+.24*grain);
	cement *= mix(vec3(1.0),vec3(.72,.78,.80),damp*.81+film*.19);
	ALBEDO = cement * (1.0-crack*(.43+.17*damp));
	AO = 1.0-crack*.17;
	AO_LIGHT_AFFECT = .26;
	ROUGHNESS = mix(clamp(.57+scan_roughness*.37,.78,.95),.49,damp*.66);
	ROUGHNESS = mix(ROUGHNESS,.34,film*.79);
	SPECULAR = mix(.13,.39,film);
	NORMAL_MAP = texture(precast_normal,scan).rgb;
	NORMAL_MAP_DEPTH = mix(.79,.29,film);
}
