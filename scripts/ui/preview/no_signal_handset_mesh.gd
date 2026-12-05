extends RefCounted
## Small pressed metal parts. The stamped receiver slots are actual recessed cavities.

static func rounded(size: Vector2, radius: float, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var half := size * 0.5
	var r := minf(radius, minf(half.x, half.y) * 0.995)
	for corner in 4:
		var sign_x := 1.0 if corner < 2 else -1.0
		var sign_y := 1.0 if corner == 1 or corner == 2 else -1.0
		var centre := Vector2(sign_x, sign_y) * (half - Vector2.ONE * r)
		for step in steps+1:
			var angle := -PI * 0.5 + (corner + float(step) / float(steps)) * PI * 0.5
			points.append(centre + Vector2.from_angle(angle) * r)
	return points

static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(c)
	st.add_vertex(b)
	st.add_vertex(a)

static func cap(st: SurfaceTool, contour: PackedVector2Array, z: float, back := false) -> void:
	var indices := Geometry2D.triangulate_polygon(contour)
	for i in range(0, indices.size(), 3):
		var a := contour[indices[i]]
		var b := contour[indices[i+1]]
		var c := contour[indices[i+2]]
		var va := Vector3(a.x, a.y, z)
		var vb := Vector3(b.x, b.y, z)
		var vc := Vector3(c.x, c.y, z)
		if back:
			tri(st, va, vc, vb)
		else:
			tri(st, va, vb, vc)

static func band(st: SurfaceTool, a: PackedVector2Array, az: float, b: PackedVector2Array, bz: float) -> void:
	for i in a.size():
		var j := (i+1) % a.size()
		var p := Vector3(a[i].x, a[i].y, az)
		var q := Vector3(b[i].x, b[i].y, bz)
		var r := Vector3(b[j].x, b[j].y, bz)
		var s := Vector3(a[j].x, a[j].y, az)
		tri(st, p, q, r)
		tri(st, p, r, s)

const SLOT_CENTRE := 1.395
const SLOT_BOTTOM := SLOT_CENTRE - 0.018
const SLOT_TOP := SLOT_CENTRE + 0.018

static func cut_rows(contour: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in contour.size():
		var a := contour[i]
		var b := contour[(i+1) % contour.size()]
		result.append(a)
		var cuts := [SLOT_BOTTOM,SLOT_CENTRE,SLOT_TOP] if b.y > a.y else [SLOT_TOP,SLOT_CENTRE,SLOT_BOTTOM]
		for y: float in cuts:
			if (a.y-y)*(b.y-y) < 0.0:
				result.append(Vector2(lerpf(a.x,b.x,(y-a.y)/(b.y-a.y)),y))
	return result

static func convex_fan(st: SurfaceTool, points: Array[Vector2], z: float, back := false) -> void:
	var centre := Vector2.ZERO
	for point in points:
		centre += point
	centre /= float(points.size())
	points.sort_custom(func(a: Vector2, b: Vector2) -> bool: return (a-centre).angle() < (b-centre).angle())
	for i in points.size():
		var a := points[i]
		var b := points[(i+1) % points.size()]
		if back:
			tri(st,Vector3(centre.x,centre.y,z),Vector3(b.x,b.y,z),Vector3(a.x,a.y,z))
		else:
			tri(st,Vector3(centre.x,centre.y,z),Vector3(a.x,a.y,z),Vector3(b.x,b.y,z))

static func receiver_cap(st: SurfaceTool, outline: PackedVector2Array, z: float) -> void:
	var below: Array[Vector2] = []
	var above: Array[Vector2] = []
	var rows: Array[float] = [SLOT_BOTTOM, SLOT_CENTRE, SLOT_TOP]
	var sides := Vector3.ZERO
	for p in outline:
		if p.y <= SLOT_BOTTOM + 0.00001: below.append(p)
		if p.y >= SLOT_TOP - 0.00001: above.append(p)
		for row in rows.size():
			if is_equal_approx(p.y, rows[row]):
				sides[row] = maxf(sides[row], absf(p.x))
	# A single pressed receiver aperture with bevelled ends and a recessed black floor.
	var widths := [.149, .170, .149]
	for i in 2:
		var lo: float = rows[i]
		var hi: float = rows[i+1]
		var a: float = widths[i]
		var b: float = widths[i+1]
		var lo_side := sides[i]
		var hi_side := sides[i + 1]
		cap(st, PackedVector2Array([Vector2(-lo_side,lo), Vector2(-a,lo), Vector2(-b,hi), Vector2(-hi_side,hi)]),z)
		cap(st, PackedVector2Array([Vector2(a,lo), Vector2(lo_side,lo), Vector2(hi_side,hi), Vector2(b,hi)]),z)
	var opening := PackedVector2Array([
		Vector2(-widths[0],SLOT_BOTTOM), Vector2(widths[0],SLOT_BOTTOM),
		Vector2(widths[1],SLOT_CENTRE), Vector2(widths[2],SLOT_TOP),
		Vector2(-widths[2],SLOT_TOP), Vector2(-widths[1],SLOT_CENTRE)])
	below.append(opening[0]); below.append(opening[1])
	above.append(opening[3]); above.append(opening[4])
	convex_fan(st, below, z)
	convex_fan(st, above, z)
	var inner := PackedVector2Array()
	for p in opening:
		inner.append(Vector2(p.x * .98, SLOT_CENTRE + (p.y - SLOT_CENTRE) * .81))
	st.set_smooth_group(-1)
	st.set_color(Color(.12,.14,.15))
	band(st, inner, z-.014, opening, z)
	st.set_color(Color(.016,.019,.022))
	cap(st, inner, z-.014)
	st.set_color(Color.WHITE)

static func panel(parent: Node3D, label: String, at: Vector3, size: Vector3, radius: float, bevel: float, mat: Material, grille := false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	var steps := clampi(ceili(radius*30.0),2,6)
	var outer := rounded(Vector2(size.x,size.y),radius,steps)
	var middle := rounded(Vector2(size.x,size.y)-Vector2.ONE*bevel*0.56,radius-bevel*0.28,steps)
	var inner := rounded(Vector2(size.x,size.y)-Vector2.ONE*bevel*2.0,radius-bevel,steps)
	var z := size.z*0.5
	var roll := minf(bevel,z*0.80)
	st.set_smooth_group(0)
	if grille:
		outer=cut_rows(outer)
		middle=cut_rows(middle)
		inner=cut_rows(inner)
		receiver_cap(st, inner, z)
	else:
		cap(st, inner, z)
	st.set_smooth_group(1)
	band(st, inner,z,middle,z-roll*0.30)
	band(st, middle,z-roll*0.30,outer,z-roll)
	band(st, outer,z-roll,outer,-z+roll)
	band(st, outer,-z+roll,middle,-z+roll*0.30)
	band(st, middle,-z+roll*0.30,inner,-z)
	st.set_smooth_group(2)
	if grille:
		var back_face: Array[Vector2] = []
		back_face.assign(inner)
		convex_fan(st,back_face,-z,true)
	else:
		cap(st,inner,-z,true)
	return finish(parent,label,at,st,mat)

static func stamp(parent: Node3D, label: String, at: Vector3, contour: PackedVector2Array, depth: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	st.set_smooth_group(0)
	cap(st, contour, depth*0.5)
	st.set_smooth_group(1)
	band(st, contour,depth*0.5,contour,-depth*0.5)
	st.set_smooth_group(2)
	cap(st, contour,-depth*0.5,true)
	return finish(parent,label,at,st,mat)

static func finish(parent: Node3D, label: String, at: Vector3, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	st.generate_normals()
	st.index()
	var part := MeshInstance3D.new()
	part.name=label
	part.mesh=st.commit()
	part.material_override=mat
	part.position=at
	parent.add_child(part)
	return part
