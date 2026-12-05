shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D holo_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 atlas_rect = vec4(0.0, 0.0, 0.125, 0.25);
uniform vec4 tint_primary : source_color = vec4(0.28, 0.92, 1.0, 1.0);
uniform float emission_gain = 1.95;
uniform float body_fill : hint_range(0.0, 0.3) = 0.0;
instance uniform float projection_coverage : hint_range(0.0, 1.0) = 1.0;
uniform float scanline_density = 52.0;
uniform float wave_amp = 0.0;
uniform float bob_amp = 0.0;
uniform float phase_offset = 0.0;
uniform bool is_beam = false;
uniform bool is_3d_mesh = false;
uniform vec4 tint_secondary : source_color = vec4(1.0, 0.35, 0.85, 1.0);
uniform float scroll_speed = 0.0;
uniform int swim_mode = 0;
uniform float body_length = 4.6;

varying vec3 local_pos;

void vertex() {
	if (!is_beam) {
		local_pos = VERTEX;
		if (is_3d_mesh) {
			float tail_t = clamp((body_length * 0.5 - VERTEX.x) / max(body_length, 0.5), 0.0, 1.0);
			if (swim_mode == 1 && abs(wave_amp) > 0.0001) {
				// A single wave travels toward the tail while the head stays steady.
				float stroke = TIME * 2.48 + phase_offset;
				VERTEX.z += sin(VERTEX.x * 1.55 + stroke) * wave_amp * (0.12 + 0.88 * tail_t * tail_t);
				VERTEX.y += cos(VERTEX.x * 2.40 + stroke) * wave_amp * 0.14 * tail_t;
			} else if (swim_mode == 2 && abs(wave_amp) > 0.0001) {
				// Sky Whale propulsion: slow majestic vertical fluke wave along dorsal-ventral Y
				VERTEX.y += sin(VERTEX.x * 1.15 + TIME * 2.2 + phase_offset) * wave_amp * (0.10 + 0.90 * tail_t * tail_t);
			}
			float gt = floor(TIME * 6.0 + phase_offset * 1.7);
			float gtrig = step(0.95, fract(sin(gt * 71.3) * 19384.7));
			float band = step(0.76, fract(sin(floor(VERTEX.y * 8.0) * 17.1 + gt) * 4123.7));
			VERTEX.x += gtrig * band * 0.05 * (fract(gt * 0.43) - 0.5);
		} else if (abs(wave_amp) > 0.0001) {
			VERTEX.z += sin(VERTEX.x * 6.2 + TIME * 4.2 + phase_offset) * wave_amp;
		}
		if (abs(bob_amp) > 0.0001) {
			VERTEX.y += sin(TIME * 2.1 + phase_offset) * bob_amp;
		}
	}
}

void fragment() {
	if (is_beam) {
		float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float vfade = smoothstep(0.0, 0.10, UV.y) * pow(max(0.0, 1.0 - UV.y), 1.45);
		float shafts = 0.65 + 0.35 * sin(UV.x * 24.0 + TIME * 1.4);
		float stripes = 0.82 + 0.18 * sin((UV.y * 26.0 - TIME * 2.4) * 3.14159);
		float cone_soft = pow(ndotv, 0.85);
		float beam_alpha = vfade * shafts * stripes * cone_soft * tint_primary.a;
		ALBEDO = tint_primary.rgb * emission_gain * beam_alpha;
		ALPHA = clamp(beam_alpha, 0.0, 1.0);
	} else if (is_3d_mesh) {
		// Cyberpunk 2077 / Nivalis Hollow-Core Volumetric Fresnel + Crisp Projection Scanlines
		float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float fresnel = pow(1.0 - ndotv, 2.55);
		float rim_sharp = pow(1.0 - ndotv, 4.4);
		float scan = 0.72 + 0.28 * sin(local_pos.y * 48.0 - TIME * 7.5);
		float grid_shimmer = 0.90 + 0.10 * sin(local_pos.x * 32.0 + local_pos.z * 32.0);
		float pulse_wave = 1.0 + 0.36 * pow(0.5 + 0.5 * sin(local_pos.y * 2.2 - TIME * 2.2 + phase_offset), 4.0);
		float micro_flicker = 0.94 + 0.06 * sin(TIME * 27.0 + phase_offset * 3.1);

		vec3 part_col = (max(COLOR.r, max(COLOR.g, COLOR.b)) > 0.05) ? COLOR.rgb : tint_primary.rgb;
		vec3 col_3d = mix(part_col, tint_secondary.rgb, rim_sharp * 0.45);
		float lum_profile = (0.14 + body_fill + 1.15 * fresnel + 0.85 * rim_sharp) * pulse_wave * scan * grid_shimmer * micro_flicker;
		ALBEDO = col_3d * emission_gain * lum_profile;
		ALPHA = clamp((0.07 + body_fill * .28 + 0.74 * fresnel + 0.24 * rim_sharp) * scan * tint_primary.a, 0.05, 0.90) * projection_coverage;
	} else {
		float glitch_tick = floor(TIME * 7.5 + phase_offset * 2.0);
		float glitch_trig = step(0.91, fract(sin(glitch_tick * 91.7) * 43758.5));
		float slice = step(0.75, fract(sin(floor(UV.y * 18.0) * 19.3 + glitch_tick) * 9127.3));
		float jitter_x = glitch_trig * slice * 0.025 * (fract(glitch_tick * 0.37) - 0.5);
		float base_u = FRONT_FACING ? UV.x : (1.0 - UV.x);
		if (abs(scroll_speed) > 0.0001) {
			base_u = fract(base_u + TIME * scroll_speed + phase_offset * 0.13);
		}
		vec2 local_uv = clamp(vec2(base_u + jitter_x, UV.y), vec2(0.002), vec2(0.998));
		vec4 tex = texture(holo_atlas, atlas_rect.xy + local_uv * atlas_rect.zw);
		if (tex.a < 0.08) {
			discard;
		}
		// Subtle chromatic dispersion split along hologram edges/glitches
		float ca_off = 0.005 + glitch_trig * slice * 0.012;
		float r_ch = texture(holo_atlas, atlas_rect.xy + clamp(local_uv + vec2(ca_off, 0.0), vec2(0.002), vec2(0.998)) * atlas_rect.zw).r;
		float b_ch = texture(holo_atlas, atlas_rect.xy + clamp(local_uv - vec2(ca_off, 0.0), vec2(0.002), vec2(0.998)) * atlas_rect.zw).b;
		vec3 ca_col = vec3(mix(tex.r, r_ch, 0.55), tex.g, mix(tex.b, b_ch, 0.55));

		float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
		float rim = 1.0 + 0.55 * pow(1.0 - ndotv, 2.0);
		float scan = 0.74 + 0.26 * sin(UV.y * scanline_density * 6.28318 + TIME * 5.2);
		float bar = 1.0 + 0.38 * (1.0 - smoothstep(0.0, 0.08, abs(fract(UV.y * 0.85 - TIME * 0.34 + 0.5) - 0.5)));
		float edge_y = smoothstep(0.0, 0.04, UV.y) * smoothstep(0.0, 0.04, 1.0 - UV.y);
		float alpha = tex.a * scan * edge_y * tint_primary.a;
		vec3 col = mix(ca_col, tint_primary.rgb, 0.12) * emission_gain * bar * rim * alpha;
		ALBEDO = col;
		ALPHA = clamp(alpha, 0.0, 1.0);
	}
}
