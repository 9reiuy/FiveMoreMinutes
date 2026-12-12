extends RefCounted
## Stage gestures in the registered 48 px body cell. The prop is composited in this
## same cell so the displayed glove, the prop and a mirrored body share one origin.

const RIG := preload("res://scripts/story/humanoid_spine.gd")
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
	RIG.sample(&"jump", t)
	air = -RIG.joint(&"root").y
	posture = Vector3(RIG.joint(&"chest").y, -RIG.joint(&"foot_l").y, -RIG.joint(&"foot_r").y)
	hands = RIG.hands()

func _sample_wave(t: float) -> void:
	RIG.sample(&"wave_left" if off_side else &"wave", t)
	var gesture := RIG.joint(&"gesture")
	wave_weight = gesture.x
	if wave_weight > 0.67:
		palm_column = 4 if off_side else 5
		palm_frame = clampi(roundi(gesture.y), 0, 2)
	hands = RIG.hands()

func _sample_prop(clip: StringName, _clock: float, _style: int, delta: float) -> void:
	var equipped := clip in [&"gun_breathe", &"gun_ready_up"]
	draw_amount = move_toward(draw_amount,1.0 if equipped else 0.0,delta/.46)
	raised = move_toward(raised,1.0 if clip==&"gun_ready_up" else 0.0,delta/.60)
	if draw_amount<=0.0 and not equipped:
		clear()
		return
	var present := smoothstep(0.0,1.0,draw_amount)
	var high := smoothstep(0.0,1.0,raised)
	RIG.sample(&"gun_breathe", 0.0)
	var low := RIG.hands()
	var low_pitch := RIG.joint(&"weapon").z
	RIG.sample(&"gun_ready_up", 0.0)
	hands = low.lerp(RIG.hands(), high) * present
	barrel_angle = lerpf(low_pitch, RIG.joint(&"weapon").z, high)
	if off_side:
		hands = Vector4(-hands.z, hands.w, -hands.x, hands.y)

func bind_prop(material: ShaderMaterial, centres: Vector4, reflect_x := false) -> void:
	material.set_shader_parameter("stage_posture",posture)
	material.set_shader_parameter("wave_glove",Vector2(palm_column,palm_frame))
	material.set_shader_parameter("prop_reveal",smoothstep(0.0,1.0,draw_amount))
	if draw_amount<=0.0:
		return
	var grip := Vector2(centres.z,centres.w) if off_side else Vector2(centres.x,centres.y)
	var mirror := 1.0 if off_side else -1.0
	material.set_shader_parameter("prop_pivot",grip)
	var side := -1.0 if reflect_x else 1.0
	material.set_shader_parameter("prop_axes", Vector4(side*mirror*cos(barrel_angle), -sin(barrel_angle), side*mirror*sin(barrel_angle), cos(barrel_angle)))
