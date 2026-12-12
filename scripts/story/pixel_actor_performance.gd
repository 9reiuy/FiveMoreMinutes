class_name PixelActorPerformance
extends Node3D
## Foot-anchored, camera-facing civilian. Each instance owns its motion and material.
## play() selects a registered pose. fall_to() plays the contact and rest poses as a side fall.
enum Costume { ENGINEER, SCIENTIST_A, SCIENTIST_B }
enum Style { STEADY, BRISK, GUIDE, LEFT_HANDED, ALERT, MEASURED }
enum Pose { WAIT, SIGNAL, RIDE, RELIEF, FLINCH, CONTACT, REST, REAR, STAND, IDLE, WALK, RUN, SIT_DOWN, SIT, STAND_UP, STOMP, SHIVER, COVER_HEAD, COVER_HOLD, UNCOVER, MOCK, JUMP, WAVE, GUN_BREATHE, GUN_READY_UP }
enum Eyes { AUTO = -1, OPEN, HALF, CLOSED }
const SEATING := preload("res://scripts/story/pixel_actor_seating.gd")
const BREATH := preload("res://scripts/story/humanoid_breath.gd")

const ACTIONS := preload("res://resources/animation/pixel_actor_actions.tres")
const OUTLINE := preload("res://scripts/story/worker_contours.gd")
const SHADER := preload("res://shaders/dream3d/worker_performance.gdshader")
const STAGE_MOTION := preload("res://scripts/story/pixel_actor_stage_motion.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const SPINE_VIEW := preload("res://scripts/story/humanoid_spine_viewport.gd")
const DIRECTION := preload("res://scripts/story/humanoid_spine_facing.gd")
const COSTUME_SKINS := [&"engineer", &"scientist", &"scientist2"]
@export var spine_skin: StringName
var spine_view: SPINE_VIEW
const WAVE_PALM := preload("res://art/characters/workers/wave_palm_mask.png")
const STAGE_PROP := preload("res://art/Dream/weapons/Guns/M92.png")
const HANDS := preload("res://scripts/story/pixel_actor_hands.gd")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const EMOTION := preload("res://scripts/story/pixel_actor_emotions.gd")
const EMOTION_ATLAS := preload("res://art/characters/workers/emotions.png")
const EMOTION_OUTLINE := preload("res://scripts/story/pixel_emotion_contours.gd")
const COVER_POSES := [Pose.COVER_HEAD, Pose.COVER_HOLD, Pose.UNCOVER]
const STEPS := preload("res://art/characters/workers/steps.png")
const LOOK := preload("res://scripts/story/pixel_actor_appearance.gd")
const PROJECTION := preload("res://scripts/dream/character_visual_projection.gd")
const PIXEL_SHADOW := preload("res://scripts/dream/staged_sprite_shadow.gd")

const PHASE := [0.82, 3.30, 1.70, 5.27, 4.22, 0.0]
const FLOOR_CLEARANCE := 0.012
const CELL_CENTRE := Vector2(24, 24)

@export var skin := Costume.ENGINEER
## Supply another registered pixel character here to use the same actions and timings.
@export var custom_appearance: LOOK
@export var style := Style.STEADY
@export var face_right := false
@export var face_away := false
## Camera-space view for skins with authored directions. Auto follows the actor.
@export_enum("自动:-1", "右:0", "右前:1", "正面:2", "左前:3", "左:4", "左后:5", "背面:6", "右后:7") var sprite_facing := -1
## Set a world heading to move the feet with the planted step. Zero plays in place.
@export var travel_direction := Vector3.ZERO
@export var eyes := Eyes.AUTO
## A level director can call advance() and align_to_camera() on its own clock.
@export var externally_driven := false
@export_range(-180.0, 180.0, 1.0, "radians_as_degrees") var fall_angle := PI / 2.0

# The two discrete property tracks in each registered action set these together.
var pose_index := Pose.WAIT
var registered_hands := PackedVector4Array()
var cycle_phase := 0.0
var _stride_origin := Vector3.ZERO
var _stride_lateral := 0.0
var seat_amount := 0.0
var emotion_amount := 0.0
var _emotion_shapes: Script
var _emotion_frame := -1
var _emotion_row := -1
var _emotion_frames := 0
var _emotion_groups := 0
var _fear_fold := 0.0
var _leaving_shiver := false
var _after_cover: StringName = &"stand"
@onready var card: Sprite3D = $Body
@onready var animation: AnimationPlayer = $AnimationPlayer
var material := ShaderMaterial.new()
var stage_motion := STAGE_MOTION.new()
var action: StringName = &"idle"
var glove_centres := Vector4.ZERO
var eye_cell := -1
var living_lean := 0.0
var body_roll := 0.0
var card_roll := 0.0
var support_depth := 21.0
var air_pixels := 0.0
var seat_back := 0.0
var fall_fraction := 0.0
var fall_lift := 0.0
var landed := false
var settled := false

var _base_gloves := Vector4.ZERO
var _from_gloves := Vector4.ZERO
var _blend_age := 0.0
var _blend_duration := 0.34
var _sampled_pose := -1
var _sampled_skin := -1
var _sampled_style := -1
var _mirrored := false
var _directional_skin := false
var _hair_previous_position := Vector3.INF
var _turn_blink := 0.0
var _clock := 0.0
var _breath_weight := 0.0
var _falling := false
var _fall_age := 0.0
var _fall_duration := 0.36
var _from_ground := Vector3.ZERO
var _to_ground := Vector3.ZERO
var _last_ground := Vector3.INF
var _last_normal := Vector3.INF
var _outlines: Script = OUTLINE
var _atlas_row := 0
var _custom: LOOK
var _socket_offset := Vector4.ZERO
var _step_frame := -1
var _step_row := -1
var _gait_frames := 32
var _seat_frames := 15
var _stomp_frames := 0
var _stomp_row_offset := 0
var _action_time := 0.0
var seating := SEATING.new()
var _seat_data: Script
var _seated_origin := Vector2(-1,0)
var pixel_shadow_enabled := true
var shadow_card: Sprite3D

func _ready() -> void:
	material.shader = SHADER
	material.set_shader_parameter("stage_prop", STAGE_PROP)
	material.set_shader_parameter("wave_palm", WAVE_PALM)
	material.set_shader_parameter("capture_texture", card.texture)
	material.set_shader_parameter("step_texture", STEPS)
	card.material_override = material
	if pixel_shadow_enabled:
		shadow_card = PIXEL_SHADOW.attach(card)
		# Both cards sample exactly the same animated body, hands, and props.
		shadow_card.material_override = material
		shadow_card.set_instance_shader_parameter(&"staged_pose_shadow_pass", true)
	set_process(not externally_driven)
	var initial_action := action
	_select_clip(&"wait")
	_base_gloves = registered_hands[style]
	glove_centres = _base_gloves
	play(initial_action)
	if not externally_driven:
		advance(0.0)
		align_to_camera(get_viewport().get_camera_3d())

func _process(delta: float) -> void:
	advance(delta)
	align_to_camera(get_viewport().get_camera_3d())

## Accepts the names in pixel_actor_actions.tres. Repeating a name continues its gesture.
func play(clip: StringName) -> bool:
	if not ACTIONS.has_animation(clip):
		if not RIG.has_animation(clip):
			return false
		if not is_instance_valid(animation):
			action = clip
			return true
		if action != clip:
			seating.clear()
			_select_clip(&"stand")
			action = clip
			_sample(0.0)
		return true
	if not is_instance_valid(animation):
		action = clip
		return true
	if clip not in [&"RESET",&"contact",&"rest"]:
		var requesting_seat := clip in SEATING.REQUESTS or (clip==&"stand_up" and action!=&"stand")
		if not seating.clip.is_empty() or requesting_seat:
			var supported := _uses_spine() or not custom_appearance or not custom_appearance.is_registered() or custom_appearance.has_seating()
			if supported:
				if _falling: reset_pose()
				seating.request(clip)
				_sample_seating(0.0)
				return true
			if not seating.clip.is_empty(): _resume_legacy_seat()
			if clip==&"bench_doze": return false
	if clip in [&"stand", &"idle"] and pose_index in COVER_POSES:
		_after_cover = clip
		if action != &"uncover": play(&"uncover")
		return true
	if (clip == &"cover_head" and action == &"cover_hold") or (clip == &"uncover" and pose_index not in COVER_POSES):
		return true
	if clip == &"RESET":
		reset_pose()
	elif clip == &"contact":
		if not _falling:
			fall_to(global_position, fall_angle)
	elif clip == &"rest":
		if not settled:
			if not _falling:
				fall_to(global_position, fall_angle)
			_fall_age = _fall_duration
			_advance_fall(0.0)
			# Direct placement is also used for an already-settled body.
			_blend_age = _blend_duration
			_sample(0.0)
			settled = true
	else:
		if _falling:
			reset_pose()
		if (clip == &"sit_down" and action == &"sit") or (clip == &"stand_up" and action == &"stand"):
			return true
		if action != clip:
			var previous := action
			var previous_seat := seat_amount
			var previous_phase := cycle_phase
			var previous_cover := emotion_amount
			_select_clip(clip)
			if clip == &"cover_head":
				_after_cover = &"stand"
				if previous == &"uncover":
					animation.seek(previous_cover * animation.current_animation_length, true)
			elif clip == &"uncover":
				animation.seek((1.0 - previous_cover) * animation.current_animation_length, true)
			if (clip == &"walk" or clip == &"run") and (previous == &"walk" or previous == &"run"):
				animation.seek(previous_phase * animation.current_animation_length, true)
			elif (clip == &"walk" or clip == &"run") and style != Style.STEADY:
				var entry: float = [0.0, 0.63, 0.28, 0.82, 0.43, 0.14][style]
				animation.seek(entry * animation.current_animation_length, true)
			elif clip == &"sit_down" and previous == &"stand_up":
				animation.seek(previous_seat * animation.current_animation_length, true)
			elif clip == &"stand_up" and previous == &"sit_down":
				animation.seek((1.0 - previous_seat) * animation.current_animation_length, true)
	return true

func _sample_seating(delta: float) -> void:
	if action!=seating.clip or animation.assigned_animation!=seating.clip:
		_select_clip(seating.clip)
		animation.pause()
	var time := seating.amount
	if seating.clip==&"stand_up": time=1.0-time
	elif seating.clip==&"bench_doze": time=seating.nap_time
	animation.seek(time,true)
	seat_amount = seating.amount
	_sample(delta)

func _clear_seated_frame() -> void:
	if _seated_origin.x>=0.0:
		_seated_origin=Vector2(-1,0)
		material.set_shader_parameter("seat_origin",_seated_origin)

func _resume_legacy_seat() -> void:
	var clip := &"sit" if seating.clip==&"bench_doze" else seating.clip
	var progress := seating.amount
	seating.clear()
	_clear_seated_frame()
	_select_clip(clip)
	if clip==&"sit_down" or clip==&"stand_up":
		var time := progress if clip==&"sit_down" else 1.0-progress
		animation.seek(time*animation.current_animation_length,true)

func _select_clip(clip: StringName) -> void:
	_leaving_shiver = action == &"shiver" and clip in [&"idle",&"stand"]
	action = clip
	_action_time = 0.0
	emotion_amount = 0.0
	seat_amount = 0.0
	cycle_phase = 0.0
	if clip in [&"walk", &"run"]:
		_stride_origin = global_position
	animation.play(clip)
	animation.advance(0.0)

## Restart at the current foot position. A retry may place the node at a new mark.
func reset_pose() -> void:
	_hair_previous_position = Vector3.INF
	if spine_view:
		spine_view.rig.reset_hair()
	seating.clear()
	_clear_seated_frame()
	if stage_motion.active:
		stage_motion.clear()
		stage_motion.bind_prop(material, glove_centres)
	_falling = false
	landed = false
	settled = false
	_fall_age = 0.0
	fall_fraction = 0.0
	fall_lift = 0.0
	body_roll = 0.0
	card_roll = 0.0
	living_lean = 0.0
	_turn_blink = 0.0
	_clock = 0.0
	_breath_weight = 0.0
	_fear_fold = 0.0
	_sampled_pose = -1
	eye_cell = -1
	_select_clip(&"wait")
	_base_gloves = registered_hands[style]
	glove_centres = _base_gloves

## The target is a world-space foot position. Roll is measured in screen radians.
func fall_to(target: Vector3, roll: float) -> void:
	if _falling:
		return
	seating.clear()
	_clear_seated_frame()
	_falling = true
	_from_ground = global_position
	_to_ground = target
	fall_angle = roll
	_fall_age = 0.0
	_fall_duration = 0.32 + 0.026 * float(style % 4)
	_select_clip(&"contact")

# Patrols and directed passengers use short steps. An actor riding a
# player-controlled parent still inherits its original movement speed.
func _uses_planted_walk() -> bool:
	return externally_driven or not travel_direction.is_zero_approx()

func advance(delta: float, remaining_travel := INF) -> void:
	if settled:
		if _custom != custom_appearance or _sampled_skin != skin or _mirrored != face_right or (spine_view and spine_view.rig.hair_moving()):
			_sample(delta)
		return
	if not seating.clip.is_empty():
		var remainder := seating.advance(delta)
		_clock += delta-remainder
		if not seating.clip.is_empty():
			_sample_seating(delta)
			return
		var next := seating.target
		_clear_seated_frame()
		_select_clip(next)
		delta = remainder
	_clock += delta
	_action_time += delta
	if _falling:
		_advance_fall(delta)
	else:
		if pose_index in [Pose.WALK, Pose.RUN, Pose.SIT_DOWN, Pose.STAND_UP, Pose.STOMP, Pose.SHIVER, Pose.MOCK, Pose.COVER_HEAD, Pose.COVER_HOLD, Pose.UNCOVER,
				Pose.JUMP, Pose.WAVE, Pose.GUN_BREATHE, Pose.GUN_READY_UP]:
			if not travel_direction.is_zero_approx() and pose_index in [Pose.WALK, Pose.RUN]:
				# Horizontal distance is the length of the planted-foot sweep divided by stance duty.
				var sweep := 11.6 if pose_index == Pose.RUN else 8.8
				var stance := 0.30 if pose_index == Pose.RUN else 0.60
				var distance := sweep * card.pixel_size * delta / (stance * animation.current_animation_length)
				global_position += travel_direction.normalized() * minf(distance, remaining_travel)
			if pose_index in [Pose.WALK, Pose.RUN]:
				# Patrols and tween-driven passengers have different controllers.
				# Consume actual travel without changing the duration of either route.
				var movement := global_position - _stride_origin
				_stride_origin = global_position
				movement.y = 0.0
				if not movement.is_zero_approx():
					_stride_lateral = GAIT.horizontal_travel(self, movement)
				var travelled := movement.length() / card.pixel_size
				var stride := GAIT.route_distance(pose_index == Pose.RUN, _uses_planted_walk())
				animation.advance(travelled / stride * animation.current_animation_length)
			else:
				animation.advance(delta)
			if not animation.is_playing():
				if pose_index == Pose.SIT_DOWN: _select_clip(&"sit")
				elif pose_index in [Pose.STAND_UP, Pose.STOMP, Pose.JUMP, Pose.WAVE]: _select_clip(&"stand")
				elif pose_index==Pose.COVER_HEAD: _select_clip(&"cover_hold")
				elif pose_index==Pose.UNCOVER: _select_clip(_after_cover)
		_sample(delta)

func _advance_fall(delta: float) -> void:
	_fall_age += delta
	var t := clampf(_fall_age / _fall_duration, 0.0, 1.0)
	fall_fraction = smoothstep(0.0, 1.0, t)
	body_roll = fall_angle * (smoothstep(0.0, 0.82, t) + 0.055 * sin(PI * clampf((t - 0.65) / 0.35, 0.0, 1.0)))
	global_position = _from_ground.lerp(_to_ground, fall_fraction)
	fall_lift = 0.085 * sin(PI * t)
	var next: StringName = &"contact" if t < 0.48 else &"rest"
	if action != next:
		_select_clip(next)
	_sample(delta)
	landed = t >= 1.0
	settled = landed and (_uses_spine() or _blend_age >= _blend_duration)

func _set_breath(hip: Vector2, strength: float) -> void:
	if _breath_weight <= 0.0:
		material.set_shader_parameter(&"breath_pose", Vector4.ZERO)
		return
	var lift := BREATH.pose(_clock + PHASE[style], BREATH.PERIOD + .047 * style) * _breath_weight * strength
	material.set_shader_parameter(&"breath_pose", Vector4(lift.x, lift.y, lift.z, hip.y))
	material.set_shader_parameter(&"breath_axis", Vector2(hip.x, 1.0))

func _sample(delta: float) -> void:
	if _uses_spine():
		_sample_spine(delta)
		return
	_directional_skin = false
	if spine_view != null and card.texture == spine_view.get_texture():
		card.region_enabled = true
		material.set_shader_parameter("use_spine_pose",false)
		material.set_shader_parameter(&"breath_pose", Vector4.ZERO)
		material.set_shader_parameter("seat_origin",Vector2(-1,0))
		_custom = null
		if shadow_card:
			shadow_card.region_enabled = true
	if _sampled_skin != skin or _custom != custom_appearance:
		var look := custom_appearance
		if look and not look.is_registered():
			push_warning("Incomplete pixel character appearance; using the selected built-in costume.")
			look = null
		_atlas_row = look.atlas_row if look else int(skin)
		_outlines = look.contours if look else OUTLINE
		var layout := _outlines.get_script_constant_map()
		_gait_frames = int(layout.get("GAIT_FRAMES", 16))
		_seat_frames = int(layout.get("SEATED_FRAMES", 7))
		_stomp_frames = int(layout.get("STOMP_FRAMES", 0))
		_stomp_row_offset = int(layout.get("STOMP_ROW_OFFSET", 0))
		var eh: Script = look.emotion_contours if look else EMOTION_OUTLINE
		var et: Texture2D = look.emotion_atlas if look else EMOTION_ATLAS
		var atlas_layout := eh.get_script_constant_map() if eh else {}
		_emotion_frames = int(atlas_layout.get("FRAMES", 0))
		_emotion_groups = int(atlas_layout.get("GROUPS",3))
		_emotion_shapes = null
		if et and _emotion_frames>1 and _emotion_groups==2:
			var rows: Array = atlas_layout.get("CONTACTS",[])
			var sockets: Array = atlas_layout.get("SHELTER_GRIPS",[])
			var count := _emotion_groups*_emotion_frames
			if (sockets.size()>_atlas_row and rows.size()>2*_atlas_row+1
					and rows[2*_atlas_row].size()>=count and rows[2*_atlas_row+1].size()>=count
					and et.get_width()>=48*count and et.get_height()>=192*(_atlas_row+1)):
				_emotion_shapes = eh
		material.set_shader_parameter("emotion_texture", et if _emotion_shapes else EMOTION_ATLAS)
		_emotion_row = -1
		card.texture = look.body_atlas if look else preload("res://art/characters/workers/performance.png")
		if shadow_card != null:
			shadow_card.texture = card.texture
		material.set_shader_parameter("capture_texture", card.texture)
		material.set_shader_parameter("step_texture", look.step_atlas if look else STEPS)
		_socket_offset = Vector4(look.left_glove_offset.x, look.left_glove_offset.y, look.right_glove_offset.x, look.right_glove_offset.y) if look else Vector4.ZERO
		_custom = custom_appearance
		_seat_data = (look.seat_registration if look.has_seating() else null) if look else SEATING.DATA
		material.set_shader_parameter("seat_texture",look.seated_atlas if look and _seat_data else SEATING.ATLAS)
		if not _seat_data and not seating.clip.is_empty(): _resume_legacy_seat()
		eye_cell = -1
		_step_row = -1
	var first := _sampled_pose < 0
	var resting := action in [&"stand", &"idle", &"wait", &"rear", &"sit", &"bench_doze", &"gun_breathe", &"gun_ready_up", &"drive", &"ride", &"phone_hold"]
	var breath_target := 1.0 if resting and not _falling else 0.0
	_breath_weight = breath_target if first or _falling else move_toward(_breath_weight, breath_target, delta * 6.0)
	var seated := not seating.clip.is_empty() and _seat_data != null
	_set_breath(SEATING.CONTACT if seated else Vector2(24, 38), .82 if seated else 1.08)
	var turned := face_right != _mirrored
	if turned and not first:
		_turn_blink = 0.094
	_turn_blink = maxf(0.0, _turn_blink - delta)
	_mirrored = face_right
	if _sampled_pose != pose_index or _sampled_style != style:
		_from_gloves = _base_gloves
		if pose_index == Pose.SIGNAL:
			_from_gloves = glove_centres + _socket_offset if first else glove_centres
		_blend_duration = 0.34
		if pose_index == Pose.FLINCH:
			_blend_duration = 0.12
		elif pose_index == Pose.CONTACT:
			_blend_duration = 0.18
		_blend_age = _blend_duration if first else 0.0
		_sampled_pose = pose_index
		_sampled_style = style
	_blend_age = minf(_blend_age + delta, _blend_duration)
	var blend := smoothstep(0.0, _blend_duration, _blend_age)
	var glove_target := registered_hands[style] + _socket_offset
	if pose_index == Pose.SIGNAL:
		if style == Style.LEFT_HANDED:
			glove_target.z = _from_gloves.z
			glove_target.w = _from_gloves.w
		else:
			glove_target.x = _from_gloves.x
			glove_target.y = _from_gloves.y
	_base_gloves = _from_gloves.lerp(glove_target, blend)
	var cel := _eye_frame()
	if cel != eye_cell or turned or skin != _sampled_skin:
		eye_cell = cel
		_sampled_skin = skin
		material.set_shader_parameter("pose_cell", Vector3(cel * 48, _atlas_row * 48, -1 if face_right else 1))
	if not seating.clip.is_empty() and _seat_data:
		var tick := seating.tick(_seat_data)
		var origin := SEATING.frame_origin(_seat_data,_atlas_row,cel,tick)
		if origin!=_seated_origin:
			_seated_origin=origin
			material.set_shader_parameter("seat_origin",origin)
		glove_centres = _seat_data.GRIPS[tick] + _socket_offset
		material.set_shader_parameter("glove_centres",glove_centres)
		if stage_motion.active:
			stage_motion.clear()
			stage_motion.bind_prop(material,glove_centres)
		material.set_shader_parameter("stage_posture", Vector3.ZERO)
		living_lean=0.0
		card_roll=0.0
		air_pixels=0.0
		seat_back=0.0
		support_depth=21.0
		return
	_clear_seated_frame()
	var step := -1
	var seat := smoothstep(0.0, 1.0, seat_amount)
	if pose_index == Pose.WALK or pose_index == Pose.RUN:
		step = GAIT.frame(GAIT.stride_phase(cycle_phase, pose_index == Pose.RUN), pose_index == Pose.RUN, _gait_frames)
	elif pose_index in [Pose.SIT_DOWN, Pose.SIT, Pose.STAND_UP]:
		step = 2 * _gait_frames + roundi(seat * (_seat_frames - 1))
	elif pose_index == Pose.STOMP and _stomp_frames > 0:
		step = 2*_gait_frames + _seat_frames + roundi(cycle_phase*(_stomp_frames-1))
	var pose_group := -1
	var fraction := clampf(emotion_amount, 0.0, 1.0)
	if pose_index == Pose.SHIVER:
		_fear_fold = smoothstep(0.025,0.26,_action_time)
	elif pose_index in [Pose.STAND, Pose.IDLE]:
		_fear_fold = move_toward(_fear_fold,0.0,delta/0.20)
	else:
		_fear_fold = 0.0
	if pose_index == Pose.SHIVER or _fear_fold>0.0:
		pose_group = 1
		fraction = _fear_fold
	elif pose_index in COVER_POSES:
		pose_group = 0
		fraction = smoothstep(0.0,1.0,fraction)
	var eframe := -1
	if pose_group >= 0 and _emotion_shapes:
		eframe = pose_group*_emotion_frames + roundi(fraction*(_emotion_frames-1))
	var erow := 4*_atlas_row+cel
	if eframe != _emotion_frame or erow != _emotion_row:
		_emotion_frame = eframe
		_emotion_row = erow
		material.set_shader_parameter("emotion_origin", Vector2(48*eframe,48*erow))
	var step_row := 2 * _atlas_row + int(cel == 3)
	if step != _step_frame or step_row != _step_row:
		_step_frame = step
		_step_row = step_row
		var origin := Vector2(step * 48, step_row * 17)
		if pose_index == Pose.STOMP and step >= 0:
			origin = Vector2(48*(step-2*_gait_frames-_seat_frames),17*(step_row+_stomp_row_offset))
		material.set_shader_parameter("step_origin",origin)

	var alive := 1.0 - smoothstep(0.0, _fall_duration, _fall_age) if _falling else 1.0

	var tilt := 0.0
	var facing := 1.0 if face_right else -1.0
	var hand_offset := Vector4.ZERO
	air_pixels = 0.0
	seat_back = 0.0
	match pose_index:
		Pose.STAND:
			tilt = 0.0
		Pose.IDLE:
			hand_offset = HANDS.idle(_clock, style)
		Pose.WAIT, Pose.REAR:
			hand_offset = HANDS.idle(_clock, style) + HANDS.WAIT_OFFSETS[style]
		Pose.WALK, Pose.RUN:
			var running := pose_index == Pose.RUN
			var phase := GAIT.stride_phase(cycle_phase, running)
			air_pixels = GAIT.stride_lift(cycle_phase, running)
			tilt = facing * GAIT.lean(phase, running)
			hand_offset = GAIT.stride_hands(cycle_phase, running, HANDS.gait(phase, running, style))
		Pose.SIT_DOWN, Pose.SIT, Pose.STAND_UP:
			hand_offset = HANDS.sit(seat)
			tilt = facing * (0.088 * sin(PI * seat) - 0.030 * seat)
			seat_back = -facing * 1.90 * smoothstep(0.06, 0.86, seat)
		Pose.MOCK:
			var shake := EMOTION.laugh_tremor(emotion_amount,style) * smoothstep(0.03,0.32,_action_time)
			tilt = facing * (0.055 + 0.052*shake)
			hand_offset = EMOTION.laughing_hands(_action_time,shake)
		Pose.SHIVER:
			var tremble := EMOTION.fearful_shake(_action_time,style)
			var recoil := smoothstep(0.0,0.095,_action_time)*(1.0-smoothstep(0.11,0.34,_action_time))
			tilt = -facing*(.072*smoothstep(0.05,0.30,_action_time) + .117*recoil + .090*tremble)
			hand_offset = EMOTION.fearful_hands(_action_time,tremble)
		Pose.COVER_HEAD, Pose.COVER_HOLD, Pose.UNCOVER:
			tilt = facing * 0.102 * smoothstep(0.0,1.0,emotion_amount)
			var sockets := Vector4(13.5,17.5,31,13.5)
			if _emotion_shapes: sockets = _emotion_shapes.SHELTER_GRIPS[_atlas_row][int(cel==3)]
			hand_offset = EMOTION.shelter_hands(emotion_amount,sockets)
		Pose.STOMP:
			var hit := HANDS.stamp_recoil(_action_time)
			tilt = facing*(-0.060*cycle_phase+0.098*hit)
			hand_offset = HANDS.stamping_hands(_action_time,cycle_phase)
		Pose.SIGNAL:
			hand_offset = HANDS.beckon(_action_time, style == Style.LEFT_HANDED) * blend
		Pose.RIDE:
			var jolt := sin(_clock * 4.35 + PHASE[style])
			tilt += jolt * 0.021 * blend
			hand_offset = Vector4(-0.33*jolt, 0.18*jolt, 0, 0) * blend
		Pose.RELIEF:
			hand_offset = Vector4(0, smoothstep(0.07,0.40,_action_time), 0, 0.78*smoothstep(0.35,0.65,_action_time))
	var sample_stage := stage_motion.active or STAGE_MOTION.uses(action)
	if sample_stage:
		stage_motion.sample(action, _action_time, _clock, style, style == Style.LEFT_HANDED, delta)
		if stage_motion.active:
			tilt = 0.0
			air_pixels = stage_motion.air
			hand_offset = stage_motion.hands
	var wanted := _base_gloves + hand_offset * alive
	var response := 50.0 if pose_index in [Pose.STOMP, Pose.SHIVER, Pose.MOCK] else GAIT.FOLLOW_RATE
	var follow := 1.0 if first else 1.0 - exp(-delta * response)
	glove_centres = glove_centres.lerp(wanted, follow)
	if _falling and _fall_age >= _fall_duration and _blend_age >= _blend_duration:
		glove_centres = _base_gloves
	if sample_stage:
		stage_motion.bind_prop(material, glove_centres)
	if not stage_motion.active:
		material.set_shader_parameter("stage_posture", Vector3.ZERO)
	material.set_shader_parameter("glove_centres", glove_centres)
	living_lean = lerpf(living_lean, tilt, follow) * alive
	if pose_index in [Pose.SIT_DOWN, Pose.SIT, Pose.STAND_UP]:
		living_lean = lerpf(living_lean, tilt, smoothstep(0.70, 0.98, seat))
	card_roll = body_roll + living_lean
	support_depth = _lowest_pixel()
	if pose_index in [Pose.SIT_DOWN, Pose.SIT, Pose.STAND_UP]:
		# The seat carries the pelvis. Extending the straight boots must not pull the hips toward the floor.
		var stool_depth := 21.0 - 2.55 * smoothstep(0.14, 0.96, seat)
		support_depth = maxf(stool_depth, support_depth)

func _uses_spine() -> bool:
	return not spine_skin.is_empty() or custom_appearance == null or not custom_appearance.spine_skin.is_empty() or not custom_appearance.is_registered()

func _camera_facing() -> int:
	if sprite_facing >= 0:
		if pose_index == Pose.REAR and not DIRECTION.ATLAS.is_back(sprite_facing):
			if sprite_facing == DIRECTION.ATLAS.Facing.DOWN:
				return DIRECTION.ATLAS.Facing.UP
			return DIRECTION.ATLAS.Facing.UP_RIGHT if DIRECTION.faces_right(sprite_facing) else DIRECTION.ATLAS.Facing.UP_LEFT
		return sprite_facing
	if face_away or pose_index == Pose.REAR:
		return DIRECTION.ATLAS.Facing.UP_RIGHT if face_right else DIRECTION.ATLAS.Facing.UP_LEFT
	if not travel_direction.is_zero_approx() and pose_index in [Pose.WALK, Pose.RUN] and is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var projected := camera.unproject_position(global_position + travel_direction.normalized()) - camera.unproject_position(global_position)
			if not projected.is_zero_approx():
				return DIRECTION.ATLAS.facing(projected)
	return DIRECTION.ATLAS.Facing.RIGHT if face_right else DIRECTION.ATLAS.Facing.LEFT

func _hair_velocity(delta: float) -> Vector2:
	var previous := _hair_previous_position
	if delta > 0.0 or not previous.is_finite():
		_hair_previous_position = position
	if not previous.is_finite() or delta <= 0.0:
		return Vector2.ZERO
	var displacement := position - previous
	if displacement.length_squared() > 4.0:
		# A director teleported the actor to a new mark.
		spine_view.rig.reset_hair()
		return Vector2.ZERO
	var velocity := displacement / (delta * card.pixel_size)
	var parent_3d := get_parent_node_3d()
	if parent_3d:
		velocity = parent_3d.global_basis * velocity
	var camera := get_viewport().get_camera_3d()
	var right := Vector3.RIGHT
	if camera:
		var axis := camera.global_basis.x
		right = Vector3(axis.x,0,axis.z).normalized()
	return Vector2(velocity.dot(right), velocity.dot(right.cross(Vector3.UP)))

func _flip_art() -> bool:
	return face_right and not _directional_skin

func _sample_spine(delta: float) -> void:
	if spine_view == null:
		spine_view = SPINE_VIEW.new()
		add_child(spine_view)
	var captured := spine_view.get_texture()
	if card.texture != captured:
		card.texture = captured
		card.region_enabled = false
		material.set_shader_parameter("use_spine_pose", true)
		material.set_shader_parameter("spine_capture", captured)
		if shadow_card:
			shadow_card.texture = captured
			shadow_card.region_enabled = false
	if face_right != _mirrored:
		_turn_blink = .094
	_mirrored = face_right
	_turn_blink = maxf(0, _turn_blink - delta)
	_custom = custom_appearance
	_sampled_skin = skin
	eye_cell = _eye_frame()
	var outfit := spine_skin
	if outfit.is_empty() and custom_appearance:
		outfit = custom_appearance.spine_skin
	if outfit.is_empty():
		outfit = COSTUME_SKINS[skin]
	var clip := action
	var seconds := _action_time
	var seat := 0.0
	if not seating.clip.is_empty():
		seat = seating.amount
		clip = &"sit_down" if seat < 1.0 else &"sit"
		seconds = seat * RIG.duration(clip)
		if seating.clip == &"bench_doze":
			clip = &"bench_doze"
			seconds = seating.fatigue * RIG.duration(clip)
	elif action in [&"cover_head",&"uncover"]:
		seconds = animation.current_animation_position / maxf(.001,animation.current_animation_length) * RIG.duration(action)
	elif action in [&"walk", &"run"]:
		seconds = GAIT.stride_phase(cycle_phase, action == &"run") * RIG.duration(clip)
	elif action in [&"idle", &"wait", &"rear"]:
		clip = &"idle_fidget"
		seconds = RIG.local_time(clip, _clock + PHASE[style], true)
	elif action == &"signal" and style == Style.LEFT_HANDED:
		clip = &"signal_left"
	elif action == &"wave" and style == Style.LEFT_HANDED:
		clip = &"wave_left"
	elif _falling and action == &"contact":
		seconds = clampf(_fall_age / (_fall_duration * .48), 0, 1) * RIG.duration(clip)
	if _leaving_shiver and _action_time < .20:
		clip = &"shiver"
		seconds = .43*(1.0-smoothstep(0,.20,_action_time))
	elif clip == &"shiver" and seconds >= RIG.duration(clip):
		var end := RIG.duration(clip)
		seconds = .45 + fposmod(seconds-end,end-.45)
	elif clip in [&"signal", &"signal_left", &"ride", &"mock", &"shiver"]:
		seconds = RIG.local_time(clip, seconds, true)
	else:
		seconds = clampf(seconds, 0, RIG.duration(clip))
	var view := &"back" if eye_cell == 3 or face_away else &"front"
	_directional_skin = DIRECTION.uses_views(outfit)
	if _directional_skin:
		view = DIRECTION.VIEWS[_camera_facing()]
	var eyes: StringName = [&"front", &"blink", &"closed", &"front"][clampi(eye_cell, 0, 3)]
	stage_motion.sample(action, _action_time, _clock, style, style == Style.LEFT_HANDED, delta)
	var grip := stage_motion.hands if stage_motion.draw_amount > 0 else Vector4.INF
	var movement := _hair_velocity(delta) if _directional_skin else Vector2.ZERO
	if not _directional_skin:
		_hair_previous_position = Vector3.INF
	if clip in [&"walk", &"run"]:
		var lateral := -_stride_lateral if _flip_art() else _stride_lateral
		spine_view.rig.stride_soles = GAIT.route_soles(cycle_phase, clip == &"run", lateral, 1.0, _uses_planted_walk())
		if grip == Vector4.INF:
			grip = GAIT.stride_hands(cycle_phase, clip == &"run", RIG.hands(), lateral)
	else:
		spine_view.rig.stride_soles = Vector4.INF
	spine_view.present(outfit, clip, seconds, view, eyes, seat, _falling, grip, delta, movement)
	var resting := clip in [&"stand", &"idle_fidget", &"gun_breathe", &"gun_ready_up", &"sit", &"bench_doze", &"drive", &"ride", &"phone_hold"]
	if clip in [&"wave", &"wave_left", &"flinch", &"relief"] and seconds >= RIG.duration(clip):
		resting = true
	_breath_weight = move_toward(_breath_weight, 1.0, delta * 5.0) if resting and not _falling else 0.0
	_set_breath(spine_view.cell_socket(&"hips") if _breath_weight > 0.0 else Vector2.ZERO, lerpf(1.08, .82, seat))
	var left := spine_view.cell_socket(&"hand_l")
	var right := spine_view.cell_socket(&"hand_r")
	glove_centres = Vector4(left.x,left.y,right.x,right.y)
	material.set_shader_parameter("glove_centres",glove_centres)
	material.set_shader_parameter("pose_cell", Vector3(0, 0, -1 if _flip_art() else 1))
	stage_motion.bind_prop(material, glove_centres, _directional_skin and DIRECTION.faces_right(DIRECTION.VIEWS.find(view)))
	var joint := spine_view.rig.socket(&"root")
	air_pixels = maxf(0, -joint.origin.y) if action in [&"jump", &"vault"] else GAIT.stride_lift(cycle_phase, action == &"run")
	living_lean = 0.0
	card_roll = body_roll
	seat_back = 0.0
	support_depth = 21.0
	if _falling:
		# Roll the entire completed silhouette about its lowest visible pixel.
		var roll := -card_roll if _flip_art() else card_roll
		var rig := spine_view.rig
		var bounds := rig.ink_bounds_rotated(roll + rig.rotation)
		support_depth = (rig.position - Vector2(48,48)).rotated(roll).y + bounds.end.y

func _eye_frame() -> int:
	if pose_index == Pose.REAR or (face_away and not _falling):
		return 3
	if _falling or _turn_blink > 0.0:
		return Eyes.CLOSED
	if eyes != Eyes.AUTO:
		return eyes
	if seating.fatigue >= .37: return Eyes.CLOSED
	if pose_index in COVER_POSES and emotion_amount>0.42: return Eyes.CLOSED
	if pose_index==Pose.SHIVER and _action_time>0.06: return Eyes.OPEN
	if pose_index == Pose.STOMP and _action_time > 0.53 and _action_time < 0.65: return Eyes.CLOSED
	var blink := fposmod(_clock + 0.41 * style, 2.68 + 0.17 * style)
	var frame := RIG.face_cell(&"blink", blink) if blink < RIG.duration(&"blink") else Eyes.OPEN
	return maxi(frame, Eyes.HALF) if seating.fatigue >= .12 else frame

func _extent(column: int, down: Vector2) -> float:
	var result := -INF
	for point: Vector2 in _outlines.CONTOURS[_atlas_row][column]:
		result = maxf(result, point.dot(down))
	return result

func _lowest_pixel() -> float:
	var down := Vector2((-1.0 if face_right else 1.0) * sin(card_roll), cos(card_roll))
	var left := Vector2(glove_centres.x, glove_centres.y) - CELL_CENTRE
	var right := Vector2(glove_centres.z, glove_centres.w) - CELL_CENTRE
	var body_extent := -INF
	if _emotion_frame >= 0:
		var shape: Array = _emotion_shapes.CONTACTS[2*_atlas_row + int(eye_cell==3)][_emotion_frame]
		for point: Vector2 in shape:
			body_extent = maxf(body_extent, point.dot(down))
	elif _step_frame < 0:
		body_extent = _extent(eye_cell, down)
	else:
		for point: Vector2 in _outlines.STEP_CONTOURS[_step_row][_step_frame]:
			body_extent = maxf(body_extent, point.dot(down))
	return maxf(body_extent, maxf(left.dot(down) + _extent(4, down), right.dot(down) + _extent(5, down)))

func align_to_camera(camera: Camera3D) -> void:
	if not is_instance_valid(camera) or eye_cell < 0 or not is_visible_in_tree():
		return
	var axes := camera.global_basis.orthonormalized()
	var ground := global_position
	var anchor := ground + Vector3.UP * (FLOOR_CLEARANCE + fall_lift)
	var ink_offset := Vector2(21.0 * sin(living_lean) + seat_back, support_depth + air_pixels) * card.pixel_size
	var roll := Basis(Vector3.BACK, -card_roll)
	card.global_transform = Transform3D(axes * roll, anchor + axes.x * ink_offset.x + axes.y * ink_offset.y)
	if shadow_card != null:
		var cast_axes := PIXEL_SHADOW.upright_basis(camera)
		if _falling:
			# Follow the fall to the floor, with the last supported ink pixel planted.
			var lay := smoothstep(0.28, 1.28, absf(body_roll))
			cast_axes = Basis(cast_axes.x, -PI * 0.48 * lay) * cast_axes
		if shadow_card.pixel_size != card.pixel_size:
			shadow_card.pixel_size = card.pixel_size
		if shadow_card.layers != card.layers:
			shadow_card.layers = card.layers
		shadow_card.global_transform = Transform3D(cast_axes * roll,
			anchor + cast_axes.x * ink_offset.x + cast_axes.y * ink_offset.y)
	var normal := Vector3(axes.z.x, 0.0, axes.z.z).normalized()
	if ground != _last_ground or normal != _last_normal:
		PROJECTION.set_material_plane(material, ground, normal)
		_last_ground = ground
		_last_normal = normal

func pixel_to_world(source_pixel: Vector2) -> Vector3:
	var offset := source_pixel - CELL_CENTRE
	if _flip_art():
		offset.x = -offset.x
	return card.to_global(Vector3(offset.x, -offset.y, 0.0) * card.pixel_size)

func right_grip_world() -> Vector3:
	return pixel_to_world(Vector2(glove_centres.z - 0.5, glove_centres.w - 1.0))
