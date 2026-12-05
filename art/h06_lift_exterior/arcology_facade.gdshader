shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

// X contains photographed luminance, YZ the OpenGL normal, W the roughness.
uniform sampler2DArray scans : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float window_power : hint_range(0.0, 1.0) = 1.0;
instance uniform float district = 0.0;
instance uniform float shadow = 1.0;
instance uniform float profile = 0.0;
instance uniform float transit_span = 0.0;
instance uniform float arcology_lighting = 0.0;
instance uniform vec4 lower_projectors = vec4(0.0);
instance uniform vec4 upper_projectors = vec4(0.0);
varying vec3 site;
varying vec3 site_normal;
varying float elevation;
varying vec3 axis_x;
varying vec3 axis_y;
varying vec3 axis_z;
varying vec2 surface_detail;

float cell_hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float terrace_wash(vec2 point, vec4 row) {
	float rise = point.y - row.w;
	float reach = smoothstep(1.0, 14.0, rise) * (1.0 - smoothstep(28.0, 128.0, rise));
	float width = 4.3 + 0.175 * max(rise, 0.0);
	vec3 axis = row.xyz - sign(row.xyz) * 0.095 * rise;
	vec3 rim = 1.0 - smoothstep(vec3(width * 0.13), vec3(width), abs(point.x - axis));
	return max(rim.x, max(rim.y, rim.z)) * reach;
}

// Pour joints are recessed and catch runoff from the lift above. The rim
// uses smaller steel panels with a separate pitch along the service decks.
vec4 inspection_cladding(vec2 metres, float steel) {
	vec2 pitch = mix(vec2(31.6, 23.8), vec2(12.8, 9.4), steel);
	vec2 course = metres / pitch + vec2(.11, .25);
	float even_lift = step(.50, fract(floor(course.y) * .5));
	float g = course.x + even_lift * .29;
	float across = city_window_coverage(g, .0, .027);
	float lift_joint = city_window_coverage(course.y, .0, .026);
	float seam = max(across, lift_joint);
	// The two faces of each bevel tilt the local normal in opposite directions.
	vec2 bevel = vec2(
		city_window_coverage(g, .035, .017) - city_window_coverage(g, -.035, .017),
		city_window_coverage(course.y, .035, .017) - city_window_coverage(course.y, -.035, .017)
	);
	float runoff = texture(scans, vec3(metres / vec2(6.7, 87.) + vec2(.31, .18), 0.)).r;
	float dampness = smoothstep(.38, .76, runoff) * mix(.30, 1., smoothstep(.25, .97, fract(course.y)));
	float batch = cell_hash(floor(vec2(g, course.y)) + vec2(12.4, 6.2));
	float finish = mix(.74, 1.24, batch) * (1.0 - .46 * seam) * (1.0 - .26 * dampness);
	return vec4(finish, bevel * mix(.42, .28, steel), dampness);
}

void vertex() {
	vec3 dim = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	site = VERTEX*dim;
	site_normal = normalize(NORMAL / max(dim,vec3(.0001)));
	elevation = VERTEX.y;
	axis_x = normalize(MODEL_MATRIX[0].xyz);
	axis_y = normalize(MODEL_MATRIX[1].xyz);
	axis_z = normalize(MODEL_MATRIX[2].xyz);
	surface_detail = UV2 * profile;
}

void fragment() {
	vec3 n = normalize(site_normal);
	bool roof = abs(n.y)>.87;
	vec3 t = roof ? vec3(1,0,0) : normalize(cross(vec3(0,1,0),n));
	vec3 b = normalize(cross(n,t));
	float lateral = abs(n.z)>abs(n.x) ? site.x : site.z;
	vec2 plan = roof ? site.xz : vec2(lateral, site.y+n.y*dot(site.xz,n.xz));
	float steel = max(max(step(.41,surface_detail.y),transit_span),float(roof)*.75);
	vec2 sample_uv = plan / mix(vec2(17.4,10.2),vec2(9.8,7.6),steel) + vec2(district*.173,0.);
	vec4 cement = texture(scans,vec3(sample_uv,0.));
	vec4 metal = texture(scans,vec3(sample_uv,1.));
	vec4 skin = mix(cement,metal,steel);
	// A coarser sample carries casting stains and runoff across several bays.
	float runoff = texture(scans,vec3(plan/vec2(59.,89.)+.37,0.)).r;
	float relief = clamp(1.+(skin.r-mix(.55,.863,steel))*1.95+(runoff-.55)*.61,.52,1.48);
	vec3 panel = mix(vec3(.083,.087,.087),vec3(.042,.050,.054),steel);
	panel = mix(panel,mix(vec3(.079,.091,.105),vec3(.036,.052,.069),steel),arcology_lighting);
	// The western plateau uses a low inspection-light setting, while the
	// district's regular hulls use the default or full-light preset.
	bool inspection = arcology_lighting > 0.0 && arcology_lighting < .10 && lower_projectors.w > 0.0;
	vec4 cladding = vec4(1., 0., 0., 0.);
	if (inspection) {
		cladding = inspection_cladding(vec2(dot(site, t), dot(site, b)), steel);
		panel *= cladding.x * mix(vec3(1.0), vec3(.87, .96, 1.04), cladding.w);
	}
	float joint = max(city_window_coverage(lateral/16.4,.06,.008),city_window_coverage(site.y/7.6,.10,.018));
	// Monumental vertical/sloped buttress ribs + dense industrial armor plate seams (Refs 1, 3, 4)
	float mega_rib = city_window_coverage(lateral/44.0, 0.5, 0.085);
	float sub_rib = city_window_coverage(lateral/11.0, 0.5, 0.032);
	panel *= relief*(1.-(inspection ? .045 : mix(.20,.11,arcology_lighting))*joint)*(1.-.47*surface_detail.x);
	panel *= (1.0 - 0.38 * mega_rib) * (1.0 - 0.16 * sub_rib);
	// Follow real floor heights inside the wider cast segments.
	vec2 frame = vec2(lateral/40.6,site.y/27.2);
	float casting = cell_hash(floor(frame)+vec2(district,2.));
	float duct_joint = max(city_window_coverage(frame.x,.02,.018),city_window_coverage(frame.y,.02,.017));
	panel *= mix(1.,(.71+.46*casting)*(1.-.31*duct_joint),arcology_lighting);
	// Tiers have occupied galleries above screened intake floors. Cast
	// concrete between the services retains the source's runoff and formwork.
	float tier = fract(elevation*6.803 + .014);
	float intake_height = smoothstep(.801,.817,tier)*(1.-smoothstep(.923,.943,tier));
	float end_bay = city_window_coverage(lateral/63.2+district*.207,.5,.376);
	float intake = profile*float(!roof)*intake_height*end_bay;
	float fins = city_window_coverage(lateral/1.75,.5,.114);
	panel *= 1.-intake*(.67-.36*fins);
	float streak = smoothstep(.49,.67,texture(scans,vec3(plan/vec2(11.2,93.)+.18,0.)).r);
	panel *= 1.-.17*streak*profile*(1.-steel);
	vec2 slope = (skin.yz*2.-1.)*mix(.50,.25,steel) + cladding.yz + vec2((mega_rib - 0.5) * 0.22, 0.0);
	vec3 local_normal = normalize(n+t*slope.x+b*slope.y);
	vec3 wn = normalize(axis_x*local_normal.x+axis_y*local_normal.y+axis_z*local_normal.z);
	NORMAL = normalize(mat3(VIEW_MATRIX)*wn);
	ROUGHNESS = clamp(mix(.28,.99,skin.w)+steel*.08,.28,.99);
	METALLIC = steel*.45;
	SPECULAR = .27;
	if (inspection) {
		ROUGHNESS = clamp(.79 + .18 * skin.w - .11 * cladding.w, .74, .97);
		METALLIC = mix(.015, .07, steel);
		SPECULAR = mix(.10, .16, cladding.w);
	}
	float exposure = .35+.78*max(dot(wn,normalize(vec3(-.75,.34,.55))),0.);
	ALBEDO = panel * shadow;
	// Clear glazing in the transit spans and dense cascading micro-window veins (Ref 1 & Ref 4).
	vec2 bay = vec2(lateral/2.6,site.y/3.1);
	float vein = smoothstep(0.48, 0.86, cell_hash(vec2(floor(lateral / 30.0) + district, 7.3)));
	float activity = cell_hash(vec2(floor(bay.x/4.5)+district,floor(bay.y)));
	float floor_window = city_window_coverage(bay.y,.57,.105)*city_window_coverage(bay.x,.49,.38);
	float hall = smoothstep(mix(.60, .32, vein), .92, activity)*(.22+.78*smoothstep(.32,.80,cell_hash(floor(bay/vec2(5.,4.))+district)));
	float concourse = step(.85,surface_detail.y)*.58;
	float span_window = transit_span*step(abs(site.y),1.28)*city_window_coverage(lateral/2.65,.5,.39);
	vec3 lamp = mix(vec3(.22,.42,.48),vec3(.48,.31,.15),smoothstep(.82,.97,activity));
	float windows = roof?0.:(floor_window*(hall+concourse)*(1.-intake)+span_window*(.32+.48*activity));
	EMISSION = panel*exposure*shadow*mix(.28,.045,arcology_lighting) + lamp*windows*window_power*(1.0 + 0.45*vein);
	// A few transfer decks carry light all the way along a setback. Their
	// return faces stay darker, so the ribs still read through the inversion.
	float side_key = max(dot(normalize(axis_x*n.x + axis_y*n.y + axis_z*n.z),
			normalize(vec3(-.66,.28,.68))), 0.);
	float landing = 1. - smoothstep(.008,.034,abs(tier-.784));
	float precinct = cell_hash(vec2(floor(lateral/32. + district),floor(elevation*6.803+.014)));
	float service = city_window_coverage(lateral/4.8,.5,.38) * smoothstep(.22,.76,precinct);
	vec3 deck_lamp = mix(vec3(.32,.62,.72), vec3(.68,.44,.22),smoothstep(.76,.94,precinct));
	EMISSION += profile * (panel * vec3(.014,.15,.26)*side_key*side_key
			+ float(!roof)*landing*service*deck_lamp*(.48+.86*side_key));
	// Iconic Akira / Blade Runner repeating array of razor-sharp ice-cyan uplight columns
	// raking straight up the sloped concrete hull from every terraced setback ledge (Refs 2 & 3)!
	if (!roof && arcology_lighting > 0.0) {
		float cell_id = floor(lateral / 22.0);
		float u_lat = abs(fract(lateral / 22.0) - 0.5) * 2.0;
		float jitter = cell_hash(vec2(cell_id, floor(elevation * 5.0) + district));
		float rise_lo = clamp((elevation - 0.04) / 0.21, 0.0, 1.0);
		float rise_mid = clamp((elevation - 0.25) / 0.135, 0.0, 1.0);
		float rise_sub = clamp((elevation - 0.378) / 0.145, 0.0, 1.0);
		float rise_hi = clamp((elevation - 0.526) / 0.28, 0.0, 1.0);
		float beam_lo = step(0.04, elevation) * step(elevation, 0.25) * pow(1.0 - rise_lo, 1.55) * smoothstep(0.0, 0.05, rise_lo);
		float beam_mid = step(0.25, elevation) * step(elevation, 0.385) * pow(1.0 - rise_mid, 1.65) * smoothstep(0.0, 0.05, rise_mid);
		float beam_sub = step(0.378, elevation) * step(elevation, 0.526) * pow(1.0 - rise_sub, 1.75) * smoothstep(0.0, 0.05, rise_sub);
		float beam_hi = step(0.526, elevation) * step(elevation, 0.824) * pow(1.0 - rise_hi, 1.8) * smoothstep(0.0, 0.05, rise_hi);
		float rise_env = max(max(beam_lo, beam_mid * 0.92), max(beam_sub * 0.84, beam_hi * 0.72));
		float spear_width = mix(0.16, 0.54, 1.0 - rise_env);
		float spear = pow(clamp(1.0 - u_lat / max(spear_width, 0.13), 0.0, 1.0), 2.25);
		float emitter_lip = (1.0 - smoothstep(0.0, 0.011, abs(elevation - 0.048)))
			+ (1.0 - smoothstep(0.0, 0.010, abs(elevation - 0.255)))
			+ (1.0 - smoothstep(0.0, 0.0085, abs(elevation - 0.381))) * 0.85
			+ (1.0 - smoothstep(0.0, 0.010, abs(elevation - 0.531)));
		float active_unit = step(0.24, jitter);
		float uplight_array = active_unit * (spear * rise_env * (0.68 + 0.52 * jitter) + emitter_lip * smoothstep(0.44, 0.0, u_lat) * 1.15);
		EMISSION += (vec3(0.038, 0.082, 0.105) + panel * 2.2) * vec3(0.56, 1.24, 1.54) * uplight_array * 0.62;
	}
	float floodlit = pow(max(dot(n,normalize(vec3(.91,.41,.13))),0.),1.6);
	float apron = 1.0 - smoothstep(.08,.76,elevation);
	EMISSION += panel * (vec3(.16,.52,.72)*floodlit + vec3(.045,.12,.15)*apron) * arcology_lighting;
	if (arcology_lighting > 0.0 && n.z > 0.52 && !roof) {
		// Local contact light on the sloped cladding. The projectors supply
		// their actual terrace positions, and the fog continues beyond the skin.
		float wash = max(terrace_wash(site.xy,lower_projectors),terrace_wash(site.xy,upper_projectors));
		float contact = 1.0;
		if (inspection) {
			float bevel_light = dot(local_normal - n, normalize(vec3(.16, -.95, .24)));
			contact = mix(.88, 1.18, smoothstep(-.19, .23, bevel_light));
		}
		EMISSION += panel * vec3(.52, 1.32, 1.75) * (wash * contact);
	}
}

