shader_type spatial;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform sampler2DArray city_paint : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray city_grain : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float daylight : hint_range(0.0, 1.0) = 0.0;
instance uniform float variation = 0.0;
instance uniform float office = 0.7;
instance uniform float roof_bounce = 0.15;
varying vec3 metres;
varying vec3 facade_normal;
varying vec3 eye_ray;

float room_number(vec2 id) {
	vec3 p = fract(id.xyx * vec3(0.1031, 0.11369, 0.0917));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}
void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	metres = VERTEX * scale;
	facade_normal = NORMAL;
	eye_ray = ((inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.0)).xyz-VERTEX)*scale;
}
void fragment() {
	vec3 texel = vec3(UV,round(UV2.x));
	vec4 paint = texture(city_paint,texel);
	vec4 surface = texture(city_grain,texel);
	vec3 n = normalize(facade_normal);
	float side = abs(n.x) > abs(n.z) ? metres.z : metres.x;
	vec2 grid = vec2(side/1.58+variation,metres.y/2.65);
	vec2 room = floor(grid);
	float occupancy = room_number(vec2(floor(room.x/2.0),room.y+variation));
	float power = room_number(vec2(floor(room.x/6.0)+variation, floor(room.y/2.0)));
	float face = 1.0-smoothstep(0.15,0.48,abs(n.y));
	float opening = city_window_coverage(grid.x,0.50,0.36)*city_window_coverage(grid.y,0.55,0.198)*face;
	float frame = city_window_coverage(grid.x,0.53,0.024)+city_window_coverage(grid.y,0.635,0.015);
	vec2 view = vec2(abs(n.x)>abs(n.z) ? eye_ray.z : eye_ray.x,eye_ray.y);
	vec2 interior = grid-clamp(view/max(abs(dot(eye_ray,n)),0.25),vec2(-2.0),vec2(2.0))*vec2(0.086,0.07);
	float rear = city_window_coverage(interior.x,0.50,0.34)*city_window_coverage(interior.y,0.55,0.17);
	float blind = city_window_coverage(grid.y,0.62,0.088)*smoothstep(0.52,0.76,room_number(room+3.1));
	float light = smoothstep(0.34,0.84,occupancy*0.74+power*0.26);
	float panes = opening*(1.0-clamp(frame,0.0,1.0))*(0.25+0.75*rear)*(1.0-0.78*blind);
	float warm = smoothstep(0.36,0.92,power);
	vec3 lamp = mix(vec3(0.27,0.275,0.24),vec3(0.54,0.335,0.17),warm);
	float body = dot(paint.rgb,vec3(0.25,0.59,0.16));
	vec3 concrete = (vec3(0.057,0.052,0.044)+mix(vec3(body),paint.rgb,0.12)*0.40)*(0.60+surface.a*0.40);
	vec3 sunlit_concrete = (vec3(0.075,0.070,0.064)+mix(vec3(body),paint.rgb,0.36)*0.73)*(0.64+surface.a*0.36);
	vec3 window_glass = mix(vec3(0.043,0.041,0.035),vec3(0.088,0.111,0.127),daylight);
	ALBEDO = mix(mix(concrete,sunlit_concrete,daylight),window_glass,opening*0.58);
	EMISSION = lamp*(panes*light*(0.42+office*0.62)+paint.a*paint.a*(0.12+0.23*power))
		+ vec3(0.039,0.036,0.032)*smoothstep(0.4,0.88,n.y)*(0.60+roof_bounce+body);
	EMISSION *= mix(1.0,0.075,daylight);
	NORMAL_MAP = vec3(surface.rg,1.0);
	NORMAL_MAP_DEPTH = 0.45;
	ROUGHNESS = max(0.65,surface.b);
	SPECULAR = 0.10;
}
