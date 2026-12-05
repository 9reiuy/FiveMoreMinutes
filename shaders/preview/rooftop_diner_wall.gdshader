shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mineral_grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 wall_tint : source_color;
uniform float panel_width = 2.14;
uniform vec2 city_loop = vec2(0.0);
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (city_loop.y > 0.0) {
		world_position.x -= floor((MODEL_MATRIX[3].x - city_loop.x) / city_loop.y) * city_loop.y;
	}
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 across = abs(world_normal.x) > abs(world_normal.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec2 metres = vec2(dot(world_position, across), world_position.y);
	float run = (metres.x + .42) / panel_width;
	float side = fract(run) - .5;
	float from_joint = (.5 - abs(side)) * panel_width;
	float aa = max(fwidth(metres.x) * .5, .002);
	float joint = 1.0 - smoothstep(.019 - aa, .019 + aa, from_joint);
	float bevel = 1.0 - smoothstep(.025 - aa, .049 + aa, from_joint);
	float panel = fract(sin(floor(run) * 127.13 + 31.0) * 43758.54);

	// Cast concrete carries upright board marks and sparse form-tie holes.
	vec2 uv = metres * vec2(.79, .58);
	float aggregate = dot(texture(concrete, uv).rgb, vec3(.26, .57, .17));
	float grain = texture(mineral_grain, metres * 1.69).r;
	float board_marks = texture(mineral_grain, metres * vec2(2.1, .19) + vec2(.45, .34)).r;
	float tie_height = abs(fract((metres.y + .48) / 2.67) - .5) * 2.67;
	float tie_distance = length(vec2(from_joint - .23, tie_height));
	float tie_hole = (1.0 - smoothstep(.032 - aa, .032 + aa, tie_distance)) * step(.26, panel);

	float wall_base = 1.0 - smoothstep(.40, 1.14, abs(metres.y));
	float deposit = wall_base * .28 * smoothstep(.35, .67, board_marks);
	vec3 cast_colour = wall_tint.rgb * (.76 + .77 * aggregate + .12 * grain + .19 * board_marks + .055 * panel);
	cast_colour *= 1.0 - deposit * .34;
	ALBEDO = mix(cast_colour, cast_colour * .49, max(joint * .69, tie_hole * .70));
	ROUGHNESS = .89 + grain * .09;
	SPECULAR = .14;

	vec2 detail = texture(concrete_normal, uv).rg * 2.0 - 1.0;
	float edge_normal = sign(side) * max(0.0, bevel - joint) * .32;
	vec3 relief = across * (detail.x * .48 + edge_normal) - up * detail.y * .48;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * relief);
}
