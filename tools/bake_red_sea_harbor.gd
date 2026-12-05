extends SceneTree
## Rebuild the editable Godot model assets from their dimensional layout.
## Run from this project with --headless --script res://tools/bake_red_sea_harbor.gd.
const DEST := "res://art/story/chapter1/red_sea/"
const CITY := preload("res://scripts/story/red_sea_harbor_geometry.gd")
const COAST := preload("res://scripts/story/red_sea_harbor_foreshore.gd")
const DOCKS := preload("res://scripts/story/red_sea_outer_docks.gd")

func _initialize() -> void:
	_bake.call_deferred()

func _bake() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	var status := _bake_model(CITY.new(), "HarborGeometry", "harbor_works.scn")
	if status == OK:
		status = _bake_model(COAST.new(), "Foreshore", "shore_and_wreck.scn")
	if status == OK:
		status = _bake_model(DOCKS.new(), "OuterDocks", "outer_docks.scn")
	if status == OK:
		status = ResourceSaver.save(_water_mesh(), DEST + "tide_mesh.res", ResourceSaver.FLAG_COMPRESS)
	if status == OK:
		var contacts := preload("res://tools/red_sea_contact_bake.gd").new()
		status = contacts.bake(PackedStringArray([DEST+"harbor_works.scn", DEST+"shore_and_wreck.scn"]),DEST+"tide_contact.res")
	if status == OK:
		var bed := preload("res://tools/red_sea_bed_bake.gd").new()
		status = bed.bake(DEST + "shore_and_wreck.scn", DEST + "tide_bed.res")
	quit(0 if status == OK else 1)

func _bake_model(model: Node3D, title: String, filename: String) -> Error:
	model.name = title
	root.add_child(model)
	model.build()
	for part in model.find_children("*", "", true, false):
		part.owner = model
	var packed := PackedScene.new()
	var err := packed.pack(model)
	if err == OK:
		err = ResourceSaver.save(packed, DEST + filename, ResourceSaver.FLAG_COMPRESS)
	print("Baked ", filename, " with ", model.find_children("*","",true,false).size(), " nodes: ", error_string(err))
	model.free()
	return err

func _water_mesh() -> ArrayMesh:
	# Resolve short crests in the visible foreground; beyond the wreck, grow
	# each interval from the same 40 cm spacing towards the far horizon.
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	const COLUMNS := 214
	const ROWS := 300
	const NEAR_ROWS := 180
	const SPACING := 0.4
	const GROWTH := 1.049
	for row in ROWS + 1:
		var depth := 0.7 + SPACING * mini(row, NEAR_ROWS)
		if row > NEAR_ROWS:
			depth += SPACING * (pow(GROWTH, row - NEAR_ROWS) - 1.0) / (GROWTH - 1.0)
		var width := 8.0 + depth * 1.16
		for col in COLUMNS + 1:
			vertices.append(Vector3(lerpf(-width, width, float(col)/COLUMNS), 0.0, 5.0 - depth))
	for row in ROWS:
		for col in COLUMNS:
			var a := row * (COLUMNS+1) + col
			var b := a + COLUMNS + 1
			indices.append_array(PackedInt32Array([a,b,a+1, a+1,b,b+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

