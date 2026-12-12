extends SceneTree
const CAST := preload("res://scenes/story/pixel_actor.tscn")
const ACTOR := preload("res://scripts/story/pixel_actor_performance.gd")
const M := preload("res://scripts/story/pixel_actor_stage_motion.gd")
const CLIPS := [&"jump",&"wave",&"gun_breathe",&"gun_ready_up"]
var actor: ACTOR
var cam := Camera3D.new()
var total := 0
var failed := 0
var profiles := 0
var context := ""
func _initialize() -> void: call_deferred("run")

func check(pass_: bool, label: String) -> void:
	total += 1
	if not pass_:
		failed += 1
		if failed <= 12: print("FAIL ",context," ",label)

func tick(dt: float) -> void:
	actor.advance(dt)
	actor.align_to_camera(cam)

func reset_stand() -> void:
	actor.reset_pose()
	actor.play(&"stand")
	tick(0.0)

func world_hand(left: bool) -> Vector3:
	var h := actor.glove_centres
	return actor.pixel_to_world(Vector2(h.x,h.y) if left else Vector2(h.z,h.w))

func run_case(fps: int) -> void:
	profiles += 1
	context = str([actor.skin,actor.style,actor.face_away,actor.face_right,fps])
	var dt := 1.0/fps
	reset_stand()
	var foot := actor.global_position
	var resting := actor.glove_centres
	var pixel := actor.card.pixel_size
	var deepest := 0.0
	var highest := 0.0
	var landing := 0.0
	var airborne := 0.0
	var different_feet := 0.0
	actor.play(&"jump")
	for i in ceili(1.48*fps):
		tick(dt)
		if actor.air_pixels>.001: airborne+=dt
		highest=maxf(highest,actor.air_pixels)
		var p := actor.stage_motion.posture
		if i*dt<.27: deepest=maxf(deepest,p.x)
		if i*dt>.88: landing=maxf(landing,p.x)
		different_feet=maxf(different_feet,absf(p.y-p.z))
	check(deepest>3.0 and highest>16.9 and landing>2.9 and absf(airborne-(M.TOUCHDOWN-M.TAKEOFF))<dt+.00001,"load, visible apex, flight duration, landing")
	check(different_feet>1.4 and actor.global_position.distance_to(foot)<.000001,"straight boots move independently above an unmoving ground mark")
	check(actor.action==&"stand" and actor.air_pixels==0.0 and actor.glove_centres.distance_to(resting)<.008,"jump settles into the original stand")

	reset_stand()
	var moving_left := actor.style==ACTOR.Style.LEFT_HANDED
	var relaxed := world_hand(not moving_left)
	var max_passive := 0.0
	var min_y := INF
	var min_x := INF
	var max_x := -INF
	var open_ticks := 0
	actor.play(&"wave")
	for i in ceili(2.34*fps):
		tick(dt)
		var h:=actor.glove_centres
		var palm:=Vector2(h.x,h.y) if moving_left else Vector2(h.z,h.w)
		min_y=minf(min_y,palm.y)
		if actor.action==&"wave" and actor._action_time>.45 and actor._action_time<1.48:
			min_x=minf(min_x,palm.x);max_x=maxf(max_x,palm.x)
			if actor.stage_motion.palm_column==(4 if moving_left else 5): open_ticks+=1
		max_passive=maxf(max_passive,world_hand(not moving_left).distance_to(relaxed)/pixel)
	check(min_y<19.1 and max_x-min_x>2.5 and open_ticks>fps*.88,"one palm opens and sweeps at head height")
	check(max_passive<.001 and actor.action==&"stand" and actor.glove_centres.distance_to(resting)<.005,"other glove stays at its mark; wave returns to the same two grips")

	reset_stand()
	actor.play(&"gun_breathe")
	var low := 0.0
	var high := -INF
	var slip := 0.0
	var origin := actor.pixel_to_world(Vector2(24,45))
	for i in 4*fps:
		tick(dt)
		if i>=fps:
			var lift: Vector4 = actor.material.get_shader_parameter(&"breath_pose")
			low=minf(low, -lift.x)
			high=maxf(high, -lift.x)
		var actual:Vector2=actor.material.get_shader_parameter("prop_pivot")
		slip=maxf(slip,actor.pixel_to_world(actual).distance_to(world_hand(not moving_left))/pixel)
	check(high - low > .75 and actor.pixel_to_world(Vector2(24,45)).distance_to(origin)<.001*pixel,"idle chest moves on the Spine curve with both soles planted")
	check(slip<.001 and actor.stage_motion.draw_amount==1.0 and actor.action==&"gun_breathe","the original game prop remains pinned to the actual visible glove")
	var previous := world_hand(not moving_left)
	var last_angle := actor.stage_motion.barrel_angle
	var max_speed := 0.0
	var max_pitch := 0.0
	var lowest_draw := 1.0
	var reached_up := false
	var reverse_high := 0.0
	for clip in [&"gun_ready_up",&"gun_breathe",&"gun_ready_up"]:
		actor.play(clip)
		for tick_no in ceili(.83*fps):
			tick(dt)
			var hand := world_hand(not moving_left)
			var theta := actor.stage_motion.barrel_angle
			max_speed=maxf(max_speed,hand.distance_to(previous)/pixel/dt)
			max_pitch=maxf(max_pitch,absf(theta-last_angle)/dt)
			var actual:Vector2=actor.material.get_shader_parameter("prop_pivot")
			slip=maxf(slip,actor.pixel_to_world(actual).distance_to(hand)/pixel)
			lowest_draw=minf(lowest_draw,actor.stage_motion.draw_amount)
			previous=hand;last_angle=theta
		if clip==&"gun_ready_up": reached_up=actor.stage_motion.raised==1.0 and rad_to_deg(last_angle)>74
		else: reverse_high=actor.stage_motion.raised
	check(reached_up and reverse_high==0.0 and lowest_draw==1.0 and slip<.001,"raise, breathe, lower and raise without detaching the prop")
	check(max_speed<28.0 and max_pitch<6.0,"a pose change preserves both the grip and the angular path")
	actor.play(&"stand")
	for i in fps: tick(dt)
	check(not actor.stage_motion.active and actor.material.get_shader_parameter("prop_reveal")==0.0 and actor.glove_centres.distance_to(resting)<.005,"return to an unarmed stand")
	actor.play(&"gun_ready_up");tick(.85)
	actor.play(&"contact");tick(.07)
	check(actor.action==&"contact" and actor.material.get_shader_parameter("prop_reveal")==0.0 and actor.material.get_shader_parameter("stage_posture")==Vector3.ZERO,"a fall interruption clears the prop presentation")
	actor.reset_pose();actor.play(&"stand");tick(0)
	actor.global_position=foot

func run() -> void:
	if AudioServer.get_driver_name()!="Dummy" or not AudioServer.is_bus_mute(0): quit(2);return
	root.add_child(cam)
	cam.position=Vector3(0,2,7)
	cam.look_at(Vector3(0,.56,0))
	cam.make_current()
	actor=CAST.instantiate() as ACTOR
	actor.externally_driven=true
	root.add_child(actor)
	for clip in CLIPS: check(actor.ACTIONS.has_animation(clip),str(clip))
	await process_frame
	for skin in 3:
		actor.skin=skin
		for style in 6:
			actor.style=style
			for view in 4:
				actor.face_right=view in [1,2];actor.face_away=view>=2
				for fps in [30,60,120]: run_case(fps)
	print("Stage gesture checks ",total-failed,"/",total," across ",profiles," profiles, including both handednesses and facing directions.")
	actor.queue_free();await process_frame;quit(1 if failed else 0)
