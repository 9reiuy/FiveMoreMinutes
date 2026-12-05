extends SceneTree
## Renderer-only offline bake. The two atlases contain the static harbour viewed from
## outside its glass walls. Dynamic traffic, the walker and the story beacons never
## become part of a reflection. Pass a destination resource directory after --.
const CHAPTER := "res://scenes/story/chapter_red_sea_shore.tscn"
const DEFAULT_OUTPUT := "res://art/story/chapter1/red_sea"
const FACE_SIZE := 128
const SIZE := Vector2i(384,192)
const SITES := {
	"exchange_reflection": Vector3(-8,121,-477),
	"dispatch_reflection": Vector3(24,85,-254),
}
const VIEWS := [Vector3.RIGHT,Vector3.LEFT,Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	AudioServer.set_bus_mute(0,true)
	var target_dir := DEFAULT_OUTPUT
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("res://"): target_dir=arg
	var viewport := SubViewport.new()
	viewport.size=Vector2i(FACE_SIZE,FACE_SIZE)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var shore: Node3D = load(CHAPTER).instantiate()
	viewport.add_child(shore)
	shore.set_process(false)
	shore.camera.current=false
	var harbor: Node3D=shore.get_node("HarborGeometry")
	for item: MeshInstance3D in harbor.find_children("*","MeshInstance3D",true,false):
		item.set_layer_mask_value(8,true)
		# Re-baking must not record the previous generation of the atlas.
		for surface in item.mesh.get_surface_count():
			var finish:=item.get_active_material(surface) as ShaderMaterial
			if finish and finish.shader.resource_path.ends_with("/red_sea_port_glass.gdshader"):
				finish.set_shader_parameter(&"reflection_strength",0.)
	var camera := Camera3D.new()
	camera.cull_mask=128
	camera.fov=90.
	camera.far=1950.
	camera.near=.6
	var env:Environment=shore.get_node("Overcast").environment.duplicate()
	env.glow_enabled=false
	env.volumetric_fog_enabled=false
	camera.environment=env
	viewport.add_child(camera)
	camera.current=true
	for label in SITES:
		camera.position=SITES[label]
		var faces: Array[Image]=[]
		var bases: Array[Basis]=[]
		for direction: Vector3 in VIEWS:
			var up:=Vector3.UP if absf(direction.y)<.5 else Vector3.FORWARD
			camera.look_at(camera.position+direction,up)
			bases.append(camera.global_transform.basis)
			for settle in 3: await RenderingServer.frame_post_draw
			var face:=viewport.get_texture().get_image()
			if face.is_empty():
				push_error("Empty reflection face. Use a graphics renderer.")
				quit(1)
				return
			faces.append(face)
		var panorama:=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8)
		for y in SIZE.y:
			var latitude:=((y+.5)/SIZE.y-.5)*PI
			for x in SIZE.x:
				var azimuth:=((x+.5)/SIZE.x-.5)*TAU
				var ray:=Vector3(cos(azimuth)*cos(latitude),sin(latitude),sin(azimuth)*cos(latitude))
				var best:=0
				for i in range(1,VIEWS.size()):
					if ray.dot(VIEWS[i])>ray.dot(VIEWS[best]): best=i
				var local:=bases[best].transposed()*ray
				var uv:=(Vector2(local.x,-local.y)/-local.z+Vector2.ONE)*.5
				var at:=(Vector2i(uv*FACE_SIZE)).clamp(Vector2i.ZERO,Vector2i.ONE*(FACE_SIZE-1))
				panorama.set_pixel(x,y,faces[best].get_pixelv(at))
		panorama.generate_mipmaps()
		var texture:=PortableCompressedTexture2D.new()
		texture.keep_compressed_buffer=true
		texture.create_from_image(panorama,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		texture.resource_name=label
		var err:=ResourceSaver.save(texture,target_dir.path_join(label+".res"),ResourceSaver.FLAG_COMPRESS)
		if err!=OK:
			push_error("Could not write "+label+": "+error_string(err))
			quit(1)
			return
		print("Saved ",label," ",panorama.get_size()," mipmaps ",panorama.get_mipmap_count())
	viewport.queue_free()
	for frame in 3: await process_frame
	quit()
