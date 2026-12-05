extends Node3D
## Distant trade quay and civilian harbor approaches. All structures sit in
## world space. The shared primitives are instanced once per finish.
const FINISH := preload("res://scripts/story/red_sea_harbor_materials.gd")
const FACADES := preload("res://scripts/story/red_sea_building_facades.gd")
const HARBOR_TRAFFIC := preload("res://scripts/story/red_sea_air_traffic.gd")
var batches := {}
var traffic: HARBOR_TRAFFIC
var flights: Array[MeshInstance3D] = []

func build() -> void:
	var building_finishes := FACADES.create()
	var quay := Vector3(-189, 0.2, -1000)
	_box("wet_concrete",quay,Vector3(264,5,38))
	for i in 9:
		var origin := quay + Vector3(-112 + i * 26,0,-6.0-sin(i*2.1)*8)
		var height := 6.5 + fmod(i*5.7,11.0)
		_box("facade_brick" if i%3==0 else "facade_cladding",origin + Vector3.UP*(2.5+height*0.5),Vector3(23,height,21))
		_box("facade_roof",origin + Vector3.UP*(height+2.8),Vector3(24,0.8,22))
		for j in 4:
			if (i+j*3)%4 == 0:
				_box("window_amber",origin+Vector3(j*4.0-6,height*0.58+2.4,10.55),Vector3(1.4,1.1,0.15))
		if i%3 == 1:
			_box("iron",origin+Vector3(3,height+5,-1),Vector3(8,4.5,5.0))
	_build_crane(quay+Vector3(-70,2.7,10),0.81)
	_build_crane(quay+Vector3(55,2.7,5),1.07)
	for i in 4:
		var p := quay+Vector3(16*i+12,3,-22)
		_tank(p,5.4,16+3*sin(i*2.0),building_finishes["facade_enamel"])
	# Store static quay beams in native mesh surfaces. Their dimensions and
	# positions then survive headless baking, editor loading, and export.
	var block := BoxMesh.new()
	for key: String in batches:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for placement: Transform3D in batches[key]:
			surface.append_from(block,0,placement)
		surface.set_material(building_finishes[key] if building_finishes.has(key) else FINISH.get_mat(key))
		var part := MeshInstance3D.new()
		part.name = key
		part.mesh = surface.commit()
		add_child(part)
	batches.clear()

func _tank(base: Vector3,r: float,height: float,finish: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 0
	mesh.material = finish
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = base + Vector3.UP * height * 0.5
	add_child(piece)
	_box("iron",base+Vector3(0,height+0.5,0),Vector3(r,1.5,r*0.6))

func _build_crane(base: Vector3, s: float) -> void:
	var center := base+Vector3.UP*14*s
	for x in [-1,1]:
		for z in [-1,1]:
			_beam("iron",base+Vector3(x*5.6,0,z*4)*s,center+Vector3(x*2.2,0,z*2.0)*s,1.15*s)
	_box("iron",center,Vector3(10,2.4,8)*s)
	_box("concrete",center+Vector3(4.7,2.4,0)*s,Vector3(7.5,4.2,7.8)*s)
	_box("glass",center+Vector3(-3,2.5,3)*s,Vector3(3.1,3.4,3.3)*s)
	var jib := center + Vector3(-23,19,-4)*s
	var elbow := center + Vector3(1.5,11,0)*s
	_beam("iron",center+Vector3(-3,1,0)*s,jib,1.0*s)
	_beam("iron",center+Vector3(-4,3,0)*s,jib+Vector3.UP*1.6*s,0.7*s)
	_beam("dark_iron",elbow,jib,0.23*s)
	_beam("iron",center,elbow,0.76*s)
	_beam("dark_iron",jib,jib+Vector3.DOWN*12*s,0.21*s)
	_box("dark_iron",jib+Vector3.DOWN*12*s,Vector3(1.4,0.8,1)*s)

func _box(kind: String, at: Vector3, dimensions: Vector3) -> void:
	if not batches.has(kind): batches[kind] = []
	batches[kind].append(Transform3D(Basis.from_scale(dimensions),at))

func _beam(kind: String, a: Vector3,b: Vector3,width: float) -> void:
	var along := (b-a).normalized()
	var cross_axis := along.cross(Vector3.RIGHT).normalized()
	var basis := Basis(cross_axis*width,along*a.distance_to(b),cross_axis.cross(along)*width)
	if not batches.has(kind): batches[kind] = []
	batches[kind].append(Transform3D(basis,(a+b)*0.5))

func bind_flights() -> void:
	if is_instance_valid(traffic):
		return
	traffic = HARBOR_TRAFFIC.new()
	traffic.name = "HarborAirTraffic"
	add_child(traffic)
	flights = traffic.vehicles

func advance(t: float) -> void:
	if traffic:
		traffic.set_time(t)
