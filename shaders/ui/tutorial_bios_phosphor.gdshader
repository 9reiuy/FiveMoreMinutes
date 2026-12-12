shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://shaders/ui/bios_phosphor_edges.gdshaderinc"

// Read the original bitmap glyphs from the terminal's own 640x360 framebuffer.
uniform sampler2D printed : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 text_bounds; // left, right, first log row top, row pitch
uniform vec2 chrome_rows; // header and footer text tops
uniform bool shade_chrome = true;
uniform float active_row = 0.0;
uniform vec2 glyph_span; // the newly typed ink, in native terminal pixels
uniform float caret_x = 0.0;
uniform float caret_head = 0.0;
uniform vec2 caret_size = vec2(7.0, 12.0);
uniform bool caret_lit = false;
uniform float caret_delay = 0.0;
uniform float key_age = 1.0;
uniform float strike_weight = 0.0;
uniform float pulse : hint_range(0.0, 1.0) = 0.0;
varying vec2 pixel;

const vec3 GREEN_INK = vec3(0.018, 0.91, 0.125);

void vertex() {
	pixel = VERTEX;
}

void fragment() {
	vec2 p = floor(pixel);
	float pitch = max(text_bounds.w, 1.0);
	if (p.x < text_bounds.x - 4.0 || p.x > text_bounds.y + 4.0) { discard; }
	float body_y = p.y - text_bounds.z;
	float row = floor(body_y / pitch);
	bool log_line = row >= 0.0 && row <= active_row;
	if (!log_line && !shade_chrome) { discard; }
	float line_y = p.y - chrome_rows.x;
	if (log_line) {
		line_y = mod(body_y, pitch);
	} else if (p.y >= chrome_rows.y) {
		line_y = p.y - chrome_rows.y;
	}
	bool writing = log_line && row == active_row;
	bool at_tip = writing && p.x >= min(glyph_span.x, caret_x) - 12.0 && p.x < caret_x + 12.0;
	bool at_feet = line_y >= 10.0 && line_y < 17.0;
	if ((!at_tip || line_y < 1.0 || line_y >= 17.0) && !at_feet) { discard; }
	vec2 texel = SCREEN_PIXEL_SIZE;
	vec3 original = textureLod(printed, SCREEN_UV, 0.0).rgb;
	float tip = writing ? 1.0 - smoothstep(4.0, 27.0, abs(p.x - glyph_span.y)) : 0.0;
	float kick = pulse * tip;
	// During a keystroke only the last glyph's lower scanlines lag behind the rest of the ink.
	if (at_tip && line_y >= 6.0 && line_y < 14.0 && p.x >= glyph_span.x && p.x < glyph_span.y + 2.0) {
		float slip = floor(2.4 * pulse * pulse * smoothstep(6.0, 12.0, line_y));
		if (slip > 0.0) {
			original = p.x - slip >= glyph_span.x
				? textureLod(printed, SCREEN_UV - vec2(slip * texel.x, 0.0), 0.0).rgb : vec3(0.0);
		}
	}
	// The green signal excites the other two guns at either side of a new stroke.
	if (at_tip && pulse > 0.0 && line_y >= 2.0 && line_y < 14.0
			&& p.x >= glyph_span.x - 4.0 && p.x < glyph_span.y + 4.0) {
		float held = key_age < caret_delay ? 0.65 : 0.0;
		vec2 shift = vec2(floor(1.4 + 2.0 * pulse + held) * texel.x, 0.0);
		float red = textureLod(printed, SCREEN_UV + shift, 0.0).g;
		float blue = textureLod(printed, SCREEN_UV - shift, 0.0).g;
		vec3 fringe = vec3(0.78 * max(red - 0.65 * blue, 0.0), 0.09 * max(red, blue),
			0.96 * max(blue - 0.65 * red, 0.0));
		float clearance = 1.0 - smoothstep(0.08, 0.53, original.g);
		original = max(original, fringe * pulse * clearance);
	}
	if (at_feet) {
		float band = smoothstep(9.5, 12.0, line_y) * (1.0 - smoothstep(15.8, 17.0, line_y));
		float spread = 1.0 + floor(2.0 * kick + 0.5);
		float drop = 1.0 + floor(2.0 * kick + 0.5);
		vec3 fringe = bios_rgb_feet(printed, SCREEN_UV, texel, spread, drop, vec3(0.0, 1.0, 0.0));
		// Displaced light settles beneath the green strokes without whitening their cores.
		float clearance = 1.0 - smoothstep(0.12, 0.55, original.g);
		float strength = log_line ? 0.29 + 0.63 * kick : 0.25;
		original = max(original, fringe * band * strength * clearance);
	}
	if (at_tip && caret_lit) {
		float sweep = smoothstep(0.0, 0.026, key_age) * (1.0 - smoothstep(0.035, 0.085, key_age));
		float curl = floor(0.5 + 11.0 * strike_weight * sweep * (1.0 - smoothstep(2.0, 13.0, line_y)));
		float x = p.x - caret_head + curl;
		if (x >= 0.0 && x < caret_size.x && line_y >= 2.0 && line_y < 2.0 + caret_size.y) {
			original = GREEN_INK * mix(0.84, 1.0, pulse);
		}
		if (line_y >= 14.0 && line_y < 16.0 && pulse > 0.0) {
			float tail = x - floor(2.0 * pulse);
			float green_tail = step(0.0, tail) - step(6.0, tail);
			float red_tail = step(4.0, tail) - step(9.0, tail);
			float blue_tail = step(-3.0, tail) - step(2.0, tail);
			vec3 fringe = vec3(red_tail, 0.58 * green_tail, 0.88 * blue_tail);
			float clearance = 1.0 - smoothstep(0.12, 0.55, original.g);
			original = max(original, fringe * pulse * (16.0 - line_y) * 0.30 * clearance);
		}
	}
	COLOR = vec4(original, 1.0);
}
