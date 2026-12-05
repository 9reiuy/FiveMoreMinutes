shader_type spatial;
render_mode cull_back, depth_draw_never;

// Each small sheet sits against a particular sill, drain or damaged slab.
uniform int kind = 0;
uniform sampler2D concrete_grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying flat vec2 seed;

float hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031,0.11369,0.13787));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}
float noise2(vec2 p) {
	vec2 k = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(k),hash(k+vec2(1,0)),f.x),mix(hash(k+vec2(0,1)),hash(k+1.0),f.x),f.y);
}
float fracture(float x) {
	return 0.48+0.21*(noise2(vec2(x*6.8,seed.x))-0.5)+0.068*(noise2(vec2(x*23.0,seed.y))-0.5);
}
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = mod(origin.xz*1.67+origin.yy*0.29,57.0);
}
void fragment() {
	vec2 p = UV;
	float grain = texture(concrete_grain,p*1.8+seed*0.13).r;
	float mottle = noise2(p*13.0+seed);
	float opacity = 0.0;
	vec3 color = vec3(0.019,0.021,0.020);
	float gloss = 0.90;
	if (kind == 0) {
		// Gravity draws separate capillaries down from the sill rather than staining a whole bay.
		float x = p.x+0.025*(noise2(vec2(p.y*3.0,p.x*9.0)+seed)-0.5);
		float channels = noise2(vec2(x*21.0,seed.y));
		float fine = noise2(vec2(x*73.0,p.y*3.1)+seed);
		float length = 0.12+0.83*channels*channels;
		opacity = (1.0-smoothstep(length-0.10,length+0.12,p.y))*(0.19+0.72*channels*fine);
		color = mix(vec3(0.016,0.021,0.018),vec3(0.105,0.061,0.029),smoothstep(0.48,0.92,fine)*0.65);
	} else if (kind == 1) {
		vec2 warped = p-0.50+0.13*vec2(noise2(4.3*p+seed)-0.50,noise2(5.7*p+seed.yx)-0.50);
		float edge = length(warped*vec2(1.96,2.03))+0.48*(noise2(p*3.3+seed)-0.50)+0.17*(mottle-0.5);
		float pool = 1.0-smoothstep(0.64,0.86,edge);
		float tide = 1.0-smoothstep(0.012,0.042,abs(edge-0.79));
		tide *= smoothstep(0.40,0.76,noise2(p*9.3+seed.yx));
		opacity = pool*(0.19+0.37*mottle)+tide*(0.046+0.11*grain);
		color = mix(vec3(0.024,0.031,0.029),vec3(0.125,0.134,0.118),tide);
		gloss = mix(0.88,0.46,pool);
	} else if (kind == 2) {
		vec2 heel = (p-vec2(0.42,0.52))*vec2(1.7,2.25);
		float arc = 1.0-smoothstep(0.020,0.075,abs(length(heel)-0.56));
		float stroke = noise2(vec2(p.x*6.0,p.y*63.0)+seed);
		opacity = arc*smoothstep(0.19,0.64,p.x)*(0.27+0.63*stroke)*smoothstep(0.15,0.65,mottle);
		color = vec3(0.032,0.030,0.026);
	} else {
		float spine = fracture(p.x);
		float aa = max(fwidth(p.y)*0.60,0.002);
		float gap = abs(p.y-spine);
		float crack = 1.0-smoothstep(0.003,0.008+aa,gap);
		float branch = abs(p.y-spine-(p.x-0.52)*0.51);
		crack = max(crack,(1.0-smoothstep(0.004,0.010+aa,branch))*smoothstep(0.51,0.56,p.x)*(1.0-smoothstep(0.69,0.83,p.x)));
		float lip = (1.0-smoothstep(0.004,0.016+aa,abs(p.y-spine+0.009)))*(1.0-crack)*smoothstep(0.22,0.77,mottle);
		opacity = (crack*0.77+lip*(0.11+0.12*mottle))*(0.49+0.51*grain);
		color = mix(vec3(0.029,0.029,0.028),vec3(0.19,0.19,0.16),lip);
	}
	vec2 feather = smoothstep(vec2(0),vec2(0.07,0.028),p)*smoothstep(vec2(0),vec2(0.07,0.035),1.0-p);
	ALBEDO = color;
	ROUGHNESS = gloss;
	SPECULAR = 0.25;
	ALPHA = clamp(opacity*feather.x*feather.y,0.0,0.94);
}
