shader_type spatial;
render_mode unshaded;
uniform sampler2DArray scans : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_plan : repeat_disable, filter_linear_mipmap_anisotropic;
varying vec2 block_metres;

float sector(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void vertex() { block_metres=VERTEX.xz; }
float line(float coord,float width) {
	float f=min(fwidth(coord)*.6,.24);
	return 1.-smoothstep(width-f,width+max(f,.001),abs(fract(coord+.5)-.5));
}
void fragment() {
	vec2 uv=block_metres/vec2(23.8,21.8);
	float ward=sector(floor(uv/4.));
	float block=sector(floor(uv));
	float roads=max(line(uv.x,.047),line(uv.y,.063));
	float collecting_road=line(uv.x*.39+sin(uv.y*.32)*.072,.015);
	float streets=max(line(uv.x+.11,.026)*line(uv.y*5.,.19),line(uv.y+.13,.023)*line(uv.x*4.,.20));
	float lights=streets*smoothstep(.43,.94,block)*(.18+.82*ward);
	vec4 pavement=texture(scans,vec3(block_metres/vec2(8.,11.),0.));
	vec3 surface=mix(vec3(.009,.013,.014),vec3(.019,.023,.022),block);
	surface*=.61+.76*pavement.r+.15*roads;
	vec2 map_uv = (block_metres - vec2(-164.0, -1252.0)) / vec2(720.0, 1152.0);
	vec3 avenue = texture(road_plan, map_uv).rgb;
	vec2 border = smoothstep(vec2(0.0), vec2(0.008), map_uv)
			* (1.0 - smoothstep(vec2(0.992), vec2(1.0), map_uv));
	avenue *= border.x * border.y;
	vec3 yard = surface + vec3(.091,.055,.031)*lights + vec3(.012,.011,.008)*collecting_road;
	vec3 asphalt = vec3(.022, .026, .028) * (.82 + .32 * pavement.r);
	ALBEDO = mix(yard, asphalt, avenue.r) + vec3(.074,.077,.072)*avenue.g
			+ vec3(.58,.30,.12)*avenue.b;
}

