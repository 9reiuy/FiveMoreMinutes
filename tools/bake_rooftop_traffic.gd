extends SceneTree
## Bake the closed, in-flight pose of the art-workshop GLBs. Surface materials and UVs come from the originals.
const DEST := "res://resources/preview/rooftop_diner/traffic/"
const SETS := {
	"CivilianHovercars_20261124": ["Hover_Sedan", "Hover_SUV", "Hover_Van"],
	"CivilianHovercars_Batch02_20261124": ["Hover_CityCar", "Hover_Fastback", "Hover_Pickup"],
	"FlyingTaxi_20261124": ["Flying_Taxi"]
}

func _initialize() -> void:
	bake_all.call_deferred()

func bake_all() -> void:
	var source := ProjectSettings.globalize_path("res://../ArtExperiments").simplify_path()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	for folder: String in SETS:
		for model: String in SETS[folder]:
			var original := source.path_join(folder).path_join("exports").path_join(model+".glb")
			if not FileAccess.file_exists(original) or not bake(original,model):
				printerr("Could not bake ", original)
				quit(1)
				return
	quit()

func bake(path: String, model: String) -> bool:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	if document.append_from_buffer(FileAccess.get_file_as_bytes(path),path.get_base_dir(),state)!=OK: return false
	var body := document.generate_scene(state)
	if not body: return false
	root.add_child(body)
	if model=="Flying_Taxi":
		var animation: AnimationPlayer = body.find_children("*","AnimationPlayer",true,false)[0]
		animation.play(&"Gullwing")
		animation.seek(0.0,true)
		animation.advance(0.0)
	var parts := body.find_children("*","MeshInstance3D",true,false)
	var first := true
	var bounds := AABB()
	for part: MeshInstance3D in parts:
		var region := part.global_transform * part.get_aabb()
		bounds = region if first else bounds.merge(region)
		first = false
	var output := ArrayMesh.new()
	var by_material := {}
	var texture_cache := {}
	for part: MeshInstance3D in parts:
		var pose := part.global_transform
		pose.origin -= bounds.get_center()
		for i in part.mesh.get_surface_count():
			var material := part.get_active_material(i) as StandardMaterial3D
			if material==null: return false
			if not by_material.has(material):
				pack_textures(material,texture_cache)
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tool.set_material(material)
				by_material[material] = tool
			var tool: SurfaceTool = by_material[material]
			tool.append_from(part.mesh,i,pose)
	var lamp_points := PackedVector3Array()
	for material: StandardMaterial3D in by_material:
		var tool: SurfaceTool = by_material[material]
		tool.commit(output)
		if material.resource_name.begins_with("Ruby") or material.resource_name.begins_with("Brake and service"):
			var vertices: PackedVector3Array = tool.commit_to_arrays()[Mesh.ARRAY_VERTEX]
			for p in vertices:
				if p.x>0.2 and p.z < -bounds.size.z*0.29: lamp_points.append(p)
	if lamp_points.is_empty() or texture_cache.is_empty():
		printerr("Missing texture or tail lamp in ",model,"; mats ",by_material.keys())
		return false
	var lens := AABB(lamp_points[0],Vector3.ZERO)
	for p in lamp_points: lens = lens.expand(p)
	var socket := lens.get_center()
	socket.z = lens.position.z-0.008
	output.set_meta(&"rear_lamp",socket)
	output.set_meta(&"source_glb_sha256",FileAccess.get_sha256(path))
	output.resource_name = model
	var resource := DEST+model.to_lower()+".res"
	if ResourceSaver.save(output,resource,ResourceSaver.FLAG_COMPRESS)!=OK: return false
	var reloaded := ResourceLoader.load(resource,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as ArrayMesh
	var checks := 0
	for i in reloaded.get_surface_count():
		var mat := reloaded.surface_get_material(i) as StandardMaterial3D
		if mat.albedo_texture:
			var pixels := mat.albedo_texture.get_image()
			if not pixels or pixels.is_empty(): return false
			checks+=1
	print("BAKED ",model," textures ",checks," size ",output.get_aabb().size," tail ",socket)
	body.free()
	return checks>0

func pack_textures(material: StandardMaterial3D, cache: Dictionary) -> void:
	for channel in BaseMaterial3D.TEXTURE_MAX:
		var source := material.get_texture(channel)
		if source==null: continue
		if not cache.has(source):
			var pixels := source.get_image()
			if pixels.is_compressed(): pixels.decompress()
			if not pixels.has_mipmaps(): pixels.generate_mipmaps(channel==BaseMaterial3D.TEXTURE_NORMAL)
			var stable := PortableCompressedTexture2D.new()
			stable.keep_compressed_buffer = true
			stable.create_from_image(pixels,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
			stable.resource_name = source.resource_name
			cache[source] = stable
		material.set_texture(channel,cache[source])
