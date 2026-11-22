extends RefCounted
## Hand offsets are authored in the unmirrored character's source pixels.
## A held value keeps that glove at its socket while the other finishes its gesture.

# Resting grips distinguish the six crew on the freight deck, even during a shared pause.
const WAIT_OFFSETS := [Vector4.ZERO, Vector4(1.4,-1,0,0), Vector4(0,0,1.6,-1.5),
		Vector4(-1.2,0.5,0.4,-0.8), Vector4(1.2,-0.8,-1.4,-0.6), Vector4(0,1.3,-0.8,1.0)]

static func pulse(t: float, start: float, lifted: float, release: float, end: float) -> float:
	return smoothstep(start, lifted, t) * (1.0 - smoothstep(release, end, t))

static func idle(age: float, style: int) -> Vector4:
	var left_time := fposmod(age + style * 0.71, 5.7 + 0.11 * style)
	var right_time := fposmod(age + style * 0.43, 6.9 - 0.13 * style)
	var left := pulse(left_time, 0.40, 0.76, 1.05, 1.46)
	var right := pulse(right_time, 2.45, 2.77, 3.04, 3.37)
	return Vector4(1.6 * left, -1.45 * left, -0.85 * right, 1.20 * right)

static func gait(t: float, running: bool, style: int) -> Vector4:
	# Front hand makes the longer stroke. The other hand releases late and stays closer to the coat.
	var near_t := fposmod(t + 0.04, 1.0)
	var far_t := fposmod(t + 0.035 * (style % 3), 1.0)
	if running:
		var thrust := pulse(near_t, 0.04, 0.29, 0.42, 0.76)
		var trail := pulse(far_t, 0.45, 0.67, 0.80, 0.99)
		return Vector4(1.1 - 3.9 * thrust, -0.5 - 1.25 * thrust, -0.50 + 2.4 * trail, -0.95 + 0.70 * trail)
	var sweep := pulse(near_t, 0.05, 0.37, 0.43, 0.83)
	var release := pulse(far_t, 0.47, 0.73, 0.77, 0.96)
	return Vector4(0.7 - 2.25 * sweep, -0.35 * sweep, -0.24 + 1.32 * release, 0.36 * release)

static func sit(t: float) -> Vector4:
	var brace := smoothstep(0.07, 0.45, t)
	var lap := smoothstep(0.43, 0.93, t)
	# Park the near glove above the thigh; leave the boot silhouette readable below it.
	return Vector4(3.85 * lap, -0.15 * lap, -0.55 * brace, 1.85 * brace - 0.40 * lap)

static func beckon(age: float, left: bool) -> Vector4:
	var t := fposmod(age, 1.28)
	var call_hand := pulse(t, 0.0, 0.20, 0.26, 0.46) + 0.65 * pulse(t, 0.49, 0.66, 0.72, 0.92)
	var x := (1.35 if left else -1.35) * call_hand
	var y := -0.55 - 2.0 * call_hand
	return Vector4(x,y,0,0) if left else Vector4(0,0,x,y)

static func stamp_recoil(age: float) -> float:
	return smoothstep(0.52,0.593,age) * (1.0-smoothstep(0.62,0.86,age))

static func stamping_hands(age: float, lift: float) -> Vector4:
	var recoil := stamp_recoil(age)
	return Vector4(1.8*lift-0.65*recoil,-2.4*lift+1.25*recoil,
			-0.7*lift, 0.75*recoil)

