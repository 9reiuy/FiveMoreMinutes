extends Node3D

const Stops := preload("res://scripts/preview/prologue_08_taxi/taxi_harbor_stops.gd")
const Station := preload("res://scripts/preview/prologue_08_taxi/taxi_station.gd")
const RESIDENT := preload("res://scenes/story/pixel_actor.tscn")
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const BRIDGE_TIME := .24
const DOOR_TIME := .28

var waiting: Array[PixelActorPerformance] = []
var stations: Array[Station] = []
var rider: PixelActorPerformance
var exchange: Tween
var ramp: MeshInstance3D

func _ready() -> void:
	for index in Stops.BERTHS.size()-1:
		var actor := RESIDENT.instantiate() as PixelActorPerformance
		actor.name = "Rider%d" % (index+1)
		actor.skin = PixelActorPerformance.Costume.SCIENTIST_A if index==0 else PixelActorPerformance.Costume.ENGINEER
		actor.style = PixelActorPerformance.Style.MEASURED if index==0 else PixelActorPerformance.Style.BRISK
		actor.externally_driven = true
		add_child(actor)
		waiting.append(actor)
	ramp = MeshInstance3D.new()
	ramp.name = "BoardingBridge"
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	ramp.mesh = mesh
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("777d77")
	steel.albedo_texture = Stops.Set.IRON
	steel.normal_enabled = true
	steel.normal_texture = Stops.Set.IRON_NORMAL
	steel.normal_scale = .58
	steel.roughness_texture = preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
	steel.roughness = .48
	steel.metallic = .66
	steel.metallic_specular = .52
	steel.uv1_triplanar = true
	steel.uv1_world_triplanar = true
	steel.uv1_scale = Vector3.ONE * .85
	steel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	ramp.material_override = steel
	add_child(ramp)
	ramp.hide()

func reset() -> void:
	if exchange:
		exchange.kill()
	exchange = null
	rider = null
	ramp.hide()
	for station in stations:
		station.set_door(0.0)
	refresh_waiting(true)

func refresh_waiting(restart := false) -> void:
	for index in waiting.size():
		var actor := waiting[index]
		if actor==rider or (not restart and waiting_at(index)!=null):
			continue
		if actor.get_parent()!=stations[index]:
			actor.reparent(stations[index])
		actor.reset_pose()
		actor.global_position = stations[index].waiting_spot()
		actor.face_right = false
		actor.face_away = false
		actor.play(&"wait")
		actor.show()
		actor.reset_physics_interpolation()

func waiting_at(index: int) -> PixelActorPerformance:
	if index>=waiting.size():
		return null
	var actor := waiting[index]
	if actor!=rider and actor.global_position.is_equal_approx(stations[index].waiting_spot()):
		return actor
	return null

func can_exchange(index: int) -> bool:
	return rider!=null or waiting_at(index)!=null

func start_exchange(index: int, cab: Vector3, body_width: float, curb_z: float, side: float) -> void:
	var station := stations[index]
	var access_x := cab.x+.19
	var lip_local := Vector3(access_x,station.position.y+.018,curb_z+side*.023)
	var lip := to_global(lip_local)
	var sill := to_global(Vector3(access_x,cab.y-.42,cab.z+side*(body_width*.5+.065)))
	var landing := to_global(lip_local+Vector3.BACK*side*.64)
	var next := waiting_at(index)
	exchange = create_tween()
	exchange.tween_method(station.set_door,0.0,1.0,DOOR_TIME).set_trans(Tween.TRANS_SINE)
	exchange.parallel().tween_method(_lay_bridge.bind(lip,sill),.0,1.0,BRIDGE_TIME)
	if rider:
		if rider.get_parent()!=station:
			rider.reparent(station)
		exchange.tween_callback(_step_out.bind(rider,sill))
		_walk(rider,PackedVector3Array([sill,lip,landing,station.threshold(),station.aisle(),station.arrival_spot()]))
		exchange.tween_callback(rider.play.bind(&"relief"))
	if next:
		_walk(next,PackedVector3Array([next.global_position,station.aisle(),station.threshold(),landing,lip,sill]))
		exchange.tween_callback(next.hide)
	exchange.tween_method(station.set_door,1.0,0.0,DOOR_TIME).set_trans(Tween.TRANS_SINE)
	exchange.parallel().tween_method(_lay_bridge.bind(lip,sill),1.0,.0,BRIDGE_TIME)
	exchange.tween_callback(_complete.bind(next))

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	for actor in waiting:
		if actor.is_visible_in_tree():
			actor.advance(delta)
			actor.align_to_camera(camera)

func _step_out(actor: PixelActorPerformance, at: Vector3) -> void:
	actor.global_position = at
	actor.show()
	actor.reset_physics_interpolation()

func _walk(actor: PixelActorPerformance, path: PackedVector3Array) -> void:
	for index in range(1,path.size()):
		var offset := path[index]-path[index-1]
		exchange.tween_callback(_face_way.bind(actor,offset))
		var speed := GAIT.PLANTED_WALK_SPEED * actor.card.pixel_size
		exchange.tween_property(actor,"global_position",path[index],maxf(.06,offset.length()/speed))

func _face_way(actor: PixelActorPerformance, offset: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	var step := camera.global_basis.inverse()*offset if camera else global_basis.inverse()*offset
	actor.face_right = step.x>.05
	actor.face_away = step.z < -absf(step.x)
	actor.play(&"walk")

func _lay_bridge(fraction: float, lip: Vector3, sill: Vector3) -> void:
	var run := sill-lip
	var frame := Basis.looking_at(-run.normalized(),Vector3.UP)
	ramp.global_transform = Transform3D(frame.scaled_local(Vector3(.83,.075,maxf(.007,run.length()*fraction))),
		lip+run*(fraction*.5)-Vector3.UP*.036)
	ramp.visible = fraction>.01

func _complete(next: PixelActorPerformance) -> void:
	ramp.hide()
	rider = next
	exchange = null
