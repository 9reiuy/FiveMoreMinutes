uniform sampler2D tourist_lavender : source_color, filter_nearest, repeat_disable;
uniform sampler2D tourist_ribbons : source_color, filter_nearest, repeat_disable;

float tourist_lids(float clock) {
	// Open, half-shut, closed, half-shut.
	return step(4.54, clock) + step(4.60, clock) * (1.0 - step(4.66, clock));
}

vec4 tourist_part(bool lavender, ivec2 pixel, ivec2 source, ivec2 size) {
	if (any(lessThan(pixel, ivec2(0))) || any(greaterThanEqual(pixel, size))) {
		return vec4(0.0);
	}
	if (lavender) {
		return texelFetch(tourist_lavender, source + pixel, 0);
	}
	return texelFetch(tourist_ribbons, source + pixel, 0);
}

vec4 tourist_over(vec4 behind, vec4 front) {
	return front.a >= .53 ? front : behind;
}

vec4 tourist_sprite(ivec2 cell, vec4 frame) {
	bool lavender = frame.y < 3.5;
	bool back = frame.x > 2.5;
	// Each drawing keeps its authored height. The standard patron card has its foot at y=45.
	ivec2 pixel = cell - ivec2(8, lavender ? 10 : 9);
	if (pixel.y < 0 || pixel.y >= (lavender ? 35 : 36) || pixel.x < 0 || pixel.x >= 32) {
		return vec4(0.0);
	}

	float stride = frame.z < 0.0 ? 0.0 : sin(frame.z * .19634954);
	int swing = int(round(stride));
	int bob = abs(stride) > .72 ? 1 : 0;
	int hip = back ? 3 : 0;
	ivec2 torso_source = back ? ivec2(64, 0) : ivec2(32, int(frame.x) * 32);
	vec4 torso = tourist_part(lavender, pixel + ivec2(0, bob), torso_source, ivec2(32, 32));
	if (pixel.y < 21) {
		return torso;
	}

	int sole = lavender ? 26 : 27;
	ivec2 left_leg = ivec2(10 + hip + swing, sole - int(round(max(0.0, stride) * 2.0)));
	ivec2 right_leg = ivec2(15 + hip - swing, sole - int(round(max(0.0, -stride) * 2.0)));
	vec4 legs = tourist_over(
		tourist_part(lavender, pixel - left_leg, ivec2(108, 44), ivec2(4, 9)),
		tourist_part(lavender, pixel - right_leg, ivec2(113, 44), ivec2(4, 9)));
	vec4 body = tourist_over(legs, torso);

	ivec2 left_hand = ivec2(4 + hip, 23 - bob - swing);
	ivec2 right_hand = ivec2((lavender ? 19 : 18) + hip, 23 - bob + swing);
	vec4 hands = tourist_over(
		tourist_part(lavender, pixel - left_hand, ivec2(102, 79), ivec2(5, 4)),
		tourist_part(lavender, pixel - right_hand, ivec2(117, 79), ivec2(5, 4)));
	return back ? tourist_over(hands, body) : tourist_over(body, hands);
}
