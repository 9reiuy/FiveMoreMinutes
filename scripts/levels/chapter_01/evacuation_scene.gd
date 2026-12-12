extends Node3D
## Region-owned civilians and speaker-anchored dialogue for the final escape.
signal spoke(speaker: int, text: String)

const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const PERFORMER := preload("res://scripts/story/pixel_actor_performance.gd")
const PERFORMANCE_SCENE := preload("res://scenes/story/pixel_actor.tscn")
const ACTOR := preload("res://scripts/levels/chapter_01/hangar_crew_actor.gd")
const ACTOR_SCENE := preload("res://scenes/entities/employee_enemy.tscn")
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const TORCH := preload("res://scripts/levels/chapter_01/evacuation_flashlight.gd")
const TRANSFER := preload("res://scripts/levels/chapter_01/staff_transfer.gd")
const HELPER := 0
const GUIDE := 2
const CLINIC_START := {1:Vector2(33.1,33.1),4:Vector2(31.72,32.85),5:Vector2(30.34,32.8)}
const OPTIONAL_STAFF_SLOTS := [4, 5, 6]
const OPTIONAL_LIFT_SLOTS := [3, 4, 5]
const ENGINEER := preload("res://art/Dream/enemy/Engineer.png")
const SCIENTIST_A := preload("res://art/Dream/enemy/Scientist.png")
const SCIENTIST_B := preload("res://art/Dream/enemy/Scientist2.png")
const SKINS := {ENGINEER: PERFORMER.Costume.ENGINEER, SCIENTIST_A: PERFORMER.Costume.SCIENTIST_A, SCIENTIST_B: PERFORMER.Costume.SCIENTIST_B}
const PORTRAITS := [ENGINEER,SCIENTIST_A,ENGINEER,ENGINEER,SCIENTIST_A,SCIENTIST_B,ENGINEER]
const UNIFORM_COLOURS := [Color.WHITE,Color.WHITE,Color(1.,.94,.48),Color(.72,.89,1.),
	Color(.72,.90,.86),Color(.82,.89,1.),Color(.94,.74,.65)]
const STAFF_ROUTES := [
	# The helper clears the lane. Clinic staff leave from their actual queue.
	[TRANSFER.SUPPORT,Vector2(41.82,34.8),Vector2(41.82,29.25),Vector2(40.8,22.4),Vector2(39.2,19.7)],
	[Vector2(37.0,33.15),Vector2(39.85,33.75),Vector2(40.16,29.4),Vector2(36.7,26.72),Vector2(36.7,20.7)],
	[TRANSFER.START_SPOT,Vector2(40.25,31.1),Vector2(40.25,29.36),Vector2(37.12,26.86),Vector2(37.16,19.5)],
	[Vector2(41.32,19.62),Vector2(41.22,16.8),Vector2(39.35,15.45)],
	[Vector2(35.65,32.85),Vector2(37.0,33.15),Vector2(39.76,33.75),Vector2(40.06,29.37),Vector2(36.62,26.2),Vector2(36.79,21.2)],
	[Vector2(34.30,32.8),Vector2(37.0,33.15),Vector2(40.27,33.75),Vector2(40.32,29.),Vector2(37.74,21.7)],
	[Vector2(33.12,18.35),Vector2(35.4,17.95),Vector2(36.87,15.35)],
]
const RUN_DELAYS := [0.,.36,.15,2.58,.63,.92,1.16]
const EXIT_APPROACH := [Vector2(38.10,15.3),Vector2(38.,11.7)]
const DECK_OFFSETS := [Vector2(-1.83,1.22),Vector2(1.73,.88),Vector2(.68,2.52),
	Vector2(-.84,-.14),Vector2(1.13,-.80),Vector2(-2.80,-1.68)]
const FLOOR_OFFSETS := [Vector2(-2.82,1.83),Vector2(2.68,1.30),Vector2(.66,3.52),
	Vector2(-2.13,-.50),Vector2(1.52,-1.32),Vector2(-2.63,-2.27)]
const FALL_ANGLES := [-1.37,1.62,-1.49,-1.72,1.34,1.73]
const STAFF_LINES := [
	"快去设施出口！[color=#7ed2f2]H06[/color] 不认工牌的！",
	"我的 [color=#7ed2f2]OHI-MED[/color] 还在更衣室——",
	"别带东西了！快跑！",
	"这他妈算工伤还是[color=#ff6464]旷工[/color]啊？！",
]
const LIFT_LINES := [
	"[shake]快启动！[/shake]",
	"门合上了[pause=0.4/]……升起来了！",
	"哈[pause=0.3/]……[color=#8ed0b1]安全了。[/color]",
]
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
const STAFF_IDS := [&"evac_1",&"evac_2",&"evac_3",&"evac_4"]
const LIFT_IDS := [&"lift_1",&"lift_2",&"lift_3"]
const RUN_SPEED := 5.75
const RUN_PACE := [1.0,.94,1.04,.97,1.02,.91,1.08]
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const GLANCE_INTERVAL := [2.49,2.73,2.27,2.36,2.54,2.18,2.84]
var world: Node3D
var on_lift := false
var sources: Node2D
var actors: Array[ACTOR] = []
var bridges: Array[Node3D] = []
var performances: Array[PERFORMER] = []
var active_slots: Array[bool] = []
var active_headcount := 0
var crowd_paused := false
var guide_held := false
var helper_pose := preload("res://scripts/levels/chapter_01/guide_shutter_pose.gd").new()
var fall_starts := PackedVector2Array()
var aftermath_settled := false
var paths: Array[Curve2D] = []
var escaped := 0
var crushed := false
var elapsed := 0.
var speech_age := 0.
var fall_age := 0.
var blood_index := 0
var next_line := 0
var speaker := -1
var bubble: SPEECH.BUBBLE
var torch: TORCH
var guide_turn_at := -1.0
var guide_distance := 0.
var has_guided := false
var heard_lines: Dictionary = {}
var staff_speakers: Dictionary = {}
var speech_ends := 0.
var next_bark_at := .075
var caption := ""
var caption_slot := -1
var last_rest_basis := Basis.IDENTITY

func prepare(art, lift: bool) -> void:
	name = "LiftEvacuees" if lift else "EscapingStaff"
	world = art.world
	on_lift = lift
	sources = Node2D.new()
	sources.name = "EvacuationPoseSources"
	sources.process_mode = Node.PROCESS_MODE_DISABLED
	art.physics_root.add_child(sources)
	var layer := CanvasLayer.new()
	layer.name = "EvacuationSpeech"
	layer.layer = 70
	layer.custom_viewport = get_tree().root
	add_child(layer)
	bubble = SPEECH.mount(layer)
	torch = TORCH.new()
	add_child(torch)
	torch.hide()
	if lift:
		process_priority = 60
		var key := SpotLight3D.new()
		key.name = "OverheadMaintenanceLamp"
		add_child(key)
		key.position = Vector3(PLAN.BOSS_MARK.x-3.8,9.5,PLAN.BOSS_MARK.y+2.1)
		key.look_at(Vector3(PLAN.BOSS_MARK.x+.2,0,PLAN.BOSS_MARK.y+1.1))
		key.light_color = Color("dce4eb")
		key.light_energy = 3.5
		key.light_specular = .09
		key.light_indirect_energy = 0.0
		key.light_volumetric_fog_energy = 0.0
		key.spot_range = 18.0
		key.spot_angle = 39.0
		key.shadow_enabled = true
	set_process(false)

func prepare_actor(index: int) -> void:
	var instance := ACTOR_SCENE.instantiate()
	instance.set_script(ACTOR)
	var actor := instance as ACTOR
	actor.name = "Evacuee%d"%(index+1)
	actor.portrait_atlas = PORTRAITS[index]
	actor.engineer = actor.portrait_atlas==ENGINEER
	actor._cached_dream_world = world
	var feet: Vector2 = PLAN.BOSS_MARK+DECK_OFFSETS[index] if on_lift else STAFF_ROUTES[index][0]
	actor.position = feet*world.CELL_PIXELS
	sources.add_child(actor)
	actor.face(Vector2.DOWN if on_lift else feet.direction_to(STAFF_ROUTES[index][1]))
	actor.random.seed = 17713+index*7919
	actor.enemy_blink_time_left = .30+index*.17 if on_lift else RUN_DELAYS[index]+.15+index*.023
	actor.body.modulate = UNIFORM_COLOURS[index]
	actor._sync_enemy_hands_visibility()
	actors.append(actor)
	active_slots.append(true)
	active_headcount = actors.size()
	var bridge: Node3D = world._spawn_depth_bridge(actor,[^"CharacterVisual"])
	bridge.reparent(self,true)
	bridge.ground_surface_height = .022
	bridges.append(bridge)
	if on_lift:
		_add_performance(actor, bridge, index)
	if not on_lift:
		var path := Curve2D.new()
		var lane := Vector2((index-(PORTRAITS.size()-1)*.5)*.27,0)
		for point: Vector2 in STAFF_ROUTES[index]:
			path.add_point(point)
		for point: Vector2 in EXIT_APPROACH:
			path.add_point(point+lane)
		path.add_point(PLAN.PASSAGES[PLAN.Visit.STAFF].at+lane+Vector2.UP*.35)
		path.get_baked_length()
		paths.append(path)

func _add_performance(actor: ACTOR, bridge: Node3D, index: int) -> void:
	var performer := PERFORMANCE_SCENE.instantiate() as PERFORMER
	performer.name = "EvacueeArt%d" % (index + 1)
	performer.externally_driven = true
	performer.skin = SKINS[actor.portrait_atlas]
	performer.style = index as PERFORMER.Style
	add_child(performer)
	performer.hide()
	performer.card.pixel_size = actor.base_visual_scale.y / 32.0
	performer.card.layers = bridge.CHARACTER_VISUAL_LAYER
	for key in [&"character_light_scale", &"character_emission_strength", &"actor_pixel_rim_enabled",
			&"actor_pixel_rim_strength", &"actor_pixel_rim_width", &"actor_pixel_rim_backscatter"]:
		var value: Variant = bridge.lit_material.get_shader_parameter(key)
		if value != null:
			performer.material.set_shader_parameter(key, value)
	# Keep the floor authority on the actor. The animated card owns the only shadow.
	bridge.actor_sprite.layers = 0
	bridge.shadow_proxy_enabled = false
	if is_instance_valid(bridge.shadow_proxy):
		bridge.shadow_proxy.hide()
	if is_instance_valid(bridge.volume_shadow):
		bridge.volume_shadow.hide()
	bridge.set_room_presentation_active(false)
	for part in [actor.head, actor.body, actor.left_hand, actor.right_hand, actor.left_leg, actor.right_leg]:
		part.hide()
	if actor.safety_helmet != null and is_instance_valid(actor.safety_helmet.sprite):
		actor.safety_helmet.sprite.hide()
	performances.append(performer)

func apply_scientist_headcount(scientist_alive: bool) -> void:
	var optional: Array = OPTIONAL_LIFT_SLOTS if on_lift else OPTIONAL_STAFF_SLOTS
	active_slots.resize(actors.size())
	active_headcount = 0
	for i in actors.size():
		var keep := scientist_alive or not (i in optional)
		active_slots[i] = keep
		if keep:
			active_headcount += 1
			if not on_lift:
				if i==GUIDE and guide_held:
					hold_guide(true)
					continue
				if not actors[i].visible and elapsed <= 0.0:
					actors[i].show()
					bridges[i].show()
					bridges[i].set_room_presentation_active(true)
			else:
				actors[i].show()
				bridges[i].show()
		else:
			actors[i].hide()
			bridges[i].hide()
			bridges[i].set_room_presentation_active(false)
			if i < performances.size() and is_instance_valid(performances[i]):
				performances[i].hide()


func _is_slot_active(index: int) -> bool:
	return index >= 0 and index < active_slots.size() and active_slots[index]


func get_active_headcount() -> int:
	return active_headcount


func hold_guide(held: bool) -> void:
	if on_lift or actors.size()<=GUIDE: return
	guide_held = held
	actors[GUIDE].visible = not held
	bridges[GUIDE].visible = not held
	bridges[GUIDE].set_room_presentation_active(not held)

func set_crowd_paused(paused: bool) -> void:
	crowd_paused = paused
	if paused:
		hide_speech()
		if not on_lift and not world.blockout.transfer.crossed:
			for i: int in CLINIC_START:
				if _is_slot_active(i): actors[i].position = CLINIC_START[i]*world.CELL_PIXELS
	elif helper_pose.applied:
		helper_pose.release(actors[HELPER])

func _wait_for_release(delta: float) -> void:
	var bay: TRANSFER = world.blockout.transfer
	var helper := actors[HELPER]
	helper.pose_escape_run(Vector2.LEFT,0.,false)
	if not bay.returning:
		helper_pose.sample(helper,bridges[HELPER],world.camera_3d,bay,1.,bay.support_grips)
	else:
		helper_pose.release(helper)
	for i: int in CLINIC_START:
		if not _is_slot_active(i): continue
		var actor := actors[i]
		var spot: Vector2 = STAFF_ROUTES[i][0]
		var feet: Vector2 = actor.position/world.CELL_PIXELS
		var toward := feet.direction_to(spot)
		feet = feet.move_toward(spot,GAIT.WORLD_WALK_SPEED*delta)
		actor.position = feet*world.CELL_PIXELS
		var walking := feet.distance_to(spot)>.01
		var distance: float = feet.distance_to(CLINIC_START[i])
		var facing := toward if walking else feet.direction_to(Vector2(38.04,34.))
		actor.pose_escape_run(facing,distance*TAU/GAIT.route_distance(false),walking,toward,false)


func activate() -> void:
	var alive := not bool(world.staff_story.scientist_killed) if is_instance_valid(world) else true
	YARN.set_var("scientist_alive", alive)
	apply_scientist_headcount(alive)
	set_process(true)
	if on_lift and crushed:
		sync_deck_art(world.camera_3d)

func deactivate() -> void:
	hide_speech()
	set_process(false)
	if on_lift:
		for performer in performances: performer.hide()

func sync_deck_art(camera: Camera3D) -> void:
	if not on_lift or not is_processing(): return
	for i in performances.size():
		var performer := performances[i]
		var bridge := bridges[i]
		performer.visible = _is_slot_active(i) and actors[i].visible and bridge.is_visible_in_tree()
		if not performer.visible: continue
		performer.global_position = bridge._character_ground()
		performer.align_to_camera(camera)

func _process(delta: float) -> void:
	if crushed:
		_present_aftermath(delta)
		return
	if not on_lift:
		for actor in actors:
			if is_instance_valid(actor) and actor.visible:
				actor.rest_clock += delta
	if crowd_paused and not on_lift:
		_wait_for_release(delta)
		for i in actors.size():
			if _is_slot_active(i) and is_instance_valid(actors[i]) and actors[i].visible:
				actors[i]._update_enemy_blink(delta)
		return
	elapsed += delta
	if not on_lift:
		_run_to_exit(delta)
	else:
		for i in actors.size():
			if _is_slot_active(i):
				_pose_lift(actors[i],i,delta)
		sync_deck_art(world.camera_3d)
	if actors.size()>GUIDE and _is_slot_active(GUIDE) and actors[GUIDE].visible:
		var guide := actors[GUIDE]
		var feet: Vector2 = guide.position/world.CELL_PIXELS
		var target := PLAN.LIFT_ENTRY if on_lift else EXIT_APPROACH[0]
		var direction: Vector2 = feet.direction_to(target).rotated(sin(elapsed*2.45)*(.19 if on_lift else .28))
		if on_lift and guide_turn_at >= 0.0:
			var towards_rei := feet.direction_to(world._feet())
			direction = direction.slerp(towards_rei,smoothstep(0.,.34,elapsed-guide_turn_at))
		if not on_lift and feet.y<16. and world._feet().y>16.2:
			direction = feet.direction_to(world._feet())
		var grip: Vector3 = performances[GUIDE].right_grip_world() if on_lift else bridges[GUIDE].get_attached_part_world_position(guide.right_hand)
		if on_lift and guide_turn_at>=0.:
			grip.y -= .28*smoothstep(.2,.85,elapsed-guide_turn_at)
		torch.carry(grip,direction,bridges[GUIDE]._character_ground().y)
		torch.show()
	else:
		torch.hide()
	if not on_lift or speech_age>0. or world._feet().y<=PLAN.LIFT_ENTRY.y+5.5:
		speech_age += delta
	_update_speech()
	if not on_lift and escaped >= active_headcount:
		deactivate()

func _run_to_exit(delta: float) -> void:
	for i in actors.size():
		if not _is_slot_active(i): continue
		var actor := actors[i]
		if not actor.visible: continue
		var path := paths[i]
		var running_age := maxf(elapsed-RUN_DELAYS[i],0.)
		var distance: float = running_age*RUN_SPEED*RUN_PACE[i]
		var holding := false
		if i==GUIDE:
			var wait_at := path.get_baked_length()-4.8
			if running_age>0.: guide_distance += delta*RUN_SPEED*RUN_PACE[i]
			if world._feet().y>16.2 and guide_distance>=wait_at:
				guide_distance = wait_at
				holding = true
			distance = guide_distance
		if distance>=path.get_baked_length():
			actor.position = path.sample_baked(path.get_baked_length())*world.CELL_PIXELS
			actor.hide()
			bridges[i].hide()
			bridges[i].set_room_presentation_active(false)
			escaped += 1
			continue
		var feet := path.sample_baked(distance)
		var toward := feet.direction_to(path.sample_baked(distance+.24))
		actor.position = feet*world.CELL_PIXELS
		var shoulder := signf(toward.x) if absf(toward.x)>.18 else float(1-2*(i%2))
		var glance := fposmod(running_age,GLANCE_INTERVAL[i])<.47
		var facing := Vector2(shoulder*.63,.81) if glance or holding else toward
		var phase: float = distance * world.CELL_PIXELS * TAU / GAIT.RUN_DISTANCE + i * 1.73
		actor.pose_escape_run(facing,phase,distance>0. and not holding,toward)
		var pumping := sin(phase) if distance>0. and not holding else 0.
		actor.body_pivot.position.y = actor.body_pivot_base_position.y+float(i%3)*.35
		actor.body_pivot.rotation = -.075+float(i%4)*.030+pumping*.023
		actor.left_hand.rotation = pumping*.20
		actor.right_hand.rotation = -pumping*.22
		match i%4:
			0:
				actor.right_hand.position += Vector2(2.0,-3.1+pumping*.8)
			1:
				actor.left_hand.position += Vector2(3.1,-3.6)
			2:
				actor.right_hand.position += Vector2(-1.4,-4.1-pumping+sin(elapsed*4.)*.75)
			3:
				actor.left_hand.position += Vector2(1.7,-8.9+pumping*.8)
		if not actor.facing_back or actor.enemy_blink_phase!=0:
			actor._update_enemy_blink(delta)

func _pose_lift(actor: ACTOR, index: int, delta: float) -> void:
	var performer := performances[index]
	var beat: float = world.boarding.elapsed if is_instance_valid(world.boarding) else -1.0
	var state: StringName = &"wait"
	var look_right := index in [0,3]
	if beat < 0.0:
		if index in [3,5]: state = &"rear"
	elif beat < 1.9:
		if index in [0,3] and beat > .43+.11*index: state = &"signal"
		if index == 5: state = &"rear"
	elif beat < 4.08:
		state = &"signal" if index == 1 else &"ride"
	elif beat < 5.15+.045*index:
		state = &"ride"
	else:
		state = &"relief"
		if index == GUIDE: look_right = true
		var mech = world.blockout.mech
		if world.boarding.elapsed > world.boarding.DROP and is_instance_valid(mech) and mech.visible and mech.position.y < (2.0 if index == GUIDE else 4.4+index*.20):
			state = &"flinch"
	performer.eyes = PERFORMER.Eyes.HALF if state == &"relief" and index == GUIDE and beat < 6.55 else PERFORMER.Eyes.AUTO
	performer.face_right = look_right
	actor.character_visual.scale.x = -absf(actor.base_visual_scale.x) if look_right else absf(actor.base_visual_scale.x)
	performer.play(state)
	performer.advance(delta)

func _in_view(index: int) -> bool:
	if not _is_slot_active(index) or not actors[index].visible or not bridges[index].is_visible_in_tree(): return false
	var camera: Camera3D = world.camera_3d
	var head: Vector3 = performances[index].card.global_position if on_lift else bridges[index].get_status_mark_world_position()
	return not camera.is_position_behind(head) and camera.get_viewport().get_visible_rect().grow(-6.).has_point(camera.unproject_position(head))

func _live_staff_line(idx: int) -> String:
	return YARN.get_line_text(YARN.CHAPTER_ONE,&"Chapter1_04_FreightWork",STAFF_IDS[idx],STAFF_LINES[idx])

func _live_lift_line(idx: int) -> String:
	return YARN.get_line_text(YARN.CHAPTER_ONE,&"Chapter1_05_ElevatorBoss",LIFT_IDS[idx],LIFT_LINES[idx])

func _staff_bark() -> void:
	next_bark_at = speech_age+.09
	var feet: Vector2 = world._feet()
	var regular_line := ""
	for line_index: int in [0,1,3]:
		var candidate := _live_staff_line(line_index)
		if not heard_lines.has(candidate):
			regular_line = candidate
			break
	var nearest := -1
	var best := 10.5*10.5
	for i in actors.size():
		if not _is_slot_active(i): continue
		if i!=GUIDE and regular_line.is_empty(): continue
		if staff_speakers.has(i) or elapsed<RUN_DELAYS[i]+.13 or not _in_view(i): continue
		var distance := feet.distance_squared_to(actors[i].position/world.CELL_PIXELS)
		if distance>10.5*10.5: continue
		if i!=GUIDE and distance>best: continue
		nearest = i
		best = distance
		if i==GUIDE: break
	if nearest<0: return
	if nearest==GUIDE:
		has_guided = true
		_say(nearest,_live_staff_line(2),2.35)
	else:
		_say(nearest,regular_line,2.45)

func say_lift_line(index: int, duration: float) -> void:
	if not on_lift or crushed: return
	if index == GUIDE: guide_turn_at = elapsed
	_say(index,_live_lift_line(index),duration)

func _say(index: int, line: String, duration: float) -> void:
	caption = line
	caption_slot = -1
	speaker = index
	next_line += 1
	heard_lines[line] = true
	staff_speakers[index] = true
	speech_ends = speech_age+duration
	next_bark_at = speech_ends+.12
	spoke.emit(index,line)

func _update_speech() -> void:
	if speaker>=0 and speech_age>=speech_ends: hide_speech()
	if not on_lift and next_line<STAFF_LINES.size() and speech_age>=next_bark_at:
		_staff_bark()
	if speaker<0: return
	if not _in_view(speaker):
		bubble.hide()
		return
	var camera: Camera3D = world.camera_3d
	var at: Vector3 = performances[speaker].card.global_position if on_lift else bridges[speaker].get_status_mark_world_position()
	var point := camera.unproject_position(at)
	var hud_point := _to_caption_canvas(camera,point)
	bubble.present_employee_line(hud_point,caption)
	if on_lift: _keep_caption_clear(camera)

func _to_caption_canvas(camera: Camera3D, point: Vector2) -> Vector2:
	return SPEECH.to_canvas(point, camera.get_viewport().get_visible_rect().size, get_tree().root.get_visible_rect().size, world)

func face_bounds(camera: Camera3D, index: int) -> Rect2:
	var card := performances[index].card
	var p := card.pixel_size
	# Inclusive of the brim, hair and chin through every registered standing pose.
	var a := _to_caption_canvas(camera,camera.unproject_position(card.to_global(Vector3(-16,21,0)*p)))
	var b := _to_caption_canvas(camera,camera.unproject_position(card.to_global(Vector3(16,-11,0)*p)))
	return Rect2(a,b-a).abs()

func _keep_caption_clear(camera: Camera3D) -> void:
	var faces: Array[Rect2] = []
	for i in actors.size():
		if _is_slot_active(i):
			faces.append(face_bounds(camera,i).grow(2.0))
	var face := face_bounds(camera, speaker).grow(2.0)
	var panel := bubble.size
	var centre := face.get_center()
	var offset := (face.size+panel)*.5+Vector2(4,5)
	# Keep the same side of the speaker until it would place text across a face.
	var targets := [Vector2(offset.x,2),Vector2(-offset.x,2),Vector2(0,-offset.y),Vector2(0,offset.y),
		Vector2(offset.x,-offset.y),Vector2(-offset.x,-offset.y),Vector2(offset.x,offset.y),Vector2(-offset.x,offset.y)]
	# The neighbouring workers also wear yellow hats. Keep the relief line
	# under the torch carrier, then move sideways only if it would cover a face.
	if speaker==GUIDE:
		targets.push_front(Vector2(0,offset.y+8.))
	var best_area := INF
	var winner := Vector2.ZERO
	var viewport_size := DreamDialogueBubble.SCREEN_SIZE
	for step in targets.size():
		var index := posmod(maxi(caption_slot,0)+step,targets.size())
		var corner: Vector2=(centre+targets[index]-panel*.5).clamp(Vector2.ONE*11.0,viewport_size-panel-Vector2.ONE*11.0).round()
		var region := Rect2(corner,panel)
		var covered := 0.
		for other in faces: covered+=region.intersection(other).get_area()
		if covered<best_area:
			best_area=covered
			winner=corner
			if covered==0.0:
				caption_slot=index
				break
	bubble.present_hint(winner+Vector2(panel.x*.5,panel.y+bubble.speech_style.space_above),caption)

func hide_speech() -> void:
	speaker = -1
	bubble.dismiss(0.)

func hit_by_crawler() -> void:
	if not on_lift or crushed: return
	crushed = true
	hide_speech()
	torch.release(Vector3(PLAN.BOSS_MARK.x+2.32,.10,PLAN.BOSS_MARK.y+3.99))
	fall_starts.clear()
	for i in actors.size():
		var actor := actors[i]
		var performer := performances[i]
		fall_starts.append(actor.position)
		if not _is_slot_active(i):
			actor.hide()
			performer.hide()
			continue
		var final_at: Vector2 = (PLAN.BOSS_MARK + FLOOR_OFFSETS[i]) * world.CELL_PIXELS
		var travel: Vector2 = (final_at - actor.position) / world.CELL_PIXELS
		var depth_parent := bridges[i].get_parent_node_3d()
		performer.global_position = bridges[i]._character_ground()
		performer.fall_to(performer.global_position + depth_parent.global_basis * Vector3(travel.x, 0, travel.y), FALL_ANGLES[i])
		actor.dead = true
		actor.current_health = 0
		actor.death_landed = false
		actor.death_pool_spawned = true
		actor.corpse_bleed_spawned = true
	set_process(true)

func _present_aftermath(delta: float) -> void:
	fall_age += delta
	var camera: Camera3D = world.camera_3d
	if not aftermath_settled or camera.global_basis != last_rest_basis:
		aftermath_settled = true
		for i in performances.size():
			if not _is_slot_active(i):
				performances[i].hide()
				continue
			var performer := performances[i]
			performer.advance(delta)
			var end: Vector2 = (PLAN.BOSS_MARK + FLOOR_OFFSETS[i]) * world.CELL_PIXELS
			actors[i].position = fall_starts[i].lerp(end, performer.fall_fraction)
			actors[i].death_landed = performer.landed
			aftermath_settled = aftermath_settled and performer.settled
		sync_deck_art(camera)
		last_rest_basis = camera.global_basis
	while blood_index < actors.size() and not _is_slot_active(blood_index):
		blood_index += 1
	if blood_index < actors.size() and fall_age >= 2.12+blood_index*.075:
		var actor := actors[blood_index]
		world.spawn_death_blood_pool(actor.global_position,0,.56,false,FLOOR_OFFSETS[blood_index].normalized())
		blood_index += 1
