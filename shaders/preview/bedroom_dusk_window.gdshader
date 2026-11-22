shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform vec4 upper_sky : source_color = vec4(.16, .27, .46, 1.);
uniform vec4 lower_sky : source_color = vec4(.42, .65, .78, 1.);
uniform vec4 glow : source_color = vec4(.75, .89, .95, 1.);
uniform vec4 distant_roof : source_color = vec4(.26, .35, .49, 1.);
uniform vec4 pole : source_color = vec4(.22, .32, .44, 1.);

float stroke(vec2 p, vec2 a, vec2 b, float width) {
	vec2 ab = b-a;
	float dist = length(p-a-ab*clamp(dot(p-a,ab)/dot(ab,ab),0.,1.));
	float aa = max(.0007,fwidth(dist));
	return 1.-smoothstep(width-aa,width+aa,dist);
}

float cable(vec2 p, vec2 ends, float sag, float width) {
	float y = mix(ends.x,ends.y,p.x) + sag*p.x*(1.-p.x)*4.;
	float aa = max(.001, fwidth(p.y-y));
	return 1.-smoothstep(width-aa,width+aa,abs(p.y-y));
}

void fragment() {
	vec2 p=UV;
	vec3 sky=mix(upper_sky.rgb,lower_sky.rgb,smoothstep(.03,1.18,p.y));
	vec2 offset=(p-vec2(.59,.71))*vec2(1.64,.93);
	float bloom=exp(-7.0*dot(offset,offset));
	sky=mix(sky,glow.rgb,.90*bloom);
	float roofs=.91 + .026*floor(3.*sin(floor(p.x*14.)*3.11)) + .025*fract(5.*p.x);
	sky=mix(sky,distant_roof.rgb,.47*smoothstep(roofs-.009,roofs+.009,p.y));
	vec2 q=vec2(2.*p.x,p.y);
	float timber=stroke(q,vec2(1.53,.109),vec2(1.565,1.06),.012);
	timber=max(timber,stroke(q,vec2(1.38,.246),vec2(1.694,.202),.009));
	timber=max(timber,stroke(q,vec2(1.434,.45),vec2(1.64,.416),.006));
	timber=max(timber,stroke(q,vec2(1.54,.38),vec2(1.43,.239),.005));
	timber=max(timber,stroke(q,vec2(1.412,.233),vec2(1.405,.191),.009));
	timber=max(timber,stroke(q,vec2(1.666,.207),vec2(1.660,.167),.009));
	float wires=cable(p,vec2(-.073,.290),.035,.0024);
	wires=max(wires,cable(p,vec2(-.137,.253),.041,.0022));
	wires=max(wires,cable(p,vec2(.304,.165),.031,.0021));
	wires=max(wires,cable(p,vec2(.49,.391),.019,.0018));
	sky=mix(sky,pole.rgb,max(timber*.90,wires*.78));
	ALBEDO=sky;
}
