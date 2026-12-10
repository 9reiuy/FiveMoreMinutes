shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform int value = -1;
uniform float fracture = -1.0;
uniform vec4 ink_top : source_color = vec4(0.96, 0.96, 0.96, 1.0);
uniform vec4 ink_bottom : source_color = vec4(0.70, 0.70, 0.70, 1.0);
uniform vec4 alarm : source_color = vec4(1.0, 0.1098, 0.204, 1.0);
uniform vec4 broken_blue : source_color = vec4(0.149, 0.424, 1.0, 1.0);

// Each of the eleven tiles contains 20 columns by 24 lines of terminal print.
// The percent sign uses the same type pitch, on the last fourteen lines.
const float COL = 0.038;
const float TILE_WIDTH = 20.0 * COL;
const float TRACK = 19.0 * COL;
const float HUNDREDS_ADVANCE = 0.585;
const float PERCENT_WIDTH = 14.0 * COL;
const float PERCENT_TOP = 10.0 / 24.0;
const float TOP_TO_BASE_WIDTH = 0.905;

float figure(vec2 p, int index) {
	if (p.x < 0.0 || p.x >= TILE_WIDTH || p.y < 0.0 || p.y >= 1.0) {
		return 0.0;
	}
	float coverage = texture(atlas, vec2((float(index) + p.x / TILE_WIDTH) / 11.0, p.y)).a;
	// A thin terminal stroke still excites the beam between raster samples.
	// Keep its cutouts black while restoring a bright centre to filtered print.
	return 1.0 - pow(1.0 - coverage, 2.75);
}

float number_ink(vec2 p, int n) {
	if (n == 100) {
		if (p.x < HUNDREDS_ADVANCE) {
			return figure(p + vec2(0.08, 0.0), 1);
		}
		p.x -= HUNDREDS_ADVANCE;
	}
	if (p.x < TRACK) {
		return figure(p, (n / 10) % 10);
	}
	if (p.x < 2.0 * TRACK) {
		return figure(p - vec2(TRACK, 0.0), n % 10);
	}
	return figure(p - vec2(2.0 * TRACK, PERCENT_TOP), 10);
}

float hash_band(vec2 id) {
	return fract(sin(dot(id, vec2(19.234, 43.671))) * 29593.156);
}

void fragment() {
	vec3 rgb = vec3(0.0);
	if (value >= 0) {
		float group_width = TRACK * 2.0 + PERCENT_WIDTH;
		group_width += value == 100 ? HUNDREDS_ADVANCE : 0.0;
		vec2 screen = 1.0 / SCREEN_PIXEL_SIZE;
		float cap = min(screen.y * 0.535, screen.x * 0.88 / group_width);
		vec2 em = vec2(cap);
		vec2 centered = (UV - 0.5) * screen / em;
		float row = centered.y + 0.5;
		// Inverse perspective for one plane carrying the entire inscription.
		// Straight uprights converge on the centreline above the top edge.
		float row_width = mix(TOP_TO_BASE_WIDTH, 1.0, clamp(row, 0.0, 1.0));
		vec2 p = vec2(group_width * 0.5 + centered.x / row_width, row);
		if (fracture < 0.0) {
			float shade = smoothstep(0.0, 1.0, 0.80 * p.y + 0.20 * p.x / group_width);
			rgb = mix(ink_top.rgb, ink_bottom.rgb, shade) * number_ink(p, value);
		} else {
			float frame = floor(fracture * 19.0);
			float band = floor(p.y * 20.0 + step(0.47, fract(p.y * 5.0)));
			float scramble = hash_band(vec2(band, frame));
			float shard = hash_band(vec2(band + 12.0, frame));
			// Reserve space for both colour channels and their filtered edges.
			float safe_half = (screen.x * 0.475 - 2.0) / (em.x * row_width);
			float travel = max(0.0, safe_half - group_width * 0.5 - 0.006);
			float split = min(0.025 + 0.18 * shard, 2.0 * travel);
			float slide = clamp((scramble - 0.5) * (0.44 + 0.42 * fracture), -travel, travel - split);
			float red = number_ink(p - vec2(slide, 0.0), value);
			float blue = number_ink(p - vec2(slide + split, 0.0), value);
			rgb = mix(broken_blue.rgb * blue, alarm.rgb, red);
			rgb *= shard < 0.13 ? 0.18 : 1.0;
		}
	}
	COLOR = vec4(rgb, 1.0);
}
