extends SceneTree
## Exercise the live player controller and inspect its eight painted views.
const LAB := preload("res://scenes/testing/GameTestLab.tscn")
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var lab: Control
var world: Node3D
var rei: CharacterBody2D
var bridge: Node3D
var camera: Camera3D
var images := {}

func _initialize() -> void:
	call_deferred("run")

func quiet() -> bool:
	if AudioServer.is_bus_mute(0) and AudioServer.get_driver_name() == "Dummy":
		return true
	AudioServer.set_bus_mute(0, true)
	push_error("Private test profile was not muted")
	quit(8)
	return false

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func frames(count: int) -> void:
	for i in count:
		await process_frame

func physical_key(key: Key, pressed: bool, ctrl_held := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	event.ctrl_pressed = ctrl_held
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func opaque(sprite: Sprite2D) -> Image:
	if not images.has(sprite.texture):
		images[sprite.texture] = sprite.texture.get_image()
	return images[sprite.texture]

func sole(boot: Sprite2D, to_upright: Transform3D) -> float:
	var rect := boot.get_rect()
	var low := -INF
	for corner: Vector2 in [rect.end, Vector2(rect.position.x, rect.end.y)]:
		var point := boot.to_global(corner) - Vector2(bridge.render_viewport.size) * 0.5
		var upright := to_upright * (Vector3(point.x, -point.y, 0.0) / 32.0)
		low = maxf(low, -upright.y * 32.0)
	return low

func foot_follows_hem(boot: Sprite2D, upper: Sprite2D) -> bool:
	var foot := opaque(boot)
	var jacket := opaque(upper)
	var to_upper := upper.global_transform.affine_inverse() * boot.global_transform
	for y in 4:
		for x in foot.get_width():
			if foot.get_pixel(x,y).a < .5:
				continue
			var mapped := to_upper * (Vector2(x+.5,y+.5) + boot.get_rect().position) - upper.get_rect().position
			var texel := Vector2i(mapped.floor())
			for dy in range(-1,2):
				for dx in range(-1,2):
					var p := texel + Vector2i(dx,dy)
					if Rect2i(Vector2i.ZERO,jacket.get_size()).has_point(p) and jacket.get_pixelv(p).a >= .5:
						return true
	return false

func run() -> void:
	if not quiet(): return
	root.get_node("SettingsManager").settings_loaded.connect(quiet)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	lab = LAB.instantiate()
	root.add_child(lab)
	lab.enemies.value = 0
	lab.checks.furniture.button_pressed = false
	while lab.busy or not lab.ready_world: await process_frame
	lab.teleport(1)
	lab.panel.hide()
	world = lab.world
	rei = world.player
	bridge = world.player_depth_bridge
	camera = world.camera_3d
	rei.set_meta(&"aim_direction_override",Vector2.RIGHT)
	rei.invulnerability_left = 0.0
	rei.equip_weapon("",world.config)
	var start := rei.global_position
	rei.reset_physics_interpolation()
	world._update_camera_and_actor_projection(0.0)
	world.set_process(false)
	world.set_physics_process(false)

	var move_heading: Vector2 = rei._camera_relative_movement_input(Vector2.RIGHT)
	var wall := StaticBody2D.new()
	wall.collision_layer = 4
	wall.collision_mask = 0
	wall.position = world.collision_root.to_local(start + move_heading * 243.0)
	wall.rotation = move_heading.angle()
	var guard := CollisionShape2D.new()
	var panel := RectangleShape2D.new()
	panel.size = Vector2(6,110)
	guard.shape = panel
	wall.add_child(guard)
	world.collision_root.add_child(wall)
	await frames(12)
	physical_key(KEY_CTRL, true)
	check(Input.is_action_pressed(&"walk_modifier"),"Physical Ctrl reaches the walk action")
	physical_key(KEY_D, true, true)
	await frames(49)
	var stride: RefCounted = rei.walk_run_pose
	var walk_speed: float = rei._time_locomotion_speed
	var walk_cycles: float = stride.cycles
	check(stride.action==&"walk" and is_equal_approx(walk_speed / rei.movement_speed,.5),"Ordinary Ctrl move walks at half speed")
	var walked := (rei.global_position - start).dot(move_heading)
	check(walked > 46.0 and stride.flight_pixels == 0.0,
		"Walk advances across the floor with no flight (%.2f px)" % walked)
	physical_key(KEY_CTRL, false)
	check(not Input.is_action_pressed(&"walk_modifier"),"Releasing Ctrl clears the modifier")
	await frames(32)
	var run_speed: float = rei._time_locomotion_speed
	check(stride.action==&"run" and run_speed>rei.movement_speed*.99,"Release Ctrl to run at the original maximum speed")
	check(stride.cycles>walk_cycles+.65 and stride.cycles<walk_cycles+1.36,"Walk/run preserves the existing step phase")
	await frames(105)
	var blocked_at := rei.global_position
	var reached := (blocked_at - start).dot(move_heading)
	await frames(20)
	check(stride.action.is_empty() and rei._time_locomotion_speed < .01
		and rei.global_position.distance_to(blocked_at) < .01 and reached > 205.0 and reached < 243.0,
		"Holding move at a real wall stops both steps and displacement (reached %.2f, speed %.2f)" % [
			reached, rei._time_locomotion_speed])
	physical_key(KEY_D, false)
	rei.set_physics_process(false)
	rei.global_position = start + Vector2(110,0)
	world._update_camera_and_actor_projection(0.0)

	var worst_floor_error := 0.0
	var foot_orphans := 0
	var wrong_facing := 0
	var right_tilt := 0.0
	var left_tilt := 0.0
	var max_walk_tilt := 0.0
	var peak_flight := 0.0
	var pose_times: Array[float] = []
	var body_copy: Node2D = bridge.render_root.get_node(^"CharacterVisual")
	var left := body_copy.get_node(^"LeftFoot") as Sprite2D
	var right := body_copy.get_node(^"RightFoot") as Sprite2D
	var upper := body_copy.get_node(^"BodyPivot/Head") as Sprite2D
	for facing in 8:
		var screen_dir := Vector2.from_angle(facing * TAU / 8.0)
		var heading: Vector2 = rei._camera_relative_movement_input(screen_dir)
		rei.set_meta(&"aim_direction_override",heading)
		stride.reset()
		for frame_no in 100:
			var travelled: Vector2 = heading * rei.movement_speed * (0.5 if frame_no<45 else 1.0)
			rei._update_direction_animation(travelled,DT,travelled)
			var started := Time.get_ticks_usec()
			bridge._process(0.0)
			pose_times.append(float(Time.get_ticks_usec()-started)/1000.0)
			var plane: Transform3D = bridge.attachment_sprite.global_transform.affine_inverse() * bridge.actor_sprite.global_transform
			var bottom := maxf(sole(left,plane),sole(right,plane))
			var expected_bottom: float = bridge.viewport_offset.y - float(bridge.render_viewport.size.y) * .5 \
				+ bridge.body_contact_local.y - stride.flight_pixels * rei.character_visual_scale
			worst_floor_error=maxf(worst_floor_error,absf(bottom-expected_bottom))
			if not foot_follows_hem(left,upper) or not foot_follows_hem(right,upper):
				foot_orphans += 1
			if (upper.texture as AtlasTexture).region != ATLAS.upper_region(facing,rei.player_head_frame_index):
				wrong_facing += 1
			var angle := rad_to_deg(stride.card_pose.get_rotation())
			if frame_no<45: max_walk_tilt=maxf(max_walk_tilt,absf(angle))
			if frame_no>60:
				right_tilt=maxf(right_tilt,angle)
				left_tilt=minf(left_tilt,angle)
				peak_flight=maxf(peak_flight,stride.flight_pixels)
	check(worst_floor_error < 0.01,"Shoes are pinned to the floor or the exact library flight height (%.4f px)" % worst_floor_error)
	check(foot_orphans == 0,"Both trouser strips stay under the original coat across all eight painted views (%s failures)" % foot_orphans)
	check(wrong_facing == 0,"Running preserves all eight authored faces and blinks")
	check(left_tilt < -6.5 and right_tilt > 6.5 and max_walk_tilt < 2.2 and peak_flight > 3.3,
		"Running leans into the direction of movement and has two flight phases")
	rei.equip_weapon("basic",world.config)
	rei.set_meta(&"aim_direction_override",Vector2.RIGHT)
	var backwards: Vector2 = Vector2.LEFT * rei.movement_speed
	var muzzle_error := 0.0
	var direction_error := 0.0
	for frame_no in 60:
		rei._update_held_weapon_aim()
		rei._update_direction_animation(backwards, DT, backwards)
		bridge._process(0.0)
		var gun := bridge.weapon_capture_root.get_node(^"WeaponRoot") as Node2D
		var marker := gun.get_node(rei.weapon_root.get_path_to(rei.projectile_origin)) as Node2D
		var point := marker.global_position - Vector2(bridge.layer_viewports[0].size)*.5
		var drawn: Vector3 = bridge.weapon_sprite.global_transform * (Vector3(point.x,-point.y,0)/32.0)
		var shot: Dictionary = bridge.get_weapon_visual_snapshot(rei.projectile_origin.global_position)
		var onscreen := camera.unproject_position(drawn)
		muzzle_error=maxf(muzzle_error,onscreen.distance_to(camera.unproject_position(shot.world_origin)))
		var handle := gun.get_node(^"HandAnchor") as Node2D
		var heading := handle.global_transform.x.normalized()
		var projected: Vector3 = bridge.weapon_sprite.global_basis * Vector3(heading.x,-heading.y,0)
		var barrel := camera.unproject_position(drawn+projected)-onscreen
		var weapon_end: Vector3 = shot.world_origin + world.global_basis.x
		var expected := camera.unproject_position(weapon_end)-onscreen
		direction_error = maxf(direction_error,absf(barrel.angle_to(expected)))
	check(muzzle_error < .08 and direction_error < .025,"Backpedal keeps visible barrel and real shot aligned")
	rei.dashing = true
	bridge._process(0.0)
	check(bridge._player_stride == null and not rei.supports_walk_run_pose(),"Dive/roll takes priority immediately")
	rei.dashing = false
	pose_times.sort()
	print("PLAYER WALK/RUN checks=",checks," failures=",failures," walk=",walk_speed," run=",run_speed,
		" poses=",pose_times.size()," capture_cpu_p95_ms=",pose_times[int(pose_times.size()*.95)],
		" floor_error_px=",worst_floor_error," muzzle_error_px=",muzzle_error," direction_error_deg=",rad_to_deg(direction_error))
	lab.free()
	await process_frame
	await create_timer(.25).timeout
	quit(0 if failures==0 else 2)
