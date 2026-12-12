extends EmployeeEnemy
## A damageable seated character using the normal pose, lighting and death rig, without AI.
signal story_killed
const PORTRAIT:=preload("res://art/Dream/enemy/Scientist2.png")
const SEATING:=preload("res://scripts/story/pixel_actor_seating.gd")
const DISPLAY := preload("res://scripts/story/humanoid_spine_display.gd")
var seating:=SEATING.new()
var seated_body := DISPLAY.new()
var seat_contact:=Marker2D.new()
var seated := true
var standing_visible_parts: Array[CanvasItem] = []
var turned := false
var swivel_reach := 0.0
var story_active := false
var breath_time := 0.0
var story_bridge:Node3D
var floor_height := 3.04
var story_collision_states:Array[Dictionary]=[]

func _character_atlas()->Texture2D:return PORTRAIT
func _back_atlas_region()->Rect2:return Rect2(64,0,32,32)

func _setup_character_parts()->void:
	super._setup_character_parts()
	set_meta(&"character_authored_facing_x",0.0)
	left_leg.texture=_make_employee_atlas_texture(Rect2(108,44,4,9))
	right_leg.texture=_make_employee_atlas_texture(Rect2(113,44,4,9))
	left_hand.texture=_make_employee_atlas_texture(Rect2(102,79,5,4))
	right_hand.texture=_make_employee_atlas_texture(Rect2(117,79,5,4))
	left_leg.position=body_pivot.position+head.position+Vector2(10,26)
	right_leg.position=body_pivot.position+head.position+Vector2(15,26)
	left_hand.position=Vector2(-12,6)
	right_hand.position=Vector2(5,6)

func _ready()->void:
	set_meta(&"narrative_character_pose",true)
	enemy_archetype=&"scientist"
	super._ready()
	_remove_awareness()
	held_weapon_id=""
	weapon_root.hide()
	if health_bar!=null:health_bar.hide_immediately()
	experience_drop_count=0
	var objects:Array=[self]
	objects.append_array(find_children("*","CollisionObject2D",true,false))
	for object:CollisionObject2D in objects:
		story_collision_states.append({"object":weakref(object),"layer":object.collision_layer,"mask":object.collision_mask})
	seated_body.name="SeatedUniform"
	seat_contact.position=body_pivot_base_position+head_base_position-Vector2(8,10)+SEATING.CONTACT
	character_visual.add_child(seated_body)
	character_visual.move_child(seated_body,body_pivot.get_index())
	character_visual.add_child(seat_contact)
	for part: CanvasItem in [head,body,left_hand,right_hand,left_leg,right_leg]:
		if part.visible:
			standing_visible_parts.append(part)
		part.hide()
	seating.request(&"sit")
	seating.request(&"bench_doze")
	set_seated_facing(false)

func set_story_active(value:bool)->void:
	story_active=value
	room_runtime_active=value
	var objects:Array=[self]
	objects.append_array(find_children("*","CollisionObject2D",true,false))
	for object:CollisionObject2D in objects:
		object.collision_layer=0
		object.collision_mask=0
	if value and not dead:
		for state:Dictionary in story_collision_states:
			var object:CollisionObject2D=state.object.get_ref()
			if is_instance_valid(object):
				object.collision_layer=state.layer
				object.collision_mask=state.mask

func _remove_awareness()->void:
	target=null
	hostile=false
	can_see_target=false
	has_last_known_target_position=false
	velocity=Vector2.ZERO

func set_seated_facing(front:bool, swivel:float = -1.0)->void:
	if dead:return
	turned=front
	if swivel < 0.0:
		swivel = PI if front else 0.0
	swivel_reach = sin(swivel)
	# The front drawing faces slightly left towards the entrance.
	var forward := -cos(swivel)
	seated_body.seat_heading = Vector2(-swivel_reach - 0.50 * maxf(forward, 0.0), forward).normalized()
	_set_back_facing(not front)
	_present_seat()

func _uses_living_hit_pose() -> bool:
	return seated or super._uses_living_hit_pose()

func _present_seat()->void:
	body_pivot.position=body_pivot_base_position
	body_pivot.rotation=0
	var eye:=enemy_head_frame_index
	if seating.fatigue>=.37: eye=2
	elif seating.fatigue>=.12: eye=maxi(eye,1)
	if facing_back: eye=3
	var view := &"back" if facing_back else &"front"
	var expression: StringName = [&"front", &"blink", &"closed", &"front"][clampi(eye,0,3)]
	var chest := Vector3(-1.25, 0.45, -0.055) * swivel_reach
	if impact_pose != null:
		chest += Vector3(impact_pose.chest.x, impact_pose.chest.y, impact_pose.chest.z)
	seated_body.pose(&"scientist2",&"bench_doze",seating.fatigue,view,expression,false,Vector4.INF,chest)
	seated_body.position = seat_contact.position - seated_body.socket(&"hips").origin
	seated_body.self_modulate = head.self_modulate

func _process(delta:float)->void:
	if dead:super._process(delta)
	elif story_active:
		_remove_awareness()
		_update_enemy_blink(delta)

func advance_seated_pose(delta:float)->void:
	if impact_pose != null and impact_pose.advance(delta):
		impact_pose = null
	breath_time = fmod(breath_time + delta, BREATH.PERIOD)
	seating.advance(delta)
	_present_seat()

func get_idle_breath_pose() -> Vector3:
	return BREATH.pose(breath_time) * 0.8 if seated and not dead and impact_pose == null else Vector3.ZERO

func _physics_process(delta:float)->void:
	if dead:super._physics_process(delta)

func is_damage_runtime_active()->bool:
	var world:=_get_world()
	return story_active and not dead and is_instance_valid(world) and not world.on_lower_floor

func set_room_runtime_active(active:bool)->void:
	room_runtime_active=active
	_remove_awareness()

func take_damage(amount:float,origin:Vector2=Vector2.INF,force:float=1.0,source:StringName=&"player_projectile")->void:
	super.take_damage(amount,origin,force,source)
	if not dead:
		_remove_awareness()
		_present_seat()

func _die()->void:
	if dead:return
	seated=false
	seated_body.hide()
	for part in standing_visible_parts:
		part.show()
	left_hand.position=left_hand_base_position
	right_hand.position=right_hand_base_position
	head.offset=Vector2.ZERO
	body.offset=Vector2.ZERO
	_set_back_facing(false)
	left_leg.rotation=0
	right_leg.rotation=0
	left_leg.position=left_leg_base_position
	right_leg.position=right_leg_base_position
	if is_instance_valid(story_bridge):
		story_bridge.bind_seat(null, null)
		story_bridge.ground_surface_height=floor_height
	super._die()
	if dead:story_killed.emit()
