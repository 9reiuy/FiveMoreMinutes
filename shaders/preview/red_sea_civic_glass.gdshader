shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform sampler2D glass_normal : hint_normal, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D casting : source_color, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform vec3 station;
uniform float deck_height=1.;
uniform int use_case=0;
varying vec3 world;
varying vec3 face;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	face=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float suite(vec2 id) {
	vec3 p=fract(id.xyx*vec3(.1031,.11369,.13787));
	p+=dot(p,p.yzx+19.19);
	return fract((p.x+p.y)*p.z);
}

void fragment() {
	vec3 n=normalize(face);
	vec3 d=world-station;
	vec3 u=abs(n.y)>.8 ? vec3(1.,0.,0.) : normalize(vec3(n.z,0.,-n.x));
	vec3 v=normalize(cross(n,u));
	// Radial bay coordinates keep the glazed office suites aligned around the drum.
	float x = use_case==0 ? atan(d.x,d.z)*22. : dot(d,u);
	float y = d.y;
	vec2 p=vec2(x,y);
	vec2 uv=p*.03125;
	float grain=dot(texture(casting,uv).rgb,vec3(.30,.57,.13));
	vec2 relief=texture(glass_normal,uv).rg*2.-1.;
	vec2 size=use_case==0 ? vec2(3.25,3.75) : (use_case==1 ? vec2(2.67,2.69) : vec2(1.56,2.28));
	vec2 cell=p/size;
	float pane=city_window_coverage(cell.x,.50,.445)*city_window_coverage(cell.y,.58,.335);
	float mullion=city_window_coverage(cell.x,.49,.022);
	float group=suite(floor(cell / vec2(7.,3.)) + station.xz * 0.067);
	float suite_light=suite(floor(cell)+vec2(19.3,3.1));
	// A few rooms keep a single task lamp after the gallery closes.
	float duty=step(.78,group);
	float lit=step(.965-.078*duty, suite_light);
	float top=use_case==2 ? 0.37 : smoothstep(.26,.88,y/deck_height);
	float angle_shade=.48+.52*max(0.,n.z);
	float interior=city_window_coverage(cell.x,.52,.29)*city_window_coverage(cell.y,.59,.17);
	vec3 lamp=vec3(.15,.35,.48) * (0.48 + 0.38*group);
	vec3 glass=use_case==2 ? vec3(.056,.046,.046) : vec3(.036,.065,.086);
	vec3 radiance=lamp*lit*interior*mix(.23,.81,top);
	float mullioned=pane*(1.-.78*mullion);
	float upright=1.-smoothstep(.18,.50,abs(n.y));
	ALBEDO=mix(vec3(.030,.042,.044)*(.67+grain),glass,mullioned*upright);
	EMISSION=radiance*mullioned*upright*angle_shade;
	ROUGHNESS=mix(.80,.39,mullioned*upright);
	SPECULAR=.19;
	NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(n+(u*relief.x+v*relief.y)*(.059+.14*(1.-mullioned))));
}
