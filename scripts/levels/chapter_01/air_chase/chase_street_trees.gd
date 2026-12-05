extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const SPRAYS := preload("res://art/chapter18_air_chase/terrace_leaf_sprays.png")
enum Species { BEECH, PLUM, ZELKOVA }

static var _models: Dictionary = {}

static func add_finishes(g: SET) -> void:
	var bark := StandardMaterial3D.new()
	bark.vertex_color_use_as_albedo = true
	bark.vertex_color_is_srgb = true
	bark.roughness = .96
	bark.metallic_specular = .10
	g.surfaces.street_tree_bark = bark
	var leaves := StandardMaterial3D.new()
	leaves.albedo_texture = SPRAYS
	leaves.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	leaves.texture_repeat = false
	leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	leaves.alpha_scissor_threshold = .285
	leaves.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	leaves.alpha_antialiasing_edge = .19
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.vertex_color_use_as_albedo = true
	leaves.vertex_color_is_srgb = true
	leaves.backlight_enabled = true
	leaves.backlight = Color("826659")
	leaves.roughness = .94
	leaves.metallic_specular = .07
	g.surfaces.street_tree_crown = leaves

# The planter owns the soil elevation and a surveyed envelope along/across its street.
static func plant(g: SET, soil: Transform3D, envelope: Vector3, seed: int) -> void:
	var species := posmod(seed,3)
	var clear_stem := envelope.y<4.3
	var form := species+(3 if clear_stem else 0)
	if not _models.has(form):
		_models[form] = TreeModel.new(species,clear_stem)
	var model: TreeModel = _models[form]
	var size := envelope/model.extent
	var facing := soil.basis.rotated(Vector3.UP,PI if posmod(seed/3,2)==1 else 0.0)
	g.piece(model.bark,"street_tree_bark",soil.origin,size,facing)
	g.piece(model.crown,"street_tree_crown",soil.origin,size,facing)

class TreeModel:
	var bark: ArrayMesh
	var crown: ArrayMesh
	var extent: Vector3
	var _wood := SurfaceTool.new()
	var _foliage := SurfaceTool.new()
	var _wood_vertices := 0
	var _leaf_vertices := 0
	var _random := RandomNumberGenerator.new()
	var _species: int

	func _init(species: int, clear_stem: bool) -> void:
		_species = species
		_random.seed = [137,491,881][species]
		_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
		_foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
		# The street nursery raises the scaffold of its smaller pavement trees above pedestrians.
		var trunk := PackedVector3Array([Vector3.ZERO,Vector3(.09,3.30 if clear_stem else 1.79,-.07),
			Vector3(.28,3.91 if clear_stem else 2.78,.14),
			Vector3(-.11,4.56 if clear_stem else 3.96,.27),Vector3(.19,5.42,.09)])
		if species==Species.ZELKOVA:
			trunk[2].x = -.38
			trunk[3].x = -.61
		var radii := PackedFloat32Array([.224,.177,.131,.097,.027])
		for i in range(1,trunk.size()):
			_limb(trunk[i-1],trunk[i],radii[i-1],radii[i],8)
		var count := 18 if species==Species.PLUM else 16
		for i in count:
			var t := float(i)/float(count-1)
			var station := lerpf(1.12,3.94,t)
			var k := floori(station)
			var base := trunk[k].lerp(trunk[k+1],station-k)
			var angle := float(i)*2.39996+_random.randf_range(-.19,.19)
			var direction := Vector3(cos(angle),0,sin(angle))
			var radius := lerpf(1.54,.42,t)+.69*sin(PI*t)
			if species==Species.BEECH:
				radius *= 1.13-.17*t
			var tip := base+direction*radius
			tip.y = lerpf(4.77 if clear_stem else 3.56,5.81,t)+_random.randf_range(-.19,.18)
			var elbow := base.lerp(tip,.52)-Vector3.UP*(.43 if species==Species.ZELKOVA else .24)
			_limb(base,elbow,lerpf(.116,.049,t),lerpf(.080,.037,t),6)
			_limb(elbow,tip,lerpf(.080,.037,t),.021,5)
			for fork in 4:
				var step := float(fork)/3.0
				var start := elbow.lerp(tip,.17+.70*step)
				var bearing := angle+(-1.0 if fork%2==0 else 1.0)*lerpf(1.08,.31,step)
				var out := Vector3(cos(bearing),0,sin(bearing))
				var end := start+out*_random.randf_range(.48,.69)+Vector3.UP*_random.randf_range(.22,.71)
				_limb(start,end,.033,.009,4)
				for sprig in 3:
					var joint := start.lerp(end,.32+float(sprig)*.32)
					var turn := bearing+(float(sprig)-1.0)*1.05+_random.randf_range(-.16,.16)
					var rise := _random.randf_range(-.09,.84)
					var axis := Vector3(cos(turn),rise,sin(turn)).normalized()
					_spray(joint,axis,_random.randf_range(.83,1.34),t)
		bark = _wood.commit()
		crown = _foliage.commit()
		_wood = null
		_foliage = null
		var bounds := bark.get_aabb().merge(crown.get_aabb())
		extent = Vector3(maxf(-bounds.position.x,bounds.end.x),bounds.end.y,maxf(-bounds.position.z,bounds.end.z))

	func _limb(a: Vector3, b: Vector3, root_radius: float, tip_radius: float, sides: int) -> void:
		var axis := a.direction_to(b)
		var cross := axis.cross(Vector3.FORWARD)
		if cross.length_squared()<.01:
			cross = axis.cross(Vector3.RIGHT)
		cross = cross.normalized()
		var around := axis.cross(cross)
		var pigment: Color = [Color("59483c"),Color("554345"),Color("6e6554")][_species]
		var start := _wood_vertices
		_wood_vertices += 2*sides
		for i in sides:
			var angle := TAU*float(i)/float(sides)
			var normal := cross*cos(angle)+around*sin(angle)
			var color := pigment.darkened(.08+.075*cos(angle*3.0))
			_wood.set_color(color)
			_wood.set_normal(normal)
			_wood.add_vertex(a+normal*root_radius)
			_wood.set_color(color)
			_wood.set_normal(normal)
			_wood.add_vertex(b+normal*tip_radius)
		for i in sides:
			var here := start+2*i
			var next := start+2*((i+1)%sides)
			for index: int in [here,here+1,next+1,here,next+1,next]:
				_wood.add_index(index)

	func _spray(root: Vector3, axis: Vector3, length: float, level: float) -> void:
		var across := axis.cross(Vector3.UP).normalized().rotated(axis,_random.randf_range(-1.18,1.18))
		var normal := across.cross(axis).normalized()
		if normal.y<0.0:
			normal = -normal
		var width := length*_random.randf_range(.71,.89)
		var droop := length*_random.randf_range(.16,.42)
		var tile := Vector2(_random.randi_range(0,1),_species)
		var tint := _random.randf_range(.79,.99)+.035*level
		var start := _leaf_vertices
		_leaf_vertices += 9
		for row in 3:
			var v := float(row)*.5
			var spine := root+axis*(length*v)-Vector3.UP*(droop*v*v)
			for col in 3:
				var u := float(col)*.5
				var at := spine+across*((u-.5)*width)
				at -= normal*(absf(u-.5)*.21*length*sin(PI*v))
				_foliage.set_normal((normal+Vector3.UP*.32+across*((u-.5)*.47)).normalized())
				_foliage.set_color(Color(tint,tint,tint).darkened(.13*(1.0-v)))
				_foliage.set_uv((tile+Vector2(u,1.0-v))/Vector2(2,3))
				_foliage.add_vertex(at)
		for row in 2:
			for col in 2:
				var a := start+row*3+col
				for index: int in [a,a+3,a+4,a,a+4,a+1]:
					_foliage.add_index(index)
