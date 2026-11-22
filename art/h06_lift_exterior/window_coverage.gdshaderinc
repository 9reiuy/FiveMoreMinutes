// Integral of a periodic window mask over the projected pixel footprint.
// A row narrower than a pixel keeps its average light as the camera moves.
float city_window_coverage(float coord, float centre, float half_width) {
	float width = 2.0 * half_width;
	float footprint = max(fwidth(coord), 0.001);
	float start = fract(coord - centre + half_width) - footprint * 0.5;
	float end = start + footprint;
	return clamp(((floor(end) - floor(start)) * width
			+ min(fract(end), width) - min(fract(start), width)) / footprint, 0.0, 1.0);
}
