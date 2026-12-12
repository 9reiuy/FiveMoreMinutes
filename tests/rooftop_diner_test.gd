extends SceneTree

const PLAYER_STRIDE := preload("res://scripts/entities/player_pixel_stride.gd")
const ROOM := preload("res://scenes/preview/rooftop_diner.tscn")
const TERRACE := preload("res://scripts/preview/rooftop_diner/terrace.gd")
const BLOCK := preload("res://scripts/preview/rooftop_diner/diner_block.gd")
const BAR := preload("res://scripts/preview/rooftop_diner/saloon.gd")
const INPUTS := [&"move_left", &"move_right", &"move_up", &"move_down"]
var space: Node3D
var output := ""
var failed := 0
var street_marker: MeshInstance3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var settings := root.get_node("SettingsManager")
	if settings.get_volume(&"master_volume") != 0 or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0,true)
		push_error("Private test audio configuration required.")
		quit(1)
		return
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--artifact-dir="):
			output = argument.trim_prefix("--artifact-dir=")
	change_scene_to_packed(ROOM)
	await scene_changed
	space = current_scene
	print("ROOFTOP_DINER pid=",OS.get_process_id()," audio=",AudioServer.get_driver_name())
	for i in 6: await physics_frame
	_check(root.title=="0-7 · 星轨餐吧","the rooftop diner opens with its prologue level name")
	_check(not space.inside and space.player.is_on_floor(),"player starts on the roof")
	var formal: Node = (load("res://scenes/levels/prologue/PrologueWorld.tscn") as PackedScene).instantiate()
	var rig: Node3D = formal.get_node("CameraRig")
	var lens: Camera3D = rig.get_node("Camera3D")
	var reference := rig.transform*lens.transform
	formal.free()
	_check(is_equal_approx(space.camera.basis.z.y,reference.basis.z.normalized().y)
		and is_equal_approx(space.camera.position.length()*space.camera_rig.scale.x,reference.origin.length())
		and space.camera.fov>=35.0,"the terrace uses the prologue camera height and tilt with room to see the harbor")
	for path: String in ["Terrace/DinerRoof/StorefrontTopBlack","Terrace/WestCutaway","Terrace/WestServiceCore","Saloon/NorthWall","Saloon/WestWall","Saloon/SouthCutaway","Saloon/SouthCutawayEast"]:
		var cap: MeshInstance3D = space.get_node(path)
		var finish: StandardMaterial3D = cap.mesh.surface_get_material(0)
		_check(finish.resource_name=="Top_Black" and finish.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED
			and finish.albedo_color==Color.BLACK,"0-3 wall cap on "+path)
	var bays: MultiMeshInstance3D = space.terrace.get_node("RoomGlass")
	var cladding: ShaderMaterial = space.terrace.get_node("PanelWall").material_override
	var west_finish: ShaderMaterial = space.terrace.get_node("WestCutaway").mesh.surface_get_material(1)
	var showcase: BaseMaterial3D = space.terrace.get_node("ShowcaseGlass").material_override
	var lintel: MeshInstance3D = space.roof.get_node("StorefrontLintel")
	var deck: ShaderMaterial = space.terrace.get_node("Roof").material_override
	var lintel_finish := lintel.mesh.surface_get_material(1) as StandardMaterial3D
	_check(cladding==west_finish and lintel_finish!=null and lintel_finish.albedo_texture!=deck.get_shader_parameter("concrete")
		and lintel_finish.roughness>0.94 and lintel_finish.metallic_specular<0.10 and lintel_finish.normal_enabled,
		"the solid storefront uses its own matte cast finish")
	_check(bays.multimesh.instance_count>24 and bays.material_override is ShaderMaterial
		and showcase.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"residential room depth and transparent takeaway hatch")
	_check(lintel.get_aabb().size.x>BAR.SHELL_SIZE.x-0.02 and lintel.is_visible_in_tree(),
		"a continuous facade closes the gap above the doorway")
	var title: MultiMeshInstance3D = space.roof.get_node("NeonTitle")
	var tubes := title.material_override as StandardMaterial3D
	_check(tubes.resource_name=="星轨餐吧" and tubes.emission_enabled and title.multimesh.instance_count>40,
		"the new storefront title is built from real neon tubes")
	Input.action_press(&"pickup_weapon")
	for i in 2: await physics_frame
	Input.action_release(&"pickup_weapon")
	_check(not space.inside and space.player.is_on_floor(),"E leaves terrace movement and position alone")
	await _capture("terrace")
	_check_sign_clearance("from the terrace")
	await _check_street_hidden("spawn")
	var door_world: Vector3 = space.terrace.to_global(TERRACE.DOOR)
	var door_local: Vector3 = TERRACE.DOOR
	var screen: Vector2 = space.camera.unproject_position(door_world+Vector3.UP*1.45)
	var fraction := screen/Vector2(root.get_visible_rect().size)
	_check(fraction.x < 0.49 and fraction.y < 0.50 and fraction.x > 0.04 and fraction.y > 0.04,"door projects upper left: "+str(fraction))
	var built_districts := 0
	for district: Node3D in space.harbor._city._sections:
		if district.get_child_count()>8:
			built_districts += 1
	_check(built_districts==6 and space.global_transform.is_equal_approx(space.Harbor.diner_placement()),
		"six authored harbor districts surround a diner seated on the original podium")
	var envelope := _bounds("DinerFoundation")
	var crown_mesh: MeshInstance3D = space.roof.get_node("UpperApartmentsWalls")
	var crown: AABB = (space.global_transform.affine_inverse()*crown_mesh.global_transform)*crown_mesh.get_aabb()
	var east := _bounds("EastAnnex")
	var west := _bounds("WestAnnex")
	var platform_left := _bounds("WestTerraceTower")
	var floor_collider: CollisionShape3D = space.saloon.get_node("ArchitectureCollision/DiningFloor")
	var dining_width := (floor_collider.shape as BoxShape3D).size.x
	_check(is_equal_approx(envelope.size.x,BAR.SHELL_SIZE.x) and envelope.end.y<0.0
		and is_equal_approx(envelope.size.z,BAR.SHELL_SIZE.z+BLOCK.SERVICE_DEPTH),
		"the existing building shell encloses the dining room")
	var left_wall: CollisionShape3D = space.saloon.get_node("ArchitectureCollision/WestWall")
	var right_wall: CollisionShape3D = space.saloon.get_node("ArchitectureCollision/EastWall")
	var left_finish: MeshInstance3D = space.saloon.get_node("WestWall")
	_check(dining_width>8.90 and dining_width<9.10 and is_equal_approx(left_finish.position.x,left_wall.position.x)
		and is_equal_approx(floor_collider.position.x-dining_width*0.5,left_wall.position.x)
		and is_equal_approx(floor_collider.position.x+dining_width*0.5,right_wall.position.x),
		"the narrower floor meets the real wall and collision on each side")
	_check(is_equal_approx(crown.position.y,BAR.SHELL_SIZE.y) and crown.end.y>crown.position.y+8
		and is_equal_approx(east.position.x,envelope.end.x) and east.end.y>envelope.end.y
		and is_equal_approx(west.end.x,envelope.position.x) and west.end.y>envelope.end.y,
		"upper floors sit on the restaurant and both taller wings meet its side walls")
	_check(is_equal_approx(platform_left.end.x,BLOCK.PLATFORM_WEST_X) and platform_left.position.z<=-4.13
		and platform_left.end.z>=5.23 and platform_left.end.y>envelope.end.y+10,
		"the full left edge of the playable terrace adjoins a taller building")
	await _walk_to(Vector3(4.63,0,0.14))
	_check(await _walk_to(Vector3(7.58,0,0.14)),"walk from the terrace onto the level parking deck")
	await _walk_to(Vector3(9.85,0,0.14),69)
	_check(space.player.position.x>8.87 and space.player.position.x<9.05 and space.player.is_on_floor(),
		"the parking railing blocks the outer edge")
	await _walk_to(Vector3(7.49,0,0.14))
	await _walk_to(Vector3(7.49,0,-2.0),60)
	_check(space.player.position.z>-.44 and space.player.position.z<-.25 and space.player.is_on_floor(),
		"the parked taxi shell stops the player")
	await _walk_to(Vector3(7.49,0,0.14))
	_check(await _walk_to(Vector3(4.63,0,0.14)),"walk back onto the terrace between the parked cars")
	await _capture("parking")
	await _check_street_hidden("parking")
	await _walk_to(Vector3(BLOCK.UPPER_GATE.x,0,0.10))
	await _check_closed_stair(BLOCK.UPPER_GATE,Vector3.FORWARD)
	await _check_street_hidden("north_stairs")
	var sample := Vector3(BLOCK.UPPER_GATE.x,3.8,-6.85)
	var world: Vector3 = space.to_global(sample)
	var stair_ray := PhysicsRayQueryParameters3D.create(world,world+Vector3.DOWN*6.5)
	stair_ray.exclude = [space.player.get_rid()]
	_check(space.get_world_3d().direct_space_state.intersect_ray(stair_ray).is_empty(),"scenic treads have no walking surface")
	await _walk_to(Vector3(5.0,0,4.74))
	await _check_street_hidden("southeast_corner")
	await _walk_to(Vector3(2.9,0,2.7))
	await _walk_to(Vector3(0,0,0.1))
	await _walk_to(Vector3(-1.5,0,0.0))
	await _walk_to(Vector3(-7.85,0,0.22))
	await _walk_to(Vector3(-8.57,0,0.32))
	_check_actor_visible("west_wall")
	await _check_street_hidden("west_wall")
	await _walk_to(Vector3(-8.54,0,4.70))
	_check_actor_visible("southwest_corner")
	await _capture("west_windows")
	await _check_street_hidden("southwest_corner")
	await _walk_to(Vector3(-8.51,0,0.22))
	await _walk_to(Vector3(-6.00,0,0.10))
	await _walk_to(Vector3(-6.00,0,-1.72))
	var left_front := Vector3(BLOCK.FRONT_X-3.85,0,BLOCK.FRONT_Z+TERRACE.ENTRY_WALL_DEPTH+0.40)
	await _walk_to(Vector3(left_front.x,0,-1.70))
	_check(await _walk_to(left_front),"the removed display has no remaining collision in front of the wall")
	await _capture("storefront_wall")
	await _walk_to(Vector3(left_front.x,0,-1.70))
	await _walk_to(Vector3(-6.00,0,-1.72))
	await _walk_to(door_local+Vector3.BACK*1.13)
	_check(space.player.position.distance_to(door_local+Vector3.BACK*1.13)<0.18,"reach the open storefront from the railing")
	await _capture("doorway")
	_check_sign_clearance("at the door")
	_check_actor_visible("doorway")
	await _check_street_hidden("doorway")
	_check(await _walk_to(door_local+Vector3.FORWARD*0.64),"walk directly from the terrace into the dining room")
	_check(space.inside and space.roof_reveal>0.999 and space.exterior_cut>0.0 and space.exterior_cut<1.0,
		"the roof opens and the exterior fades while the player crosses the doorway")
	await _capture("threshold")
	if DisplayServer.get_name()!="headless":
		var masked := root.get_texture().get_image()
		var camera_scale := Vector2(masked.get_size())/root.get_visible_rect().size
		var deck_view: Vector2 = space.camera.unproject_position(space.to_global(Vector3(0.85,0,-1.18)))
		var room_view: Vector2 = space.camera.unproject_position(space.saloon.to_global(Vector3(2.43,0,3.03)))
		var deck_pixel := Vector2i(deck_view*camera_scale)
		var room_pixel := Vector2i(room_view*camera_scale)
		space.top_black.hide()
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var unmasked := root.get_texture().get_image()
		space.top_black.show()
		var exterior_darkens := unmasked.get_pixelv(deck_pixel).get_luminance()-masked.get_pixelv(deck_pixel).get_luminance()>.02
		var room_keeps_light := absf(masked.get_pixelv(room_pixel).get_luminance()-unmasked.get_pixelv(room_pixel).get_luminance())<.015
		_check(exterior_darkens and room_keeps_light,"the doorway mask darkens the deck while the room stays lit")
	var spawn_inside: Vector3 = space.saloon.position+BAR.SPAWN
	_check(await _walk_to(spawn_inside),"walk on the dining room floor from the shared threshold")
	_check(space.inside and space.saloon.visible and not space.terrace.visible and space.player.is_on_floor()
		and current_scene==space and space.view_environment.background_color==Color.BLACK,
		"the exterior becomes TopBlack in the same scene with a continuous camera and floor")
	var bar_area: Node3D = space.saloon.get_node("BarArea")
	_check(bar_area.global_basis.z.dot(space.global_basis.x)>0.999,
		"the bar serves toward the public aisle on the right")
	var shadow_count := 0
	for lamp in space.saloon.find_children("*","SpotLight3D",true,false):
		shadow_count += int(lamp.shadow_enabled)
	var service_light := bar_area.get_node_or_null(^"BarServicePool") as SpotLight3D
	var aisle_light := space.saloon.get_node_or_null(^"GuestAislePool") as SpotLight3D
	_check(shadow_count==6 and space.view_environment.ssao_light_affect>0.0
		and service_light!=null and service_light.shadow_enabled and aisle_light!=null and aisle_light.shadow_enabled,
		"the pendants, booths and service lighting cast shadows across the bar and guest aisle")
	var bar_center: Vector3 = space.saloon.to_local(bar_area.to_global(Vector3(0,0,BAR.BAR_Z)))
	var prep: CollisionShape3D = bar_area.get_node("ArchitectureCollision/PrepCounter")
	var prep_center: Vector3 = space.saloon.to_local(prep.global_position)
	var prep_span := (prep.shape as BoxShape3D).size
	var bar_back := bar_center.x-BAR.BAR_HALF_DEPTH
	var prep_front := prep_center.x+prep_span.z*0.5
	var inner_left_wall := left_wall.position.x+0.14
	_check(bar_back-prep_front>=1.30 and absf(prep_center.x-prep_span.z*0.5-inner_left_wall)<0.03,
		"the prep cabinet reaches the left wall with a wide aisle behind the bar")
	var north_z := -1.68
	var probe: Vector3 = space.saloon.to_global(Vector3(prep_center.x,0.68,north_z))
	var ray := PhysicsRayQueryParameters3D.create(probe,space.saloon.to_global(Vector3(prep_center.x,0.68,north_z-1.9)))
	ray.exclude = [space.player.get_rid()]
	var bench_hit := space.get_world_3d().direct_space_state.intersect_ray(ray)
	var upper_gap := 0.0
	if not bench_hit.is_empty():
		var bench_edge: Vector3 = space.saloon.to_local(bench_hit.position)
		upper_gap = prep_center.z-prep_span.x*0.5-bench_edge.z
	_check(upper_gap>=1.48,"clearance between the left booth and the bar: %.2f m" % upper_gap)
	var serving_collider: CollisionShape3D = bar_area.get_node("ArchitectureCollision/CounterFront")
	var serving_center: Vector3 = space.saloon.to_local(serving_collider.global_position)
	var bar_end_z := serving_center.z+(serving_collider.shape as BoxShape3D).size.x*0.5
	var south_wall_z := BAR.DOOR.z-0.11
	var lower_gap := south_wall_z-bar_end_z
	_check(lower_gap>=1.10,"clearance at the lower end of the bar: %.2f m" % lower_gap)
	var lower_turn_z := (bar_end_z+south_wall_z)*0.5
	var landing := Vector3(BAR.DOOR.x,0,4.16)
	var south_aisle := Vector3(1.92,0,landing.z)
	var aisle := Vector3(south_aisle.x,0,2.15)
	await _indoor_walk(landing,"clear landing by the terrace entrance")
	await _indoor_walk(south_aisle,"cross the landing past the end of the bar")
	await _indoor_walk(aisle,"access to the public aisle to the right of the bar")
	await _capture("interior")
	if DisplayServer.get_name()!="headless":
		var room_view := root.get_texture().get_image()
		var black_border := true
		for uv: Vector2 in [Vector2(.06,.54),Vector2(.94,.54),Vector2(.50,.94)]:
			var pixel := Vector2i(uv*Vector2(room_view.get_size()))
			black_border = black_border and room_view.get_pixelv(pixel).get_luminance()<.007
		_check(black_border,"TopBlack reaches the sides and bottom of the game camera")
	var doorway: Vector2 = space.camera.unproject_position(space.saloon.to_global(BAR.DOOR))
	var counter: Vector2 = space.camera.unproject_position(bar_area.to_global(Vector3(0,BAR.BAR_SURFACE,BAR.BAR_Z)))
	var size := Vector2(root.get_visible_rect().size)
	_check(doorway.x>size.x*0.64 and doorway.y>size.y*0.70 and doorway.y<size.y,
		"the opening reads in the lower right of the dining room")
	_check(counter.x<size.x*0.45,"the bar reads on the left of the dining room")
	var counter_approach := Vector3(aisle.x,0,bar_center.z+0.36)
	await _indoor_walk(counter_approach,"access to the serving edge from the central aisle")
	await _walk_to(space.saloon.position+Vector3(bar_center.x,0,counter_approach.z),54)
	var front_stop: Vector3 = space.player.position-space.saloon.position
	_check(absf(front_stop.x-(bar_center.x+BAR.BAR_HALF_DEPTH+0.28))<0.08 and absf(front_stop.z-counter_approach.z)<0.08,
		"the counter stops the player at the right-facing serving edge")
	await _indoor_walk(counter_approach,"step out from between the stools")
	var work_x := (bar_back+prep_front)*0.5
	var north_turn := Vector3(aisle.x,0,north_z)
	await _indoor_walk(north_turn,"walk to the upper end of the bar")
	await _indoor_walk(Vector3(work_x,0,north_turn.z),"turn through the gap between the bar and upper booth")
	await _walk_to(space.saloon.position+Vector3(BAR.WEST_WALL_X-0.52,0,north_turn.z),43)
	_check(absf(space.player.position.x-space.saloon.position.x-(inner_left_wall+0.28))<0.06,
		"the new left wall stops the player inside the reduced room")
	await _indoor_walk(Vector3(work_x,0,north_turn.z),"turn back into the bar work aisle")
	await _indoor_walk(Vector3(work_x,0,bar_center.z),"walk between counter and prep cabinet")
	_check_actor_visible("bar work aisle")
	await _capture("interior_work_aisle")
	await _indoor_walk(Vector3(work_x,0,lower_turn_z),"continue through the work aisle to the doorway end")
	await _indoor_walk(Vector3(south_aisle.x,0,lower_turn_z),"leave the work aisle around the lower end")
	await _indoor_walk(aisle,"return to the central aisle")
	var indoor_skin := {"PrepStone":"NaturalStone01","ShadeEnamel":"metro_metal012","Chrome":"brushed_iron_01"}
	for piece: String in indoor_skin:
		var mat: ShaderMaterial = bar_area.get_node(piece).material_override
		var image: Texture2D = mat.get_shader_parameter(&"finish_albedo")
		_check(image.resource_path.contains(indoor_skin[piece]) and mat.get_shader_parameter(&"finish_normal")!=null
			and mat.get_shader_parameter(&"finish_roughness")!=null,"physical finish on "+piece)
	var paddle: MeshInstance3D = bar_area.get_node("CeilingFan/Rotor/Paddle1")
	var grain: ShaderMaterial = paddle.mesh.surface_get_material(0)
	_check(paddle.mesh.get_surface_count()>=3 and grain.get_shader_parameter(&"object_space_finish")
		and grain.get_shader_parameter(&"finish_albedo").resource_path.contains("walnut_veneer"),
		"rotating walnut grain and separate metal blade hardware")
	for table: Vector2 in [BAR.LEFT_BOOTH,BAR.RIGHT_BACK_BOOTH,BAR.RIGHT_FRONT_BOOTH]:
		var table_side := Vector3(aisle.x,0,table.y)
		await _indoor_walk(table_side,"reach booth from the public aisle "+str(table))
		await _walk_to(space.saloon.position+Vector3(table.x,0,table.y),85)
		var booth_stop: Vector3 = space.saloon.to_local(space.player.global_position)
		var table_distance := (table.x-booth_stop.x)*signf(table.x-aisle.x)
		_check(table_distance>1.18 and table_distance<1.45 and absf(booth_stop.z-table.y)<0.12,
			"booth table stops the player at its edge "+str(table))
		await _indoor_walk(table_side,"step away from booth")
		await _indoor_walk(south_aisle,"return down the public aisle")
		await _indoor_walk(landing,"clear right turn from the seats to the entrance")
		await _indoor_walk(BAR.SPAWN,"return from booth to the lower-right door")
		_check(space.inside,"exit landing reachable from booth at "+str(table))
		await _indoor_walk(landing,"back onto the landing")
		await _indoor_walk(south_aisle,"back into the public aisle")
	var wall_beside_door := BAR.DOOR+Vector3.LEFT*1.60
	await _indoor_walk(wall_beside_door+Vector3.FORWARD*0.66,"clear landing beside the left jamb")
	Input.action_press(&"pickup_weapon")
	for i in 3: await physics_frame
	Input.action_release(&"pickup_weapon")
	_check(space.inside,"E beside the jamb keeps the player in the room")
	await _walk_to(space.saloon.position+wall_beside_door+Vector3.BACK*0.42,34)
	_check(space.player.position.z-space.saloon.position.z<BAR.DOOR.z-0.28,"solid collision beside the left jamb")
	await _indoor_walk(BAR.SPAWN,"return to the threshold")
	for side: float in [-1.0,1.0]:
		var lane := BAR.DOOR+Vector3(side*(BAR.HALF_OPENING-0.37),0,-0.66)
		await _indoor_walk(lane,"approach side of the doorway")
		await _indoor_walk(lane+Vector3.BACK*1.08,"walk through the open leaves")
		_check(not space.inside and space.player.is_on_floor(),"walk from the dining room onto the terrace")
		await _indoor_walk(lane,"walk back between the jambs")
	await _indoor_walk(BAR.SPAWN,"line up with the center of the doorway")
	_check(await _walk_to(door_local+Vector3.BACK*1.52),"walk continuously back onto the terrace")
	_check(not space.inside and space.roof_reveal<0.001 and space.focus_profile.dof_blur_amount>0.0
		and space.terrace.visible and space.exterior_cut==0.0,"the storefront and city reappear on the terrace side")
	var restart := InputEventKey.new()
	restart.keycode = KEY_F5
	restart.pressed = true
	var previous_visit := space.get_instance_id()
	Input.parse_input_event(restart)
	for i in 45:
		await physics_frame
		if current_scene != null and current_scene.get_instance_id() != previous_visit:
			break
	space = current_scene
	_check(space != null and space.get_instance_id() != previous_visit and not space.inside
		and space.player.position.distance_to(TERRACE.SPAWN)<0.12,"F5 starts a new visit on the terrace")
	print("ROOFTOP_DINER failures=",failed," renderer=",RenderingServer.get_current_rendering_method())
	quit(1 if failed else 0)

func _bounds(label: String) -> AABB:
	var part: CollisionShape3D = space.terrace.get_node("ArchitectureCollision/"+label)
	var size: Vector3 = part.shape.size
	return (space.global_transform.affine_inverse()*part.global_transform)*AABB(-size*0.5,size)

func _check_actor_visible(label: String) -> void:
	var head: Vector3 = space.player.global_position+Vector3.UP*1.0
	var cast := PhysicsRayQueryParameters3D.create(head,space.camera.global_position)
	cast.exclude = [space.player.get_rid()]
	var hit := space.get_world_3d().direct_space_state.intersect_ray(cast)
	var clear := hit.is_empty()
	# With less camera lag, the ray can cross the setback above the west
	# ledge. The movement collider fills this void, so test both real walls.
	if not clear and hit.collider == space.terrace.get_node("ArchitectureCollision"):
		var owner_id: int = hit.collider.shape_find_owner(hit.shape)
		if hit.collider.shape_owner_get_owner(owner_id).name == &"WestTerraceTower":
			clear = true
			for part: MeshInstance3D in [space.terrace.get_node("WestCutaway"),space.terrace.get_node("WestUpperFloors")]:
				if part.mesh.get_aabb().intersects_segment(part.to_local(head),part.to_local(cast.to)) != null:
					clear = false
	_check(space.camera.is_position_in_frustum(head) and clear,
		"unobstructed player at "+label)

# A diagnostic colour at street level tests the entire real camera image, including gaps
# between decorative meshes that have no physics shape. Only the test scene adds this mesh.
func _check_street_hidden(label: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	if street_marker==null:
		street_marker = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(1200,1200)
		var shader := Shader.new()
		shader.code = "shader_type spatial; render_mode unshaded, fog_disabled; uniform vec3 marker = vec3(2.0,0.0,2.0); void fragment(){ ALBEDO=marker; }"
		var ink := ShaderMaterial.new()
		ink.shader = shader
		plane.material = ink
		street_marker.mesh = plane
		street_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		space.terrace.add_child(street_marker)
		street_marker.position.y = space.camera.global_position.y-space.global_position.y-.75
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var control := root.get_texture().get_image()
		var center := control.get_pixel(control.get_width()/2,control.get_height()/2)
		_check(center.r>0.70 and center.g<0.30 and center.b>0.70,"street visibility marker positive control")
	street_marker.position.y = -132.4-space.global_position.y
	street_marker.show()
	var pink := await _marker_frame(Vector3(2,0,2))
	var green := await _marker_frame(Vector3(0,2,0))
	street_marker.hide()
	var first := pink.get_data()
	var second := green.get_data()
	var exposed := 0
	for i in range(0,first.size(),3):
		# A genuine leak changes with the marker. Shop lights may be either colour.
		if first[i]>178 and first[i+1]<76 and first[i+2]>178 and second[i]<76 and second[i+1]>178 and second[i+2]<76:
			exposed += 1
	if exposed>0 and not output.is_empty():
		pink.save_png(output.path_join("street_"+label+".png"))
	_check(exposed==0,"street-level pixels at %s = %d" % [label,exposed])

func _marker_frame(color: Vector3) -> Image:
	var ink := street_marker.mesh.surface_get_material(0) as ShaderMaterial
	ink.set_shader_parameter(&"marker",color)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return picture

func _check_closed_stair(gate: Vector3, outward: Vector3) -> void:
	var side := outward.cross(Vector3.UP)
	var closed := true
	for lane: float in [0.0,-0.66,0.66]:
		var at := gate+side*lane
		await _walk_to(at-outward*0.82)
		await _walk_to(at+outward*1.8,38)
		var offset: Vector3 = space.player.position-at
		closed = closed and offset.dot(outward)<-0.23 and offset.length()<0.61 and space.player.is_on_floor()
	Input.action_press(&"pickup_weapon")
	for i in 4: await physics_frame
	Input.action_release(&"pickup_weapon")
	_check(closed and not space.inside,"scenic staircase stays closed across its entrance "+str(gate))

func _indoor_walk(local: Vector3, description: String) -> void:
	var target: Vector3 = space.saloon.position+local
	await _walk_to(target)
	_check(space.player.position.distance_to(target)<0.18,description)

func _walk_to(target: Vector3, limit := 210) -> bool:
	var continuous := true
	var brake_rate: float = space.actor.runtime_config.player_movement_deceleration / 32.0
	Input.action_press(&"walk_modifier")
	# Keep the same attempted path length at the new Ctrl walking speed.
	for tick in ceili(limit * .5 / PLAYER_STRIDE.WALK_SPEED_RATIO):
		var displacement: Vector3 = target-space.player.position
		displacement.y = 0
		var direction := displacement.normalized()
		var velocity: Vector3 = space.global_basis.inverse() * space.player.velocity
		var approach := maxf(0.0, velocity.dot(direction))
		var braking_distance := approach * approach / (2.0 * brake_rate)
		if displacement.length() < 0.07 + braking_distance:
			break
		var right: Vector3 = space.global_basis.inverse()*space.camera.global_basis.x
		right.y = 0
		right = right.normalized()
		var x := direction.dot(right)
		var y := direction.dot(right.cross(Vector3.UP))
		var strengths := [-x,x,-y,y]
		for i in INPUTS.size():
			if strengths[i] > 0:
				Input.action_press(INPUTS[i],strengths[i])
			else:
				Input.action_release(INPUTS[i])
		var before: Vector3 = space.player.position
		var camera_before: Vector3 = space.camera.position+space.camera_rig.position
		await physics_frame
		continuous = continuous and space.player.is_on_floor() and space.player.position.distance_to(before)<0.09
		continuous = continuous and (space.camera.position+space.camera_rig.position).distance_to(camera_before)<0.32
	for action in INPUTS:
		Input.action_release(action)
	Input.action_release(&"walk_modifier")
	for tick in 10:
		await physics_frame
		if Vector2(space.player.velocity.x, space.player.velocity.z).length_squared() < 0.0001:
			break
	return continuous and space.player.position.distance_to(target)<0.18

func _projected_outline(item: GeometryInstance3D) -> PackedVector2Array:
	var bounds := item.get_aabb()
	var points := PackedVector2Array()
	for i in 8:
		points.append(space.camera.unproject_position(item.to_global(bounds.get_endpoint(i))))
	return Geometry2D.convex_hull(points)

func _check_sign_clearance(location: String) -> void:
	var title: MultiMeshInstance3D = space.roof.get_node("MarqueeHousing")
	var open_sign: MultiMeshInstance3D = space.roof.get_node("OpenHousing")
	var title_hull := _projected_outline(title)
	var open_hull := _projected_outline(open_sign)
	var door := _projected_outline(space.roof.get_node("StorefrontPlinth"))
	var title_center: Vector2 = space.camera.unproject_position(title.to_global(title.get_aabb().get_center()))
	var open_center: Vector2 = space.camera.unproject_position(open_sign.to_global(open_sign.get_aabb().get_center()))
	_check(open_center.x>title_center.x and Geometry2D.intersect_polygons(title_hull,open_hull).is_empty(),
		"OPEN remains legible to the right of the marquee "+location)
	_check(Geometry2D.intersect_polygons(title_hull,door).is_empty(),"the marquee leaves the doorway clear in the game camera "+location)

func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless" or output.is_empty():
		return
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	_check(picture != null and picture.save_png(output.path_join(label+".png")) == OK,"game camera capture "+label)
	var gaps: Array[float] = []
	var stamp := Time.get_ticks_usec()
	for i in 49:
		await process_frame
		var now := Time.get_ticks_usec()
		if i > 0: gaps.append((now-stamp)*0.001)
		stamp = now
	gaps.sort()
	print("CAMERA_SAMPLE ",label," frames=",gaps.size()," median_ms=",gaps[24]," max_ms=",gaps.back())

func _check(value: bool, description: String) -> void:
	if not value: failed += 1
	print("OK " if value else "FAIL ",description)
