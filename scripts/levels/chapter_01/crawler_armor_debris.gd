extends Node3D
## The core blast throws a handful of painted armor plates onto the live lift deck.

const WAREHOUSE := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const PLATE_FLAT := Basis(Vector3.RIGHT, -PI * .5)
const PAINT_UV_CENTER := Vector2(.334, .86)
const PAINT_UV_SCALE := Vector2(-.071, .071)
const OFFSETS: Array[Vector3] = [
	Vector3(-.49, .68, .41), Vector3(.55, .64, .39), Vector3(.51, .71, -.22),
	Vector3(-.40, .71, -.48), Vector3(.33, .74, .77), Vector3(-.36, .55, .90),
	Vector3(.23, .75, -.64),
]
const PLATE_SIZES: Array[float] = [1.23, 1.11, .89, .76, .61, .53, .47]

var _shell: MeshInstance3D
var _panels: Array[ArrayMesh] = []
var _flying: Array[Dictionary] = []


func configure(shell: MeshInstance3D) -> void:
	_shell = shell
	var paint := shell.get_active_material(0)
	if paint is BaseMaterial3D:
		var pixel_paint := paint.duplicate() as BaseMaterial3D
		pixel_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		paint = pixel_paint
	var metal := (WAREHOUSE.materials().steel_mid as StandardMaterial3D).duplicate() as StandardMaterial3D
	metal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	metal.albedo_color = Color("8c9aa2")
	metal.roughness = .54
	_panels.append(_plate(PackedVector2Array([Vector2(-.44, -.19), Vector2(.19, -.29),
		Vector2(.41, -.10), Vector2(.32, .23), Vector2(.02, .15), Vector2(-.20, .28), Vector2(-.47, .10)]), paint, metal))
	_panels.append(_plate(PackedVector2Array([Vector2(-.33, -.27), Vector2(.18, -.25),
		Vector2(.42, -.04), Vector2(.23, .10), Vector2(.29, .30), Vector2(-.17, .24), Vector2(-.39, .01)]), paint, metal))
	_panels.append(_plate(PackedVector2Array([Vector2(-.29, -.12), Vector2(.17, -.20),
		Vector2(.36, .07), Vector2(.04, .23), Vector2(-.10, .12), Vector2(-.34, .17)]), paint, metal))


func _ready() -> void:
	set_physics_process(false)


func eject(core_at: Vector3) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 806
	var core := to_local(core_at)
	var initial_basis := global_basis.inverse() * _shell.global_basis * PLATE_FLAT
	for i in OFFSETS.size():
		var piece := MeshInstance3D.new()
		piece.name = "ArmorPlate%d" % i
		piece.mesh = _panels[i % _panels.size()]
		piece.position = to_local(_shell.to_global(OFFSETS[i]))
		piece.basis = initial_basis.rotated(Vector3.UP, random.randf_range(-.35, .35)).scaled(Vector3.ONE * PLATE_SIZES[i])
		add_child(piece)
		var heading := (piece.position - core).slide(Vector3.UP).normalized()
		heading = heading.rotated(Vector3.UP, random.randf_range(-.22, .22))
		var lift := random.randf_range(4.2, 6.5)
		var speed := random.randf_range(4.3, 7.7)
		var tumble := random.randf_range(6., 11.)
		var spin := (heading.cross(Vector3.UP) + Vector3.UP * random.randf_range(-.65, .65)) * tumble
		_flying.append({"node":piece, "vel":heading*speed + Vector3.UP*lift, "spin":spin,
			"bounds":piece.mesh.get_aabb(), "scale":piece.scale, "age":0.0, "settled":false})
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	FREIGHT.tick_container_debris(delta, _flying, PLAN.ARENA_DECK)
	if _flying.is_empty(): queue_free()


func _plate(outline: PackedVector2Array, paint: Material, metal: Material) -> ArrayMesh:
	var rim := PackedVector3Array()
	var back := PackedVector3Array()
	var face_uv := PackedVector2Array()
	for point in outline:
		var bend := maxf(0., point.x + point.y - .06) * .24
		rim.append(Vector3(point.x, point.y, .031 + bend))
		back.append(Vector3(point.x, point.y, -.031 + bend))
		face_uv.append(PAINT_UV_CENTER + point * PAINT_UV_SCALE)
	var builder := WAREHOUSE.MeshBuilder.new()
	var triangles := Geometry2D.triangulate_polygon(outline)
	for i in range(0, triangles.size(), 3):
		var a := triangles[i]
		var b := triangles[i + 1]
		var c := triangles[i + 2]
		var normal := (rim[b] - rim[a]).cross(rim[c] - rim[a]).normalized()
		if normal.z < 0.: normal = -normal
		builder._tri(paint, rim[a], rim[b], rim[c], normal, face_uv[a], face_uv[b], face_uv[c])
		builder._tri(metal, back[a], back[b], back[c], -normal, outline[a], outline[b], outline[c])
	for i in outline.size():
		var next := (i + 1) % outline.size()
		var edge := rim[next] - rim[i]
		builder.quad(metal, rim[i], rim[next], back[next], back[i], Vector3(edge.y, -edge.x, 0.))
	return builder.bake()
