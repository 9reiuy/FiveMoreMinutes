extends Node3D
## Fixed-length strap and swivel for a pendant on the right edge of a handset.

var cord_length := .151
@onready var eye_distance := cord_length + .049
# Handset cross-section, sorted by depth. Y is the inset from the outer edge.
var rim_section := PackedVector2Array()
var pendant := MeshInstance3D.new()
var clasp_material: StandardMaterial3D
var case_half_width: float
var _strap := Node3D.new()
var _swivel := Node3D.new()
var _cord := MeshInstance3D.new()
var _strap_angle := Vector2.ZERO
var _strap_velocity := Vector2.ZERO
var _body_angle := Vector2.ZERO
var _body_velocity := Vector2.ZERO
var _twist := 0.0
var _twist_velocity := 0.0
var _last_anchor := Vector3.ZERO
var _last_facing := Vector3.BACK
var _last_usec := 0
var _last_velocity := Vector3.ZERO
var _points := PackedVector3Array()
var _edges := PackedInt32Array()
var _section := PackedVector2Array()
var _cached_body := Basis.IDENTITY
var _cached_depth := INF
var _cached_limit := -INF


func _init() -> void:
	add_child(_strap)
	_strap.add_child(_cord)
	_strap.add_child(_swivel)
	_swivel.add_child(pendant)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1
	set_process(false)
	_ring(self, "CaseEyelet", Vector3(.012, 0, 0), .023, .040, -.23)
	_strap.name = "CordPivot"
	_strap.position = Vector3(.042, -.022, .004)

	var braid := StandardMaterial3D.new()
	braid.albedo_color = Color("737f8e")
	braid.roughness = .90
	braid.metallic_specular = .13
	_cord.name = "CordLoop"
	_cord.mesh = _cord_mesh()
	_cord.material_override = braid
	_ring(_strap, "SplitRing", Vector3(0, -cord_length-.009, 0), .022, .036, .34)
	_swivel.name = "PendantSwivel"
	_swivel.position = Vector3.DOWN * eye_distance
	_ring(_swivel, "PendantEyelet", Vector3.ZERO, .014, .026, -1.12)

	pendant.material_override = pendant.mesh.surface_get_material(0)
	_cache_contact_mesh()
	_apply_pose()


func _ring(parent: Node3D, part_name: String, at: Vector3, inner: float, outer: float, yaw: float) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = 9
	torus.ring_segments = 4
	var ring := MeshInstance3D.new()
	ring.name = part_name
	ring.mesh = torus
	ring.material_override = clasp_material
	ring.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI/2), at)
	parent.add_child(ring)
	return ring


func _cord_mesh() -> ArrayMesh:
	const SECTIONS := 12
	const SIDES := 5
	var path := PackedVector3Array()
	for i in SECTIONS:
		var angle := TAU * i / SECTIONS
		var t := (1.0 - cos(angle)) * .5
		var half_width := lerpf(.025,.013,t)
		path.append(Vector3(half_width*sin(angle),
				lerpf(.017, -cord_length, t), .012*cos(angle) + .007*sin(angle)))
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var flex := PackedVector3Array()
	var flex_normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in SECTIONS:
		var next := (i+1) % SECTIONS
		var tangent := (path[next]-path[posmod(i-1,SECTIONS)]).normalized()
		var side := tangent.cross(Vector3.BACK).normalized()
		var front := side.cross(tangent)
		var t := (0.017 - path[i].y) / (cord_length + 0.017)
		# Keep both eyelets fixed while the middle of the cord bows behind their motion.
		var bow := Vector3(.064, 0, .023)
		var bend := sin(PI*t)
		var slope := -PI*cos(PI*t)/(cord_length + .017)
		for j in SIDES:
			var angle := TAU * j / SIDES
			var normal := side*cos(angle) + front*sin(angle)
			vertices.append(path[i] + normal*.0105)
			normals.append(normal)
			flex.append(bow*bend)
			var bent_normal := normal - Vector3.UP * slope * normal.dot(bow)
			flex_normals.append(bent_normal.normalized() - normal)
			var k := (j+1) % SIDES
			indices.append_array([i*SIDES+j, next*SIDES+k, next*SIDES+j,
					i*SIDES+j, i*SIDES+k, next*SIDES+k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("Cord bow")
	var bent := []
	bent.resize(Mesh.ARRAY_MAX)
	bent[Mesh.ARRAY_VERTEX] = flex
	bent[Mesh.ARRAY_NORMAL] = flex_normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [bent])
	return mesh


func follow_phone() -> void:
	_last_anchor = _strap.global_position
	_last_facing = global_basis.z
	_last_usec = Time.get_ticks_usec()
	_last_velocity = Vector3.ZERO
	_strap_angle = Vector2.ZERO
	_strap_velocity = Vector2.ZERO
	_body_angle = Vector2.ZERO
	_body_velocity = Vector2.ZERO
	_twist = 0.0
	_twist_velocity = 0.0
	_apply_pose()
	set_process(true)


func stow() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	# Handset motion uses real time while the game is paused or slowed.
	var now := Time.get_ticks_usec()
	var elapsed := maxf((now - _last_usec) * .000001, .0001)
	_last_usec = now
	var local_frame := global_basis.orthonormalized().transposed()
	var travel := (_strap.global_position - _last_anchor) / elapsed
	var velocity := _last_velocity.lerp(travel, 1.0-exp(-minf(elapsed,.1)*28.0))
	var acceleration := local_frame * (velocity - _last_velocity) / elapsed
	_last_velocity = velocity
	var turn := local_frame * (global_basis.z - _last_facing) / elapsed
	_last_anchor = _strap.global_position
	_last_facing = global_basis.z
	var load := local_frame * Vector3.DOWN * 11.0 - acceleration.limit_length(45.0)
	# Torque of apparent gravity about each hinge. Constant speed exerts no force.
	var dt := minf(elapsed, .10)
	var steps := maxi(1, ceili(dt * 120.0))
	var h := dt / steps
	for i in steps:
		var rope_torque := Vector2(-load.z*cos(_strap_angle.x) + load.y*sin(_strap_angle.x),
				load.x*cos(_strap_angle.y) + load.y*sin(_strap_angle.y))
		_strap_velocity += (rope_torque / eye_distance - _strap_velocity * 5.8) * h
		_strap_angle += _strap_velocity * h
		_strap_angle = _strap_angle.clamp(Vector2(-.44,-.94), Vector2(.44,1.20))
		var body_torque := Vector2(-load.z*cos(_body_angle.x) + load.y*sin(_body_angle.x),
				load.x*cos(_body_angle.y) + load.y*sin(_body_angle.y))
		_body_velocity += (body_torque / .24 + (_strap_velocity-_body_velocity)*2.8 - _body_velocity*6.2) * h
		_body_angle += _body_velocity * h
		_body_angle = _body_angle.clamp(Vector2(-.27,-.37),Vector2(.27,.39))
		var twist_target := clampf(.15*_body_velocity.y + .24*turn.x, -.27, .27)
		_twist_velocity += ((twist_target - _twist)*100.0 - _twist_velocity*15.5) * h
		_twist += _twist_velocity * h
	_apply_pose()


func _apply_pose() -> void:
	var body := Basis(Vector3.BACK,_body_angle.y) * Basis(Vector3.RIGHT,_body_angle.x) * Basis(Vector3.UP,_twist)
	var anchor := position + _strap.position
	var reach := eye_distance * cos(_strap_angle.x)
	var tip_depth := anchor.z - eye_distance * sin(_strap_angle.x)
	var stop_x := _contact_limit(body, tip_depth)
	var stop_angle := asin(clampf((stop_x-anchor.x)/reach,-1.0,1.0))
	if _strap_angle.y < stop_angle:
		_strap_angle.y = stop_angle
		_strap_velocity.y = maxf(0.0, _strap_velocity.y)
	_strap.basis = Basis(Vector3.BACK,_strap_angle.y) * Basis(Vector3.RIGHT,_strap_angle.x)
	_swivel.basis = _strap.basis.transposed() * body
	_cord.set_blend_shape_value(0,clampf(-.16*_strap_velocity.y + .10*_body_velocity.y,-.6,.6))


func _cache_contact_mesh() -> void:
	var vertices := {}
	var seen_edges := {}
	var triangles := pendant.mesh.get_faces()
	for start in range(0,triangles.size(),3):
		var ids := Vector3i()
		for j in 3:
			var p := triangles[start+j]
			if not vertices.has(p):
				vertices[p] = _points.size()
				_points.append(pendant.transform * p)
			ids[j] = vertices[p]
		for j in 3:
			var a := ids[j]
			var b := ids[(j+1)%3]
			var key := Vector2i(mini(a,b),maxi(a,b))
			if not seen_edges.has(key):
				seen_edges[key] = true
				_edges.append(a)
				_edges.append(b)
	_section.resize(_points.size())


func _contact_limit(body: Basis, tip_depth: float) -> float:
	# Slice the real toy against the chassis in X/Z. The tightest vertex or edge
	# crossing gives the exact sideways stop for this pose, including the bevel.
	if absf(tip_depth - _cached_depth) < .00001 and body.is_equal_approx(_cached_body):
		return _cached_limit
	var limit := -INF
	for i in _points.size():
		var p := body * _points[i]
		var z := tip_depth + p.z
		_section[i] = Vector2(p.x,z)
		for j in range(1,rim_section.size()):
			var lo: Vector2 = rim_section[j-1]
			var hi: Vector2 = rim_section[j]
			if z >= lo.x and z <= hi.x:
				var inset := remap(z,lo.x,hi.x,lo.y,hi.y)
				limit = maxf(limit,case_half_width-inset-p.x)
				break
	for i in range(0,_edges.size(),2):
		var a := _section[_edges[i]]
		var b := _section[_edges[i+1]]
		if case_half_width-minf(a.x,b.x) <= limit:
			continue
		for rim: Vector2 in rim_section:
			if rim.x > minf(a.y,b.y) and rim.x < maxf(a.y,b.y):
				var x := remap(rim.x,a.y,b.y,a.x,b.x)
				limit = maxf(limit, case_half_width-rim.y-x)
	_cached_depth = tip_depth
	_cached_body = body
	_cached_limit = limit
	return limit
