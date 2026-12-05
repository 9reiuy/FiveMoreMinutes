shader_type spatial;
render_mode cull_back, diffuse_burley;

#include "chase_tenant_interior.gdshaderinc"

uniform sampler2D glass_dust : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float world_repeat_z = 0.0;
uniform bool shop_lighting = false;
uniform bool layered_night = false;
uniform bool furnished = false;
uniform bool after_hours = false;
uniform vec4 shop_tint : source_color = vec4(1.0, .65, .30, 1.0);
uniform float interior_gain : hint_range(0.0, 1.0) = 1.0;
uniform float shop_occupancy : hint_range(0.0, 1.0) = 1.0;
varying vec3 pane_position;
varying vec3 eye_position;
varying flat vec2 address;
varying flat float upper_storey;

void vertex() {
	pane_position = VERTEX;
	eye_position = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 site = MODEL_MATRIX[3].xyz;
	upper_storey = layered_night ? smoothstep(3.2, 12.6, site.y) : 0.0;
	if (world_repeat_z > 0.0) {
		site.z = mod(site.z + .002, world_repeat_z);
	}
	site = floor(site * vec3(1.3, 1.2, .94));
	address = fract(sin(vec2(dot(site, vec3(19.7, 57.23, 31.5)),
		dot(site, vec3(39.4, 13.7, 17.6)))) * vec2(7563.816, 6129.253));
}

float soft_box(vec2 point, vec2 center, vec2 extent) {
	vec2 distance = abs(point - center) - extent;
	vec2 width = max(fwidth(point), vec2(.002));
	vec2 fill = 1.0 - smoothstep(-width, width, distance);
	return fill.x * fill.y;
}

vec3 shop_display(vec2 pane, vec2 slope, float type, float variation) {
	// The ray stops at the first reveal or the back wall. An oblique view sees the depth of the jamb.
	vec2 edge = step(vec2(0.0), slope);
	vec2 walls = (edge - pane) / (mix(vec2(-1.0), vec2(1.0), edge) * max(abs(slope), vec2(.0001)));
	float depth = mix(.78, 1.24, variation);
	float travel = min(depth, min(walls.x, walls.y));
	vec2 wall = pane + slope * travel;
	float back = smoothstep(.87 * depth, depth, travel);
	float lamp_x = mix(.24, .76, variation);
	float pool = 1.0 - smoothstep(.04, .87, length((wall - vec2(lamp_x, .78)) * vec2(1.18, .97)));
	vec3 light = shop_tint.rgb;
	vec3 lining = mix(vec3(.15, .16, .16), light, .75);
	vec3 room = lining * (.17 + .47 * pool + .18 * back);
	float display_depth = .31;
	vec2 stock = pane + slope * display_depth;
	float visible = smoothstep(display_depth - .035, display_depth + .035, travel);
	if (type < .36) {
		// A grocer has two tiers of stock below a lit shelf.
		float shelf = soft_box(wall, vec2(.48, .56), vec2(.36, .029));
		float tins = soft_box(wall, vec2(.29, .647), vec2(.075, .075))
			+ soft_box(wall, vec2(.55, .666), vec2(.124, .09));
		room = mix(room, light * .23, back * clamp(tins, 0.0, 1.0));
		room += light * shelf * back * .81;
		float counter = soft_box(stock, vec2(.42, .11), vec2(.35, .16));
		float till = soft_box(stock, vec2(.66, .326), vec2(.063, .072));
		room = mix(room, lining * .15, visible * max(counter, till));
	} else if (type < .69) {
		// A kiosk has a row of dark metal lockers and an illuminated service hatch.
		float lockers = soft_box(wall, vec2(.26, .36), vec2(.18, .30));
		float handles = soft_box(wall, vec2(.20, .43), vec2(.042, .018))
			+ soft_box(wall, vec2(.34, .43), vec2(.042, .018));
		room = mix(room, vec3(.115, .15, .17) + light * handles, lockers * back);
		room += light * back * soft_box(wall, vec2(.68, .65), vec2(.19, .11)) * .80;
		room *= 1.0 - .69 * visible * soft_box(stock, vec2(.73, .20), vec2(.24, .083));
	} else {
		// The pendant and counter share a plane in front of the rear dining-room door.
		room *= 1.0 - .62 * back * soft_box(wall, vec2(.73, .41), vec2(.13, .30));
		float cord = soft_box(stock, vec2(lamp_x, .94), vec2(.010, .13));
		float shade = soft_box(stock, vec2(lamp_x, .79), vec2(.102, .053));
		float counter = soft_box(stock, vec2(.44, .25), vec2(.30, .036));
		room *= 1.0 - .77 * visible * max(cord, counter);
		room += light * visible * shade * 1.19;
	}
	return room;
}

void fragment() {
	vec2 pane = pane_position.xy + .5;
	vec3 ray = pane_position - eye_position;
	vec2 slope = ray.xy / max(-ray.z, .001);
	vec2 back_wall = pane + clamp(slope * .29, vec2(-.49), vec2(.49));
	float choice = fract(address.x + .14);
	float seed = address.y;
	float lamp = 1.0 - smoothstep(.06, .82, length((back_wall - vec2(.24 + seed * .50, .84)) * vec2(1.04, .83)));
	vec3 interior_light = mix(vec3(.57, .27, .10), vec3(.69, .48, .27), step(.51, seed));
	vec3 room = interior_light * (.31 + lamp * .74);
	float floor_line = smoothstep(.13, .23, back_wall.y);
	room *= mix(.43, 1.0, floor_line);
	if (furnished && !shop_lighting) {
		float design = min(7.0, floor(seed * 8.0));
		room = tenant_room(pane, slope, fwidth(pane), design, choice);
		if (after_hours || choice > .70) {
			// A sill-height gap still shows the room behind a partially lowered blind.
			float open_to = after_hours ? mix(.13, .53, seed) : mix(.44, .83, seed);
			float blind = smoothstep(open_to - .012, open_to + .012, pane.y);
			float detail = 1.0 - smoothstep(.018, .092, fwidth(pane.y));
			float slats = .87 + .13 * cos((pane.y - open_to) * 55.0) * detail;
			vec3 weave = mix(vec3(.066,.082,.088),vec3(.114,.102,.087),seed);
			room = mix(room, (weave + room * .19) * slats, blind * .97);
		}
	} else if (choice < .29) {
		// Through clear glass, the workbench and equipment sit behind the sash.
		vec2 furniture = pane + slope * .12;
		float bench = soft_box(furniture, vec2(.49, .27), vec2(.36, .054));
		float cabinet = soft_box(furniture, vec2(.71, .34), vec2(.094, .149));
		room = mix(room, vec3(.078, .080, .073), max(bench, cabinet));
	} else if (choice < .55) {
		// A few broad textile folds stay in the upper plane of the drape.
		float edge = .43 + seed * .29 + .018 * sin(pane.y * 5.0);
		float drape = 1.0 - smoothstep(edge - .021, edge + .021, pane.x);
		float fold = cos((pane.x * 3.0 + .018 * pane.y) * TAU);
		float definition = 1.0 - smoothstep(.09, .23, fwidth(pane.x));
		vec3 fabric = mix(vec3(.21, .15, .106), vec3(.20, .26, .22), step(.64, seed));
		room = mix(room, fabric * (.86 + lamp * .26 + fold * definition * .085), drape);
	} else if (choice < .74) {
		vec3 diffusion = mix(interior_light, vec3(.21, .355, .34), step(.61, seed));
		room = diffusion * (.28 + lamp * .48);
	} else {
		room = vec3(.023, .031, .031) + room * .047;
	}
	if (shop_lighting) {
		float open_bays = shop_occupancy * mix(1.0, .72, upper_storey);
		if (choice >= open_bays) {
			float blind = mix(.41, .65, smoothstep(.23, .53, fract(pane.y * 8.0)));
			blind = mix(blind, .53, smoothstep(.025, .079, fwidth(pane.y)));
			room = shop_tint.rgb * .063 * blind;
		} else {
			room = shop_display(pane, slope, seed, choice);
		}
	}
	float margin = min(min(pane.x, 1.0 - pane.x), min(pane.y, 1.0 - pane.y));
	float reveal_shadow = mix(.52, 1.0, smoothstep(.018, .19, margin));
	float grazing = pow(1.0 - clamp(-normalize(ray).z, 0.0, 1.0), 2.0);
	float reflected_sky = smoothstep(.29, 1.0, pane.y - slope.y * .18);
	float dust = texture(glass_dust, pane * vec2(1.13, .87)).r;
	vec3 reflection = vec3(.105, .158, .189) * (.29 + .46 * reflected_sky + .25 * grazing) * (.85 + .23 * dust);
	if (furnished && !shop_lighting) {
		reflection *= .51;
	}
	float night_power = mix(1.0, .33, upper_storey);
	vec3 glass = room * interior_gain * night_power * reveal_shadow * (1.0 - grazing * .36) + reflection;
	ALBEDO = glass * .36;
	EMISSION = glass * .78;
	ROUGHNESS = .42 + dust * .22;
	SPECULAR = .16;
}
