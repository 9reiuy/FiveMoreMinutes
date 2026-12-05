shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform sampler2D plaster : source_color, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D plaster_normal : hint_normal, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform vec4 render_colour : source_color = vec4(.57,.56,.50,1.);
uniform vec4 room_light : source_color = vec4(.86,.83,.69,1.);
uniform float lamp_energy = .48;
uniform float occupancy = .26;
uniform float bay_width = 4.25;
uniform float room_seed = 0.;
uniform int frontage = 0;
varying vec3 position_m;
varying vec3 outside;

void vertex() {
	position_m = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	outside = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float apartment_hash(vec2 k) {
	vec3 p = fract((k.xyx+vec3(.41,1.7,31.27))*vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	vec3 n = normalize(outside);
	bool horizontal = abs(n.y)>.8;
	vec3 along = horizontal ? vec3(1.,0.,0.) : normalize(vec3(n.z,0.,-n.x));
	vec3 up = normalize(cross(n,along));
	vec2 p = vec2(dot(position_m,along),dot(position_m,up));
	vec2 tex_uv = p * 32. / vec2(textureSize(plaster,0));
	vec3 grain = texture(plaster,tex_uv).rgb;
	vec2 bump = texture(plaster_normal,tex_uv).xy*2.-1.;
	vec3 surface = render_colour.rgb * (vec3(.60)+grain*.95);
	float meter_footprint = max(fwidth(p.x), fwidth(p.y));
	float readable_plaster = 1.0 - smoothstep(.32,1.45,meter_footprint);
	vec3 light = vec3(0.);
	float roughness = .93;
	float specular = .072;
	if (frontage == 3) {
		// Glass on the front of a real, shallow stairwell housing. The ends
		// and hood remain opaque; the light falls off between landings.
		float joint = city_window_coverage(p.y/3.48,.04,.040);
		float rib = city_window_coverage(p.x/1.06,.5,.045);
		float diffuser = (.71+.12*grain.r)*(1.-.83*joint)*(1.-.54*rib);
		float landing_light = step(.81,apartment_hash(vec2(floor(p.y/3.48),room_seed)));
		light = vec3(.19,.37,.42)*lamp_energy*diffuser*landing_light*smoothstep(.5,.90,n.z);
		bump *= .24;
		bump.y += joint*.31;
		roughness=.51;
		specular=.21;
	} else if (!horizontal) {
		vec2 bay = p/vec2(bay_width,3.48);
		bay.x += room_seed;
		vec2 block = floor(bay);
		// A pier every four bays and a deeper service course every five
		// floors remain legible when individual frames become subpixel.
		float outside_wall = city_window_coverage(bay.x/4.,.07,.071);
		float service_belt = city_window_coverage((bay.y + .21*room_seed)/5.,.09,.037);
		float service_lip = city_window_coverage((bay.y + .21*room_seed)/5.,.133,.013);
		float half_w = frontage == 1 ? .33 : (frontage == 2 ? .37 : .28);
		float half_h = frontage == 1 ? .205 : (frontage == 2 ? .18 : .245);
		float pane = city_window_coverage(bay.x,.51,half_w)*city_window_coverage(bay.y,.56,half_h);
		float blind = apartment_hash(block+room_seed);
		float mullion = frontage == 0 ? city_window_coverage(bay.x,.51,.031)
				: max(city_window_coverage(bay.x,.393,.014),city_window_coverage(bay.x,.624,.017));
		float shutters = step(.79,blind) * city_window_coverage(bay.y,.74,.12);
		float open_pane = pane*(1.-outside_wall)*(1.-.9*mullion)*(1.-.87*shutters);
		float sill = city_window_coverage(bay.x,.51,half_w+.044)
			* city_window_coverage(bay.y,.55-half_h,.034);
		float window_reveal = max(0., city_window_coverage(bay.x,.51,half_w+.055)
			* city_window_coverage(bay.y,.56,half_h+.065)-pane) * (1.0-outside_wall);
		float belt = city_window_coverage(bay.y,.032,.032);
		// Lime render remains dry under the window head; the unprotected jamb
		// and the run down from the end of the sill weather in a wider streak.
		float washed = city_window_coverage(bay.x,.51+half_w*.86,.091)
			* smoothstep(.02,.32,fract(bay.y)) * (1.-smoothstep(.32,.40,fract(bay.y)));
		float lime = texture(plaster,tex_uv*vec2(.31,.13)+vec2(0.21,0.48)).r;
		float repairs = apartment_hash(vec2(floor(bay.x/4.),floor(bay.y/3.))+room_seed);
		vec3 old_plaster = surface * (.71+.52*lime) * mix(.84,1.16,repairs);
		vec3 plaster_trim = vec3(.112,.129,.140) * (.84+.24*lime);
		surface = old_plaster * (1.-.22*belt-.35*washed*blind);
		surface = mix(surface,old_plaster*.73+plaster_trim*.17,outside_wall*.80);
		surface = mix(surface,surface*.58,service_belt*.86);
		surface *= 1.-.56*window_reveal;
		vec3 glass_colour = mix(vec3(.014,.025,.034),vec3(.027,.048,.061),blind);
		surface = mix(surface,glass_colour,pane*(1.-outside_wall)*.94);
		surface = mix(surface,vec3(.066,.074,.071),pane*shutters*.62);
		if (frontage == 2) {
			float fluting = city_window_coverage(bay.x*4.,.18,.055);
			float breast = city_window_coverage(bay.y,.12,.16);
			surface *= 1.-breast*(.29+fluting*.18);
			bump.x += fluting*.11*breast;
		}
		surface = mix(surface, plaster_trim, clamp(.55*sill+.69*service_lip,0.0,1.0));
		// Most of the block is dark. On an occupied stair, light one window
		// independently of its neighbours instead of the full strip of bays.
		float suite = apartment_hash(floor(block/vec2(4.,2.))+room_seed);
		float apartment = apartment_hash(block.yx+vec2(11.11,37.9)+room_seed);
		float chance = occupancy * (.021+.16*step(.65,suite));
		float lit = step(1.-chance,apartment);
		float landing = city_window_coverage((bay.y+room_seed)/8.,.37,.11);
		float rear_wall = (.27+.59*lit+.18*landing)*(.53+.47*suite);
		// At street distance a partially drawn curtain and the lit ceiling
		// make distinct shapes inside the glass. Let mip-sized panes resolve
		// to the average so distant lit corridors read as a single floor.
		float footprint = max(fwidth(bay.x),fwidth(bay.y));
		float ceiling = city_window_coverage(bay.y,.56+half_h*.6,half_h*.38);
		float drape = city_window_coverage(bay.x,.51-half_w*.63,half_w*.33);
		float draped = smoothstep(.53,.83,blind);
		float transmission = mix((.74+.26*ceiling)*(1.-.74*draped*drape),.84-.14*draped,
				smoothstep(.22,.88,footprint));
		float warm_room = step(.82, suite);
		vec3 bulb = mix(mix(vec3(.19,.38,.48), vec3(.28,.50,.56), blind), vec3(.78,.54,.30), warm_room * .65)
				* mix(.67,1.,dot(room_light.rgb,vec3(.2126,.7152,.0722)));
		// Recessed glass reveals less of a room seen at a grazing angle.
		float frontal = max(dot(normalize(mat3(VIEW_MATRIX)*n),VIEW),0.);
		float room_view = mix(.48,1.,smoothstep(.15,.78,frontal));
		float floor_use = apartment_hash(vec2(floor(block.x/13.),block.y)+room_seed);
		float lit_floor = mix(.33,1.,smoothstep(.18,.72,floor_use));
		light = bulb*(lamp_energy*1.38*lit*rear_wall*lit_floor*(.64+.36*blind)*room_view)*open_pane*transmission;
		// Spill back onto the inside reveal immediately around a lit window.
		float reveal = max(0.,city_window_coverage(bay.x,.51,half_w+.032)
				*city_window_coverage(bay.y,.56,half_h+.047)-pane);
		light += bulb*.18*lamp_energy*lit*reveal*(1.-outside_wall);
		float readable_pane = 1.-smoothstep(.25,.84,footprint);
		vec2 pane_tilt = vec2(suite-.5,blind-.5)*vec2(.057,.045)*readable_pane;
		bump = mix(bump*mix(.30,.86,readable_plaster),pane_tilt,open_pane);
		bump.y += .22*sill-.13*belt+.18*service_lip-.11*service_belt;
		roughness = mix(.92,.35+.20*blind,open_pane);
		specular = mix(.072,.29,open_pane);
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(n+bump.x*along+bump.y*up));
	ALBEDO = surface;
	EMISSION = light;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}
