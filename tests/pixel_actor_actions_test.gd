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
			check(cell.z < 0 and worker.spine_view.rig.eyes == &"closed", "blink and mirror latch together")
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
				var rig := worker.spine_view.rig
				var signed_roll := -worker.card_roll if worker.face_right else worker.card_roll
				var end := rig.ink_bounds_rotated(signed_roll+rig.rotation).end.y
				var distance := (rig.position-Vector2(48,48)).rotated(signed_roll).y + end
				var bottom := worker.card.global_position - camera.global_basis.y * distance *worker.card.pixel_size
				check(absf(bottom.y - target.y - WORKER.FLOOR_CLEARANCE) < .0001,"rotated mesh silhouette touches the floor")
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
				walk_frames[worker.spine_view.cell_socket(&"foot_l").snapped(Vector2(.05,.05))] = true
			var walked := start_x - worker.position.x
			var stride := (8.8/0.60) * worker.card.pixel_size
			check(walk_frames.size() >= 32 and absf(walked-stride)<.0001,
				"complete planted walking stride " + str([skin,style,walk_frames.size(),walked,stride]))
			worker.advance(0.22)
			var previous := worker.cycle_phase
			worker.play(&"run")
			check(absf(worker.cycle_phase - previous) < 0.0001, "run keeps the leading foot when switching gait")
			start_x = worker.position.x
			var run_frames := {}
			for frame in 96:
				worker.advance(0.48 / 96.0)
				run_frames[worker.spine_view.cell_socket(&"foot_l").snapped(Vector2(.05,.05))] = true
			check(run_frames.size()>=32 and absf(start_x-worker.position.x-(11.6/.30)*worker.card.pixel_size)<.0001,"running uses the longer planted stride")
			worker.travel_direction = Vector3.ZERO
			worker.play(&"sit_down")
			worker.advance(0.17)
			var seat_before := worker.spine_view.cell_socket(&"foot_r")
			var seated_grips := worker.glove_centres
			worker.play(&"stand_up")
			worker.advance(0.0)
			check(worker.spine_view.cell_socket(&"foot_r").is_equal_approx(seat_before) and worker.glove_centres.is_equal_approx(seated_grips),"reversing half-sit keeps shoes and hands registered")
			worker.advance(0.75)
			check(worker.action == &"stand" and worker._step_frame == -1, "rise ends standing")
			worker.play(&"sit_down")
			worker.advance(1.00)
			check(worker.action==&"sit" and worker.spine_view.cell_socket(&"hips").is_equal_approx(WORKER.SEATING.CONTACT), "seated pelvis meets chair")
			worker.face_away = true
			worker.advance(0.0)
			check(worker.eye_cell==3 and worker.spine_view.rig.facing==&"back","rear view selects registered skin back")
			worker.align_to_camera(camera)
			var planted_hip:=worker.pixel_to_world(WORKER.SEATING.CONTACT)
			worker.play(&"bench_doze")
			worker.advance(3.0)
			worker.align_to_camera(camera)
			check(worker.seating.fatigue>.99 and planted_hip.distance_to(worker.pixel_to_world(WORKER.SEATING.CONTACT))<.0001,"deep nod preserves the seated contact")
			var deepest := worker.spine_view.cell_socket(&"head")
			worker.play(&"sit")
			check(worker.spine_view.cell_socket(&"head").is_equal_approx(deepest),"wake starts from current head pose")
			worker.advance(.60)
			check(worker.action==&"sit" and worker.seating.fatigue==0.0,"wake seated")
			worker.play(&"bench_doze")
			worker.advance(2.75)
			worker.play(&"walk")
			worker.advance(1.67)
			check(worker.action==&"walk" and worker.spine_view.rig.clip==&"walk","wake and rise before moving")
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
					var boot := worker.spine_view.cell_socket(&"foot_r").y
					worker.play(&"stomp")
					worker.advance(.47)
					check(worker.spine_view.cell_socket(&"foot_r").y < boot-3.5,"striking boot lifts")
					worker.advance(.13)
					check(absf(worker.spine_view.cell_socket(&"foot_r").y-boot)<1 and worker.eye_cell==(3 if rear else 2),"striking boot returns to the ground")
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
