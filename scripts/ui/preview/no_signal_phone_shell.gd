extends "res://scripts/ui/flip_phone_shell.gd"
## Ice-blue enamel clamshell used by the No Signal preview.

const SHAPE := preload("res://scripts/ui/preview/no_signal_handset_mesh.gd")
const KEYPAD := preload("res://scripts/ui/preview/no_signal_square_keypad.gd")
const GLASS_SIZE := Vector2(1.40, 2.49)
const PEBBLE := preload("res://assets/ui/preview/no_signal_handset/pebbled_coat.png")
const BRUSH := preload("res://assets/ui/preview/no_signal_handset/satin_brush.png")

func _ready() -> void:
	# Frame the full direction pad in the sample's 360-pixel-high layout.
	scale = Vector2(0.90, 0.90)
	_camera.fov = 27.0
	_camera.position.y = 0.35

class FinishBridge extends PhoneEnvironmentBridge:
	const FINISH := preload("res://scripts/ui/preview/no_signal_handset_surface.gdshader")
	var satin_room: ImageTexture

	func configure(source_world: Node3D, source_camera: Camera3D, phone_camera: Camera3D, target_root: Node3D, ui_texture: Texture2D, fallback: Texture2D = null) -> void:
		super.configure(source_world, source_camera, phone_camera, target_root, ui_texture, fallback)
		if fallback and not (source_world and source_camera):
			# Broad satin reflections keep the ambient colour and lose the fine linework of the 2D room.
			var filtered := fallback.get_image()
			if filtered and not filtered.is_empty():
				filtered.resize(20, 12, Image.INTERPOLATE_LANCZOS)
				satin_room = ImageTexture.create_from_image(filtered)

	func get_body_material(source: StandardMaterial3D) -> ShaderMaterial:
		if not source.has_meta(&"finish_texture"):
			body_shader = BODY_SHADER
			return super.get_body_material(source)
		body_shader = FINISH
		var material := super.get_body_material(source)
		material.set_shader_parameter(&"finish_texture", source.get_meta(&"finish_texture"))
		material.set_shader_parameter(&"finish_strength", source.get_meta(&"finish_strength"))
		material.set_shader_parameter(&"satin_room", satin_room)
		return material

func create_environment_bridge() -> PhoneEnvironmentBridge:
	return FinishBridge.new()

func _finish(material: StandardMaterial3D, detail: Texture2D, strength: float, roughness: float, metallic: float) -> void:
	material.set_meta(&"finish_texture", detail)
	material.set_meta(&"finish_strength", strength)
	material.roughness = roughness
	material.metallic = metallic
	material.metallic_specular = 0.54

func _surface(id: String, colour: String, texture: Texture2D, strength: float, rough: float, metal: float) -> StandardMaterial3D:
	var finish := _material(id, Color(colour), rough)
	_finish(finish, texture, strength, rough, metal)
	return finish

func _build_handset() -> void:
	var frame := _surface("ice_enamel", "acc8cd", PEBBLE, 0.23, 0.45, 0.23)
	frame.metallic_specular = 0.43
	var silver := _surface("silver_trim", "c0d0d1", BRUSH, 0.24, 0.32, 0.52)
	var seam := _surface("blue_steel_seam", "536d78", BRUSH, 0.31, 0.45, 0.38)
	var glass_seal := _surface("glass_seal", "191e24", PEBBLE, 0.16, 0.54, 0.06)
	var sheet := _surface("keypad_pearl", "c2d4d5", PEBBLE, 0.20, 0.40, 0.19)
	var keys := _surface("aqua_keys", "76b4c3", PEBBLE, 0.21, 0.45, 0.14)
	_lid.position.z = .17
	_closed_angle = PI - .045
	_build_cover(frame, silver, seam, glass_seal)
	for cover_part: Node3D in _lid.get_children():
		cover_part.position.z -= .10
	_build_spine(frame, silver, seam)
	KEYPAD.build(self, frame, sheet, seam, keys, silver)
	_finish_assembly(.80, silver)

func _finish_assembly(case_half_width: float, clasp: StandardMaterial3D) -> void:
	_charm = COW_CHARM.new()
	_charm.name = "PolishCowCharm"
	_charm.position = Vector3(case_half_width - .008, -.670, .051)
	_charm.case_half_width = case_half_width
	_charm.clasp_material = clasp
	_pointer_pose.add_child(_charm)

	# A broad reflection source for the bedside preview only lights the handset coating.
	# The bridge switches off local lights when the phone receives light from a 3D room.
	for mesh: MeshInstance3D in _stage.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh is CylinderMesh and not _charm.is_ancestor_of(mesh):
			(mesh.mesh as CylinderMesh).rings = 0
		if mesh.material_override and mesh.material_override.has_meta(&"finish_texture"):
			mesh.set_layer_mask_value(2, true)
	var strip := AreaLight3D.new()
	strip.name = "HandsetSoftbox"
	strip.position = Vector3(-1.4, 1.25, 2.15)
	strip.look_at_from_position(strip.position, Vector3(0.0, -0.5, 0.0))
	strip.area_size = Vector2(0.70, 2.60)
	strip.area_range = 7.0
	strip.light_energy = 0.76
	strip.light_color = Color("fff9ef")
	strip.light_cull_mask = 2
	_stage.get_parent().add_child(strip)

func _build_cover(frame: Material, silver: Material, seam: Material, glass_seal: Material) -> void:
	var centre := Vector3(0, 1.617, 0)
	SHAPE.panel(_lid, "UpperCase", centre, Vector3(1.60, 3.19, .141), .064, .024, frame)
	SHAPE.panel(_lid, "FrontTrim", centre + Vector3(0, 0, .066), Vector3(1.584, 3.169, .021), .057, .008, seam)
	SHAPE.panel(_lid, "ReceiverFace", centre + Vector3(0, 0, .079), Vector3(1.558, 3.144, .040), .052, .012, frame, true)
	SHAPE.panel(_lid, "BackCoverSeam", centre + Vector3(0, 0, -.068), Vector3(1.561, 3.147, .015), .050, .005, seam)
	SHAPE.panel(_lid, "BackCover", centre + Vector3(0, 0, -.079), Vector3(1.543, 3.127, .022), .048, .008, frame)
	var lcd := Vector3(0, 1.514, .109)
	SHAPE.panel(_lid, "WindowSeal", lcd - Vector3(0, 0, .008), Vector3(GLASS_SIZE.x + .055, GLASS_SIZE.y + .062, .013), .017, .004, glass_seal)
	_add_display(lcd, GLASS_SIZE)
	# Two flush sensor windows are moulded into the flat lower bezel.
	SHAPE.panel(_lid, "LightSensor", Vector3(-.465, .163, .100), Vector3(.052, .050, .005), .007, .002, seam)
	_disc(_lid, Vector3(.464, .161, .100), .016, .004, glass_seal, 12).name = "SensorPinhole"
	SHAPE.panel(_lid, "VolumeRocker", Vector3(-.805, 1.72, -.008), Vector3(.029, .31, .044), .011, .004, silver)

func _build_spine(frame: Material, silver: Material, seam: Material) -> void:
	# Shared pin under the broad moving knuckle and the two fixed hinge cheeks.
	_cylinder(_pointer_pose, _lid.position, 1.542, .091, seam, true, 20).name = "PivotAxle"
	_hinge_sleeve(_lid, "LidBarrel", Vector3.ZERO, .859, frame)
	for side in [-1, 1]:
		var ear := _lid.position + Vector3(side * .607, 0, 0)
		SHAPE.panel(_pointer_pose, "HingeBracket", ear + Vector3(0, -.083, -.047), Vector3(.331, .244, .140), .033, .021, seam)
		_hinge_sleeve(_pointer_pose, "FixedBarrel", ear, .346, frame)
		_cylinder(_pointer_pose, ear + Vector3(side * .173, 0, 0), .008, .053, silver, true, 16).name = "PinEnd"

func _hinge_sleeve(parent: Node3D, label: String, at: Vector3, width: float, material: Material) -> void:
	# Extrude the rolled cross-section along the axle so neighbouring faces meet at a thin straight seam.
	var sleeve := SHAPE.panel(parent, label, at, Vector3(.216, .209, width), .056, .004, material)
	sleeve.rotation.y = PI / 2.0
