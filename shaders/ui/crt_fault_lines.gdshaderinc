float crt_fault_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// The dropped row and its broken horizontal signal.
vec2 crt_line_dropout(vec2 cell, float tick, float threshold) {
	float line = floor(cell.y / 2.0);
	float tear = crt_fault_hash(vec2(line, tick));
	float packet = crt_fault_hash(vec2(floor((cell.x + tear * 80.0) / 118.0), line + tick * 17.0));
	float dropout = step(threshold, tear);
	return vec2(dropout, (packet - 0.44) * dropout);
}

float crt_roll_distance(float screen_y, float clock) {
	return abs(screen_y - fract(0.32 + clock * 0.72));
}

// The whole signal jumps, with harder integer-pixel slips in a few horizontal strips.
float crt_tracking_shift(float screen_y, float tick, float strength) {
	float strip = floor(screen_y * 46.0);
	float slip = crt_fault_hash(vec2(strip, tick));
	float jitter = (crt_fault_hash(vec2(tick, 31.0)) - 0.5) * 11.0;
	float tear = (crt_fault_hash(vec2(strip + 29.0, tick)) - 0.5) * 33.0;
	return round(strength * (jitter + step(0.60, slip) * tear)) / 640.0;
}
