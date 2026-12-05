shader_type spatial;
uniform sampler2DArray scans : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D road_plan : repeat_disable, filter_linear_mipmap_anisotropic;
instance uniform vec2 map_offset = vec2(0.0);
varying vec2 block_metres;

void vertex() {
	block_metres = VERTEX.xz + map_offset;
}
void fragment() {
	float pavement = texture(scans,vec3(block_metres/vec2(8.,11.),0.)).r;
	float wear = texture(scans,vec3(block_metres/vec2(66.,47.)+vec2(.29,.72),0.)).r;
	vec2 map_uv = (block_metres - vec2(-164.0, -1252.0)) / vec2(720.0, 1152.0);
	vec3 avenue = texture(road_plan, map_uv).rgb;
	vec2 border = smoothstep(vec2(0.0), vec2(0.008), map_uv)
			* (1.0 - smoothstep(vec2(0.992), vec2(1.0), map_uv));
	avenue *= border.x * border.y;
	vec3 yard = vec3(.050,.058,.068) * (.58 + .48*pavement + .33*wear);
	vec3 asphalt = vec3(.032,.040,.050) * (.82 + .32 * pavement);
	ALBEDO = mix(yard, asphalt, avenue.r) + vec3(.074,.077,.072)*avenue.g;
	ROUGHNESS = .94;
	SPECULAR = .08;
	EMISSION = vec3(.58,.30,.12)*avenue.b;
}

