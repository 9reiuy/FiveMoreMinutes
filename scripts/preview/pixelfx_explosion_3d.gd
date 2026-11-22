extends "res://scripts/dream/pixelfx_explosion_burst_3d.gd"
## The preview adds two comparison looks to the production pixel burst.
const SOFT_LIGHT := preload("res://shaders/preview/pixelfx_explosion_soft_light.gdshader")
const SMOOTH_VOLUME := preload("res://scripts/preview/pixelfx_explosion_smooth_volume.gd")
const GRID_STEP := 0.125

enum FireStyle { PIXEL_CEL, VOXEL, SMOOTH }

const FACES := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]
const LOBES := [
	Vector4(0.0, -0.06, 0.0, 0.78),
	Vector4(-0.36, 0.32, 0.23, 0.59),
	Vector4(0.34, 0.43, -0.24, 0.50),
	Vector4(0.34, -0.13, 0.24, 0.56),
	Vector4(-0.08, 0.12, -0.41, 0.53),
]


var style := FireStyle.PIXEL_CEL
var flat_style: bool:
	get: return style == FireStyle.PIXEL_CEL
var _voxel_mesh: ArrayMesh
var _smooth_volume: SMOOTH_VOLUME


func _init() -> void:
	pooled = false


func _ready() -> void:
	super._ready()
	set_style(style)


func _draw_puff(puff: Puff) -> bool:
	if style == FireStyle.SMOOTH:
		return puff.cel_shape == CelShape.FLASH
	return style == FireStyle.VOXEL or super._draw_puff(puff)


func _present() -> void:
	if style == FireStyle.SMOOTH:
		_smooth_volume.present(age)
	super._present()


func stop() -> void:
	if is_instance_valid(_smooth_volume):
		_smooth_volume.hide()
	super.stop()


func set_flat_style(enabled: bool) -> void:
	set_style(FireStyle.PIXEL_CEL if enabled else FireStyle.VOXEL)


func set_style(next: FireStyle) -> void:
	style = next
	_cel_layout = style != FireStyle.VOXEL
	if _fire == null:
		return
	var smooth := style == FireStyle.SMOOTH
	if smooth and _smooth_volume == null:
		_smooth_volume = SMOOTH_VOLUME.new()
		_smooth_volume.name = "ContinuousGas"
		add_child(_smooth_volume)
	if is_instance_valid(_smooth_volume):
		_smooth_volume.hide()
	if style == FireStyle.VOXEL:
		if _voxel_mesh == null:
			_voxel_mesh = _sculpt_puff()
		_fire.mesh = _voxel_mesh
		_puff_material.shader = VOXEL_SHADER
	else:
		_fire.mesh = _cel_mesh
		_puff_material.shader = SOFT_LIGHT if smooth else CEL_SHADER
	_bits.mesh = _cel_mesh if smooth else _spark_cube
	_spark_material.shader = SOFT_LIGHT if smooth else VOXEL_SHADER
	if smooth:
		_spark_material.set_shader_parameter(&"draw_embers", true)
	for material: ShaderMaterial in [_ring_material, _arc_material, _smoke_material]:
		material.set_shader_parameter(&"continuous", smooth)


func _sculpt_puff() -> ArrayMesh:
	# Union of lobes, carved into solid cells. Omit faces buried inside the puff.
	var cells: Dictionary[Vector3i, Vector3] = {}
	for x in range(-9, 9):
		for y in range(-9, 9):
			for z in range(-9, 9):
				var cell := Vector3i(x, y, z)
				var point := (Vector3(cell) + Vector3.ONE * 0.5) * GRID_STEP
				var nearest := -1.0
				var normal := Vector3.UP
				for lobe in LOBES:
					var off := point - Vector3(lobe.x, lobe.y, lobe.z)
					var inside: float = lobe.w - off.length()
					if inside > nearest:
						nearest = inside
						normal = off.normalized()
				if nearest > 0.0:
					cells[cell] = normal

	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grain := RandomNumberGenerator.new()
	grain.seed = 7
	var smoke_noise := FastNoiseLite.new()
	smoke_noise.seed = 31
	smoke_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	smoke_noise.frequency = 1.45
	smoke_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	for cell in cells:
		var center := (Vector3(cell) + Vector3.ONE * 0.5) * GRID_STEP
		var voxel := grain.randf()
		var breakup := clampf(0.50 + smoke_noise.get_noise_3dv(center) * 0.56, 0.03, 0.97)
		for face: Vector3i in FACES:
			if cells.has(cell + face):
				continue
			var outward := Vector3(face)
			var tangent := outward.cross(Vector3.UP if face.y == 0 else Vector3.RIGHT) * GRID_STEP
			var bitangent := outward.cross(tangent)
			var first := center + (outward * GRID_STEP - tangent - bitangent) * 0.5
			mesh.set_normal(cells[cell].lerp(outward, 0.34).normalized())
			mesh.set_color(Color(voxel, breakup, 0.0))
			for vertex: Vector3 in [first, first + bitangent, first + tangent + bitangent,
					first, first + tangent + bitangent, first + tangent]:
				mesh.add_vertex(vertex)
	mesh.index()
	return mesh.commit()
