extends RefCounted
## Bakes the upper surface of the existing littoral mesh and rock shelves.
## Linear data: red encodes world Y, green identifies the upper surface as rock.

const SIZE := Vector2i(512, 1024)
const ORIGIN := Vector2(-22.0, -154.0)
const EXTENT := Vector2(62.0, 148.0)
const MIN_ELEVATION := -4.0
const MAX_ELEVATION := 1.0
const GROUND_SHADER := "res://shaders/preview/red_sea_littoral_ground.gdshader"
const ROCK_GROUPS := ["BrokenStrataAndWavecutLedges", "TidalRockOutcrops", "UndercutBasaltShelves"]
const CELL := EXTENT / Vector2(SIZE)

var _heights := PackedFloat32Array()
var _rock := PackedByteArray()

func bake(shore_path: String, destination: String) -> Error:
	var source := ResourceLoader.load(shore_path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if source == null:
		return ERR_CANT_OPEN
	var shore := source.instantiate() as Node3D
	if shore == null:
		return ERR_INVALID_DATA
	var bank := shore.get_node_or_null("RevetmentWalkSurface") as MeshInstance3D
	if bank == null or bank.mesh == null:
		shore.free()
		return ERR_INVALID_DATA
	_heights.resize(SIZE.x * SIZE.y)
	_heights.fill(MIN_ELEVATION)
	_rock.resize(_heights.size())
	_rock.fill(0)

	var sand_surfaces := 0
	for index in bank.mesh.get_surface_count():
		var material := bank.get_active_material(index) as ShaderMaterial
		if material != null and material.shader.resource_path == GROUND_SHADER:
			_rasterize_surface(bank.mesh, index, shore.transform * bank.transform, 0)
			sand_surfaces += 1
	for name: String in ROCK_GROUPS:
		var group := shore.get_node_or_null(name) as Node3D
		if group != null:
			_rasterize_rock(group, shore.transform)
	shore.free()
	if sand_surfaces == 0:
		return ERR_INVALID_DATA

	var pixels := PackedByteArray()
	pixels.resize(_heights.size() * 4)
	var occupied := 0
	var rocky := 0
	for index in _heights.size():
		var height := _heights[index]
		pixels[index*4] = roundi(clampf(inverse_lerp(MIN_ELEVATION, MAX_ELEVATION, height), 0.0, 1.0)*255.0)
		pixels[index*4+1] = _rock[index]
		pixels[index*4+3] = 255
		occupied += int(height > MIN_ELEVATION)
		rocky += int(_rock[index] != 0)
	var image := Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8, pixels)
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	print("Tide bed: ", SIZE, " occupied=", occupied, " rocky=", rocky)
	return ResourceSaver.save(texture, destination)

func _rasterize_rock(node: Node3D, parent: Transform3D) -> void:
	var transform := parent * node.transform
	if node is MeshInstance3D and node.mesh != null:
		for surface in node.mesh.get_surface_count():
			_rasterize_surface(node.mesh, surface, transform, 255)
	for child: Node in node.get_children():
		if child is Node3D:
			_rasterize_rock(child, transform)

func _rasterize_surface(mesh: Mesh, surface: int, transform: Transform3D, rock: int) -> void:
	if mesh is ArrayMesh and mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
		return
	var buffers := mesh.surface_get_arrays(surface)
	var vertices: PackedVector3Array = transform * (buffers[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var indices = buffers[Mesh.ARRAY_INDEX]
	if indices == null or indices.is_empty():
		for i in range(0, vertices.size()-2, 3):
			_rasterize_triangle(vertices[i], vertices[i+1], vertices[i+2], rock)
	else:
		for i in range(0, indices.size()-2, 3):
			_rasterize_triangle(vertices[indices[i]], vertices[indices[i+1]], vertices[indices[i+2]], rock)

func _rasterize_triangle(a: Vector3, b: Vector3, c: Vector3, rock: int) -> void:
	var pa := Vector2(a.x,a.z)
	var pb := Vector2(b.x,b.z)
	var pc := Vector2(c.x,c.z)
	var ab := pb-pa
	var ac := pc-pa
	var denominator := ab.cross(ac)
	if absf(denominator) < 0.000001:
		return
	var limits := Rect2(pa, Vector2.ZERO).expand(pb).expand(pc)
	var start := Vector2i(((limits.position-ORIGIN)/CELL-Vector2(0.5,0.5)).ceil()).max(Vector2i.ZERO)
	var end := Vector2i(((limits.end-ORIGIN)/CELL-Vector2(0.5,0.5)).floor()).min(SIZE-Vector2i.ONE)
	for y in range(start.y,end.y+1):
		var z := ORIGIN.y + (y+0.5)*CELL.y
		for x in range(start.x,end.x+1):
			var west := ORIGIN.x + (x+0.5)*CELL.x
			var offset := Vector2(west,z)-pa
			var u := offset.cross(ac)/denominator
			var v := ab.cross(offset)/denominator
			if u >= -0.00001 and v >= -0.00001 and u+v <= 1.00001:
				var height := a.y + u*(b.y-a.y) + v*(c.y-a.y)
				var index := y*SIZE.x+x
				if height > _heights[index]:
					_heights[index] = height
					_rock[index] = rock
