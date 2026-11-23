extends RefCounted
## Shared by the action actor and seated story characters using the normal damage rig.
const ATLAS := preload("res://art/characters/workers/seated.png")
const DATA := preload("res://scripts/story/worker_seat_registration.gd")
const CONTACT := Vector2(25,39)
const REQUESTS := [&"sit_down", &"sit", &"bench_doze"]
const NODS := [Vector2(0,0),Vector2(.42,.10),Vector2(1.10,.51),Vector2(1.29,.48),
	Vector2(1.57,.18),Vector2(1.89,.24),Vector2(2.70,.89),Vector2(2.98,1),
	Vector2(3.31,1),Vector2(3.61,.09),Vector2(3.84,0),Vector2(4.12,0)]
const PERIOD := 4.12
var clip: StringName = &""
var target: StringName = &"stand"
var amount := 0.0
var fatigue := 0.0
var nap_time := 0.0
var waking := false

static func frame_origin(data: Script, row: int, eye: int, tick: int) -> Vector2:
	var id: int = data.FRAMES[row*4+eye][tick]
	return Vector2(id%data.COLUMNS, floori(float(id)/data.COLUMNS)) * 48.0

func tick(data: Script) -> int:
	return roundi(amount*data.SIT_END) + roundi(fatigue*data.DOZE_END)

func clear() -> void:
	clip = &""
	target = &"stand"
	amount = 0.0
	fatigue = 0.0
	nap_time = 0.0
	waking = false

func _settle() -> void:
	clip = &"bench_doze" if target == &"bench_doze" else &"sit"
	nap_time = 0.0
	fatigue = 0.0
	waking = false

func request(next: StringName) -> void:
	if clip.is_empty():
		amount = 1.0 if next in [&"sit",&"stand_up"] else 0.0
	target = &"stand" if next == &"stand_up" else next
	if clip == &"bench_doze":
		if next == &"bench_doze":
			if waking:
				var a := 1.57 if fatigue>=.18 else 0.0
				var b := 2.98 if fatigue>=.18 else 1.10
				for i in 16:
					var mid := (a+b)*.5
					if _depth(mid)<fatigue: a=mid
					else: b=mid
				nap_time = (a+b)*.5
			waking = false
		else:
			waking = true
		return
	if target not in REQUESTS:
		clip = &"stand_up"
	elif amount < 1.0:
		clip = &"sit_down"
	elif clip != &"sit" or next == &"bench_doze":
		_settle()

static func _depth(time: float) -> float:
	for i in range(1,NODS.size()):
		var a: Vector2=NODS[i-1]
		var b: Vector2=NODS[i]
		if time<=b.x: return lerpf(a.y,b.y,smoothstep(a.x,b.x,time))
	return 0.0

## Return the time left to pass to a queued standing action at the end of a rise.
func advance(delta: float) -> float:
	var left := maxf(0.0,delta)
	while left>.000001 and not clip.is_empty():
		match clip:
			&"sit_down":
				var used := minf(1.0-amount,left)
				amount += used
				left -= used
				if amount>=.999999:
					amount=1.0
					_settle()
			&"stand_up":
				var used := minf(amount,left)
				amount -= used
				left -= used
				if amount<=.000001:
					amount=0.0
					clip=&""
			&"bench_doze":
				if waking:
					var used := minf(fatigue/1.90,left)
					fatigue=maxf(0.0,fatigue-1.90*used)
					left-=used
					if fatigue<=.000001:
						_settle()
						if target not in REQUESTS: clip=&"stand_up"
				else:
					nap_time=fposmod(nap_time+left,PERIOD)
					fatigue=_depth(nap_time)
					left=0.0
			&"sit":
				left=0.0
	return left
