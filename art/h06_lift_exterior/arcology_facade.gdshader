shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

// X contains photographed luminance, YZ the OpenGL normal, W the roughness.
uniform sampler2DArray scans : repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform float district = 0.0;
instance uniform float shadow = 1.0;
instance uniform float profile = 0.0;
instance uniform float transit_span = 0.0;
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
	float joint = max(city_window_coverage(lateral/16.4,.06,.008),city_window_coverage(site.y/7.6,.10,.018));
	panel *= relief*(1.-.20*joint)*(1.-.47*surface_detail.x);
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
	vec2 slope = (skin.yz*2.-1.)*mix(.50,.25,steel);
	vec3 local_normal = normalize(n+t*slope.x+b*slope.y);
	vec3 wn = normalize(axis_x*local_normal.x+axis_y*local_normal.y+axis_z*local_normal.z);
	NORMAL = normalize(mat3(VIEW_MATRIX)*wn);
	ROUGHNESS = clamp(mix(.28,.99,skin.w)+steel*.08,.28,.99);
	METALLIC = steel*.45;
	SPECULAR = .27;
	float exposure = .35+.78*max(dot(wn,normalize(vec3(-.75,.34,.55))),0.);
	ALBEDO = panel * shadow;
	// Clear glazing in the transit spans and sparse inhabited transfer floors.
	vec2 bay = vec2(lateral/3.6,site.y/4.2);
	float activity = cell_hash(vec2(floor(bay.x/6.)+district,floor(bay.y)));
	float floor_window = city_window_coverage(bay.y,.57,.105)*city_window_coverage(bay.x,.49,.38);
	float hall = smoothstep(.64,.96,activity)*(.14+.86*smoothstep(.41,.85,cell_hash(floor(bay/vec2(7.,5.))+district)));
	float concourse = step(.85,surface_detail.y)*.52;
	float span_window = transit_span*step(abs(site.y),1.28)*city_window_coverage(lateral/2.65,.5,.39);
	vec3 lamp = mix(vec3(.080,.098,.097),vec3(.228,.143,.068),smoothstep(.779,.95,activity));
	float windows = roof?0.:(floor_window*(hall+concourse)*(1.-intake)+span_window*(.32+.48*activity));
	EMISSION = panel*exposure*shadow*.42 + lamp*windows;
	// A few transfer decks carry light all the way along a setback. Their
	// return faces stay darker, so the ribs still read through the inversion.
	float side_key = max(dot(normalize(axis_x*n.x + axis_y*n.y + axis_z*n.z),
			normalize(vec3(-.66,.28,.68))), 0.);
	float landing = 1. - smoothstep(.012,.042,abs(tier-.784));
	float precinct = cell_hash(vec2(floor(lateral/51. + district),floor(elevation*6.803+.014)));
	float service = city_window_coverage(lateral/7.5,.5,.32) * smoothstep(.36,.83,precinct);
	vec3 deck_lamp = mix(vec3(.20,.31,.38), vec3(.38,.261,.174),smoothstep(.83,.97,precinct));
	EMISSION += profile * (panel * vec3(.01,.13,.23)*side_key*side_key
			+ float(!roof)*landing*service*deck_lamp*(.26+.64*side_key));
}

