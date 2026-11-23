extends SceneTree
## Checks the public worker library without constructing a chapter, enemy, or depth bridge.
const WORKER := preload("res://scripts/story/pixel_actor_performance.gd")
const SCENE := preload("res://scenes/story/pixel_actor.tscn")
const CLIPS := [&"wait", &"signal", &"ride", &"relief", &"flinch", &"contact", &"rest", &"rear"]
var failed := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(message)

func run() -> void:
	if AudioServer.get_driver_name() != "Dummy" and not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
		quit(2)
		return
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 4, 7)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	var cast: Array[WORKER] = []
	for skin in 3:
		for style in 6:
			var worker := SCENE.instantiate() as WORKER
			worker.skin = skin as WORKER.Costume
			worker.style = style as WORKER.Style
			worker.externally_driven = true
			worker.position = Vector3(style, 0.22, skin)
			stage.add_child(worker)
			cast.append(worker)
			worker.advance(1.0 / 60.0)
			worker.align_to_camera(camera)
			check(worker.registered_hands.size() == 6 and worker.eye_cell >= 0, "registered "+str([skin, style]))
			for name: StringName in CLIPS:
				check(worker.animation.has_animation(name), "native clip "+name)
			for name: StringName in [&"signal", &"ride", &"relief", &"flinch", &"rear", &"wait"]:
				worker.play(name)
				for frame in 4: worker.advance(1.0 / 60.0)
				var pose := CLIPS.find(name)
				var authored: PackedVector4Array = WORKER.ACTIONS.get_animation(name).track_get_key_value(1, 0)
				check(worker.pose_index == pose and worker.registered_hands[style] == authored[style], "changed to "+name)
			worker.eyes = WORKER.Eyes.OPEN
			worker.face_right = true
			worker.advance(1.0 / 60.0)
			var cell: Vector3 = worker.material.get_shader_parameter("pose_cell")
			check(cell == Vector3(96, skin * 48, -1), "blink and mirror latch together")
			for frame in 7: worker.advance(1.0 / 60.0)
			check(worker.eye_cell == 0 and worker.card.region_rect == Rect2(0,0,48,48), "static UV while opening eyes")
			var start := worker.global_position
			var target := start + Vector3(0.62, 0.0, -0.20)
			var roll := -1.37 if style % 2 == 0 else 1.62
			worker.fall_to(target, roll)
			worker.fall_to(start + Vector3.ONE, -roll)
			worker.advance(1.0 / 60.0)
			check(worker.action == &"contact" and worker.eye_cell == 2, "first impact holds closed eyes")
			for frame in 40: worker.advance(1.0 / 60.0)
			check(worker.action == &"rest" and worker.settled and worker.global_position.is_equal_approx(target), "fall reached first target")
			for direction: Vector3 in [Vector3(0, 1, 4), Vector3(2, 2, -2), Vector3(-2, 4, 1), Vector3(0.2, 0.4, -2)]:
				camera.global_position = target + direction
				camera.look_at(target)
				worker.align_to_camera(camera)
				var axes := worker.card.global_basis.orthonormalized()
				check(axes.z.dot(camera.global_basis.z) > 0.9999, "corpse faces actual camera")
				var bottom := INF
				for column in [worker.eye_cell, 4, 5]:
					var centre := Vector2(24, 24)
					if column == 4: centre = Vector2(worker.glove_centres.x, worker.glove_centres.y)
					if column == 5: centre = Vector2(worker.glove_centres.z, worker.glove_centres.w)
					for p: Vector2 in WORKER.OUTLINE.CONTOURS[skin][column]:
						bottom = minf(bottom, worker.pixel_to_world(centre + p).y)
				check(absf(bottom - target.y - WORKER.FLOOR_CLEARANCE) < 0.0001, "authored edge meets floor")
			worker.play(&"RESET")
			worker.play(&"signal")
			worker.advance(1.0 / 60.0)
			check(not worker.landed and not worker.settled and is_zero_approx(worker.body_roll), "replay stands from settled pose")
			check(not worker.play(&"missing") and worker.action == &"signal", "invalid name preserves current action")
			worker.face_right = false
			worker.play(&"stand")
			worker.advance(0.0)
			var start_x := worker.position.x
			worker.travel_direction = Vector3.LEFT
			worker.play(&"walk")
			var walk_frames := {}
			for frame in 96:
				worker.advance(1.08 / 96.0)
				walk_frames[worker._step_frame] = true
			var walked := start_x - worker.position.x
			var stride := (8.8/0.60) * worker.card.pixel_size
			check(walk_frames.size() == 32 and absf(walked-stride) < 0.00010,
				"complete planted walking stride " + str([skin,style,walk_frames.size(),walked,stride]))
			worker.advance(0.22)
			var previous := worker.cycle_phase
			worker.play(&"run")
			check(absf(worker.cycle_phase - previous) < 0.0001, "run keeps the leading foot when switching gait")
			start_x = worker.position.x
			var run_frames := {}
			for frame in 96:
				worker.advance(0.48 / 96.0)
				run_frames[worker._step_frame] = true
			check(run_frames.size() == 32 and run_frames.has(63) and absf(start_x - worker.position.x - (11.6/0.30)*worker.card.pixel_size) < 0.0001, "running uses the longer planted stride")
			worker.travel_direction = Vector3.ZERO
			worker.play(&"sit_down")
			worker.advance(0.17)
			var seat_before: Vector2 = worker.material.get_shader_parameter("seat_origin")
			var seated_grips := worker.glove_centres
			worker.play(&"stand_up")
			worker.advance(0.0)
			check(worker.material.get_shader_parameter("seat_origin")==seat_before and worker.glove_centres==seated_grips, "reversing a half-sit keeps the drawing and both hands")
			worker.advance(0.75)
			check(worker.action == &"stand" and worker._step_frame == -1, "rise ends standing")
			worker.play(&"sit_down")
			worker.advance(1.00)
			var data: Script=WORKER.SEATING.DATA
			check(worker.action == &"sit" and worker.material.get_shader_parameter("seat_origin")==WORKER.SEATING.frame_origin(data,skin,worker.eye_cell,data.SIT_END), "sitting holds the registered jacket and boots")
			worker.face_away = true
			worker.advance(0.0)
			check(worker.eye_cell == 3 and worker.material.get_shader_parameter("seat_origin")==WORKER.SEATING.frame_origin(data,skin,3,data.SIT_END), "rear view selects the registered back")
			worker.align_to_camera(camera)
			var planted_hip:=worker.pixel_to_world(WORKER.SEATING.CONTACT)
			worker.play(&"bench_doze")
			worker.advance(3.0)
			worker.align_to_camera(camera)
			check(worker.seating.fatigue>.99 and planted_hip.distance_to(worker.pixel_to_world(WORKER.SEATING.CONTACT))<.0001,"deep nod preserves the seated contact")
			var deepest: Vector2=worker.material.get_shader_parameter("seat_origin")
			worker.play(&"sit")
			check(worker.material.get_shader_parameter("seat_origin")==deepest,"wake starts from the current drawing")
			worker.advance(.60)
			check(worker.action==&"sit" and worker.seating.fatigue==0.0,"wake seated")
			worker.play(&"bench_doze")
			worker.advance(2.75)
			worker.play(&"walk")
			worker.advance(1.67)
			check(worker.action==&"walk" and worker.material.get_shader_parameter("seat_origin").x<0.0,"wake and rise before moving")
			worker.eyes = WORKER.Eyes.AUTO
			for mirror in [false,true]:
				for rear in [false,true]:
					worker.face_right = mirror
					worker.face_away = rear
					worker.reset_pose()
					worker.play(&"stand")
					worker.advance(0)
					worker.align_to_camera(camera)
					var planted := worker.global_position
					var reach := 2*WORKER.OUTLINE.GAIT_FRAMES + WORKER.OUTLINE.SEATED_FRAMES
					worker.play(&"stomp")
					worker.advance(0.47)
					var origin: Vector2 = worker.material.get_shader_parameter("step_origin")
					check(worker._step_frame==reach+16 and origin==Vector2(16*48,(2*skin+int(rear)+WORKER.OUTLINE.STOMP_ROW_OFFSET)*17),"registered striking shoe at full lift")
					worker.advance(0.13)
					check(worker._step_frame==reach and worker.eye_cell==(3 if rear else 2),"strike frame grounded on the correct side")
					worker.advance(0.51)
					check(worker.action==&"stand" and worker.global_position.is_equal_approx(planted),"stomp completes on its original mark")
	var independent := cast[0].material != cast[1].material and cast[0].animation != cast[1].animation
	cast[0].play(&"rest")
	check(independent and cast[0].settled and not cast[1].settled, "per-instance playback, fall and material")
	var appearance := preload("res://scripts/story/pixel_actor_appearance.gd").new()
	appearance.body_atlas = preload("res://art/characters/workers/performance.png")
	appearance.step_atlas = WORKER.STEPS
	appearance.contours = WORKER.OUTLINE
	appearance.atlas_row = 2
	cast[1].custom_appearance = appearance
	cast[1].play(&"walk")
	cast[1].advance(0.1)
	var selected_row: Vector3 = cast[1].material.get_shader_parameter("pose_cell")
	check(selected_row.y == 96 and cast[1]._step_row == 5, "alternate registered skin on the same walk clip")
	cast[1].play(&"sit")
	cast[1].advance(0)
	check(cast[1]._step_frame==78 and not cast[1].play(&"bench_doze"),"old registrations retain their own seated drawing")
	cast[1].custom_appearance=null
	cast[1].play(&"bench_doze")
	cast[1].advance(2.8)
	cast[1].custom_appearance=appearance
	cast[1].advance(0)
	check(cast[1].action==&"sit" and cast[1].material.get_shader_parameter("seat_origin").x<0.0,"changing to an older costume while seated restores its existing pose")
	var automatic := SCENE.instantiate() as WORKER
	automatic.play(&"signal")
	stage.add_child(automatic)
	for frame in 6: await process_frame
	check(automatic.is_processing() and automatic.action == &"signal" and automatic.pose_index == WORKER.Pose.SIGNAL, "standalone scene advances the requested action")
	stage.queue_free()
	await process_frame
	print("Pixel actor actions: ", checks - failed, "/", checks, " (18 skin/style combinations)")
	quit(1 if failed else 0)
