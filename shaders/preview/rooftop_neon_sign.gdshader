shader_type spatial;
render_mode cull_back;

uniform sampler2D lettering : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 cell;
uniform sampler2D oxide : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 uv = (cell + clamp(UV,vec2(0.005),vec2(0.995))) / vec2(3.0,2.0);
	vec3 ink = texture(lettering,uv).rgb;
	vec2 edges = min(UV,1.0-UV);
	float rim = (1.0-smoothstep(0.025,0.10,min(edges.x,edges.y))) * 0.70;
	float dust = texture(oxide,UV*vec2(2.93,3.64)+cell*0.83).r;
	float deposits = rim*smoothstep(0.30,0.69,dust);
	ink *= 1.0-deposits*0.70;
	float powered = smoothstep(0.075,0.34,max(ink.r,max(ink.g,ink.b)));
	ALBEDO = ink * 0.40 + vec3(0.062,0.045,0.026)*deposits;
	EMISSION = ink * (0.12 + 2.75 * powered);
	ROUGHNESS = 0.55;
	SPECULAR = 0.18;
}
