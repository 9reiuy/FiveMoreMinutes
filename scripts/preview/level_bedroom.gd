extends Node3D
## The open south section is viewed square-on. Movement stays on the gameplay X/Z floor.
const CONFIG := preload("res://resources/demo_config.tres")
const FINISHES := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const CELL := 32.0
@onready var player: CharacterBody2D = $GameplayCanvas/GameplayWorld/DreamPlayer
@onready var canvas: CanvasLayer = $GameplayCanvas
@onready var bridge := $PlayerDepthVisual3D
@onready var camera_3d: Camera3D = $PortraitCamera
@onready var interactions := $BedroomInteraction
var destination: Variant = null
var blocked_time := 0.0
const FOOTPRINT := preload("res://scripts/audio/footstep_surface_bounds.gd")
@onready var _boards := FOOTPRINT.footprint(self, $Room/Floorboards)
@onready var _threshold := FOOTPRINT.footprint(self, $Room/Entry)


func get_player_footstep_event(feet: Vector2) -> StringName:
	var point := feet / CELL
	if _boards.has_point(point) or _threshold.has_point(point):
		return &"footstep_wood"
	return &"footstep"


func _ready() -> void:
	$Room/TopBlack.material_override = FINISHES.wall_top_black()
	for boundary in [
		["North", Vector3(0,1,-2.69), Vector3(8.75,2,.16)],
		["West", Vector3(-4.33,1,0), Vector3(.16,2,5.48)],
		["East", Vector3(4.33,1,0), Vector3(.16,2,5.48)],
		["SouthWest", Vector3(-2.64,.5,2.69), Vector3(3.40,1,.15)],
		["SouthEast", Vector3(2.33,.5,2.69), Vector3(4.06,1,.15)],
		["Landing", Vector3(-.32,.5,2.95), Vector3(1.51,1,.12)]
	]:
		_add_obstacle(boundary[0],boundary[1],boundary[2])
	for fixture in ["Wardrobe","Desk","BedMat","Chair"]:
		var node := $Room.get_node(fixture) as MeshInstance3D
		var bounds := node.global_transform * node.get_aabb()
		_add_obstacle(fixture,bounds.get_center(),bounds.size)
	var feet: Vector2 = player.get_node("CollisionShape2D").position
	player.position = Vector2(-2.40,-.39) * CELL - feet
	player.set_meta(&"aim_direction_override", Vector2(.44,.90).normalized())
	player.configure_weapon("",CONFIG,{})
	player.suppress_local_weapon_name_label = true
	player.set_attacking_enabled(false)
	player.set_dash_enabled(false)
	bridge.character_pixel_shadow_enabled = true
	bridge.configure(player,bridge.get_node("ActorDepthViewport"),
			bridge.get_node("ActorDepthViewport/ActorDepthRenderRoot"),canvas,[^"CharacterVisual"])
	bridge.set_world_camera(camera_3d)
	$WindowLight.look_at(Vector3(.84,0,1.45),Vector3.UP)
	$WindowFill.look_at(Vector3(-1.75,.25,-.12),Vector3.UP)
	$WardrobeBounce.look_at(Vector3(-3.62,1.35,-.62),Vector3.UP)
	var bottle: MeshInstance3D = $Room/Medicine
	var bottle_center := bottle.to_global(bottle.get_aabb().get_center())
	$MedicineView.position = bottle_center + Vector3(.235,.500,.79)
	$MedicineView.look_at(bottle_center + Vector3(-.09,-.027,-.02),Vector3.UP)
	get_viewport().size_changed.connect(_frame_room)
	_frame_room()
	interactions.bind_room(self)


func _frame_room() -> void:
	var size := get_viewport().get_visible_rect().size
	if size.y < 1.0:
		return
	# Fit the full front jambs at narrow aspects and retain vertical clearance on ultrawide.
	var depth := camera_3d.position.z - 2.99
	var half_height := maxf(1.64, 4.84 * size.y / size.x)
	camera_3d.fov = rad_to_deg(2.0 * atan(half_height / depth))


func _add_obstacle(title: String, center: Vector3, size: Vector3) -> void:
	var obstacle := StaticBody2D.new()
	obstacle.name = title
	obstacle.collision_layer = 4
	obstacle.collision_mask = 0
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(size.x,size.z)*CELL
	collider.shape = shape
	obstacle.add_child(collider)
	$GameplayCanvas/GameplayWorld/Solids.add_child(obstacle)
	obstacle.position = Vector2(center.x,center.z)*CELL


func walk_to(at: Vector2) -> void:
	destination = at * CELL
	blocked_time = 0.0


func _physics_process(delta: float) -> void:
	player.movement_enabled = not interactions.medicine.visible
	var motion := Input.get_vector("move_left","move_right","move_up","move_down")
	if destination != null:
		var to_point: Vector2 = destination - player.get_node("CollisionShape2D").global_position
		if motion != Vector2.ZERO or not player.movement_enabled or to_point.length() < 2.0 or blocked_time > .20:
			player.clear_scripted_locomotion()
			destination = null
		else:
			player.set_scripted_locomotion(to_point, minf(74.0,to_point.length()/maxf(delta,.001)))
			blocked_time = blocked_time + delta if player.get_slide_collision_count() > 0 else 0.
			motion = to_point.normalized()
	if player.movement_enabled and motion != Vector2.ZERO:
		player.set_meta(&"aim_direction_override",motion.normalized())


func _process(_delta: float) -> void:
	var ground := player.position/CELL
	var projected := camera_3d.unproject_position(Vector3(ground.x,0.,ground.y))
	canvas.transform = Transform2D(Vector2.RIGHT,Vector2.DOWN,projected-player.position)
	if bridge.actor_sprite:
		$CharacterPick.global_transform = Transform3D(camera_3d.global_basis,bridge.get_hit_feedback_world_position())
