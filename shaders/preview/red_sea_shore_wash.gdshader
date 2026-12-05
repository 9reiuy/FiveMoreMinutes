shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://shaders/preview/red_sea_swash.gdshaderinc"

uniform float seconds;
uniform float clear_sky = 1.0;
varying vec3 world;

float cell(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yzx + 33.33);
	return fract((q.x+q.y)*q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(cell(i),cell(i+vec2(1,0)),f.x),mix(cell(i+vec2(0,1)),cell(i+vec2(1)),f.x),f.y);
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	// The same packet strikes the rock crowns just before it reaches dry sand.
	float phase = fract(swash_phase(world.z,seconds)+.12);
	float splash = smoothstep(.015,.115,phase)*(1.0-smoothstep(.20,.35,phase));
	float spill = smoothstep(.13,.26,phase)*(1.0-smoothstep(.29,.51,phase));
	float roll = mix(.29,.74,smoothstep(.11,.47,phase));
	vec2 flow = vec2(world.z, UV.y*2.8-.36*smoothstep(.08,.48,phase));
	float broken = noise(flow*vec2(2.6,1.0))*.63 + noise(flow*vec2(9.2,3.8))*.37;
	float edges = smoothstep(.03,.21,UV.x)*(1.0-smoothstep(.8,.99,UV.x));
	float lip = 1.0-smoothstep(.07,.22,abs(UV.y-.40));
	float drips = (1.0-smoothstep(.055,.20,abs(UV.y-roll))) * spill;
	float film = edges*smoothstep(.42,.71,broken)*max(lip*splash,.58*drips);
	ALBEDO = mix(vec3(.031,.043,.050),vec3(.107,.129,.140),broken)*(.76+.24*clear_sky);
	ALPHA = film*.55;
}
