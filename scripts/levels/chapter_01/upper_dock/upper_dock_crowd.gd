extends Node3D

const ACTOR := preload("res://scenes/story/pixel_actor.tscn")
const STYLES := [PixelActorPerformance.Style.STEADY,PixelActorPerformance.Style.ALERT,
	PixelActorPerformance.Style.BRISK,PixelActorPerformance.Style.GUIDE]

var people: Array[PixelActorPerformance] = []
var aim_progress := PackedFloat32Array()
var formation := PackedVector3Array()

func build() -> void:
	for side: float in [-1.0,1.0]:
		for row in 3:
			for member in 5:
				var x := side*(2.25+float(member)*2.24+float(row%2)*.88)
				var z := -9.25-float(row)*5.98-float(member)*.68+sin(float(member+row*3))*.35
				_add_person(Vector3(x,.016,z))
		for flank in 3:
			_add_person(Vector3(side*(14.2+float(flank%2)*.94),.016,-5.25-float(flank)*3.39))
	reset()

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
		actor.reset_pose()
		actor.face_right = actor.position.x<0.0
		actor.play(&"gun_breathe")
		actor.advance(.60+float(index%7)*.130)
		aim_progress[index] = 0.0
	hide()

func present(delta: float, camera: Camera3D, threat: Vector3, aim_age: float, breach_age: float) -> void:
	var target := camera.unproject_position(threat+Vector3.UP*.74)
	for index in people.size():
		var actor := people[index]
		var at := formation[index]
		var delay := float((index*5)%11)*.043
		var retreat := smoothstep(0.0,.65,breach_age-delay*.55)
		var near_lane := 1.0-smoothstep(2.4,9.2,absf(at.x))
		var recoil := retreat*(.24+near_lane*1.13)
		actor.position = at+Vector3(signf(at.x)*recoil,0,.28*recoil)
		var direction := target-camera.unproject_position(actor.global_position)
		if absf(direction.x)>3.0:
			actor.face_right = direction.x>0.0
		var amount := smoothstep(0.0,.55,aim_age-delay)
		if amount>0.0 and aim_progress[index]==0.0:
			actor.play(&"gun_ready_up")
		aim_progress[index] = amount
		actor.advance(delta)
		actor.align_to_camera(camera)
		if amount>0.0:
			var flinch := retreat*(1.0-smoothstep(.49,.93,breach_age-delay))
			_aim_at(actor,camera,target,amount*(1.0-.68*flinch))

static func _aim_at(actor: PixelActorPerformance, camera: Camera3D, target: Vector2, amount: float) -> void:
	var pivot: Vector2 = actor.material.get_shader_parameter("prop_pivot")
	var from := camera.unproject_position(actor.pixel_to_world(pivot))
	var heading := from.direction_to(target)
	heading.x *= -1.0 if actor.face_right else 1.0
	var rest: Vector4 = actor.material.get_shader_parameter("prop_axes")
	var barrel := Vector2.from_angle(lerp_angle(Vector2(rest.x,rest.y).angle(),heading.angle(),amount))
	var side := Vector2(-barrel.y,barrel.x)*(1.0 if barrel.x>0.0 else -1.0)
	actor.material.set_shader_parameter("prop_axes",Vector4(barrel.x,barrel.y,side.x,side.y))
