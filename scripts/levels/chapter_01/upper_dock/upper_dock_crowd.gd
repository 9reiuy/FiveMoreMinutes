extends Node3D

const ACTOR := preload("res://scenes/story/pixel_actor.tscn")
const STYLES := [PixelActorPerformance.Style.STEADY,PixelActorPerformance.Style.ALERT,
	PixelActorPerformance.Style.BRISK,PixelActorPerformance.Style.GUIDE]

var people: Array[PixelActorPerformance] = []
var aim_progress := PackedFloat32Array()
var formation := PackedVector3Array()
var _laser_indices: Array[int] = []
var _laser_beams: Array[MeshInstance3D] = []
var _laser_dots: Array[MeshInstance3D] = []
var _laser_mat: StandardMaterial3D
var _laser_dot_mat: StandardMaterial3D


func build() -> void:
	for side: float in [-1.0,1.0]:
		for row in 3:
			for member in 5:
				var x := side*(2.25+float(member)*2.24+float(row%2)*.88)
				var z := -9.25-float(row)*5.98-float(member)*.68+sin(float(member+row*3))*.35
				_add_person(Vector3(x,.016,z))
		for flank in 3:
			_add_person(Vector3(side*(14.2+float(flank%2)*.94),.016,-5.25-float(flank)*3.39))
	_build_targeting_lasers()
	reset()


func _build_targeting_lasers() -> void:
	# Select 10 well-distributed front-row and flank guards to project crisp red targeting beams onto Rei.
	_laser_indices = [0, 1, 2, 5, 15, 18, 19, 20, 23, 33]
	_laser_mat = StandardMaterial3D.new()
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.albedo_color = Color(1.0, 0.14, 0.12, 0.88)
	_laser_mat.emission_enabled = true
	_laser_mat.emission = Color("ff2420")
	_laser_mat.emission_energy_multiplier = 3.2
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_laser_mat.no_depth_test = false
	_laser_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_laser_dot_mat = StandardMaterial3D.new()
	_laser_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_dot_mat.albedo_color = Color(1.0, 0.25, 0.20, 0.95)
	_laser_dot_mat.emission_enabled = true
	_laser_dot_mat.emission = Color("ff3228")
	_laser_dot_mat.emission_energy_multiplier = 4.6
	_laser_dot_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_laser_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser_dot_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(0.022, 0.022, 1.0)
	var dot_mesh := QuadMesh.new()
	dot_mesh.size = Vector2(0.085, 0.085)

	for i in _laser_indices.size():
		var beam := MeshInstance3D.new()
		beam.name = "RedLaserSight%02d" % (i + 1)
		beam.mesh = beam_mesh
		beam.material_override = _laser_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		add_child(beam)
		_laser_beams.append(beam)

		var dot := MeshInstance3D.new()
		dot.name = "RedLaserDot%02d" % (i + 1)
		dot.mesh = dot_mesh
		dot.material_override = _laser_dot_mat
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.visible = false
		add_child(dot)
		_laser_dots.append(dot)

func _add_person(at: Vector3) -> void:
	var index := people.size()
	var actor := ACTOR.instantiate() as PixelActorPerformance
	actor.name = "DockGuard%02d" % (index+1)
	actor.skin = (index+index/6)%3
	actor.style = STYLES[index%STYLES.size()]
	actor.externally_driven = true
	actor.position = at
	add_child(actor)
	actor.card.pixel_size = .03125
	actor.material.set_shader_parameter("character_light_scale",1.20)
	people.append(actor)
	aim_progress.append(0.0)
	formation.append(at)

func reset() -> void:
	for index in people.size():
		var actor := people[index]
		actor.position = formation[index]
		if actor.spine_view:
			actor.spine_view.rig.side_step = Vector4.ZERO
		actor.reset_pose()
		actor.face_right = actor.position.x<0.0
		actor.play(&"gun_breathe")
		actor.advance(.60+float(index%7)*.130)
		aim_progress[index] = 0.0
	for beam in _laser_beams:
		beam.visible = false
	for dot in _laser_dots:
		dot.visible = false
	hide()


func present(delta: float, camera: Camera3D, threat: Vector3, aim_age: float, breach_age: float, lock_target: Vector3 = Vector3.INF) -> void:
	var target := camera.unproject_position(threat+Vector3.UP*.74)
	for index in people.size():
		var actor := people[index]
		var at := formation[index]
		var delay := float((index*5)%11)*.043
		var retreat := smoothstep(0.0,.65,breach_age-delay*.55)
		var near_lane := 1.0-smoothstep(2.4,9.2,absf(at.x))
		var distance := .24 + near_lane * 1.13
		var recoil := retreat * distance
		actor.position = at+Vector3(signf(at.x)*recoil,0,.28*recoil)
		var direction := target-camera.unproject_position(actor.global_position)
		if absf(direction.x)>3.0:
			actor.face_right = direction.x>0.0
		var amount := smoothstep(0.0,.55,aim_age-delay)
		if amount>0.0 and aim_progress[index]==0.0:
			actor.play(&"gun_ready_up")
		aim_progress[index] = amount
		# Keep the authored path and stagger. The innermost rows need a
		# second shuffle to clear the lane. Mirror only after solving the feet.
		if actor.spine_view:
			var outward := signf(at.x) * (-1.0 if actor.face_right else 1.0)
			actor.spine_view.rig.side_step = _sidestep(retreat, distance / actor.card.pixel_size, outward)
		actor.advance(delta)
		actor.align_to_camera(camera)
		if amount>0.0:
			var flinch := retreat*(1.0-smoothstep(.49,.93,breach_age-delay))
			_aim_at(actor,camera,target,amount*(1.0-.68*flinch))
	_present_lasers(aim_age, breach_age, lock_target if lock_target.is_finite() else threat)


static func _sidestep(progress: float, pixels: float, outward: float) -> Vector4:
	if progress <= 0.0 or progress >= 1.0:
		return Vector4.ZERO
	var steps := 2 if pixels > 20.0 else 1
	var phase := fposmod(progress * steps, 1.0)
	var span := pixels / steps
	var lift := lerpf(1.8, 2.8, smoothstep(7.0, 40.0, pixels))
	var push := clampf(phase * 2.0, 0.0, 1.0)
	var close := clampf(phase * 2.0 - 1.0, 0.0, 1.0)
	# Pin the supporting shoe on the way in and out. Limit the reach
	# during the wide split to the length of the short Spine legs.
	var lead := clampf((smoothstep(0, 1, push) - phase) * span, -4.2, 4.2) * outward
	var trail := clampf((smoothstep(0, 1, close) - phase) * span, -4.2, 4.2) * outward
	var up := sin(PI * push) * lift
	var follow := sin(PI * close) * lift
	return Vector4(trail, follow, lead, up) if outward > 0 else Vector4(lead, up, trail, follow)


func _present_lasers(aim_age: float, breach_age: float, rei_pos: Vector3) -> void:
	var lock_on := aim_age >= 0.35 and breach_age < 0.08
	var scatter := breach_age >= 0.0 and breach_age < 0.08
	for i in _laser_indices.size():
		var idx := _laser_indices[i]
		var beam := _laser_beams[i]
		var dot := _laser_dots[i]
		if not lock_on or idx >= people.size():
			beam.visible = false
			dot.visible = false
			continue
		var actor := people[idx]
		var ramp := smoothstep(0.35 + float(i) * 0.045, 0.72 + float(i) * 0.045, aim_age)
		if ramp <= 0.01:
			beam.visible = false
			dot.visible = false
			continue
		var from_pt := actor.global_position + Vector3(0.28 * (1.0 if actor.face_right else -1.0), 0.74, 0.14)
		var jitter_phase := aim_age * 4.4 + float(i) * 1.91
		var target_offset := Vector3(
			sin(jitter_phase) * 0.07 + float((i % 3) - 1) * 0.06,
			0.62 + float((i % 4)) * 0.085 + cos(jitter_phase * 1.3) * 0.035,
			0.05
		)
		var to_pt := rei_pos + target_offset
		if scatter:
			var whip := clampf(breach_age / 0.08, 0.0, 1.0)
			to_pt += Vector3(signf(from_pt.x) * whip * 2.4, whip * 1.6, -whip * 1.8)
		var cur_end := from_pt.lerp(to_pt, ramp)
		var span := cur_end - from_pt
		var length := span.length()
		if length < 0.05:
			beam.visible = false
			dot.visible = false
			continue
		beam.visible = true
		beam.global_position = (from_pt + cur_end) * 0.5
		beam.look_at(cur_end, Vector3.UP)
		beam.scale = Vector3(1.0, 1.0, length)
		dot.visible = ramp >= 0.92 and not scatter
		dot.global_position = to_pt + (from_pt - to_pt).normalized() * 0.06

static func _aim_at(actor: PixelActorPerformance, camera: Camera3D, target: Vector2, amount: float) -> void:
	var pivot: Vector2 = actor.material.get_shader_parameter("prop_pivot")
	var from := camera.unproject_position(actor.pixel_to_world(pivot))
	var heading := from.direction_to(target)
	heading.x *= -1.0 if actor.face_right else 1.0
	var rest: Vector4 = actor.material.get_shader_parameter("prop_axes")
	var barrel := Vector2.from_angle(lerp_angle(Vector2(rest.x,rest.y).angle(),heading.angle(),amount))
	var side := Vector2(-barrel.y,barrel.x)*(1.0 if barrel.x>0.0 else -1.0)
	actor.material.set_shader_parameter("prop_axes",Vector4(barrel.x,barrel.y,side.x,side.y))
