shader_type spatial;
render_mode cull_back;
uniform sampler2D plaster : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool varied_treatments = false;
uniform bool layered_night = false;
uniform float daylight : hint_range(0.0, 1.0) = 0.0;
uniform vec2 city_loop = vec2(0.0);
uniform float world_repeat_z = 0.0;
varying vec3 point_local;
varying vec3 eye_local;
varying flat float apartment;
varying flat vec2 treatment;
varying flat float night_power;

void vertex() {
	point_local = VERTEX;
	eye_local = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD,1.0)).xyz;
	vec3 site = MODEL_MATRIX[3].xyz;
	night_power = layered_night ? mix(1.0, .39, smoothstep(3.2, 14.0, site.y)) : 1.0;
	if (city_loop.y > 0.0) {
		site.x = city_loop.x + mod(site.x - city_loop.x, city_loop.y);
	}
	if (world_repeat_z > 0.0) {
		site.z = mod(site.z + .002, world_repeat_z);
	}
	vec3 address = floor(site * vec3(1.01,0.83,1.07));
	apartment = fract(sin(dot(address,vec3(13.41,39.28,23.73))) * 4375.273);
	treatment = fract(sin(vec2(dot(address,vec3(47.17,9.29,23.47)),
		dot(address,vec3(29.01,54.73,12.61)))) * vec2(6377.319,12331.637));
}

float rect_mask(vec2 p, vec2 center, vec2 half_size) {
	vec2 gap = abs(p-center)-half_size;
	vec2 aa = max(fwidth(p)*0.54, vec2(0.003));
	vec2 cover = 1.0-smoothstep(-aa,aa,gap);
	return cover.x*cover.y;
}

vec3 dress_window(vec2 uv, vec3 room, float warm) {
	float choice = treatment.x;
	float detail = treatment.y;
	float light_on = smoothstep(0.14,0.91,apartment);
	if (choice<0.46) {
		// Heavy drapes are visible even in an unlit room. The hem and folds stay on the window plane.
		float side = mix(uv.x,1.0-uv.x,step(0.53,detail));
		float edge = mix(0.36,0.71,fract(detail*3.27))+0.018*sin(uv.y*7.0);
		float coverage = choice<0.225 ? 1.0 : 1.0-smoothstep(edge-0.018,edge+0.018,side);
		float pleat = cos((uv.x+0.016*sin(uv.y*4.3))*44.0);
		float fold = 0.64+0.31*pleat;
		float overlap = smoothstep(0.014,0.047,abs(uv.x-0.51+0.017*sin(uv.y*3.6)));
		float hem = 0.71+0.29*smoothstep(0.04,0.12,uv.y);
		vec3 fabric = mix(vec3(0.47,0.22,0.13),vec3(0.61,0.46,0.28),step(0.32,detail));
		fabric = mix(fabric,vec3(0.23,0.38,0.34),step(0.71,detail));
		fabric *= fold*hem*mix(0.34,1.24,light_on);
		if (choice<0.225) {
			fabric *= mix(0.29,1.0,overlap);
		}
		return mix(room*mix(0.68,1.10,light_on),fabric,coverage);
	}
	if (choice<0.62) {
		// Partly lowered slats show a darker band above the clear lower pane.
		float hem = mix(0.21,0.71,detail);
		float wave = cos(uv.y*50.3);
		float aa = clamp(fwidth(uv.y)*25.1,0.06,0.66);
		float slats = smoothstep(hem-0.02,hem+0.02,uv.y)*smoothstep(-0.36-aa,-0.36+aa,wave);
		vec3 finish = mix(vec3(0.16,0.24,0.25),vec3(0.70,0.58,0.40),warm);
		return mix(room,finish*(0.78+0.22*wave),slats*0.95);
	}
	if (choice<0.75) {
		// Frost gives a soft light patch and obscures sharp room details.
		vec2 offset = (uv-vec2(mix(0.27,0.66,detail),0.71))*vec2(1.1,1.54);
		float pool = 1.0-smoothstep(0.12,0.81,length(offset));
		float diffusion = 1.0-smoothstep(0.58,0.64,uv.y);
		float frosting = detail>0.40 ? 1.0 : diffusion;
		vec3 glass = mix(vec3(0.145,0.22,0.22),vec3(0.27,0.46,0.39),pool);
		glass = mix(glass,vec3(0.61,0.48,0.30)*(0.43+0.48*pool),warm*0.66);
		return mix(room,glass*mix(0.61,1.23,light_on),frosting);
	}
	if (choice<0.88) {
		// Dark apartments retain edge reflection and a weak light spill in the hall.
		float reflection = smoothstep(0.55,0.96,uv.y)*mix(0.51,1.0,uv.x);
		return room*0.115+vec3(0.019,0.034,0.039)*(0.49+reflection);
	}
	vec3 occupancy = mix(vec3(0.53,0.84,0.79),vec3(1.18,0.95,0.74),detail);
	return room*occupancy;
}

void fragment() {
	vec2 uv = clamp(point_local.xy+0.5,vec2(0.001),vec2(0.999));
	vec3 ray = point_local-eye_local;
	ray = normalize(vec3(ray.xy, max(-ray.z,0.001)/0.67));
	vec2 edge = step(vec2(0.0),ray.xy);
	vec2 safe_ray = mix(vec2(-1.0),vec2(1.0),edge)*max(abs(ray.xy),vec2(0.0001));
	vec2 walls = (edge-uv)/safe_ray;
	float back = 1.0/max(ray.z,0.001);
	float travel = min(min(walls.x,walls.y),back);
	vec3 hit = vec3(uv,0.0)+ray*travel;
	bool floor_hit = walls.y<=walls.x && walls.y<back && ray.y<0.0;
	bool side_hit = walls.x<walls.y && walls.x<back;
	vec2 surface_uv = floor_hit ? hit.xz : (side_hit ? vec2(hit.z,hit.y) : hit.xy);
	float warm = smoothstep(0.19,0.77,apartment);
	vec3 wall_tint = mix(vec3(0.22,0.215,0.19),vec3(0.71,0.51,0.32),warm);
	vec3 grain = texture(plaster,surface_uv*1.8).rgb;
	vec3 room = wall_tint*(0.44+0.52*grain);
	if (floor_hit) {
		room = mix(vec3(0.16,0.151,0.122),vec3(0.49,0.29,0.15),warm)*(0.43+texture(timber,surface_uv*2.1).rgb);
		room *= mix(0.75,1.0,smoothstep(0.0,0.06,fract(hit.x*6.0)));
	} else {
		float skirting = 1.0-smoothstep(0.04,0.09,hit.y);
		room = mix(room,vec3(0.06,0.062,0.058),skirting);
		if (!side_hit && ray.y<0.0) {
			vec2 print_center = vec2(0.72-0.31*apartment,0.67);
			room = mix(room,vec3(0.13,0.10,0.069),rect_mask(hit.xy,print_center,vec2(0.15,0.12)));
			room = mix(room,wall_tint*0.78,rect_mask(hit.xy,print_center,vec2(0.122,0.091)));
		}
	}
	room *= (side_hit ? 0.70 : 1.0)*(0.72+0.28*hit.z);
	// Separate planes inside the room move behind the frame as the camera passes.
	float furniture_z = mix(0.21,0.45,apartment);
	vec2 furniture = uv+ray.xy*(furniture_z/max(ray.z,0.001));
	if (hit.z>furniture_z) {
		float desk = rect_mask(furniture,vec2(0.49,0.38),vec2(0.35,0.037));
		desk = max(desk,rect_mask(furniture,vec2(0.22,0.19),vec2(0.023,0.18)));
		desk = max(desk,rect_mask(furniture,vec2(0.76,0.19),vec2(0.022,0.18)));
		room = mix(room,vec3(0.068,0.052,0.047),desk);
		float lamp_x = mix(0.33,0.66,apartment);
		float shade = rect_mask(furniture,vec2(lamp_x,0.63),vec2(0.089,0.064));
		room = mix(room,vec3(0.12,0.105,0.085),rect_mask(furniture,vec2(lamp_x,0.49),vec2(0.012,0.075)));
		room = mix(room,mix(vec3(0.52,0.49,0.37),vec3(1.1,0.67,0.29),warm),shade);
	}
	if (varied_treatments) {
		room = dress_window(uv,room,warm);
	} else if (apartment<0.39) {
		float hem = 0.23+apartment*1.12;
		float slat = cos(uv.y*67.5);
		float aa = clamp(fwidth(uv.y)*34.0,0.06,0.69);
		float blind = smoothstep(hem-0.01,hem+0.01,uv.y)*smoothstep(-0.52-aa,-0.52+aa,slat);
		room = mix(room,vec3(0.235,0.211,0.16)*(0.84+0.16*slat),blind*0.94);
	} else {
		float edge_width = 0.07+0.19*apartment;
		float curtain = 1.0-smoothstep(edge_width-0.012,edge_width,uv.x);
		curtain = max(curtain,smoothstep(0.97-edge_width*0.42,0.98-edge_width*0.42,uv.x));
		vec3 folds = vec3(0.35,0.225,0.15)*(0.69+0.23*cos(uv.x*106.0));
		room = mix(room,folds,curtain*0.97);
	}
	vec3 sky = vec3(0.098,0.101,0.093)*(0.65+uv.y*0.30);
	sky = mix(sky,vec3(0.21,0.27,0.31)*(0.70+uv.y*0.30),daylight);
	vec3 lit = mix(sky,room*night_power,0.76+0.18*ray.z);
	ALBEDO = lit*0.58;
	EMISSION = lit*(0.19+0.42*warm)*mix(1.0,0.15,daylight);
	ROUGHNESS = 0.48;
	SPECULAR = 0.17;
}
