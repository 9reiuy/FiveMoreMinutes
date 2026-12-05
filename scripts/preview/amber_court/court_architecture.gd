extends RefCounted

const Kit := preload("res://scripts/preview/amber_court/court_kit.gd")
const UPPER_Y := 3.26
const GALLERY_EDGE := -6.32
const STAIR_X := 8.62
const STAIR_WIDTH := 1.92
const STAIR_FOOT := 0.82
const PIT_HALF := Vector2(4.68, 3.26)

var upper_rear: Node3D
var upper_west: Node3D
var upper_east: Node3D
var _world: Node3D
var _kit: Kit


func _init(world: Node3D, kit: Kit) -> void:
	_world = world
	_kit = kit


func _group(title: String) -> Node3D:
	var group := Node3D.new()
	group.name = title
	_world.add_child(group)
	return group


func build() -> void:
	_build_base()
	_build_garden()
	_build_facades()
	_build_gallery()
	_build_stairs()
	_build_top_black()


func _bounds(group: Node3D, left: float, right: float, back: float, front: float,
		surface: float, depth: float, material: StringName) -> void:
	var at := Vector3((left + right) * 0.5, surface - depth * 0.5, (back + front) * 0.5)
	_kit.box(group, at, Vector3(right - left, depth, front - back), material, false)


func _finished_deck(group: Node3D, area: Vector4, y: float, edging: StringName, face: StringName) -> void:
	_bounds(group, area.x, area.y, area.z, area.w, y - 0.006, 0.235, edging)
	var center := Vector3((area.x + area.y) * 0.5, y, (area.z + area.w) * 0.5)
	_kit.floor_surface(group, center, Vector2(area.y - area.x, area.w - area.z), face)


func _build_base() -> void:
	var base := _group("GroundLevel")
	# The physics deck sits flush across the finishes, including the glass.
	_kit.colliding_box(&"Ground", Vector3(0, -0.144, -0.63), Vector3(24, 0.31, 17.22))
	for bounds: Vector4 in [Vector4(-11.96, -6.94, -9.15, 7.96), Vector4(6.94, 11.96, -9.15, 7.96),
			Vector4(-6.94, 6.94, -9.15, -5.48), Vector4(-6.94, 6.94, 5.43, 7.96)]:
		_finished_deck(base, bounds, 0.013, &"Endgrain", &"WornWalnut")
	for slice: Vector4 in [Vector4(-6.94, -PIT_HALF.x, -5.48, 5.43),
			Vector4(PIT_HALF.x, 6.94, -5.48, 5.43), Vector4(-PIT_HALF.x, PIT_HALF.x, -5.48, -PIT_HALF.y),
			Vector4(-PIT_HALF.x, PIT_HALF.x, PIT_HALF.y, 5.43)]:
		_finished_deck(base, slice, 0.016, &"Slate", &"WornStone")
	for x: float in [-6.94, 6.94]:
		_kit.box(base, Vector3(x, 0.014, -0.025), Vector3(0.09, 0.025, 10.86), &"Bronze", false)
	for z: float in [-5.48, 5.43]:
		_kit.box(base, Vector3(0, 0.014, z), Vector3(13.90, 0.025, 0.09), &"Bronze", false)
	_bounds(base, -12.13, 12.13, -9.35, 8.06, -0.62, 0.78, &"Cut")
	_bounds(base, -2.36, 2.36, 7.96, 9.20, -0.02, 0.50, &"Slate")
	_kit.box(base, Vector3(0, 0.013, 7.94), Vector3(4.7, 0.047, 0.13), &"Bronze", false)
	_kit.colliding_box(&"Ground", Vector3(0, -0.174, 8.54), Vector3(4.7, 0.32, 1.32))
	_kit.colliding_box(&"HallBoundary", Vector3(0, 1.11, 9.23), Vector3(4.95, 2.4, 0.15))
	for side: int in [-1, 1]:
		_kit.colliding_box(&"HallBoundary", Vector3(side * 2.37, 0.78, 8.57), Vector3(0.17, 1.72, 1.42))
		_kit.colliding_box(&"HallBoundary", Vector3(side * 7.22, 0.88, 8.04), Vector3(9.74, 1.76, 0.23))
		_kit.box(base, Vector3(side * 7.22, 0.30, 8.06), Vector3(9.74, 0.67, 0.24), &"Cut")
		_kit.box(base, Vector3(side * 7.22, 0.602, 8.06), Vector3(9.74, 0.129, 0.34), &"Endgrain")
		_kit.colliding_box(&"HallBoundary", Vector3(side * 12.02, 1.51, -0.63), Vector3(0.24, 3.2, 17.47))
	_kit.colliding_box(&"HallBoundary", Vector3(0, 1.54, -9.29), Vector3(24.06, 3.2, 0.22))


func _build_garden() -> void:
	var chamber := _group("GlassCourt")
	var bed := MeshInstance3D.new()
	var sand := PlaneMesh.new()
	sand.size = PIT_HALF * 2.0
	bed.name = "RakedGravel"
	bed.mesh = sand
	bed.material_override = _kit.materials[&"Sand"]
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bed.position = Vector3(0, -0.54, 0)
	chamber.add_child(bed)
	for side: int in [-1, 1]:
		var x := side * (PIT_HALF.x - 0.04)
		var z := side * (PIT_HALF.y - 0.04)
		_kit.box(chamber, Vector3(x, -0.26, 0), Vector3(0.11, 0.55, 6.53), &"GardenBasin", false)
		_kit.box(chamber, Vector3(0, -0.26, z), Vector3(9.34, 0.55, 0.11), &"GardenBasin", false)
		_kit.box(chamber, Vector3(x - side * 0.062, -0.136, 0), Vector3(0.041, 0.063, 6.30), &"CourtRim", false)
		_kit.box(chamber, Vector3(0, -0.136, z - side * 0.063), Vector3(9.14, 0.063, 0.041),
			&"CourtWarmRim" if side > 0 else &"CourtRim", false)
		_kit.box(chamber, Vector3(x, 0.018, 0), Vector3(0.128, 0.041, 6.59), &"Iron", false)
		_kit.box(chamber, Vector3(0, 0.018, z), Vector3(9.39, 0.041, 0.128), &"Iron", false)
	var cell := Vector2(1.56, 1.63)
	for col in 6:
		if col > 0:
			_kit.box(chamber, Vector3(-PIT_HALF.x + col * cell.x, 0.019, 0),
				Vector3(0.037, 0.028, 6.48), &"Iron", false)
		for row in 4:
			var tile := Vector3(-PIT_HALF.x + (col + 0.5) * cell.x, 0.0305,
				-PIT_HALF.y + (row + 0.5) * cell.y)
			_kit.floor_surface(chamber, tile, cell - Vector2(0.031, 0.030), &"ReflectiveGlass")
	for row in range(1, 4):
		_kit.box(chamber, Vector3(0, 0.019, -PIT_HALF.y + row * cell.y),
			Vector3(9.28, 0.029, 0.037), &"Iron", false)
	for detail: Array in [
			[Vector3(-2.56, -0.54, -0.79), Vector3(1.42, 0.39, 1.02), 33],
			[Vector3(-3.22, -0.54, -0.41), Vector3(0.82, 0.26, 0.54), 12],
			[Vector3(-2.72, -0.54, -1.55), Vector3(0.42, 0.17, 0.53), 17],
			[Vector3(1.97, -0.54, 1.07), Vector3(1.18, 0.37, 0.78), 24],
			[Vector3(2.65, -0.54, 1.24), Vector3(0.61, 0.25, 0.65), 23],
			[Vector3(0.20, -0.54, -1.72), Vector3(0.83, 0.30, 0.73), 48],
			[Vector3(-0.28, -0.54, -1.91), Vector3(0.36, 0.19, 0.34), 71],
			[Vector3(3.53, -0.54, -2.47), Vector3(0.39, 0.151, 0.28), 90],
			[Vector3(-3.74, -0.54, 1.78), Vector3(0.43, 0.128, 0.32), 85]]:
		_rock(chamber, detail[0], detail[1], detail[2])


func _faceted_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		expected: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(expected) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	for vertex: Vector3 in [a, b, c]:
		surface.set_normal(normal)
		surface.set_color(color)
		surface.add_vertex(vertex)


func _rock(group: Node3D, at: Vector3, size: Vector3, seed: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = seed
	var facets := 7 + seed % 3
	var low := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var cap := PackedVector3Array()
	var spin := random.randf_range(0, TAU)
	for i in facets:
		var angle := spin + TAU * i / facets + random.randf_range(-0.09, 0.09)
		var rim := Vector3(cos(angle), 0, sin(angle)) * size * random.randf_range(0.40, 0.59)
		low.append(rim * 0.77)
		shoulder.append(rim + Vector3.UP * (size.y * random.randf_range(0.20, 0.48)))
		cap.append(rim * random.randf_range(0.38, 0.71) +
			Vector3(size.x * 0.09, size.y * random.randf_range(0.75, 0.99), -size.z * 0.055))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := Color("47554e")
	var top := Color("788179")
	for i in facets:
		var j := (i + 1) % facets
		var side := (low[i] + low[j]).normalized()
		var mineral := dark.lerp(top, random.randf_range(0.0, 0.37))
		_faceted_triangle(surface, low[i], shoulder[i], shoulder[j], side, mineral)
		_faceted_triangle(surface, low[i], shoulder[j], low[j], side, mineral.darkened(0.08))
		_faceted_triangle(surface, shoulder[i], cap[i], cap[j], side + Vector3.UP, mineral.lightened(0.06))
		_faceted_triangle(surface, shoulder[i], cap[j], shoulder[j], side + Vector3.UP, mineral)
		_faceted_triangle(surface, cap[i], cap[j], Vector3(size.x * 0.09, size.y, -size.z * 0.055),
			Vector3.UP, top.lerp(mineral, random.randf_range(0.12, 0.65)))
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface.commit()
	var slate := StandardMaterial3D.new()
	slate.vertex_color_use_as_albedo = true
	slate.vertex_color_is_srgb = true
	slate.roughness = 0.89
	slate.metallic_specular = 0.22
	mesh.material_override = slate
	mesh.position = at
	group.add_child(mesh)


func _screen(group: Node3D, at: Vector3, size: Vector2, yaw: float, columns: int, rows: int,
		material: StringName, dark := false) -> void:
	var axes := Basis(Vector3.UP, yaw)
	var edge: StringName = &"Iron" if dark else &"Posts"
	_kit.sheet(group, at, size, material, yaw)
	for x: float in [-size.x * 0.5, size.x * 0.5]:
		_kit.box(group, at + axes * Vector3(x, 0, 0.045), Vector3(0.105, size.y + 0.16, 0.13), edge, true, axes)
	for y: float in [-size.y * 0.5, size.y * 0.5]:
		_kit.box(group, at + axes * Vector3(0, y, 0.045), Vector3(size.x + 0.111, 0.105, 0.13), edge, true, axes)
	for index in range(1, columns):
		var x := size.x * (float(index) / columns - 0.5)
		_kit.box(group, at + axes * Vector3(x, 0, 0.034), Vector3(0.047, size.y, 0.060), edge, true, axes)
	for index in range(1, rows):
		var y := size.y * (float(index) / rows - 0.5)
		_kit.box(group, at + axes * Vector3(0, y, 0.031), Vector3(size.x, 0.034, 0.055), edge, true, axes)


func _column(group: Node3D, x: float, z: float, bottom: float, top: float, width: float) -> void:
	_kit.box(group, Vector3(x, (bottom + top) * 0.5, z), Vector3(width, top - bottom, width), &"Posts")
	_kit.box(group, Vector3(x, bottom + 0.10, z), Vector3(width + 0.13, 0.20, width + 0.13), &"Endgrain")
	_kit.box(group, Vector3(x, bottom + 0.234, z), Vector3(width + 0.075, 0.05, width + 0.075), &"Bronze")
	_kit.box(group, Vector3(x, top - 0.115, z), Vector3(width + 0.19, 0.23, width + 0.19), &"Endgrain")


func _build_facades() -> void:
	var back := _group("RearScreenWall")
	var west := _group("MoonlitWindows")
	var east := _group("SideBooths")
	_kit.box(back, Vector3(0, 3.17, -9.41), Vector3(24.14, 6.50, 0.28), &"Plaster")
	_kit.box(back, Vector3(0, 3.14, -9.20), Vector3(24.05, 0.32, 0.17), &"Endgrain")
	_kit.box(back, Vector3(0, 6.10, -9.18), Vector3(24.11, 0.27, 0.18), &"Posts")
	for index in 8:
		var x := -10.5 + 3.0 * index
		_kit.box(back, Vector3(x, 0.228, -9.19), Vector3(2.89, 0.46, 0.25), &"Endgrain")
		var painted := index in [3, 4]
		var paper: StringName = &"PaperMuted"
		if painted:
			paper = &"InkPanel" if index == 3 else &"InkPanelDusk"
		elif index in [1, 5, 7]:
			paper = &"PaperHoney" if index != 7 else &"PaperCream"
		_screen(back, Vector3(x, 1.68, -9.24), Vector2(2.84, 2.43), 0.0,
			2 if painted else 4, 1 if painted else 4, paper)
		if index in [0, 3, 5, 7]:
			_kit.box(back, Vector3(x, 5.39, -9.20), Vector3(2.85, 1.37, 0.225), &"Endgrain")
			for leaf: float in [-0.89, 0.0, 0.89]:
				_kit.box(back, Vector3(x + leaf, 5.40, -9.072), Vector3(0.729, 1.23, 0.037),
					&"LacquerDark" if index in [3, 5] else &"Plaster")
			_screen(back, Vector3(x, 4.077, -9.24), Vector2(2.84, 1.03), 0.0, 5, 2, &"PaperMuted")
		else:
			var upper_paper: StringName = &"InkPanelDusk" if index in [1, 6] else &"PaperHoney"
			_screen(back, Vector3(x, 4.83, -9.24), Vector2(2.84, 2.47), 0.0, 3, 2, upper_paper)
		_kit.box(back, Vector3(x, 3.48, -9.165), Vector3(2.89, 0.38, 0.20), &"Endgrain")
		if index in [2, 4, 6]:
			_kit.box(back, Vector3(x - 1.19, 5.13, -9.07), Vector3(0.15, 0.37, 0.12), &"Sconce", false)
		if index in [0, 3, 4, 7]:
			_kit.box(back, Vector3(x, 2.965, -9.12), Vector3(0.32, 0.19, 0.09), &"Sconce", false)
	for index in 9:
		_column(back, -12.0 + index * 3.0, -9.14, 0.0, 6.44, 0.24)
	_kit.box(west, Vector3(-12.19, 2.91, -0.64), Vector3(0.32, 5.82, 17.10), &"Plaster")
	_kit.box(west, Vector3(-11.96, 0.36, -0.64), Vector3(0.21, 0.73, 17.11), &"Endgrain")
	_kit.box(west, Vector3(-11.94, 3.20, -0.64), Vector3(0.24, 0.22, 17.11), &"Iron")
	for index in 7:
		var z := -7.95 + 2.43 * index
		_screen(west, Vector3(-11.96, 1.92, z), Vector2(2.27, 2.13), PI * 0.5, 4, 4,
			&"PaperMoon" if index in [1, 4, 5] else &"PaperDusk", true)
		_screen(west, Vector3(-11.96, 4.50, z), Vector2(2.27, 2.213), PI * 0.5, 3, 3,
			&"PaperDusk", true)
		_column(west, -11.84, z - 1.20, 0, 5.79, 0.22)
	_kit.box(east, Vector3(12.11, 0.39, -0.64), Vector3(0.29, 0.82, 17.15), &"Plaster")
	for index in 3:
		var z := -7.914 + 2.51 * index
		_screen(east, Vector3(11.99, 1.80, z), Vector2(2.36, 2.05), -PI * 0.5, 3, 3,
			&"PaperHoney" if index == 0 else &"InkPanel")
		_column(east, 11.94, z - 1.2, 0.0, 3.22, 0.22)
	_kit.box(east, Vector3(12.07, 3.22, -5.41), Vector3(0.38, 0.223, 7.56), &"Posts")
	# The near walls are cut at the dark cap for the gameplay camera.
	for x: float in [-2.31, 2.31]:
		_column(back, x, 8.03, 0.0, 2.52, 0.29)
		_kit.box(back, Vector3(x, 1.59, 8.21), Vector3(0.20, 0.41, 0.14), &"Lamp", false)
		_kit.colliding_box(&"HallBoundary", Vector3(x, 1.27, 8.03), Vector3(0.37, 2.54, 0.39))


func _guard(group: Node3D, a: Vector3, b: Vector3) -> void:
	var run := b - a
	var width := run.length()
	_kit.rod(group, a + Vector3.UP * 0.99, b + Vector3.UP * 0.99, 0.14, 0.105, &"Endgrain")
	_kit.rod(group, a + Vector3.UP * 0.936, b + Vector3.UP * 0.936, 0.092, 0.045, &"RailDetail")
	_kit.rod(group, a + Vector3.UP * 0.24, b + Vector3.UP * 0.24, 0.125, 0.12, &"Posts")
	var posts := ceili(width / 0.57)
	for index in range(posts + 1):
		var point := a.lerp(b, float(index) / posts)
		var heavy := index % 4 == 0 or index == posts
		var thickness := 0.12 if heavy else 0.050
		_kit.box(group, point + Vector3.UP * 0.50, Vector3(thickness, 1.0, thickness), &"Posts")
		if heavy:
			_kit.box(group, point + Vector3.UP * 1.02, Vector3(0.15, 0.07, 0.15), &"Bronze")
	var axes := Basis.looking_at(-run.normalized())
	_kit.colliding_box(&"GalleryGuards", (a+b) * 0.5 + Vector3.UP * 0.56, Vector3(0.13, 1.10, width), axes)


func _build_gallery() -> void:
	var supports := _group("GalleryColumns")
	upper_rear = _group("RearGallery")
	upper_west = _group("WestGallery")
	upper_east = _group("EastGallery")
	var stair_left := STAIR_X - STAIR_WIDTH * 0.5
	var stair_right := STAIR_X + STAIR_WIDTH * 0.5
	for x: float in [-11.44, -8.03, -4.24, -1.06, 2.78, 6.57, 11.41]:
		_column(supports, x, GALLERY_EDGE - 0.06, 0.0, UPPER_Y, 0.23)
		_kit.colliding_box(&"GallerySupports", Vector3(x, 1.50, GALLERY_EDGE - 0.06), Vector3(0.29, 3.10, 0.29))
	_kit.box(upper_rear, Vector3(0, UPPER_Y - 0.237, GALLERY_EDGE - 0.12),
		Vector3(23.82, 0.28, 0.38), &"Endgrain")
	_kit.box(upper_rear, Vector3(0, UPPER_Y - 0.324, GALLERY_EDGE + 0.025),
		Vector3(23.82, 0.071, 0.16), &"RailDetail")
	_finished_deck(upper_rear, Vector4(-11.94, 11.94, -9.11, GALLERY_EDGE),
		UPPER_Y + 0.002, &"Endgrain", &"WornWalnut")
	_kit.colliding_box(&"GalleryFloor", Vector3(0, UPPER_Y - 0.115, (-9.12+GALLERY_EDGE)*0.5),
		Vector3(23.91, 0.234, absf(-9.12-GALLERY_EDGE)))
	_guard(upper_rear, Vector3(-9.66, UPPER_Y, GALLERY_EDGE), Vector3(stair_left, UPPER_Y, GALLERY_EDGE))
	_guard(upper_rear, Vector3(stair_right, UPPER_Y, GALLERY_EDGE), Vector3(9.99, UPPER_Y, GALLERY_EDGE))
	for data: Array in [[upper_west, -11.94, -9.66, -1.32, -9.66],
			[upper_east, 9.99, 11.94, -2.10, 9.99]]:
		var group: Node3D = data[0]
		var left: float = data[1]
		var right: float = data[2]
		var tip: float = data[3]
		var inside: float = data[4]
		_finished_deck(group, Vector4(left, right, GALLERY_EDGE, tip),
			UPPER_Y + 0.002, &"Endgrain", &"WornWalnut")
		_kit.colliding_box(&"GalleryFloor", Vector3((left+right)*0.5, UPPER_Y-0.115, (GALLERY_EDGE+tip)*0.5),
			Vector3(right-left+0.009, 0.234, tip-GALLERY_EDGE+0.009))
		_guard(group, Vector3(inside, UPPER_Y, GALLERY_EDGE), Vector3(inside, UPPER_Y, tip))
		_guard(group, Vector3(left, UPPER_Y, tip), Vector3(right, UPPER_Y, tip))
		_column(supports, inside, tip - 0.08, 0.0, UPPER_Y, 0.21)
		_kit.colliding_box(&"GallerySupports", Vector3(inside, 1.53, tip - 0.08), Vector3(0.27, 3.11, 0.27))
	for x: float in [-12.02, 12.02]:
		_kit.colliding_box(&"GalleryGuards", Vector3(x, 4.14, -5.32), Vector3(0.20, 1.86, 7.81))
	_kit.colliding_box(&"GalleryGuards", Vector3(0, 4.14, -9.24), Vector3(24.05, 1.86, 0.22))
	for index in 8:
		var x := -10.3 + index * 2.94
		_kit.box(upper_rear, Vector3(x, 2.999, GALLERY_EDGE - 0.59), Vector3(0.20, 0.048, 0.18), &"Sconce", false)
		for z: float in [GALLERY_EDGE + 0.055, GALLERY_EDGE - 0.15]:
			_kit.box(upper_rear, Vector3(x, 3.017, z), Vector3(0.207, 0.24, 0.12), &"Posts")
		_kit.box(upper_rear, Vector3(x, 2.932, GALLERY_EDGE - 1.27), Vector3(0.155, 0.15, 2.36), &"Posts")


func _build_top_black() -> void:
	var caps := _group("TopBlack")
	_kit.box(caps, Vector3(0, 6.468, -9.38), Vector3(24.39, 0.115, 0.61), &"TopBlack", false)
	_kit.box(caps, Vector3(-12.15, 5.866, -0.64), Vector3(0.60, 0.117, 17.47), &"TopBlack", false)
	_kit.box(caps, Vector3(12.07, 3.370, -5.41), Vector3(0.53, 0.093, 7.81), &"TopBlack", false)
	_kit.box(caps, Vector3(12.07, 0.850, -0.64), Vector3(0.43, 0.111, 17.29), &"TopBlack", false)
	for side: int in [-1, 1]:
		_kit.box(caps, Vector3(side * 7.22, 0.689, 8.06), Vector3(9.75, 0.076, 0.41), &"TopBlack", false)
		_kit.box(caps, Vector3(side * 2.31, 2.548, 8.03), Vector3(0.50, 0.066, 0.50), &"TopBlack", false)


func _build_stairs() -> void:
	var stairs := _group("EastStairs")
	var steps := 20
	var tread := (STAIR_FOOT - GALLERY_EDGE) / steps
	var riser := UPPER_Y / steps
	for index in steps:
		var z := STAIR_FOOT - tread * (index + 0.5)
		var y := (index + 1) * riser
		_kit.box(stairs, Vector3(STAIR_X, y - 0.092, z), Vector3(STAIR_WIDTH + 0.06, 0.184, tread + 0.014), &"Endgrain")
		_kit.box(stairs, Vector3(STAIR_X, y - 0.013, z), Vector3(STAIR_WIDTH + 0.11, 0.056, tread + 0.046), &"Walnut")
		_kit.box(stairs, Vector3(STAIR_X, y - 0.002, z + tread * 0.50),
			Vector3(STAIR_WIDTH + 0.113, 0.041, 0.037), &"RailDetail")
	_kit.ramp(&"StairRamp", STAIR_X, STAIR_WIDTH + 0.02, STAIR_FOOT + 0.04, GALLERY_EDGE - 0.025, 0.022, UPPER_Y + 0.01)
	for side: int in [-1, 1]:
		var x := STAIR_X + side * (STAIR_WIDTH * 0.5 + 0.033)
		var low := Vector3(x, 0.02, STAIR_FOOT + 0.045)
		var high := Vector3(x, UPPER_Y, GALLERY_EDGE)
		_kit.rod(stairs, low - Vector3.UP * 0.135, high - Vector3.UP * 0.135, 0.22, 0.26, &"Posts")
		_kit.rod(stairs, low + Vector3.UP * 0.97, high + Vector3.UP * 0.97, 0.128, 0.104, &"Endgrain")
		_kit.rod(stairs, low + Vector3.UP * 0.31, high + Vector3.UP * 0.31, 0.061, 0.070, &"RailDetail")
		for post in range(11):
			var at := low.lerp(high, post / 10.0)
			var size := 0.13 if post % 5 == 0 else 0.062
			_kit.box(stairs, at + Vector3.UP * 0.47, Vector3(size, 1.0, size), &"Posts")
		var slope := (low - high).normalized()
		var axes := Basis(Vector3.RIGHT, slope.cross(Vector3.RIGHT), slope)
		_kit.colliding_box(&"StairGuards", (low + high) * 0.5 + Vector3.UP * 0.475,
			Vector3(0.115, 0.94, low.distance_to(high)), axes)
