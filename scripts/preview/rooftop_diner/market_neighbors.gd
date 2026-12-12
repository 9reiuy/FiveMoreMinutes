extends Node3D

const CIVILIAN := preload("res://scenes/story/pixel_actor.tscn")
var neighbors: Array[PixelActorPerformance] = []
var walkers: Array[Patrol] = []
var seats: Dictionary[PixelActorPerformance,Marker3D] = {}

class Patrol:
	var actor: PixelActorPerformance
	var stops: PackedVector3Array
	var index := 1
	var wait := 0.0

func _ready() -> void:
	_seated("DinerGuest","Coffee",2,3)
	_seated("CounterRegular","Supper",0,0)
	_walker("DinerAttendant",1,2,PackedVector3Array([
		Vector3(-6.8,0,-2.4),Vector3(-4.1,0,-2.4),Vector3(-3.8,0,-.14)]),.72)

func _person(title: String, at: Vector3, costume: int, manner: int, pose: StringName, right: bool) -> PixelActorPerformance:
	var resident := CIVILIAN.instantiate() as PixelActorPerformance
	resident.name = title
	resident.skin = costume as PixelActorPerformance.Costume
	resident.style = manner as PixelActorPerformance.Style
	resident.face_right = right
	resident.externally_driven = true
	resident.position = at
	add_child(resident)
	resident.play(pose)
	resident.advance(0.05+0.078*neighbors.size())
	neighbors.append(resident)
	return resident

func _walker(title: String, costume: int, manner: int, stops: PackedVector3Array, initial_wait: float) -> void:
	var patrol := Patrol.new()
	patrol.actor = _person(title,stops[0],costume,manner,&"stand",false)
	patrol.stops = stops
	patrol.wait = initial_wait
	walkers.append(patrol)

func _seated(title: String, chair: String, costume: int, manner: int) -> void:
	var support := get_parent().get_node("Seats/"+chair) as Marker3D
	var resident := _person(title,support.position,costume,manner,&"sit",support.get_meta(&"facing_right"))
	# Both base drawings look left. The second guest is mirrored as a whole.
	resident.spine_view.rig.seat_heading = Vector2(-0.94, 0.34).normalized()
	seats[resident] = support

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var camera := get_viewport().get_camera_3d()
	for patrol in walkers:
		var resident := patrol.actor
		var target := patrol.stops[patrol.index]
		# The terrace is rotated in the harbor. The actor advances in world space.
		var offset := global_basis * (target - resident.position)
		var remaining := offset.length()
		if remaining < .0001:
			resident.position = target
			resident.travel_direction = Vector3.ZERO
			resident.play(&"idle")
			patrol.index = (patrol.index+1)%patrol.stops.size()
			patrol.wait = 0.95+0.24*resident.style
		elif patrol.wait>0:
			patrol.wait -= delta
		else:
			resident.travel_direction = offset.normalized()
			var heading := camera.global_basis.inverse() * offset if camera else offset
			resident.face_right = heading.x > 0.0
			resident.face_away = heading.z < -absf(heading.x)
			resident.play(&"walk")
		resident.advance(delta, remaining)
		resident.align_to_camera(camera)
	for resident in seats:
		resident.advance(delta)
		resident.align_to_camera(camera)
		if is_instance_valid(camera):
			var support := seats[resident].global_position
			var hip := resident.spine_view.cell_socket(&"hips")
			resident.card.global_position += support-resident.pixel_to_world(hip)
			# The boot drawing extends below the cushion. Its depth plane belongs just in front of the lip.
			var normal := Vector3(camera.global_basis.z.x,0,camera.global_basis.z.z).normalized()
			PixelActorPerformance.PROJECTION.set_material_plane(resident.material,support+normal*0.032,normal)
