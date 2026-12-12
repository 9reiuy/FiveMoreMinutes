extends SceneTree

const DINER := preload("res://scenes/preview/rooftop_diner.tscn")
const STORAGE := "res://scenes/levels/prologue/PrologueWorld.tscn"
const BLOCK := preload("res://scripts/preview/rooftop_diner/diner_block.gd")
# Original RGB pixel hashes from the workshop exports, before engine import.
const PAINT_HASHES := {
	"Hover_Sedan":"16aa2c8c56a149b48fba7c679722bd4e2993c1cfb784d00b169169219bb450ab",
	"Hover_SUV":"25ddcdc75c5e672446bbe226068332b7857a10cb58ab47bad50af217d2f739c6",
	"Hover_Van":"3be1fd0b8234124e44e6cca4a1f0bc2d474bfe588563f5193bb5cd0b9e5a3938",
	"Hover_CityCar":"e6cd2ba52b8345bdd807ae6473e4adf73c6046c907396c62fead59bcaea85db3",
	"Hover_Fastback":"abd73b20b92c6d2a37a053477697f0dba941fa88632d8d3161ec742bd6a45038",
	"Hover_Pickup":"073410da7ef3b46e84e4e6d92fd05cd18c37d8273b96e3a791a1f7b96826535d"}

const TERRACE := preload("res://scripts/preview/rooftop_diner/terrace.gd")
var space: Node3D
var output := ""
var failures := 0
var screen_capture: bool
var facing_pointer := Vector2.ZERO

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	output = OS.get_environment("FORKLIFT_EVIDENCE")
	if output.is_empty() or not OS.get_user_data_dir().replace("\\","/").begins_with(output.replace("\\","/")+"/"):
		quit(2)
		return
	screen_capture = DisplayServer.get_name()!="headless"
	change_scene_to_packed(DINER)
	await scene_changed
	space = current_scene
	for i in 5: await physics_frame
	var harbor = space.harbor
	var populated := 0
	for district: Node3D in harbor._city._sections:
		if district.get_child_count()>8:
			populated += 1
	check(populated==6 and harbor._city._market.patrons!=null,
		"inhabited harbor districts extend below the rooftop")
	check(space.view_environment.volumetric_fog_enabled and harbor._city._atmosphere.has_node("CanyonDepthHaze"),
		"the native harbor volume lights the street below")
	var deck: ShaderMaterial = space.terrace.get_node("Roof").material_override
	var dampness: Variant = deck.get_shader_parameter("dampness")
	check(space.terrace.has_node("Runoff") and space.terrace.has_node("PaintedRail")
		and deck.get_shader_parameter("weather")!=null and (not screen_capture or float(dampness)>0.0),
		"weathering is attached to the diner facade, ironwork and deck")
	await check_seats()
	await check_fleet()
	space._place_at(Vector3(5.03,0,0.14))
	space.actor.set_meta(&"presentation_pointer_position",func(): return facing_pointer)
	facing_pointer = space.camera.unproject_position(space.player.global_position+Vector3.UP*0.72)+Vector2.DOWN*95
	var profile: CameraAttributesPractical = space.camera.attributes
	check(profile!=null and profile.dof_blur_far_enabled and profile.dof_blur_amount>0.0,"outdoor lens focuses on the playable terrace")
	if screen_capture:
		# Hold living subjects in one pose for the optical comparison.
		space.terrace.get_node("Neighborhood").set_process(false)
		space.set_process(false)
		await capture("focus_on")
		space.camera.attributes = null
		await capture("focus_off")
		space.camera.attributes = profile
	space.actor.player_blink_time_left = 0.0
	var phases := {}
	for i in 26:
		await physics_frame
		phases[space.actor.player_head_frame_index] = true
	check(phases.has(0) and phases.has(1) and phases.has(2),"original player blinks while waiting outside")
	var sprite = space.actor.head_part
	var images := {}
	for direction: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		facing_pointer = space.camera.unproject_position(space.player.global_position+Vector3.UP*0.72)+direction*100
		await physics_frame
		await physics_frame
		images[space.actor.character_facing_index] = sprite.texture
	check(images.size()==4,"native character turns independently of walking")
	space._place_at(BLOCK.DINING_ORIGIN+Vector3(1.92,0,2.15),Vector2.UP)
	check(space.inside and space.focus_profile.dof_blur_amount<0.001 and not space.terrace.is_visible_in_tree()
		and not space.harbor.is_visible_in_tree()
		and is_equal_approx(space.exterior_cut,1.0),"the lens shifts indoors and the exterior becomes TopBlack")
	space._place_at(TERRACE.SPAWN)
	space.set_physics_process(false)
	hold_pose(space.actor)
	var visit := await actor_sample(space.display)
	if screen_capture: await capture("rooftop_player")
	space.queue_free()
	await process_frame
	await process_frame
	var formal = load(STORAGE).instantiate()
	formal.start_in_tutorial = false
	formal.generate_on_ready = false
	formal.spawn_content = false
	formal.persist_profile = false
	root.add_child(formal)
	current_scene = formal
	formal.regenerate(31113)
	formal._finish_opening_time()
	formal._arrive_in_garage(false)
	formal._arrive_in_storage()
	formal.player.position = (Vector2(formal.STORAGE_OFFSET)+Vector2(8.2,2.8))*32.0-formal.player.body_collision.position
	formal.set_current_room_id(formal.STORAGE_ROOM_ID)
	formal.player.set_physics_process(false)
	formal._update_camera_and_actor_projection(0.0)
	for i in 36: await physics_frame
	hold_pose(formal.player)
	var reference := await actor_sample(formal.player_depth_bridge)
	check(visit.path==reference.path and visit.scale==reference.scale and visit.pixel==reference.pixel,
		"rooftop and 0-3 use the same front-facing player artwork, actor scale and world pixel size")
	if screen_capture:
		var box: Rect2i = visit.bounds
		var official: Rect2i = reference.bounds
		print("ACTOR_CAPTURE rooftop=",box," storage=",official)
		check(box.has_area() and official.has_area() and (box.size-official.size).length()<2.5,
			"rendered character silhouette matches 0-3 to within two pixels")
		await capture("storage_player")
	print("NIGHT_STREET failures=",failures)
	quit(0 if failures==0 else 1)

func check_seats() -> void:
	var neighborhood = space.terrace.get_node("Neighborhood")
	check(neighborhood.seats.size()==2,"two diner guests use the contact points on their own seats")
	neighborhood.set_process(false)
	space._place_at(Vector3(-2.45,0,1.55))
	for i in 5: await physics_frame
	neighborhood._process(0.0)
	var sitters: Array[PixelActorPerformance] = []
	for guest: PixelActorPerformance in neighborhood.seats:
		var seat: Marker3D = neighborhood.seats[guest]
		sitters.append(guest)
		var hip := guest.pixel_to_world(guest.spine_view.cell_socket(&"hips"))
		check(hip.distance_to(seat.global_position)<0.002,"seated hips meet "+str(seat.name))
		var thigh := guest.pixel_to_world(guest.spine_view.cell_socket(&"thigh_l"))
		var knee := guest.pixel_to_world(guest.spine_view.cell_socket(&"shin_l"))
		var towards := 1.0 if seat.get_meta(&"facing_right") else -1.0
		check((knee - thigh).dot(space.camera.global_basis.x) * towards > guest.card.pixel_size,
				"seated knees point towards the table on "+str(seat.name))
	if screen_capture:
		var visible_guests := await capture("terrace_seats")
		for guest in sitters: guest.card.hide()
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		var empty := root.get_texture().get_image()
		var to_image := Vector2(empty.get_size())/root.get_visible_rect().size
		for guest in sitters:
			var boots := 0
			for joint in [&"foot_l", &"foot_r"]:
				var foot := guest.spine_view.cell_socket(joint)
				var center := Vector2i(space.camera.unproject_position(guest.pixel_to_world(foot))*to_image)
				var area := Rect2i(center-Vector2i(3,2),Vector2i(7,5)).intersection(Rect2i(Vector2i.ZERO,empty.get_size()))
				for y in range(area.position.y,area.end.y):
					for x in range(area.position.x,area.end.x):
						var a := visible_guests.get_pixel(x,y)
						var b := empty.get_pixel(x,y)
						if maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))>0.028: boots += 1
			guest.card.show()
			check(boots>=4,"boots render past the seat edge for %s (%d changed samples)" % [guest.name,boots])
	neighborhood.set_process(true)

func check_fleet() -> void:
	var fleet = space.harbor._fleet
	check(fleet.background.size()==72 and space.harbor._upper.vehicles().size()==10,
		"the harbor has four air lanes and the upper ferry service")
	var paint_checked := {}
	var active = null
	for craft in fleet.background:
		if active==null and craft.rig.visible:
			active = craft
		var model: Mesh = craft.hull.mesh
		if not PAINT_HASHES.has(model.resource_name) or paint_checked.has(model.resource_name):
			continue
		paint_checked[model.resource_name] = true
		check(craft.hull.material_override==null and
			craft.trail.get_instance_shader_parameter(&"tail_lamp")==model.get_meta(&"rear_lamp"),
			"the original paint and tail lenses are used for "+model.resource_name)
		if not screen_capture:
			continue
		var hashes := []
		for i in model.get_surface_count():
			var material := model.surface_get_material(i) as StandardMaterial3D
			if material==null or material.albedo_texture==null:
				continue
			var pixels := material.albedo_texture.get_image()
			pixels.clear_mipmaps()
			pixels.convert(Image.FORMAT_RGB8)
			var sha := HashingContext.new()
			sha.start(HashingContext.HASH_SHA256)
			sha.update(pixels.get_data())
			hashes.append(sha.finish().hex_encode())
		check(PAINT_HASHES[model.resource_name] in hashes, "original RGB paint pixels: "+model.resource_name)
	check(paint_checked.size()==PAINT_HASHES.size() and active!=null, "all authored civilian hulls are available")
	if active!=null:
		var before: Vector3 = active.rig.position
		for i in 5:
			await process_frame
		check(active.rig.position.distance_to(before)>.02,"civilian vehicles move through the street")

func hold_pose(actor: Node) -> void:
	actor.set_attacking_enabled(false)
	actor.set_meta(&"aim_direction_override",Vector2.DOWN)
	actor.invulnerability_left = 0.0
	actor.player_blink_phase = 0
	actor.player_blink_time_left = 10.0
	actor._set_player_head_frame(0)
	actor.walk_run_pose.reset()
	actor.idle_animation_time = 0.0
	actor.velocity = Vector2.ZERO
	actor._update_direction_animation(Vector2.ZERO,0.0,Vector2.ZERO)
	actor._update_visual_feedback()

func actor_sample(bridge: Node) -> Dictionary:
	bridge._process(0.0)
	var actor = bridge.source_actor
	var data := {"path":actor.head_part.texture.resource_path,"scale":actor.visual.scale,"pixel":bridge.actor_sprite.pixel_size}
	if screen_capture:
		for frame in 4: await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = bridge.render_viewport.get_texture().get_image()
		data.bounds = img.get_used_rect()
	return data

func capture(label: String) -> Image:
	for frame in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(output.path_join(label+".png"))==OK,"camera "+label)
	return image

func check(ok: bool, message: String) -> void:
	if not ok: failures += 1
	print("OK " if ok else "FAIL ",message)
