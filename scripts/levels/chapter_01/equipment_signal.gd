extends RefCounted
## Only the diffuser changes state. Local mapping keeps the ribs attached to moving hardware.
const STOP := Color("e24538")
const READY := Color("53c8a9")
const WAIT := Color("dfaa63")
const DARK := Color("344143")
const LAMP_GAIN := 2.95
static var _lenses := {}
static var _glass_meshes := {}
static var _frost: Texture2D
static var _core: Texture2D
static var _normal: Texture2D
static var _case: StandardMaterial3D

static func _make_glass() -> void:
	var frost := Image.create(32,32,false,Image.FORMAT_RGB8)
	var normal := Image.create(32,32,false,Image.FORMAT_RGB8)
	var core := Image.create(32,32,false,Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var grain := float((x*17+y*31+x*y*7)%19)/18.-.5
			var ridge := sin((x+.5)*PI*.5)
			var value := .85+.075*ridge+.065*grain
			frost.set_pixel(x,y,Color(value,value,value))
			normal.set_pixel(x,y,Color(.5+.16*cos((x+.5)*PI*.5),.5+.12*grain,.98))
			# Local ribs catch the room light. A narrow internal strip lights the middle.
			var beam := 1.-smoothstep(.08,.88,absf((y-15.5)/16.))
			var ends := 1.-smoothstep(.77,1.,absf((x-15.5)/16.))
			var glow := (.66+.34*beam*ends)*(.945+.065*ridge+.028*grain)
			core.set_pixel(x,y,Color(glow,glow,glow))
	frost.generate_mipmaps()
	core.generate_mipmaps()
	normal.generate_mipmaps(true)
	_frost = ImageTexture.create_from_image(frost)
	_core = ImageTexture.create_from_image(core)
	_normal = ImageTexture.create_from_image(normal)

static func diffuser(size: Vector3, face: Vector3) -> ArrayMesh:
	var key := [size,face.abs()]
	if _glass_meshes.has(key): return _glass_meshes[key]
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.surface_get_arrays(0)
	# UV2 spans the aperture once, independently of the material's triplanar grain.
	var along := Vector3.ZERO
	along[(size-face.abs()*size.dot(face.abs())).max_axis_index()] = 1.
	var across := along.cross(face).abs()
	var uv := PackedVector2Array()
	for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var local := v/size
		uv.append(Vector2(local.dot(along)+.5,local.dot(across)+.5))
	arrays[Mesh.ARRAY_TEX_UV2] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_glass_meshes[key] = mesh
	return mesh

static func lens(tint: Color, power := .84) -> StandardMaterial3D:
	var key := Vector4(tint.r,tint.g,tint.b,power)
	if _lenses.has(key): return _lenses[key]
	if _frost == null: _make_glass()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint.darkened(.30)
	mat.albedo_texture = _frost
	mat.uv1_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = .65
	mat.metallic_specular = .16
	mat.normal_enabled = true
	mat.normal_texture = _normal
	mat.normal_scale = .62
	mat.emission_enabled = power > 0.
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	var lit := tint == STOP or tint == READY
	mat.emission_on_uv2 = lit
	mat.emission_texture = _core if lit else _frost
	mat.emission = tint
	mat.emission_energy_multiplier = power * (LAMP_GAIN if lit else 1.)
	_lenses[key] = mat
	return mat

static func casing() -> StandardMaterial3D:
	if _case != null: return _case
	var steel := Image.create(32,32,false,Image.FORMAT_RGB8)
	var relief := Image.create(32,32,false,Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var scuff := float((x*3+y*23+x*y)%37)/36.-.5
			var v := .52+.09*sin(y*2.4)+.1*scuff
			steel.set_pixel(x,y,Color(v*.9,v*.96,v))
			relief.set_pixel(x,y,Color(.5+.05*scuff,.5+.1*sin(y*2.4),.99))
	steel.generate_mipmaps()
	relief.generate_mipmaps(true)
	_case = StandardMaterial3D.new()
	_case.albedo_texture = ImageTexture.create_from_image(steel)
	_case.uv1_triplanar = true
	_case.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_case.normal_enabled = true
	_case.normal_texture = ImageTexture.create_from_image(relief)
	_case.normal_scale = .65
	_case.metallic = .43
	_case.metallic_specular = .27
	_case.roughness = .64
	return _case

static func local_spill(source: OmniLight3D) -> OmniLight3D:
	source.light_specular = .018
	source.light_indirect_energy = 0.
	source.light_volumetric_fog_energy = .04
	return source
