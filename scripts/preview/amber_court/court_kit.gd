extends RefCounted

const PAPER := preload("res://shaders/preview/amber_court_paper.gdshader")
const SAND := preload("res://shaders/preview/amber_court_sand.gdshader")
const GLASS := preload("res://shaders/preview/amber_court_glass.gdshader")
const FLOOR := preload("res://shaders/preview/amber_court_floor.gdshader")
const MAINTENANCE := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const WEAR := preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Diffuse.res")
const WOOD := "res://art/Dream/ReceptionLobby/walnut_veneer/"
const TILE := "res://art/Dream/CC0/AtriumLoop11/polyhaven/large_grey_tiles_"
const CONCRETE := "res://art/Dream/CC0/AtriumLoop11/polyhaven/precast_concrete_wall_"

var materials: Dictionary[StringName, Material] = {}
var _boxes := BoxMesh.new()
var _quads := QuadMesh.new()
var _plane := PlaneMesh.new()
var _cylinders: Dictionary[Vector2, CylinderMesh] = {}
var _batches: Dictionary = {}
var _bodies: Dictionary[StringName, StaticBody3D] = {}
var _world: Node3D


func _init(world: Node3D) -> void:
	_world = world
	_plane.size = Vector2.ONE
	_make_materials()


func _finish(key: StringName, tint: String, roughness: float, specular := 0.31) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = str(key)
	material.albedo_color = Color(tint)
	material.roughness = roughness
	material.metallic_specular = specular
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	materials[key] = material
	return material


func _small_map(path: String, is_normal := false, target := Vector2i(128, 128)) -> ImageTexture:
	var source := load(path) as Texture2D
	var image := source.get_image()
	if image.is_compressed():
		image.decompress()
	image.resize(target.x, target.y, Image.INTERPOLATE_LANCZOS)
	image.generate_mipmaps(is_normal)
	return ImageTexture.create_from_image(image)


func _pbr(material: StandardMaterial3D, color: Texture2D, normal: Texture2D, uv: Vector3, relief: float) -> void:
	material.albedo_texture = color
	material.normal_enabled = true
	material.normal_texture = normal
	material.normal_scale = relief
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = uv


func _light_finish(key: StringName, tint: String, power: float) -> void:
	var material := _finish(key, tint, 0.68)
	material.emission_enabled = true
	material.emission = Color(tint)
	material.emission_energy_multiplier = power


func _paper(key: StringName, color: String, pigment: String, glow: float, motif: float, shift := 0.0) -> void:
	var material := ShaderMaterial.new()
	material.resource_name = str(key)
	material.shader = PAPER
	material.set_shader_parameter("paper", Color(color))
	material.set_shader_parameter("ink", Color(pigment))
	material.set_shader_parameter("lamp", glow)
	material.set_shader_parameter("print_strength", motif)
	material.set_shader_parameter("print_shift", shift)
	materials[key] = material


func _floor_material(key: StringName, tint: String, maps: Array[Texture2D], timber: bool) -> void:
	var material := ShaderMaterial.new()
	material.resource_name = str(key)
	material.shader = FLOOR
	material.set_shader_parameter("tint", Color(tint))
	material.set_shader_parameter("finish", maps[0])
	material.set_shader_parameter("finish_normal", maps[1])
	material.set_shader_parameter("finish_roughness", maps[2])
	material.set_shader_parameter("wear", WEAR)
	material.set_shader_parameter("timber", timber)
	materials[key] = material


func _make_materials() -> void:
	var walnut := _small_map(WOOD + "albedo.jpg")
	var walnut_normal := _small_map(WOOD + "normal.jpg", true)
	_floor_material(&"WornWalnut", "916749", [walnut, walnut_normal, _small_map(WOOD + "roughness.jpg")], true)
	var stone_size := Vector2i(192, 224)
	_floor_material(&"WornStone", "718482", [_small_map(TILE + "diff_1k.jpg", false, stone_size),
		_small_map(TILE + "nor_gl_1k.jpg", true, stone_size),
		_small_map(TILE + "rough_1k.jpg", false, stone_size)], false)
	for data: Array in [[&"Walnut", "ae8865", 0.67], [&"Endgrain", "5a463b", 0.81],
			[&"Posts", "635344", 0.77], [&"Furniture", "835b43", 0.68]]:
		var wood := _finish(data[0], data[1], data[2])
		_pbr(wood, walnut, walnut_normal, Vector3(0.36, 0.29, 0.24), 0.48)
	var stone := _finish(&"Slate", "849695", 0.73)
	_pbr(stone, _small_map(TILE + "diff_1k.jpg"), _small_map(TILE + "nor_gl_1k.jpg", true),
		Vector3.ONE * 0.25, 0.67)
	var plaster := _finish(&"Plaster", "58666c", 0.89)
	_pbr(plaster, _small_map(CONCRETE + "diff_1k.jpg"), _small_map(CONCRETE + "nor_gl_1k.jpg", true),
		Vector3.ONE * 0.25, 0.42)
	_finish(&"Cut", "10181d", 0.96, 0.10)
	var black := MAINTENANCE.wall_top_black()
	black.disable_fog = true
	materials[&"TopBlack"] = black
	_finish(&"GardenBasin", "304946", 0.85)
	_finish(&"Iron", "343b39", 0.66)
	_finish(&"Bronze", "80694c", 0.55)
	_finish(&"LampShade", "49564d", 0.59)
	_finish(&"RailDetail", "76614d", 0.73)
	_finish(&"Lacquer", "6e2826", 0.74)
	_finish(&"LacquerDark", "4b2928", 0.88)
	_finish(&"Cloth", "9b3e34", 0.95)
	_finish(&"Cushion", "4b3331", 0.98)
	_finish(&"Ivory", "d7c9ac", 0.67)
	_finish(&"Ceramic", "516960", 0.63)
	_light_finish(&"CourtRim", "afc0b7", 0.49)
	_light_finish(&"CourtWarmRim", "bba080", 0.44)
	_light_finish(&"Sconce", "ffd19b", 1.32)
	_light_finish(&"Lamp", "ffdbaa", 1.58)
	_paper(&"PaperHoney", "c49e70", "663c2c", 0.46, 0.0)
	_paper(&"PaperCream", "e1bd83", "784832", 0.54, 0.0)
	_paper(&"PaperMuted", "a78462", "5f4a3e", 0.26, 0.12)
	_paper(&"PaperDusk", "548496", "1d3947", 0.42, 0.67)
	_paper(&"PaperMoon", "699eaf", "2b4e5f", 0.48, 0.27, 0.21)
	_paper(&"InkPanel", "d7af74", "5c3c34", 0.54, 0.78)
	_paper(&"InkPanelDusk", "b89461", "543d35", 0.34, 0.84, 0.17)
	var sand := ShaderMaterial.new()
	sand.resource_name = "Raked gravel"
	sand.shader = SAND
	materials[&"Sand"] = sand
	var glass := ShaderMaterial.new()
	glass.resource_name = "Clear glass with local reflections"
	glass.shader = GLASS
	glass.render_priority = 1
	materials[&"ReflectiveGlass"] = glass


func box(group: Node3D, at: Vector3, size: Vector3, material: StringName, cast_shadow := true,
		orientation := Basis.IDENTITY) -> void:
	_queue(group, _boxes, Transform3D(orientation.scaled_local(size), at), material, cast_shadow)


func sheet(group: Node3D, at: Vector3, size: Vector2, material: StringName, yaw := 0.0) -> void:
	var axes := Basis(Vector3.UP, yaw)
	_queue(group, _quads, Transform3D(axes.scaled_local(Vector3(size.x, size.y, 1)), at), material, false)


func floor_surface(group: Node3D, at: Vector3, size: Vector2, material: StringName) -> void:
	var axes := Basis.from_scale(Vector3(size.x, 1, size.y))
	_queue(group, _plane, Transform3D(axes, at), material, false)


func rod(group: Node3D, a: Vector3, b: Vector3, width: float, depth: float, material: StringName) -> void:
	var up := (b - a).normalized()
	var side := Vector3.FORWARD.cross(up).normalized()
	if absf(up.dot(Vector3.FORWARD)) > 0.98:
		side = Vector3.RIGHT
	var axes := Basis(side, up, side.cross(up).normalized())
	box(group, (a + b) * 0.5, Vector3(width, a.distance_to(b), depth), material, true, axes)


func round_piece(group: Node3D, at: Vector3, diameter: float, height: float, material: StringName,
		top_ratio := 1.0, segments := 8) -> void:
	var key := Vector2(top_ratio, segments)
	if not _cylinders.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = top_ratio * 0.5
		mesh.bottom_radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = segments
		mesh.rings = 0
		_cylinders[key] = mesh
	var size := Vector3(diameter, height, diameter)
	_queue(group, _cylinders[key], Transform3D(Basis.from_scale(size), at), material, true)


func _queue(group: Node3D, mesh: Mesh, transform: Transform3D, material: StringName, casts: bool) -> void:
	var key := "%s/%s/%s/%s" % [group.get_instance_id(), mesh.get_instance_id(), material, casts]
	if not _batches.has(key):
		_batches[key] = {"group": group, "mesh": mesh, "material": material, "casts": casts, "placements": []}
	_batches[key]["placements"].append(transform)


func finish_batches() -> void:
	for data: Dictionary in _batches.values():
		var placements: Array = data["placements"]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = data["mesh"]
		batch.instance_count = placements.size()
		for i in placements.size():
			batch.set_instance_transform(i, placements[i])
		var instance := MultiMeshInstance3D.new()
		instance.name = data["material"]
		instance.multimesh = batch
		instance.material_override = materials[data["material"]]
		instance.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if data["casts"]
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		data["group"].add_child(instance, true)
	_batches.clear()


func _body(key: StringName) -> StaticBody3D:
	if not _bodies.has(key):
		var body := StaticBody3D.new()
		body.name = key
		_world.add_child(body)
		_bodies[key] = body
	return _bodies[key]


func colliding_box(key: StringName, at: Vector3, size: Vector3, axes := Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var piece := CollisionShape3D.new()
	piece.shape = shape
	piece.transform = Transform3D(axes, at)
	_body(key).add_child(piece)


func ramp(key: StringName, x: float, width: float, front: float, rear: float, low: float, high: float) -> void:
	var points := PackedVector3Array()
	for sx: float in [-width * 0.5, width * 0.5]:
		points.append(Vector3(x + sx, low, front))
		points.append(Vector3(x + sx, high, rear))
		points.append(Vector3(x + sx, low - 0.24, front))
		points.append(Vector3(x + sx, high - 0.24, rear))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var piece := CollisionShape3D.new()
	piece.shape = shape
	_body(key).add_child(piece)
