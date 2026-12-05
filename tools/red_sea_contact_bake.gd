extends RefCounted
## Stores metres to the actual sea-level intersection of the baked meshes.
## This is a spatial lookup (linear R8); it contains no scenery or colour.
const SIDE := 1024
const ORIGIN := Vector2(-94,-173)
const EXTENT := Vector2(164,182)
const REACH := 3.5
const LEVEL := 0.015
var distances := PackedByteArray()
var segments := 0

func bake(paths: PackedStringArray, destination: String) -> Error:
	distances.resize(SIDE*SIDE)
	distances.fill(255)
	for path in paths:
		var scene: PackedScene = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		var model := scene.instantiate() as Node3D
		_trace(model,Transform3D.IDENTITY)
		model.free()
	if segments == 0:
		return ERR_INVALID_DATA
	var field := Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_L8,distances)
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(field,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	print("Tide contact field: ",segments," mesh intersections, ",SIDE," square")
	return ResourceSaver.save(texture,destination)

func _trace(node: Node, parent: Transform3D) -> void:
	if node.has_meta("tide_decoration"): return
	var transform := parent
	if node is Node3D: transform = parent * node.transform
	if node is MeshInstance3D and node.mesh:
		_trace_mesh(node.mesh,transform)
	if node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
		for i in node.multimesh.instance_count:
			_trace_mesh(node.multimesh.mesh,transform * node.multimesh.get_instance_transform(i))
	for child in node.get_children():
		_trace(child,transform)

func _trace_mesh(mesh: Mesh, transform: Transform3D) -> void:
	var bounds: AABB = transform * mesh.get_aabb()
	if bounds.end.y < LEVEL or bounds.position.y > LEVEL:
		return
	var survey := Rect2(ORIGIN,EXTENT).grow(REACH)
	if not survey.intersects(Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z)),true):
		return
	var faces := mesh.get_faces()
	for i in range(0,faces.size(),3):
		var a := transform * faces[i]
		var b := transform * faces[i+1]
		var c := transform * faces[i+2]
		var ab := (a.y < LEVEL) != (b.y < LEVEL)
		var bc := (b.y < LEVEL) != (c.y < LEVEL)
		var ca := (c.y < LEVEL) != (a.y < LEVEL)
		if not (ab or bc): continue
		var p := _intersection(a,b) if ab else _intersection(b,c)
		var q := _intersection(c,a) if ca else _intersection(b,c)
		_rasterize(p,q)

func _intersection(a:Vector3,b:Vector3) -> Vector2:
	var v:=a.lerp(b,(LEVEL-a.y)/(b.y-a.y))
	return Vector2(v.x,v.z)

func _rasterize(a:Vector2,b:Vector2) -> void:
	var edge := b-a
	var squared := edge.length_squared()
	if squared < 0.0000001: return
	var step := EXTENT / SIDE
	var box := Rect2(a,Vector2.ZERO).expand(b).grow(REACH)
	var start := Vector2i(((box.position-ORIGIN)/step).floor()).max(Vector2i.ZERO)
	var end := Vector2i(((box.end-ORIGIN)/step).ceil()).min(Vector2i(SIDE-1,SIDE-1))
	if start.x>end.x or start.y>end.y: return
	segments+=1
	for y in range(start.y,end.y+1):
		var row_z := ORIGIN.y+(y+0.5)*step.y
		for x in range(start.x,end.x+1):
			var relative := Vector2(ORIGIN.x+(x+0.5)*step.x,row_z)-a
			var t := clampf(relative.dot(edge)/squared,0.0,1.0)
			var length_to_edge := (relative-edge*t).length()
			var sample_value := roundi(minf(1.0,length_to_edge/REACH)*255)
			var idx := y*SIDE+x
			distances[idx] = mini(distances[idx],sample_value)
