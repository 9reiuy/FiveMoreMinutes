extends RefCounted
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
## Presentation only. The crew's combat/physics callbacks stay disabled.
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const CLIPBOARD := preload("res://art/icon/Sprites_Cropped/Software_Clipbaord_List_File_Copy_Paste.png")
const WRENCH := preload("res://art/Dream/weapons/Weapons/22.png")
var actor: EmployeeEnemy
var role := 0
var anchor := Vector2.ZERO
var age := 0.0
var current_task: StringName = &"inspect"
var prop := Sprite2D.new()

func bind(owner_actor: EmployeeEnemy, index: int) -> void:
	actor = owner_actor
	role = index
	anchor = actor.position
	prop.name = "WorkProp"
	prop.texture = WRENCH if role==2 else CLIPBOARD
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	prop.scale = Vector2.ONE*(0.55 if role==2 else 0.70)
	prop.z_index = 2
	actor.body_pivot.add_child(prop)
	actor.random.seed = hash(["hangar_crew_blink",role])
	actor.enemy_blink_time_left = 0.75+role*0.63
	present()

func advance(delta: float) -> void:
	age += delta
	present()
	actor._update_enemy_blink(delta)

func reset_pose() -> void:
	actor.clear_stride()
	actor.character_visual.position = actor.character_visual_base_position
	actor.character_visual.rotation = 0
	actor.body_pivot.position = actor.body_pivot_base_position
	actor.body_pivot.rotation = 0
	actor.head.position = actor.head_base_position
	actor.head.rotation = 0
	actor.left_leg.position = actor.left_leg_base_position
	actor.right_leg.position = actor.right_leg_base_position
	actor.left_leg.rotation = 0
	actor.right_leg.rotation = 0
	actor.left_hand.position = actor.left_hand_base_position
	actor.right_hand.position = actor.right_hand_base_position
	actor.left_hand.rotation = 0
	actor.right_hand.rotation = 0
	prop.hide()

func present() -> void:
	reset_pose()
	actor.position = anchor
	var t := fmod(age,[14.4,16.8,17.1][role])
	if role==0:
		if t<3.5: task(&"inspect")
		elif t<5.7: walk(Vector2.ZERO,Vector2(-0.65,-0.95),(t-3.5)/2.2)
		elif t<9.0:
			actor.position += Vector2(-0.65,-0.95)*32
			task(&"record")
		elif t<11.2: walk(Vector2(-0.65,-0.95),Vector2.ZERO,(t-9.0)/2.2)
		else: task(&"point")
	elif role==1:
		if t<4.4: task(&"record")
		elif t<6.6: walk(Vector2.ZERO,Vector2(0.50,-0.70),(t-4.4)/2.2)
		elif t<10.6:
			actor.position += Vector2(0.50,-0.70)*32
			task(&"inspect")
		elif t<12.8: walk(Vector2(0.50,-0.70),Vector2.ZERO,(t-10.6)/2.2)
		else: task(&"record")
	else:
		if t<2.3: walk(Vector2.ZERO,Vector2(0.68,-1.86),t/2.3)
		elif t<6.9:
			actor.position += Vector2(0.68,-1.86)*32
			task(&"repair")
		elif t<9.7:
			actor.position += Vector2(0.68,-1.86)*32
			task(&"check_tool")
		elif t<12.0: walk(Vector2(0.68,-1.86),Vector2.ZERO,(t-9.7)/2.3)
		elif t<14.6: task(&"inspect")
		else: task(&"check_tool")
	if actor.breath_presenter == null or actor.breath_presenter.get_ref() == null:
		actor.body_pivot.position.y -= actor.get_idle_breath_lift()

func walk(start: Vector2, finish: Vector2, progress: float) -> void:
	current_task = &"walk"
	var u := clampf(progress,0,1)
	actor.position = anchor+start.lerp(finish,GAIT.walk_progress(u))*32
	actor.face(finish-start)
	var walked: float = actor.position.distance_to(anchor + start * 32.0)
	actor.present_stride(finish-start, walked / GAIT.PLANTED_WALK_DISTANCE, false, smoothstep(0.0, .12, minf(u, 1.0-u)))
	apply_joints()
	if role == 2: show_tool(.10 + actor.right_hand.rotation)

func apply_joints() -> void:
	var torso := RIG.joint(&"chest")
	var left := RIG.joint(&"hand_l")
	var right := RIG.joint(&"hand_r")
	actor.body_pivot.position += Vector2(torso.x,torso.y)
	actor.body_pivot.rotation = torso.z
	actor.left_hand.position += Vector2(left.x,left.y)
	actor.right_hand.position += Vector2(right.x,right.y)
	actor.left_hand.rotation = left.z
	actor.right_hand.rotation = right.z

func task(kind: StringName) -> void:
	current_task = kind
	var look := Vector2(-3,1.6)-actor.position/32
	if kind == &"record": look = Vector2(-.35,1)
	if kind == &"check_tool": look = Vector2(.25,1)
	actor.face(look)
	RIG.sample(kind,RIG.local_time(kind,age,true))
	apply_joints()
	var angle := RIG.joint(&"weapon").z
	if kind == &"record":
		prop.position = Vector2(-2,6)
		prop.rotation = angle
		prop.show()
	elif kind in [&"check_tool",&"repair"]:
		show_tool(angle)

func show_tool(angle: float) -> void:
	prop.position = actor.right_hand.position+Vector2(2,0)
	prop.rotation = angle
	prop.show()
