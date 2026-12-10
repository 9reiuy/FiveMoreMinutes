extends RefCounted
## Stage gestures in the registered 48 px body cell. The prop is composited in this
## same cell so the displayed glove, the prop and a mirrored body share one origin.

const TAKEOFF := 0.285
const TOUCHDOWN := 0.875
const JUMP_HEIGHT := 17.0
const BREATH := preload("res://scripts/story/humanoid_breath.gd")
const BREATH_PERIOD := BREATH.PERIOD
const READY_BARREL_DEGREES := 76.0

var active := false
var air := 0.0
var hands := Vector4.ZERO
# Rigid upper-body shift, left and right boot lift. All values are source pixels.
var posture := Vector3.ZERO
var draw_amount := 0.0
var raised := 0.0
var barrel_angle := 0.0
var palm_column := -1
var palm_frame := 0
var off_side := false
var wave_weight := 0.0

static func uses(clip: StringName) -> bool:
	return clip in [&"jump", &"wave", &"gun_breathe", &"gun_ready_up"]

static func _pulse(t: float, start: float, crest: float, release: float, end: float) -> float:
	return smoothstep(start,crest,t) * (1.0-smoothstep(release,end,t))

func clear() -> void:
	active = false
	palm_column = -1
	hands = Vector4.ZERO
	posture = Vector3.ZERO
	air = 0.0
	draw_amount = 0.0
	raised = 0.0
	wave_weight = 0.0

func sample(clip: StringName, age: float, clock: float, style: int, left_handed: bool, delta: float) -> void:
	active = true
	palm_column = -1
	air = 0.0
	posture = Vector3.ZERO
	hands = Vector4.ZERO
	wave_weight = 0.0
	off_side = left_handed
	if clip in [&"gun_breathe", &"gun_ready_up"] or (draw_amount > 0.0 and clip in [&"stand", &"idle"]):
		_sample_prop(clip,clock,style,delta)
		return
	draw_amount = 0.0
	raised = 0.0
	match clip:
		&"jump": _sample_jump(age)
		&"wave": _sample_wave(age)
		_: clear()

func sample_jump_wave(jump_time: float, wave_time: float) -> void:
	_sample_jump(jump_time)
	off_side = false
	_sample_wave(wave_time)

func _sample_jump(t: float) -> void:
	var preparation := _pulse(t,0.0,.18,.21,TAKEOFF)
	var impact := _pulse(t,TOUCHDOWN,.946,.973,1.19)
	var phase := clampf((t-TAKEOFF)/(TOUCHDOWN-TAKEOFF),0.0,1.0)
	air = JUMP_HEIGHT*4.0*phase*(1.0-phase)
	var trail_foot := _pulse(t,.35,.47,.58,.73)
	var lead_foot := _pulse(t,.40,.53,.62,.78)
	posture = Vector3(3.6*preparation+3.15*impact,1.25*lead_foot,2.9*trail_foot)
	var lead := _pulse(t,.19,.39,.52,.84)
	var trail := _pulse(t,.23,.48,.61,.91)
	hands = Vector4(1.1*preparation-4.3*lead, 2.1*preparation-8.3*lead+2.1*impact,
			1.6*preparation+3.2*trail, 1.0*preparation-5.9*trail+1.45*impact)

func _sample_wave(t: float) -> void:
	var lifted := _pulse(t,.025,.42,1.53,1.96)
	wave_weight = lifted
	var sweep := _pulse(t,.40,.58,.65,.82) + .88*_pulse(t,.83,1.0,1.055,1.22)
	sweep += .56*_pulse(t,1.23,1.38,1.42,1.55)
	var out := (6.6+3.9*sweep)*lifted
	if lifted>.67:
		palm_column = 4 if off_side else 5
		palm_frame = clampi(roundi(2.0*sweep),0,2)
	var up := (-14.8-2.2*sweep)*lifted
	if off_side:
		hands = Vector4(-out,up,0,0)
	else:
		hands = Vector4(0,0,out,up)

func _sample_prop(clip: StringName, clock: float, style: int, delta: float) -> void:
	var equipped := clip in [&"gun_breathe", &"gun_ready_up"]
	draw_amount = move_toward(draw_amount,1.0 if equipped else 0.0,delta/.46)
	raised = move_toward(raised,1.0 if clip==&"gun_ready_up" else 0.0,delta/.60)
	if draw_amount<=0.0 and not equipped:
		clear()
		return
	var present := smoothstep(0.0,1.0,draw_amount)
	var high := smoothstep(0.0,1.0,raised)
	# The breathing clock survives changes between the two armed loops.
	var breath := BREATH.sample(clock + 0.19 * style)
	posture.x = -1.85*breath*present
	var grip := Vector2(lerpf(2.9,-5.4,high),lerpf(-.5,-2.6,high)-1.75*breath)
	var free := Vector2(lerpf(-1.3,-3.3,high),lerpf(-.1,-2.1,high)-.55*breath)
	if off_side:
		hands = Vector4(-free.x,free.y,-grip.x,grip.y)*present
	else:
		hands = Vector4(grip.x,grip.y,free.x,free.y)*present
	barrel_angle = deg_to_rad(lerpf(-24.0+4.0*breath,READY_BARREL_DEGREES+1.2*breath,high))

func bind_prop(material: ShaderMaterial, centres: Vector4) -> void:
	material.set_shader_parameter("stage_posture",posture)
	material.set_shader_parameter("wave_glove",Vector2(palm_column,palm_frame))
	material.set_shader_parameter("prop_reveal",smoothstep(0.0,1.0,draw_amount))
	if draw_amount<=0.0:
		return
	var grip := Vector2(centres.z,centres.w) if off_side else Vector2(centres.x,centres.y)
	var mirror := 1.0 if off_side else -1.0
	material.set_shader_parameter("prop_pivot",grip)
	material.set_shader_parameter("prop_axes",Vector4(mirror*cos(barrel_angle),-sin(barrel_angle),mirror*sin(barrel_angle),cos(barrel_angle)))
