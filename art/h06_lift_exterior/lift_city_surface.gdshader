shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform sampler2DArray city_paint : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray city_grain : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray cladding : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D membrane_color : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D membrane_normal : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D membrane_roughness : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform int roof_finish = -1;
instance uniform float variation = 0.0;
instance uniform float office = 0.2;
instance uniform float floor_height = 3.35;
instance uniform float distant_windows = 0.0;
instance uniform float skyline_glazing = 0.0;
instance uniform float window_brightness = 1.0;
instance uniform float roof_service_height = 1.1;
instance uniform float roof_service_rise = 0.0;
varying vec3 metres;
varying vec3 face_normal;
varying vec3 axis_x;
varying vec3 axis_z;
varying float local_y;
varying flat float address;

float house_hash(vec2 point) {
	vec3 h = fract(vec3(point.xyx) * vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

vec3 projected_normal(vec3 n, vec3 u, vec3 v, vec2 sample_xy) {
	vec3 t = normalize(u - n * dot(u,n));
	vec3 b = normalize(v - n * dot(v,n) - t * dot(v,t));
	return normalize(n + t * sample_xy.x + b * sample_xy.y);
}

void vertex() {
	mat4 view_model = VIEW_MATRIX * MODEL_MATRIX;
	vec3 scale = vec3(length(view_model[0].xyz), length(view_model[1].xyz), length(view_model[2].xyz));
	axis_x = view_model[0].xyz / scale.x;
	axis_z = view_model[2].xyz / scale.z;
	local_y = VERTEX.y;
	// Town buildings share the same roof equipment height across storey counts.
	if (roof_service_rise > 0.0 && roof_service_height < 1.0) {
		float cap = min(roof_service_rise / scale.y, .62);
		float stretch;
		if (local_y < roof_service_height) {
			stretch = (1.0 - cap) / roof_service_height;
			VERTEX.y *= stretch;
		} else {
			stretch = cap / (1.0 - roof_service_height);
			VERTEX.y = 1.0 - cap + (local_y - roof_service_height) * stretch;
		}
		NORMAL = normalize(vec3(NORMAL.x, NORMAL.y / stretch, NORMAL.z));
	}
	metres = VERTEX * scale;
	face_normal = NORMAL;
	address = house_hash(floor(MODEL_MATRIX[3].xz * .23) + variation);
}

void fragment() {
	vec3 n = normalize(face_normal);
	vec3 view_up = normalize(cross(axis_z, axis_x));
	bool x_face = abs(n.x) > abs(n.z);
	vec3 u = x_face ? axis_z : axis_x;
	bool horizontal = abs(n.y) >= .50;
	bool roof = n.y >= .50;
	bool services = roof_service_height <= 1.0 && local_y >= roof_service_height;
	float side_m = x_face ? metres.z : metres.x;
	vec2 wall = vec2(side_m, metres.y);
	if (horizontal || services) {
		vec2 plan = (horizontal ? metres.xz : wall) + vec2(address*26., variation);
		float weather = texture(cladding, vec3(plan/vec2(20.,23.), 0.)).r;
		bool rolled = roof && address < .43;
		float metal = (services && (!roof || address > .83)) ? 1.0 : 0.0;
		if (roof_finish == 0) {
			rolled = false;
			metal = 0.0;
		}
		vec4 finish = texture(cladding, vec3(plan/vec2(7.5,7.5),metal));
		vec3 slate = mix(vec3(.125,.137,.152),vec3(.068,.096,.118),metal);
		vec3 color = slate * clamp(.31+finish.r*1.02+weather*.29, .41, 1.30);
		vec2 bump = (finish.gb*2.-1.) * mix(.52,.31,metal);
		float roughness = mix(.74,.95,finish.a);
		if (rolled) {
			vec2 repeat = plan / 29.0;
			color = texture(membrane_color,repeat).rgb * mix(.56,1.22,weather) * vec3(.82,.95,1.10);
			bump = (texture(membrane_normal,repeat).rg*2.-1.)*.41;
			roughness = texture(membrane_roughness,repeat).r;
		}
		NORMAL = projected_normal(NORMAL, horizontal ? axis_x : u, horizontal ? axis_z : view_up, bump);
		ALBEDO = color;
		ROUGHNESS = clamp(roughness,.57,.97);
		METALLIC = metal*.13;
		SPECULAR = mix(.095,.19,metal);
	} else {
		vec3 texel = vec3(UV, round(UV2.x));
		vec4 art = texture(city_paint, texel);
		vec4 finish = texture(city_grain, texel);
		vec4 mineral = texture(cladding,vec3((wall+vec2(variation,address*17.))/7.5,0.));
		float concrete = 1. - smoothstep(.27,.77,office);
		vec3 body = art.rgb * vec3(.48,.58,.72) + vec3(.030,.036,.045);
		vec3 stone = vec3(.120,.129,.139) * (.29+1.17*mineral.r);
		body = mix(body,stone,concrete*.76) * mix(.45,1.,finish.a);
		vec2 unit = wall / vec2(mix(3.55,2.35,office),floor_height);
		float lintel = city_window_coverage(unit.y,.98,.044);
		body *= 1.0 - lintel * mix(.21,.46,office);

		// The floor height is fixed in metres across the entire city. Windows
		// in one room share an interior light and are divided by darker mullions.
		float ribbon = smoothstep(.59,.87,office) * mix(.35,1.,smoothstep(.22,.82,address));
		float window_x = city_window_coverage(unit.x,.5,mix(.20,.425,ribbon));
		float window_y = city_window_coverage(unit.y,.56,mix(.15,.265,ribbon));
		float on_wall = 1. - smoothstep(.21,.50,abs(n.y));
		float mapped = clamp(art.a*1.2,0.,1.);
		float pane = mix(mapped,window_x*window_y,skyline_glazing)*on_wall;
		vec2 room = floor(unit);
		float group = house_hash(floor(room/vec2(4.,2.)) + address*61. + variation);
		float empty_room = house_hash(room+address*39.);
		float occupancy = smoothstep(.51,.84,group*.77+empty_room*.23);
		occupancy = mix(occupancy,.16,smoothstep(.42,1.30,max(fwidth(unit.x),fwidth(unit.y))));
		float warm = smoothstep(.36,.75,house_hash(floor(room/vec2(5.,4.))+address*71.));
		vec3 spill = mix(vec3(.245,.387,.52),vec3(.84,.64,.398),warm);
		vec3 glass = mix(vec3(.014,.033,.067),vec3(.042,.081,.122),ribbon);
		vec2 detail = mix((finish.rg*2.-1.)*.37,(mineral.gb*2.-1.)*.46,concrete);
		NORMAL = projected_normal(NORMAL,u,view_up,detail*(1.-pane*.93));
		ALBEDO = mix(body,glass,pane);
		ROUGHNESS = mix(clamp(.76+finish.b*.19,.76,.96),.61,pane);
		SPECULAR = mix(.095,.18,pane);
		float building_use = mix(.45,1.14,smoothstep(.16,.85,address));
		EMISSION = spill * pane * occupancy * window_brightness * building_use * (.91+distant_windows*.38);
	}
}
