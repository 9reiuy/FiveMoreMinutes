extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const DOOR_WIDTH := 1.62
const DOOR_HEIGHT := 2.10
const RECESS := .82
const LANDING_WIDTH := 2.42
const BRIDGE_LANDING_DEPTH := 1.43
const ESCAPE_LANDING_DEPTH := 2.38
const BRIDGE_WIDTH := 1.68
const BRIDGE_UNDERSIDE := .27
const FLIGHT_LENGTH := 4.27
const FLOOR_RISE := 2.81
const FLIGHT_WIDTH := .99
const FLIGHT_OFFSETS := [.66,1.76]

static func building_index(bank: Array, x: float) -> int:
	var result := 0
	var nearest := INF
	for i in bank.size():
		var site: Vector4 = bank[i]
		var slot := clampf(x,left_slot(site),right_slot(site))
		var distance := absf(x-slot)
		if distance<nearest:
			result = i
			nearest = distance
	return result

static func left_slot(site: Vector4) -> float:
	return site.x-site.y*.5+LANDING_WIDTH*.5+.17

static func right_slot(site: Vector4) -> float:
	return site.x+site.y*.5-LANDING_WIDTH*.5-.17

static func plan_walkways(north: Array, south: Array, profiles: Array) -> Array[PackedVector3Array]:
	var spans: Array[PackedVector3Array] = []
	for profile: Vector3 in profiles:
		var x1 := profile.x-profile.z*.5
		var x2 := profile.x+profile.z*.5
		var a: Vector4 = north[building_index(north,x1)]
		var b: Vector4 = south[building_index(south,x2)]
		var floor := minf(profile.y,minf(a.w,b.w)-DOOR_HEIGHT-.23)
		spans.append(PackedVector3Array([
			Vector3(clampf(x1,left_slot(a),right_slot(a)),floor,a.z),
			Vector3(clampf(x2,left_slot(b),right_slot(b)),floor,b.z),
		]))
	return spans

static func plan_escape(start: Vector3, site: Vector4) -> PackedVector3Array:
	var direction := -1.0 if start.x>site.x else 1.0
	var shift := direction*(LANDING_WIDTH+FLIGHT_LENGTH)
	var path := PackedVector3Array()
	for level in 4:
		path.append(start+Vector3(shift*float(level%2),-FLOOR_RISE*float(level),0))
	return path

static func openings_on(all: PackedVector3Array, site: Vector4) -> PackedVector3Array:
	var result := PackedVector3Array()
	for at in all:
		if is_equal_approx(at.z,site.z) and absf(at.x-site.x)<site.y*.5:
			result.append(at)
	return result

static func opening(at: Vector3) -> Rect2:
	return Rect2(at.x-DOOR_WIDTH*.5,at.y,DOOR_WIDTH,DOOR_HEIGHT)

static func covers_opening(doors: PackedVector3Array, piece: Rect2) -> bool:
	for at in doors:
		if opening(at).grow(.14).intersects(piece):
			return true
	return false

static func wall(g: Set, finish: String, extent: Rect2, face: float, toward: float, depth: float, doors: PackedVector3Array) -> void:
	if not covers_opening(doors,extent):
		_panel(g,finish,extent,face-toward*depth*.5,depth)
		return
	var back_depth := depth-RECESS
	_panel(g,finish,extent,face-toward*(RECESS+back_depth*.5),back_depth)
	trimmed_wall(g,finish,extent,face-toward*RECESS*.5,RECESS,doors)

static func trimmed_wall(g: Set, finish: String, extent: Rect2, center_z: float, depth: float, doors: PackedVector3Array) -> void:
	var pieces: Array[Rect2] = [extent]
	for at in doors:
		var keep: Array[Rect2] = []
		for piece in pieces:
			var hole := piece.intersection(opening(at))
			if not hole.has_area():
				keep.append(piece)
				continue
			var end := piece.end
			keep.append(Rect2(piece.position,Vector2(hole.position.x-piece.position.x,piece.size.y)))
			keep.append(Rect2(hole.end.x,piece.position.y,end.x-hole.end.x,piece.size.y))
			keep.append(Rect2(hole.position.x,piece.position.y,hole.size.x,hole.position.y-piece.position.y))
			keep.append(Rect2(hole.position.x,hole.end.y,hole.size.x,end.y-hole.end.y))
		pieces = keep
	for piece in pieces:
		if piece.size.x>.005 and piece.size.y>.005:
			_panel(g,finish,piece,center_z,depth)

static func _panel(g: Set, finish: String, extent: Rect2, center_z: float, depth: float) -> void:
	var center := extent.get_center()
	g.box(finish,Vector3(center.x,center.y,center_z),Vector3(extent.size.x,extent.size.y,depth))

static func build(g: Set, spans: Array[PackedVector3Array], stairs: Array[PackedVector3Array]) -> void:
	var attached := {}
	for path in stairs:
		attached[path[0]] = true
		_fire_escape(g,path)
	for span in spans:
		var a := span[0]
		var b := span[1]
		var da := ESCAPE_LANDING_DEPTH if attached.has(a) else BRIDGE_LANDING_DEPTH
		var db := ESCAPE_LANDING_DEPTH if attached.has(b) else BRIDGE_LANDING_DEPTH
		if not attached.has(a):
			_portal(g,a)
			_landing(g,a,da,true)
		if not attached.has(b):
			_portal(g,b)
			_landing(g,b,db,true)
		_crossing(g,a+Vector3.BACK*da,b-Vector3.BACK*db)

static func _portal(g: Set, at: Vector3) -> void:
	var toward := -signf(at.z)
	var inside := at-Vector3.BACK*toward*.55
	g.box("black",at-Vector3.BACK*toward*(RECESS-.015)+Vector3.UP*1.047,Vector3(DOOR_WIDTH-.13,2.08,.034))
	g.box("podium",inside-Vector3.UP*.062,Vector3(DOOR_WIDTH,.13,RECESS*.85))
	for side: float in [-1.0,1.0]:
		var jamb := at+Vector3(side*(DOOR_WIDTH*.5-.037),DOOR_HEIGHT*.5,toward*.075)
		g.box("painted_rail",jamb,Vector3(.135,DOOR_HEIGHT+.073,.26))
	g.box("painted_rail",at+Vector3(0,DOOR_HEIGHT-.036,toward*.063),Vector3(DOOR_WIDTH+.13,.171,.26))
	g.box("zinc",at+Vector3(0,.025,-toward*.038),Vector3(DOOR_WIDTH-.14,.052,.34))
	# The recessed steel leaf is propped inwards, leaving the approach and a dark passage visible.
	var hinge := at+Vector3(-DOOR_WIDTH*.5+.096,1.03,-.071*toward)
	var tilt := Basis(Vector3.UP,toward*1.09)
	g.piece(g.box_mesh,"enamel",hinge+tilt.x*.353,Vector3(.707,1.979,.105),tilt)
	g.piece(g.box_mesh,"iron",hinge+tilt.x*.51+tilt.z*toward*.066,Vector3(.271,.072,.052),tilt)
	var head := at+Vector3(0,DOOR_HEIGHT+.14,toward*.158)
	g.box("painted_rail",head,Vector3(.96,.194,.252))
	g.box("tube_mint",head+Vector3.BACK*toward*.141,Vector3(.76,.083,.049))
	g.lamp(at+Vector3(0,1.48,toward*.51),Color("bdc8a3"),.91,2.42)

static func _landing(g: Set, at: Vector3, depth: float, bridge: bool, stair_side := 0.0, flights := 0) -> void:
	var toward := -signf(at.z)
	var middle := at+Vector3(0,-.098,toward*(depth*.5-.02))
	g.box("painted_rail",middle,Vector3(LANDING_WIDTH,.198,depth+.04))
	var lip := at+Vector3.BACK*toward*depth
	var left := lip-Vector3.RIGHT*LANDING_WIDTH*.5
	var right := lip+Vector3.RIGHT*LANDING_WIDTH*.5
	if bridge:
		g.rail(left,lip-Vector3.RIGHT*.93,1)
		g.rail(lip+Vector3.RIGHT*.93,right,1)
	else:
		g.rail(left,right,2)
	for side: float in [-1.0,1.0]:
		var jamb := at+Vector3.RIGHT*side*LANDING_WIDTH*.5
		var anchor := jamb+Vector3(0,-.57,toward*.029)
		g.rod("iron",anchor,jamb+Vector3(0,-.14,toward*(depth-.19)),.101)
		var outside := jamb+Vector3.BACK*toward*depth
		if side!=stair_side:
			g.rail(jamb+Vector3.BACK*toward*.08,outside,2)
		elif flights==1:
			g.rail(jamb+Vector3.BACK*toward*(FLIGHT_OFFSETS[0]+FLIGHT_WIDTH*.5),outside,1)
		elif flights==2:
			g.rail(jamb+Vector3.BACK*toward*.08,jamb+Vector3.BACK*toward*(FLIGHT_OFFSETS[1]-FLIGHT_WIDTH*.5),1)
	for rib in 5:
		var tread := at+Vector3(0,.005,toward*(.18+float(rib)*(depth-.32)/5.0))
		g.box("iron",tread,Vector3(2.17,.022,.073))

static func _crossing(g: Set, a: Vector3, b: Vector3) -> void:
	var along := (b-a).normalized()
	var across := Vector3.UP.cross(along)
	var orientation := Basis(across,Vector3.UP,along)
	var span := a.distance_to(b)
	var extension := absf(across.z)*BRIDGE_WIDTH*.5+.055
	var center := (a+b)*.5
	g.piece(g.box_mesh,"iron",center-Vector3.UP*.102,Vector3(BRIDGE_WIDTH,.18,span+extension*2.0),orientation)
	var panels := ceili(span/1.41)
	for seam in panels:
		var rib := a.lerp(b,(float(seam)+.5)/float(panels))
		g.piece(g.box_mesh,"painted_rail",rib-Vector3.UP*.212,Vector3(BRIDGE_WIDTH+.10,.116,.16),orientation)
		g.piece(g.box_mesh,"painted_rail",rib+Vector3.UP*.004,Vector3(BRIDGE_WIDTH-.13,.020,.073),orientation)
	for side: float in [-1.0,1.0]:
		var edge := across*side*BRIDGE_WIDTH*.475
		g.rail(a+edge,b+edge,maxi(2,ceili(span/1.92)))
		var light := a.lerp(b,.22 if side<0 else .77)+edge
		g.box("table_light",light+Vector3.UP*1.048,Vector3(.148,.066,.129))

static func _fire_escape(g: Set, path: PackedVector3Array) -> void:
	for i in path.size():
		var at := path[i]
		_portal(g,at)
		var next := i+1 if i<path.size()-1 else i-1
		var stair_side := signf(path[next].x-at.x)
		var flights := 0
		if i>0:
			flights |= 1 << ((i-1)%2)
		if i<path.size()-1:
			flights |= 1 << (i%2)
		_landing(g,at,ESCAPE_LANDING_DEPTH,i==0,stair_side,flights)
		if i<path.size()-1:
			_flight(g,at,path[i+1],i%2)

static func _flight(g: Set, high: Vector3, low: Vector3, lane: int) -> void:
	var side := signf(low.x-high.x)
	var shift := Vector3.BACK*-signf(high.z)*float(FLIGHT_OFFSETS[lane])
	var a := high+Vector3.RIGHT*side*LANDING_WIDTH*.5+shift
	var b := low-Vector3.RIGHT*side*LANDING_WIDTH*.5+shift
	var steps := 15
	var stride := absf(b.x-a.x)/float(steps)
	for i in steps:
		var fraction := float(i+1)/steps
		var nose := a.lerp(b,fraction)-Vector3.RIGHT*side*stride*.5
		g.box("iron",nose-Vector3.UP*.047,Vector3(stride+.019,.094,FLIGHT_WIDTH))
		g.box("brass" if i%5==0 else "zinc",nose+Vector3(side*stride*.38,.006,0),
			Vector3(.036,.022,FLIGHT_WIDTH-.113))
	for edge_side: float in [-1.0,1.0]:
		var edge := Vector3.BACK*edge_side*FLIGHT_WIDTH*.50
		g.rod("painted_rail",a+edge-Vector3.UP*.144,b+edge-Vector3.UP*.144,.132)
		g.rail(a+edge,b+edge,5)
