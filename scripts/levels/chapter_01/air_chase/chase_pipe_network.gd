extends MeshInstance3D

const SIDES := 16
const CORNER_STEP := PI/12.0

class Run:
	var points := PackedVector3Array()
	var axes := PackedVector3Array()
	var mitres := PackedVector3Array()

	func add(at: Vector3, forward: Vector3, mitre := Vector3.ZERO) -> void:
		points.append(at)
		axes.append(forward)
		mitres.append(mitre)

class Surface:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	func vertex(at: Vector3, normal: Vector3) -> void:
		positions.append(at)
		normals.append(normal)

	func triangle(a: int, b: int, c: int) -> void:
		indices.append(a)
		indices.append(b)
		indices.append(c)

var _materials: Dictionary[Material,Surface] = {}

static func for_section(section: Node3D) -> Node3D:
	var network := section.get_node_or_null(^"ServicePipes")
	if network==null:
		network = preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd").new()
		network.name = "ServicePipes"
		section.add_child(network)
	return network

func add_pipe(points: PackedVector3Array, frame: Transform3D, finish: Material, diameter: float) -> void:
	var path := _rounded_run(points,diameter*.5)
	if path.points.size()<2:
		return
	if not _materials.has(finish):
		_materials[finish] = Surface.new()
	var surface := _materials[finish]
	var first := surface.positions.size()
	var forward := path.axes[0]
	var helper := Vector3.UP if absf(forward.y)<.91 else Vector3.RIGHT
	var radial := forward.cross(helper).normalized()
	var normals_to_world := frame.basis.inverse().transposed()
	for row in path.points.size():
		var tangent := path.axes[row]
		radial = Quaternion(forward,tangent)*radial
		forward = tangent
		var transverse := tangent.cross(radial)
		var mitre := path.mitres[row]
		var stretch := mitre.length()
		var direction := mitre.normalized()
		var base := surface.positions.size()
		for side in SIDES:
			var angle := TAU*float(side)/float(SIDES)
			var normal := radial*cos(angle)+transverse*sin(angle)
			var offset := (normal+mitre*normal.dot(direction))*diameter*.5
			var lighting_normal := normal-direction*(normal.dot(direction)*stretch/(1.0+stretch))
			surface.vertex(frame*(path.points[row]+offset),(normals_to_world*lighting_normal).normalized())
		if row>0:
			var prev := base-SIDES
			for side in SIDES:
				var next := (side+1)%SIDES
				surface.triangle(prev+side,base+side,base+next)
				surface.triangle(prev+side,base+next,prev+next)
	_cap(surface,first,frame*path.points[0],-(normals_to_world*path.axes[0]).normalized(),false)
	var last := first+(path.points.size()-1)*SIDES
	_cap(surface,last,frame*path.points[-1],(normals_to_world*path.axes[-1]).normalized(),true)

func bake() -> void:
	var pipes := ArrayMesh.new()
	for material: Material in _materials:
		var surface := _materials[material]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface.positions
		arrays[Mesh.ARRAY_NORMAL] = surface.normals
		arrays[Mesh.ARRAY_INDEX] = surface.indices
		pipes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		pipes.surface_set_material(pipes.get_surface_count()-1,material)
	mesh = pipes
	_materials.clear()

static func _rounded_run(raw_points: PackedVector3Array, pipe_radius: float) -> Run:
	var points := PackedVector3Array()
	for point: Vector3 in raw_points:
		if not points.is_empty() and point.distance_squared_to(points[-1])<.000001:
			continue
		while points.size()>1:
			var forward := (points[-1]-points[-2]).normalized()
			var onward := (point-points[-1]).normalized()
			if absf(forward.dot(onward))<.9999:
				break
			points.remove_at(points.size()-1)
		if points.is_empty() or point.distance_squared_to(points[-1])>=.000001:
			points.append(point)
	var run := Run.new()
	if points.size()<2:
		return run
	run.add(points[0],(points[1]-points[0]).normalized())
	for i in range(1,points.size()-1):
		var corner := points[i]
		var before := corner-points[i-1]
		var after := points[i+1]-corner
		var incoming := before.normalized()
		var outgoing := after.normalized()
		var bend := incoming.angle_to(outgoing)
		var axis := incoming.cross(outgoing).normalized()
		var half := bend*.5
		var radius := minf(pipe_radius*2.0,minf(before.length(),after.length())*.41/tan(half))
		if radius<pipe_radius*1.08:
			# Tight fittings use a sealed mitre instead of folding the inner radius through itself.
			var median := (incoming+outgoing).normalized()
			var expand := 1.0/cos(half)-1.0
			run.add(corner,median,axis.cross(median)*expand)
			continue
		var start := corner-incoming*(radius*tan(half))
		var center := start+axis.cross(incoming)*radius
		var segments := maxi(2,ceili(bend/CORNER_STEP))
		for segment in range(segments+1):
			var angle := bend*float(segment)/float(segments)
			run.add(center+(start-center).rotated(axis,angle),incoming.rotated(axis,angle))
	run.add(points[-1],(points[-1]-points[-2]).normalized())
	return run

static func _cap(surface: Surface, ring: int, at: Vector3, normal: Vector3, tail: bool) -> void:
	var center := surface.positions.size()
	surface.vertex(at,normal)
	for side in SIDES:
		surface.vertex(surface.positions[ring+side],normal)
	for side in SIDES:
		var a := center+1+side
		var b := center+1+(side+1)%SIDES
		if tail:
			surface.triangle(center,b,a)
		else:
			surface.triangle(center,a,b)
