shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/preview/red_sea_swash.gdshaderinc"

uniform float seconds = 0.0;
uniform float clear_sky = 1.0;
uniform sampler2D aggregate : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_arm : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray swash_density : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_apron_scan = false;
uniform sampler2D apron_color : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D apron_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D apron_roughness : filter_nearest_mipmap_anisotropic, repeat_enable;
varying vec3 shore_position;
varying vec3 shore_normal;

void vertex() {
	shore_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash2(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float bed_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash2(i),hash2(i+vec2(1.,0.)),f.x),
	           mix(hash2(i+vec2(0.,1.)),hash2(i+vec2(1.)),f.x),f.y);
}

float foam_at(vec2 uv, float layer) {
	float a = floor(layer);
	return mix(texture(swash_density,vec3(uv,mod(a,32.))).r,
		texture(swash_density,vec3(uv,mod(a+1.,32.))).r,fract(layer));
}

void fragment() {
	vec2 p = shore_position.xz;
	// Keep the registered colour, packed roughness and normal at the scan's 15 m scale.
	vec2 st = p/15.0 + vec2(.26,.41);
	vec3 sand = texture(aggregate,st).rgb;
	vec3 arm = texture(gravel_arm,st).rgb;
	const vec3 luma = vec3(.30,.59,.11);
	float value = dot(sand,luma);
	float bed_value = dot(textureLod(aggregate,st,5.0).rgb,luma);
	vec2 footprint = fwidth(p);
	float grain_visibility = 1.0 - smoothstep(.22,.85,sqrt(footprint.x*footprint.y));
	float chip = clamp((value-bed_value)/max(.13,bed_value),-.60,.65) * grain_visibility;

	float drift = bed_noise(p*vec2(.19,.13));
	float shingle = bed_noise(p*.64);
	shingle = mix(shingle,.5,smoothstep(.78,2.40,max(footprint.x,footprint.y)));
	float exposed = smoothstep(.27,.72,drift*.59 + shingle*.41);
	float level = UV.x + .64*drift + .45*shingle;
	float bank = smoothstep(.14,.79,shore_position.y+(value-.16)*.63);
	float wrack = (1.0-smoothstep(.07,.35,abs(level-4.6))) * smoothstep(.30,.72,drift*.76+exposed*.24);
	vec3 mineral = mix(vec3(value),sand,.68) * vec3(.91,.82,.73);
	// Smooth beds of sand alternate with clusters of pale chips. Use the
	// scan's own grain for the chips, so they shade with the relief map.
	float dry_gravel = mix(.75,1.37,exposed);
	mineral *= (0.67+1.90*value) * dry_gravel * (1.0+chip*mix(.39,.94,exposed));
	ALBEDO = mineral * mix(.62,1.0,bank) * (1.0-.24*wrack);
	AO = arm.r;
	AO_LIGHT_AFFECT = .38;

	// The long scan stays registered when the slope changes. Fade the upper
	// normal frequencies at grazing distance so movement can't make them sparkle.
	vec3 geometric_normal = normalize(shore_normal);
	vec3 tangent = normalize(vec3(1.0,0.0,0.0)-geometric_normal*geometric_normal.x);
	vec3 bitangent = cross(geometric_normal,tangent);
	vec2 details = texture(grain_normal,st).xy * 2.0 - 1.0;
	float grain_height = mix(.32,mix(.54,.91,exposed),grain_visibility) * mix(.86,1.13,bank);
	vec3 n = normalize(geometric_normal + (tangent*details.x+bitangent*details.y)*grain_height);
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
	ROUGHNESS = clamp(arm.g * mix(.88,1.13,bank) + .047*(exposed-.5),.44,.98);
	SPECULAR = mix(.16,.20,bank);

	// Remnants of two maintenance aprons. Cross-shore UV is in metres from
	// the surveyed tide line. Keep the slabs above it on the intact grade.
	float flat_ground = smoothstep(.69,.92,geometric_normal.y);
	float dry_bank = smoothstep(6.05,8.2,UV.x)
		* smoothstep(.45,.70,shore_position.y) * (1.0-smoothstep(1.45,2.60,shore_position.y));
	float near_apron = smoothstep(8.3,11.8,p.x)*(1.0-smoothstep(28.0,36.0,p.x))
		* smoothstep(-65.0,-54.0,p.y)*(1.0-smoothstep(-19.0,-13.0,p.y));
	float outfall_apron = smoothstep(21.0,23.9,p.x)*(1.0-smoothstep(34.0,40.0,p.x))
		* smoothstep(-96.0,-88.0,p.y)*(1.0-smoothstep(-71.0,-64.0,p.y));
	float paving = flat_ground * dry_bank * max(near_apron,outfall_apron);
	if (paving > .001) {
		// Stagger the construction joints along the original shoreline.
		const vec2 axis = vec2(.958,.287);
		const vec2 shoreward = vec2(-.287,.958);
		vec2 deck = vec2(dot(p,axis),dot(p,shoreward));
		const vec2 slab_size = vec2(3.65,4.45);
		float course = floor(deck.y/slab_size.y);
		vec2 panel_uv = deck/slab_size + vec2(mod(course,2.0)*.46,0.0);
		vec2 panel_id = floor(panel_uv);
		vec2 inside = fract(panel_uv)*slab_size;
		vec2 from_edge = min(inside,slab_size-inside);
		float slab_tone = hash2(panel_id+vec2(11.4,7.7));
		float worn = bed_noise(deck*vec2(.87,.68))*.67 + .33*shingle;
		float edge_width = .062+.15*smoothstep(.40,.67,worn);
		vec2 aa = clamp(.56*fwidth(deck),vec2(.007),vec2(.32));
		vec2 slab_sides = smoothstep(vec2(edge_width)-aa,vec2(edge_width)+aa,from_edge);

		// Broken panels leave irregular openings in the shingle below.
		float survived = smoothstep(.27,.65, .39*slab_tone+.61*drift);
		float layout = smoothstep(.24,.65,paving*mix(.48,1.09,drift)+.11*survived);
		float chipped_corner = 1.0-smoothstep(.13,.45,
			from_edge.x+from_edge.y+1.2*(1.0-worn));
		float body = slab_sides.x*slab_sides.y*layout*survived*(1.0-.75*chipped_corner);
		float joint = (1.0-min(slab_sides.x,slab_sides.y))*layout*survived;

		// Water sits in broad shallow low spots with exposed, rough edges.
		float low_spot = bed_noise(deck*vec2(.43,.31)+vec2(3.6,8.2));
		float damp = smoothstep(.30,.73,low_spot*.68+worn*.32);
		float puddle = smoothstep(.57,.78,low_spot+.11*shingle)*flat_ground;
		vec3 concrete = vec3(.177,.184,.188) * (.86+.46*value);
		vec2 slab_grain = details;
		float dry_slab_roughness = .83;
		if (use_apron_scan) {
			vec2 scan = deck / 6.4 + vec2(.11,.17);
			vec3 cement = texture(apron_color,scan).rgb;
			concrete = vec3(.117,.124,.126) + cement*vec3(.40,.43,.45);
			slab_grain = texture(apron_normal,scan).xy*2.0-1.0;
			dry_slab_roughness = clamp(.24+.75*texture(apron_roughness,scan).r,.75,.94);
		}
		concrete *= (.82+.33*slab_tone)*(.83+.34*worn);
		concrete *= mix(vec3(1.0),vec3(.70,.76,.79),damp*.69+puddle*.15);
		ALBEDO = mix(ALBEDO*(1.0-.28*joint*(.59+.41*damp)),concrete,body);
		AO *= 1.0-.20*joint;
		float slab_roughness = mix(dry_slab_roughness,.42,damp*.62);
		ROUGHNESS = mix(ROUGHNESS,mix(slab_roughness,.15,puddle*.86),body);
		ROUGHNESS = mix(ROUGHNESS,.44,joint*damp*.45);
		SPECULAR = mix(SPECULAR,mix(.20,.78,puddle),body);

		// A little relief belongs to the worn edges, not to the standing water.
		vec2 bevel = (1.0-smoothstep(vec2(edge_width)+aa,vec2(edge_width+.23)+aa,from_edge))
			* slab_sides * (step(slab_size*.5,inside)*2.0-1.0);
		vec2 groove = slab_grain*mix(.44,.76,grain_visibility)*(1.0-.67*puddle)
			+ .14*bevel*grain_visibility;
		vec3 along = normalize(vec3(axis.x,0.0,axis.y)
			-geometric_normal*dot(geometric_normal,vec3(axis.x,0.0,axis.y)));
		vec3 across = cross(along,geometric_normal);
		vec3 slab_normal = normalize(geometric_normal + along*groove.x - across*groove.y);
		NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(mix(n,slab_normal,body)));
	}

	if (UV.x < 5.8 && shore_position.y < 1.5) {
		float z = p.y;
		float cycle = swash_phase(z,seconds);
		float phase = fract(cycle);
		float peak = swash_peak(z,floor(cycle));
		float front = swash_reach(z,floor(cycle),phase);
		float cross_shore = UV.x + (bed_noise(vec2(UV.x*.62,z*.73))-.5)*.49;
		float distance_back = front-cross_shore;
		float wet = swash_damp(cross_shore,z,cycle,front);
		float retreat = smoothstep(.42,.96,phase);
		float film = smoothstep(-.14,.30,distance_back) * (1.0-smoothstep(.86,1.25,shore_position.y));
		film *= 1.0-.75*retreat;
		float relief = bed_noise(vec2(cross_shore*.73,z*.56));
		float hollows = smoothstep(.48,.77,relief*.68 + (1.0-exposed)*.32);
		float settling = wet*(1.0-film);
		float slicks = smoothstep(.09,.57,settling)*hollows;
		ALBEDO *= mix(1.0,mix(.62,.76,relief),wet);
		float pale_chips = smoothstep(.07,.32,chip) * exposed * (1.0-film);
		ALBEDO *= 1.0 + .28*pale_chips*settling;
		ROUGHNESS = mix(ROUGHNESS,clamp(arm.g*.74,.44,.86),wet);
		ROUGHNESS = mix(ROUGHNESS,.28,slicks);
		SPECULAR = mix(SPECULAR,.54,max(slicks,film));

		float residue = swash_residue(phase) * (1.0-smoothstep(.24,1.60,abs(peak-.63-cross_shore)));
		if (distance_back > -.30 || residue > .001) {
			float advance = smoothstep(.025,.42,phase);
			vec2 coords = vec2(z,cross_shore - .50*advance*(peak+2.25));
			float streak = bed_noise(coords*vec2(.27,.52));
			vec2 uv = coords*vec2(.166,.27) + .22*vec2(streak,-streak);
			float layer = mod(5.2*seconds+.24*z,32.0);
			float foam = foam_at(uv,layer);
			float bubbles = foam_at(uv*2.77+vec2(.21,.43),layer+9.0);
			float gaps = smoothstep(.25,.74,.64*foam+.44*bubbles);
			float lip = 1.0-smoothstep(.07,.42,abs(distance_back-.14));
			float veil = smoothstep(.10,.41,distance_back)*(1.0-smoothstep(.60,1.7,distance_back));
			float fresh = swash_incoming(phase) * (.62*lip+.27*veil) * gaps;
			float left = residue * .19 * gaps * hollows;
			float spume = max(fresh,left);
			vec3 under_film = mix(ALBEDO,vec3(.078,.014,.022),.48);
			ALBEDO = mix(ALBEDO,under_film,.58*film);
			// The wash follows the stone grade while the sand texture shows through it.
			NORMAL = normalize(mix(NORMAL,mat3(VIEW_MATRIX)*geometric_normal,.34*film));
			ROUGHNESS = mix(ROUGHNESS,mix(.18,.32,relief),film);
			ALBEDO = mix(ALBEDO,vec3(.48,.46,.47),.86*spume);
			ROUGHNESS = mix(ROUGHNESS,.78,spume);
			EMISSION = (vec3(.022,.025,.028)*spume + vec3(.011,.0014,.0022)*film*(1.-spume))*mix(.65,1.0,clear_sky);
		}
	}
}
