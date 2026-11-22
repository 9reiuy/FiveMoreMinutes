shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform sampler2DArray coachwork : source_color, filter_nearest_mipmap_anisotropic;
instance uniform float livery : hint_range(0.0, 1.0) = 0.4;
varying flat vec2 fitting;
varying vec3 local_normal;

void vertex() {
	fitting = UV2;
	local_normal = NORMAL;
}

void fragment() {
	float panel=dot(texture(coachwork,vec3(UV,round(fitting.y))).rgb, vec3(.26,.58,.16));
	float kind=round(fitting.x);
	float roof=smoothstep(-.22,.88,normalize(local_normal).y);
	vec3 enamel=mix(vec3(.081,.088,.089),vec3(.274,.267,.235),livery);
	if (kind==8.) { enamel*=.70; }
	if (kind==9.) { enamel*=.37; }
	ALBEDO=enamel*(.28+panel*.95);
	ROUGHNESS=.62;
	SPECULAR=.18;
	EMISSION=enamel*(.12+.34*roof)*(.44+.56*panel);
	if (kind==1.) {
		ALBEDO=vec3(.021,.030,.033);
		EMISSION=mix(vec3(.009,.015,.016),vec3(.103,.116,.114),roof);
		ROUGHNESS=.29;
	} else if (kind>1.5 && kind<7.5) {
		ALBEDO=vec3(.029,.031,.032);
		EMISSION=vec3(.007,.009,.010);
		if (kind==3.) { EMISSION=vec3(1.22,.99,.68); }
		if (kind==5.) { EMISSION=vec3(1.31,.29,.059); }
		if (kind==6.) { EMISSION=vec3(1.18,.45,.13); }
	}
}
