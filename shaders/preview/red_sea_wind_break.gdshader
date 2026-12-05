shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords;
#include "res://shaders/preview/red_sea_swell.gdshaderinc"

uniform float seconds;
uniform float clear_sky = 1.0;
varying vec2 surface_point;
varying float phase;
varying float crest_height;

float speck(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float froth_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(speck(i),speck(i+vec2(1,0)),f.x),mix(speck(i+vec2(0,1)),speck(i+vec2(1)),f.x),f.y);
}
void vertex() {
	phase = fract(seconds / mix(6.5,10.0,UV2.x) + UV2.x*6.71);
	vec2 wind = vec2(cos(UV2.y),sin(UV2.y));
	vec2 p = VERTEX.xz + wind * (phase-.5) * 6.7;
	surface_point = p;
	vec3 sea = ocean_displacement(p,seconds);
	float shoulder = sin(UV.x*3.14159);
	float curl = sin(UV.y*3.14159);
	float travel = smoothstep(.05,.35,phase)*(1.0-smoothstep(.46,.85,phase));
	crest_height = sea.y;
	VERTEX = vec3(p.x,0,p.y) + sea;
	VERTEX.y += .012 + .037*shoulder*curl*travel;
	VERTEX.xz += wind*.046*curl*travel;
}
void fragment() {
	float activity = smoothstep(.09,.39,phase)*(1.0-smoothstep(.52,.88,phase));
	float growing = smoothstep(.04,.27,crest_height);
	float end_fade = smoothstep(.02,.22,UV.x)*(1.0-smoothstep(.77,.99,UV.x));
	float flecks = froth_noise(surface_point*vec2(4.6,6.4) + vec2(phase*1.8,0));
	float tears = froth_noise(surface_point*vec2(1.13,1.61));
	float width = .015+.16*tears*activity;
	float spine = 1.0-smoothstep(width,width+.13,abs(UV.y-.50-.35*(tears-.5)));
	float lace = smoothstep(.46,.69, flecks*.55+tears*.45);
	float coverage = spine*lace*activity*end_fade*growing;
	ALBEDO = mix(vec3(.035,.040,.046),vec3(.117,.145,.16),flecks) * (.75+.25*clear_sky);
	ALPHA = coverage*.48;
}
