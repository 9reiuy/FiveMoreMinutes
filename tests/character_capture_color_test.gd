extends SceneTree
## GPU regression: the same 2D character swatches and ordinary 3D paint must agree
## under neutral ambient and direct light, including in a room with no office setup.
const BRIDGE := preload("res://scenes/dream/3d/ActorDepthBridge3D.tscn")
const PLAYER := preload("res://scenes/entities/dream_player.tscn")
const CHIPS := [Color("#28262c"), Color("#efc1b9"), Color("#84704f"), Color("#536476")]
var failures := 0
var view := SubViewport.new()
var capture := SubViewport.new()
var environment := Environment.new()
var sun := DirectionalLight3D.new()
var specimen := MeshInstance3D.new()
var actor: Node2D
var actor_world := Node3D.new()

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		printerr("This test needs a Forward+ rendering device.")
		quit(2)
		return
	var source_layer := CanvasLayer.new()
	root.add_child(actor_world)
	root.add_child(source_layer)
	actor = PLAYER.instantiate()
	source_layer.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	source_layer.hide()
	_build_chart()
	for hdr: bool in [false,true]:
		capture.use_hdr_2d = hdr
		for office: bool in [false,true]:
			await _check_bridge(hdr,office)
	print("Character capture colour failures: ",failures)
	root.remove_child(source_layer)
	source_layer.free()
	actor_world.queue_free()
	view.queue_free()
	capture.queue_free()
	await process_frame
	quit(int(failures != 0))


func _build_chart() -> void:
	capture.size = Vector2i(64,16)
	capture.disable_3d = true
	capture.world_2d = World2D.new()
	capture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(capture)
	for i in CHIPS.size():
		var patch := ColorRect.new()
		patch.color = CHIPS[i]
		patch.position = Vector2(i*16,0)
		patch.size = Vector2(16,16)
		capture.add_child(patch)
	view.size = Vector2i(192,96)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2
	camera.position.z = 4
	view.add_child(camera)
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	camera.environment = environment
	view.add_child(sun)
	var band := QuadMesh.new()
	band.size = Vector2(4,1)
	specimen.mesh = band
	specimen.position.y = .5
	view.add_child(specimen)
	for i in CHIPS.size():
		var mesh := QuadMesh.new()
		var surface := StandardMaterial3D.new()
		surface.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		surface.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		surface.albedo_color = CHIPS[i]
		mesh.material = surface
		var reference := MeshInstance3D.new()
		reference.mesh = mesh
		reference.position = Vector3(-1.5+i,-.5,0)
		view.add_child(reference)


func _check_bridge(hdr: bool, office: bool) -> void:
	var bridge := BRIDGE.instantiate()
	actor_world.add_child(bridge)
	var body_input: SubViewport = bridge.get_node("ActorDepthViewport")
	body_input.use_hdr_2d = hdr
	bridge.office_linear_lighting = office
	bridge.configure(actor,body_input,bridge.get_node("ActorDepthViewport/ActorDepthRenderRoot"),null,[^"CharacterVisual"])
	bridge.set_process(false)
	if bridge.weapon_material.get_shader_parameter("legacy_prop_response") != false \
			or bridge.weapon_material.get_shader_parameter("hdr_capture") != hdr \
			or bridge.layer_viewports[0].use_hdr_2d != hdr:
		failures += 1
	var material: ShaderMaterial = bridge.lit_material.duplicate()
	material.set_shader_parameter("capture_texture",capture.get_texture())
	material.set_shader_parameter("reference_depth_enabled",false)
	material.set_shader_parameter("actor_pixel_rim_enabled",false)
	material.set_shader_parameter("character_emission_strength",0.0)
	material.set_shader_parameter("character_light_scale",1.0)
	specimen.material_override = material
	for direct: bool in [false,true]:
		sun.visible = direct
		environment.ambient_light_energy = 0.0 if direct else 1.0
		for n in 4:
			await process_frame
			await RenderingServer.frame_post_draw
		var im := view.get_texture().get_image()
		var max_error := 0
		for i in CHIPS.size():
			var x := 24+48*i
			var actual := im.get_pixel(x,24)
			var expected := im.get_pixel(x,72)
			if i == 1 and expected.r8 < 105:
				failures += 1
			max_error = maxi(max_error,maxi(absi(actual.r8-expected.r8),maxi(absi(actual.g8-expected.g8),absi(actual.b8-expected.b8))))
		print("hdr=",hdr," office=",office," direct=",direct," max RGB delta /255 = ",max_error)
		if max_error > 3:
			failures += 1
	bridge.queue_free()
	await process_frame
