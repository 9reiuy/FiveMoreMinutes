extends RefCounted
## Timings use native clip phase; offsets are measured in the costume's 48-pixel cell.

static func laugh_tremor(phase: float, style: int) -> float:
	var t := fposmod(phase + 0.037 * style, 1.0)
	var first := smoothstep(0.10, 0.17, t) * (1.0 - smoothstep(0.31, 0.38, t))
	var second := smoothstep(0.51, 0.60, t) * (1.0 - smoothstep(0.76, 0.90, t))
	return first*sin(TAU*(16.0*t+0.04*style)) + 0.82*second*sin(TAU*(13.0*t+0.27))

static func laughing_hands(age: float, shake: float) -> Vector4:
	var first := smoothstep(0.02, 0.27, age)
	var second := smoothstep(0.15, 0.48, age)
	return Vector4((4.1+0.46*shake)*first, (-4.9+0.28*shake)*first,
			(-3.15+0.22*shake)*second, (-2.2-0.35*shake)*second)

# Uneven, damped muscle twitches, separated by intervals in which the actor listens.
const FLINCHES := [Vector3(.27,.24,1.0),Vector3(.64,.17,.58),Vector3(.90,.22,.83),
		Vector3(1.51,.20,.96),Vector3(1.78,.13,.51),Vector3(2.37,.27,.86),Vector3(2.81,.15,.54)]

static func fearful_shake(age: float, style: int) -> float:
	var t := fposmod(age + 0.029*style,3.16)
	var value := 0.0
	for hit: Vector3 in FLINCHES:
		var u := (t-hit.x)/hit.y
		if u>0.0 and u<1.0:
			value += hit.z*sin(TAU*(1.6*u+0.32*u*u))*sin(PI*u)*exp(-1.15*u)
	return value*smoothstep(0.08,0.36,age)

static func fearful_hands(age: float, twitch: float) -> Vector4:
	var near := smoothstep(0.025,0.235,age)
	var other := smoothstep(0.15,0.42,age)
	return Vector4((5.7+1.45*twitch)*near,(1.50-0.95*twitch)*near,
			(-4.5-0.48*twitch)*other, (-0.12-0.65*twitch)*other)

static func shelter_hands(t: float, sockets: Vector4) -> Vector4:
	var lead := smoothstep(0.0,0.53,t)
	var other := smoothstep(0.18,0.83,t)
	var fold := smoothstep(0.0,1.0,t)
	# The left glove finds the near temple first. The right crosses above the far side.
	var target := sockets - Vector4(14.5,35.0,29.5,35.0) + Vector4(-1.6,4.2,-1.6,4.2)*fold
	return Vector4(target.x*lead,target.y*lead,target.z*other,target.w*other)
