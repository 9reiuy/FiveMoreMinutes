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
	RIG.sample(&"idle_fidget", left_time)
	var left := RIG.joint(&"hand_l")
	RIG.sample(&"idle_fidget", right_time)
	var right := RIG.joint(&"hand_r")
	return Vector4(left.x, left.y, right.x, right.y)


const RIG := preload("res://scripts/story/humanoid_spine.gd")
const WALK_HANDS := [&"walk", &"walk_hands_1", &"walk_hands_2"]
const RUN_HANDS := [&"run", &"run_hands_1", &"run_hands_2"]

static func gait(t: float, running: bool, style: int) -> Vector4:
	var clip: StringName = RUN_HANDS[posmod(style, 3)] if running else WALK_HANDS[posmod(style, 3)]
	RIG.sample(clip, fposmod(t, 1.0) * RIG.duration(clip))
	return RIG.hands()

static func sit(t: float) -> Vector4:
	RIG.sample(&"sit_down", clampf(t, 0.0, 1.0))
	return RIG.hands()

static func beckon(age: float, left: bool) -> Vector4:
	RIG.sample(&"signal_left" if left else &"signal", fposmod(age, 1.28))
	return RIG.hands()

static func stamp_recoil(age: float) -> float:
	return smoothstep(0.52,0.593,age) * (1.0-smoothstep(0.62,0.86,age))

static func stamping_hands(age: float, lift: float) -> Vector4:
	var recoil := stamp_recoil(age)
	return Vector4(1.8*lift-0.65*recoil,-2.4*lift+1.25*recoil,
			-0.7*lift, 0.75*recoil)

