shader_type spatial;
#include "res://shaders/dream3d/surface_relief.gdshaderinc"

uniform sampler2D steel_grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D steel_normal : hint_normal, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D wear_grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 city_loop = vec2(0.0);
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	if (city_loop.y > 0.0) {
		world.x -= floor((MODEL_MATRIX[3].x - city_loop.x) / city_loop.y) * city_loop.y;
	}
	face = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 n = abs(normalize(face));
	vec2 p = n.y>max(n.x,n.z) ? world.xz : (n.x>n.z ? world.zy : world.xy);
	vec3 metal = texture(steel_grain,p*0.72).rgb;
	float coarse = texture(wear_grain,p*0.67).r;
	float grit = texture(wear_grain,p*4.4+vec2(0.24,0.57)).r;
	float mottling = dot(metal,vec3(0.25,0.61,0.14));
	float exposure = smoothstep(0.32,0.68,clamp(face.y,0.0,1.0)*0.48+0.55*coarse+0.21*grit);
	float chipped = smoothstep(0.47,0.64,exposure*(0.60+grit*0.46));
	float oxide = smoothstep(0.36,0.58,coarse*(0.38+0.70*grit))*(1.0-chipped);
	vec3 enamel = mix(vec3(0.047,0.070,0.067),vec3(0.076,0.093,0.088),coarse);
	vec3 corroded = mix(enamel,vec3(0.165,0.082,0.040),oxide*0.70);
	ALBEDO = mix(corroded,vec3(0.24,0.244,0.211)*(0.63+0.80*mottling),chipped);
	METALLIC = mix(0.15,0.63,chipped);
	ROUGHNESS = mix(0.87,0.46,chipped);
	SPECULAR = 0.29;
	vec2 slope = texture(steel_normal, p * 0.72).rg * 2.0 - 1.0;
	NORMAL = surface_detail_normal(NORMAL, VERTEX, p, slope * mix(0.18, 0.32, chipped));
}
