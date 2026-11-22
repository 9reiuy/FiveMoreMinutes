shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// A cutout writes scene depth only inside its inked silhouette.
varying flat vec4 flight;
varying flat float outward;
const int BODY = 0;
const int CROWN = 1;
const int BASE = 2;
const int DUST = 3;
const int FLASH = 4;

void vertex() {
	flight = INSTANCE_CUSTOM;
	outward = dot(normalize(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[0].xyz);
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	mat4 facing = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
	VERTEX.xy *= size;
}

float oval(vec2 p, vec2 center, vec2 radii) {
	return (length((p - center) / radii) - 1.0) * min(radii.x, radii.y);
}

// A curved tongue tapers to a point. Its centreline can curl back over its base.
float tongue(vec2 p, vec2 root, float height, float width, float lean, float hook) {
	float y = p.y - root.y;
	float t = clamp(y / height, 0.0, 1.0);
	float x = root.x + lean * t + hook * sin(3.14159 * t);
	return max(abs(p.x - x) - width * (1.0 - t * t), max(-y, y - height));
}

float flame_contour(vec2 p, float roll, int shape) {
	float base = oval(p, vec2(-0.05, -0.24), vec2(0.75, 0.48));
	base = min(base, oval(p, vec2(0.30, -0.02), vec2(0.44, 0.40)));
	if (shape == BASE) {
		float wing = tongue(p.yx, vec2(-0.19, -0.10), 1.03, 0.22, 0.44 + 0.08 * roll, 0.08);
		float shoulder = oval(p, vec2(-0.16, 0.02), vec2(0.52, 0.39));
		return min(base, min(wing, shoulder));
	}
	if (shape == BODY) {
		float shoulder = oval(p, vec2(-0.19, 0.12), vec2(0.51, 0.46));
		float crest = tongue(p, vec2(0.13, -0.05), 0.68 + 0.08 * roll, 0.29, 0.41, -0.09);
		return min(base, min(shoulder, crest));
	}
	float crown = tongue(p, vec2(-0.13, -0.19), 1.01, 0.32, 0.27 + 0.19 * roll, -0.22);
	float right = tongue(p, vec2(0.44, -0.21), 0.84, 0.21, 0.29, -0.16 + 0.07 * roll);
	float left = tongue(p, vec2(-0.48, -0.28), 0.66, 0.24, -0.26, 0.15);
	return min(min(base, crown), min(right, left));
}

float smoke_contour(vec2 p, float roll) {
	float belly = oval(p, vec2(-0.13, -0.24), vec2(0.66, 0.45));
	float back = oval(p, vec2(-0.42, 0.04 + 0.08 * roll), vec2(0.38, 0.35));
	float crown = oval(p, vec2(0.01 + 0.13 * roll, 0.26), vec2(0.48, 0.45));
	float cheek = oval(p, vec2(0.40, 0.01), vec2(0.39, 0.37));
	return min(min(belly, back), min(crown, cheek));
}

vec3 smoke_ink(vec2 p, float roll, float age, int shape) {
	// Two offset cut lines leave an open curl in a broad area of flat charcoal.
	float fold = p.y + 0.13 + 0.17 * sin(4.8 * p.x + roll);
	vec3 color = fold > 0.0 ? vec3(88.0, 80.0, 82.0) : vec3(56.0, 49.0, 55.0);
	vec2 center = vec2(-0.05 + 0.13 * roll, 0.26);
	float curl = max(oval(p, center, vec2(0.43, 0.38)),
		-oval(p, center + vec2(0.13, -0.11), vec2(0.41, 0.33)));
	if (curl < 0.0 && p.x < center.x + 0.26 && (shape == CROWN || (shape == BODY && flight.y > 0.52))) {
		color = vec3(117.0, 106.0, 105.0);
	}
	float undercurl = max(oval(p, vec2(0.32, -0.12), vec2(0.37, 0.28)),
		-oval(p, vec2(0.26, -0.04), vec2(0.35, 0.29)));
	if (undercurl < 0.0 && (shape == BASE || shape == BODY)) {
		color = vec3(63.0, 55.0, 61.0);
	}
	return color * (age > 1.60 ? 0.88 : 1.0);
}

vec3 fire_ink(vec2 p, float roll, float age, int shape) {
	vec3 vermilion = age < 0.36 ? vec3(242.0, 86.0, 29.0) : vec3(187.0, 44.0, 33.0);
	float sheet = p.y + 0.17 + 0.17 * sin(4.7 * p.x + roll);
	vec3 color = sheet > 0.0 ? vec3(255.0, 138.0, 42.0) : vermilion;
	if (shape == BASE) {
		float lip = tongue(p.yx, vec2(-0.25, -0.34), 1.13, 0.12, 0.43, -0.11);
		float curl = max(oval(p, vec2(0.05, -0.24), vec2(0.53, 0.26)),
			-oval(p, vec2(-0.06, -0.11), vec2(0.50, 0.26)));
		return min(lip, curl) < 0.0 ? vec3(255.0, 204.0, 72.0) : color;
	}
	if (shape == BODY) {
		float shoulder = oval(p, vec2(-0.16, 0.12 + 0.04 * roll), vec2(0.47, 0.39));
		float hollow = oval(p, vec2(-0.01, -0.08), vec2(0.48, 0.42));
		float curl = max(shoulder, -hollow);
		return curl < 0.0 ? vec3(255.0, 222.0, 105.0) : color;
	}
	float ribbon = tongue(p, vec2(-0.18, -0.35), 0.99, 0.19, 0.35 + 0.11 * roll, -0.15);
	ribbon = min(ribbon, oval(p, vec2(-0.17, -0.27), vec2(0.40, 0.25)));
	float lick = tongue(p, vec2(0.38, -0.25), 0.62, 0.11, 0.23, -0.10);
	if (min(ribbon, lick) < 0.0) {
		color = vec3(255.0, 208.0, 78.0);
	}
	float core = tongue(p, vec2(-0.19, -0.41), 0.67 - 0.22 * age, 0.105, 0.22, -0.08);
	if (core < 0.0) {
		color = vec3(255.0, 244.0, 177.0);
	}
	return color;
}

void fragment() {
	vec2 p = ((floor(UV * 42.0) + 0.5) / 42.0 - 0.5) * vec2(2.0, -2.0);
	int shape = int(round(flight.w * 4.0));
	vec3 color;
	vec3 radiance = vec3(0.0);
	if (shape == FLASH) {
		// The instantaneous flash gets one sharp drawing before the fire rolls in.
		float star = sqrt(abs(p.x)) + sqrt(abs(p.y));
		if (star > 1.02) {
			discard;
		}
		color = star < 0.84 ? vec3(255.0, 250.0, 207.0) : vec3(255.0, 194.0, 61.0);
		radiance = mix(vec3(9.0, 3.8, 0.9), vec3(21.0, 11.0, 3.7), 1.0 - step(0.84, star));
		radiance *= 1.0 - 0.72 * smoothstep(0.10, 0.28, flight.x);
	} else {
		float age = flight.x;
		float cel = floor(age * 14.0) / 14.0;
		float roll = sin(flight.y * 18.7 + cel * 3.4);
		if (shape == BASE || shape == DUST) {
			p.x *= outward < 0.0 ? -1.0 : 1.0;
			p.y *= 1.10;
		} else {
			p.x *= flight.y < 0.5 ? -1.0 : 1.0;
		}
		p.x += 0.08 * roll * p.y + 0.055 * sin(4.1 * p.y + flight.y * 9.0 + cel * 2.5);
		p.y += 0.04 * sin(p.x * 5.8 - cel * 1.7 + flight.y * 12.0);
		float smoke = smoothstep(0.40, 0.92, cel);
		float silhouette = mix(flame_contour(p, roll, shape), smoke_contour(p, roll), smoke);
		float erosion = flight.z;
		if (silhouette + 0.56 * erosion * erosion > 0.0) {
			discard;
		}
		// Growing notches remove connected pieces of the plume, in the same pixel grid.
		float notch = min(length((p - vec2(-0.38, -0.39)) / vec2(0.84, 0.59)),
			length((p - vec2(0.45, 0.13)) / vec2(0.51, 0.72)));
		if (notch < erosion * 1.18) {
			discard;
		}
		float soot_front = length((p - vec2(-0.22, -0.30)) / vec2(1.05, 0.86))
			+ 0.10 * sin(5.0 * p.x - roll);
		if (age < 0.92 && soot_front > smoke * 1.65 - 0.12) {
			color = fire_ink(p, roll, age, shape);
			// Only hot strokes feed the HDR glow. The darker inks still bound each cel.
			float heat = smoothstep(169.0, 237.0, color.g) * (1.0 - smoothstep(0.40, 0.92, age));
			radiance = vec3(8.5, 2.5, 0.34) * heat;
		} else {
			color = smoke_ink(p, roll, age, shape);
		}
	}
	ALBEDO = pow(color / 255.0, vec3(2.2)) + radiance;
}
