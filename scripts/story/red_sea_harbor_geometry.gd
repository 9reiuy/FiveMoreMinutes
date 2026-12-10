extends Node3D
## The harbor is surveyed from the chapter camera; all structures are solid meshes
## in meters. Pixel coordinates below establish the major construction axes only.
const MATERIALS = preload("res://scripts/story/red_sea_harbor_materials.gd")
const PORT_TOWERS := preload("res://scripts/story/red_sea_port_towers.gd")
const CIVIC := preload("res://scripts/story/red_sea_civic_frontages.gd")
const OUTLET_AGGREGATE := preload("res://art/story/chapter1/red_sea/sea_concrete/hacked_concrete_color.res")
const OUTLET_AGGREGATE_NORMAL := preload("res://art/story/chapter1/red_sea/sea_concrete/hacked_concrete_normal.res")
const OUTLET_AGGREGATE_ROUGHNESS := preload("res://art/story/chapter1/red_sea/sea_concrete/hacked_concrete_rough.res")
const OUTLET_WORN_ROUGHNESS := preload("res://art/Dream/CC0/Chapter18Surfaces/worn_concrete_roughness.res")
const EYE := Vector3(0,3,0)
const FOCAL := 730.0
const SIGNAL_MARKS := [Vector3(569,126,760), Vector3(630,31,540), Vector3(735,64,300)]
const SIGN_FONT := preload("res://assets/fonts/signage/ChakraPetch-Bold.ttf")
const OUTFALL_CENTER := Vector3(29.0,5.65,-82.0)
const OUTFALL_BASIS := Basis(Vector3(.64996750,0,.75996200),Vector3.UP,Vector3(-.75996200,0,.64996750))
const OUTFALL_INVERT := -4.67
const PIPE_SIDES := 40

var batches := {}
var structures: Node3D
var red_status := StandardMaterial3D.new()
var finishes:Dictionary[String,Material]={}

func point(pixel: Vector2, depth: float) -> Vector3:
	var tilt := Basis(Vector3.RIGHT, atan(87.0 / FOCAL))
	return EYE + tilt * Vector3((pixel.x-600.)/FOCAL, (205.-pixel.y)/FOCAL, -1.) * depth

func build() -> void:
	if get_node_or_null("OuterStacks"):
		return
	red_status.albedo_color = Color("#d54333")
	red_status.emission_enabled = true
	red_status.emission = Color("#de4c3e")
	red_status.emission_energy_multiplier = .83
	finishes["status_red"]=red_status
	var limestone:=MATERIALS.get_mat("sea_wall").duplicate() as ShaderMaterial
	limestone.set_shader_parameter("tint",Color("#3b4b52"))
	limestone.set_shader_parameter("meters_per_tile",23.)
	finishes["shadow_masonry"]=limestone
	var normals := preload("res://scripts/dream/surface_normals.gd")
	for finish:String in ["old_casting","tower_glass","tower_steel"]:
		var surface:=StandardMaterial3D.new()
		surface.albedo_color={"old_casting":Color("#263338"),"tower_glass":Color("#182833"),"tower_steel":Color("#29363e")}[finish]
		if finish == "tower_glass":
			surface.metallic = .16
			surface.metallic_specular = .72
			surface.roughness = .12
			surface.clearcoat_enabled = true
			surface.clearcoat = .82
			surface.clearcoat_roughness = .08
		elif finish == "tower_steel":
			surface.metallic = .72
			surface.metallic_specular = .56
			surface.roughness = .42
			normals.apply_plain(surface, normals.BRUSHED_STEEL, .52, true)
		else:
			surface.metallic = .32
			surface.metallic_specular = .34
			surface.roughness = .66
			normals.apply_plain(surface, normals.STONE, .54, true)
		finishes[finish]=surface
	finishes.merge(preload("res://scripts/story/red_sea_building_facades.gd").create())
	finishes["rolling_mill_glass"] = CIVIC.glass("Annealing hall clerestory",Vector3.ZERO,1.,2)
	var red_iron := finishes["facade_cladding"].duplicate() as ShaderMaterial
	red_iron.resource_name = "Red oxide coated rolling hall"
	red_iron.set_shader_parameter("tint",Color("#a24b3d"))
	finishes["red_oxide_wall"] = red_iron
	var charcoal := finishes["facade_cladding"].duplicate() as ShaderMaterial
	charcoal.resource_name = "Dark enamel pump shed"
	charcoal.set_shader_parameter("tint",Color("#3c5457"))
	finishes["charcoal_wall"] = charcoal
	finishes["quay_caisson"] = preload("res://art/story/chapter1/red_sea/quay_caisson.tres")
	finishes["pier_concrete"] = preload("res://art/story/chapter1/red_sea/pier_concrete.tres")
	_begin_group("OuterStacks")
	_furnace(Vector3(494,196,925), 9.1)
	_furnace(SIGNAL_MARKS[0], 12.4)
	_finish_group()
	_begin_group("CentralSignalTower")
	_central_tower()
	_finish_group()
	_begin_group("TideGauges")
	_headworks(SIGNAL_MARKS[2])
	_battered_quay()
	_finish_group()
	_begin_group("HarborPumpWorks")
	_pump_works()
	_finish_group()
	preload("res://scripts/story/red_sea_inland_city.gd").new(self).build()
	_begin_group("FlaredSeaPiers")
	_build_retaining_wall()
	_finish_group()
	_begin_group("SeawallInspection")
	_build_retaining_inspection()
	_finish_group()
	_begin_group("QuaySuperstructure")
	_build_quay_superstructure()
	_finish_group()
	_begin_group("QuayLightingFrames")
	_build_quay_lighting_frames()
	_finish_group()
	_begin_group("AbandonedOutfall")
	_build_outfall()
	_finish_group()

func _begin_group(label: String) -> void:
	structures = Node3D.new()
	structures.name = label
	add_child(structures)

func _finish_group() -> void:
	for role: String in batches:
		var tool: SurfaceTool = batches[role]
		tool.index()
		var piece := MeshInstance3D.new()
		piece.name = role.to_pascal_case()
		piece.mesh = tool.commit()
		piece.mesh.surface_set_material(0, finishes[role] if finishes.has(role) else MATERIALS.get_mat(role))
		structures.add_child(piece)
	batches.clear()

func _batch(role: String) -> SurfaceTool:
	if not batches.has(role):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[role] = tool
	return batches[role]

func _vertex(tool: SurfaceTool, v: Vector3, n: Vector3) -> void:
	var uv := Vector2(v.x,v.z)
	if absf(n.y)<.65:
		uv = Vector2(v.z if absf(n.x)>absf(n.z) else v.x,-v.y)
	tool.set_normal(n)
	tool.set_uv(uv*.32)
	tool.add_vertex(v)

func _tri(role: String, a: Vector3, b: Vector3, c: Vector3, outside: Vector3) -> void:
	var normal := (c-a).cross(b-a)
	var backwards := normal.dot(outside) < 0.
	normal = normal.normalized()
	if backwards:
		normal = -normal
	var tool := _batch(role)
	_vertex(tool,a,normal)
	_vertex(tool,c if backwards else b,normal)
	_vertex(tool,b if backwards else c,normal)

func _quad(role: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3,outside: Vector3) -> void:
	_tri(role,a,b,c,outside)
	_tri(role,a,c,d,outside)

# Closed volume assembled from successive horizontal sections. Rectangular
# pier sections have clipped corners; the round reservoirs have polygonal decks.
func _loft(site: Vector3, sections: Array, roles: Array, sides: int, squared: bool=false) -> void:
	var rings: Array[PackedVector3Array] = []
	var rectangular := [Vector2(.76,1),Vector2(-.76,1),Vector2(-1,.76),Vector2(-1,-.76),
		Vector2(-.76,-1),Vector2(.76,-1),Vector2(1,-.76),Vector2(1,.76)]
	for section: Vector4 in sections:
		var ring := PackedVector3Array()
		for i in sides:
			var unit := Vector2.from_angle(TAU * float(i)/sides)
			if squared:
				unit = rectangular[i]
			ring.append(site+Vector3(unit.x*section.y+section.w,section.x,unit.y*section.z))
		rings.append(ring)
	for j in rings.size()-1:
		var center: Vector3 = site + Vector3.RIGHT * (sections[j].w+sections[j+1].w)*.5
		for i in sides:
			var k := (i+1)%sides
			var out: Vector3 = (rings[j][i]+rings[j][k])*.5-center
			out.y=0.
			_quad(roles[j],rings[j][i],rings[j][k],rings[j+1][k],rings[j+1][i],out)
	for i in range(1,sides-1):
		_tri(roles[0],rings[0][0],rings[0][i],rings[0][i+1],Vector3.DOWN)
		_tri(roles[-1],rings[-1][0],rings[-1][i],rings[-1][i+1],Vector3.UP)

func _box(role: String, pos: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var x:=basis.x*size.x*.5
	var y:=basis.y*size.y*.5
	var z:=basis.z*size.z*.5
	_quad(role,pos-x-y-z,pos+x-y-z,pos+x+y-z,pos-x+y-z,-z)
	_quad(role,pos-x-y+z,pos+x-y+z,pos+x+y+z,pos-x+y+z,z)
	_quad(role,pos-x-y-z,pos-x-y+z,pos-x+y+z,pos-x+y-z,-x)
	_quad(role,pos+x-y-z,pos+x-y+z,pos+x+y+z,pos+x+y-z,x)
	_quad(role,pos-x+y-z,pos+x+y-z,pos+x+y+z,pos-x+y+z,y)
	_quad(role,pos-x-y-z,pos+x-y-z,pos+x-y+z,pos-x-y+z,-y)

func _beam(role: String, a: Vector3, b: Vector3, width: float) -> void:
	var up := a.direction_to(b)
	var reference := Vector3.RIGHT if absf(up.x)<.8 else Vector3.BACK
	var side := up.cross(reference).normalized()
	_box(role,(a+b)*.5,Vector3(width,a.distance_to(b),width),Basis(side,up,side.cross(up)))

func _beacon_mount(index:int, top:Vector3, width:float) -> void:
	# The projecting cap faces the sea. The socket moves with the actual
	# mast when its height or the diameter of the roof changes.
	var cap:=top+Vector3(0.,.13*width,.45*width)
	_box("iron",cap,Vector3(width,.26*width,width*1.9))
	var socket:=Marker3D.new()
	socket.name="BeaconMount%d" % index
	socket.position=cap+Vector3(0.,.24*width,.83*width)
	structures.add_child(socket)

func _furnace(mark: Vector3,radius: float) -> void:
	var top := point(Vector2(mark.x,mark.y),mark.z)
	var site := Vector3(top.x,0,top.z)
	var h := top.y-1.0
	_loft(site,[Vector4(-1,radius*1.45,radius*1.45,0),Vector4(h*.21,radius*1.31,radius*1.31,0),
		Vector4(h*.29,radius,radius,0),Vector4(h*.67,radius*.42,radius*.42,0),
		Vector4(h*.94,radius*.28,radius*.28,0),Vector4(h,radius*.27,radius*.27,0)],
		["wet_concrete","facade_stack_brick","facade_stack_brick","facade_stack_brick","iron"],12)
	_loft(site,[Vector4(h*.28,radius*1.05,radius*1.05,0),Vector4(h*.3,radius*1.02,radius*1.02,0)],
		["iron"],12)
	_beam("iron",top-Vector3.UP*2.0,top,.36)
	if mark==SIGNAL_MARKS[0]:
		_beacon_mount(0,top,.69)
	else:
		_box("window_amber",top,Vector3(.45,.46,.45))

func _central_tower() -> void:
	var top:=point(Vector2(SIGNAL_MARKS[1].x,SIGNAL_MARKS[1].y),SIGNAL_MARKS[1].z)
	var site:=Vector3(top.x,0,top.z)
	var h:=top.y-3.
	PORT_TOWERS.exchange(structures,site,h)
	CIVIC.exchange_sign(self,site,h)
	_beacon_mount(1,site+Vector3(-6.,h-1.2,15.9),.88)

func _porthole(site: Vector3,y:float,radius:float,angle:float,width:float,height:float,role:String,sides:int)->void:
	var radial:=Vector3(cos(angle),0,sin(angle))
	var tangent:=Vector3(sin(angle),0,-cos(angle))
	var half_sector:=PI/float(sides)
	var local_angle:=fposmod(angle,2.*half_sector)-half_sector
	var skin:=radius*cos(half_sector)/cos(local_angle)
	_box(role,site+radial*skin+Vector3.UP*y,Vector3(width,height,.12),Basis(tangent,Vector3.UP,radial))

# Locks, retaining wall and city stand on the same continuous waterfront.
# Cross sections reach down through the shore, with an inclined face towards the sea.
func _retaining_wall(backbone:Array, stone:String) -> void:
	var rings:Array[PackedVector3Array]=[]
	for section:Vector4 in backbone:
		var x:=section.x
		var y:=section.y
		var z:=section.z
		var foot:=x-section.w
		rings.append(PackedVector3Array([Vector3(foot,-2,z),Vector3(x,y,z),
			Vector3(x+12.,y+.23,z),Vector3(x+12.,-2.,z)]))
	for i in rings.size()-1:
		var a:=rings[i]
		var b:=rings[i+1]
		_quad(stone,a[0],a[1],b[1],b[0],Vector3.LEFT)
		_quad("iron",a[1],a[2],b[2],b[1],Vector3.UP)
		_quad(stone,a[2],a[3],b[3],b[2],Vector3.RIGHT)
		_quad(stone,a[3],a[0],b[0],b[3],Vector3.DOWN)
	_quad(stone,rings[0][0],rings[0][1],rings[0][2],rings[0][3],Vector3.FORWARD)
	var last:=rings.back() as PackedVector3Array
	_quad(stone,last[0],last[1],last[2],last[3],Vector3.BACK)

func _battered_quay() -> void:
	# This shoulder connects the inspection bunker to the tall gate towers.
	var ridge:=[Vector4(49.,8.,-369.,9.),Vector4(43.4,14.7,-320.,10.6),
		Vector4(39.5,24.,-265.,11.7),Vector4(39.,27.6,-232.,11.),
		Vector4(38.2,30.3,-205.,10.6),Vector4(38.3,32.9,-180.,10.7),
		Vector4(39.4,31.2,-151.,11.1),Vector4(38.2,26.,-121.,9.)]
	_retaining_wall(ridge,"quay_caisson")
	# Recesses between concrete pours end at a narrow service road on the crest.
	for i in ridge.size()-1:
		var a:Vector4=ridge[i]
		var b:Vector4=ridge[i+1]
		var crest_a:=Vector3(a.x-.16,a.y-.3,a.z)
		var crest_b:=Vector3(b.x-.16,b.y-.3,b.z)
		_beam("dark_iron",crest_a,crest_b,.65)
		for n in 4:
			var f:=float(n)/4.
			var q:=a.lerp(b,f)
			var upper:=Vector3(q.x-.16,q.y-.3,q.z)
			var toe:=Vector3(q.x-q.w,.2,q.z)
			_beam("iron",toe.lerp(upper,.19)-Vector3.RIGHT*.05,upper,.23)
			if (n+i)%3==0:
				_box("iron",upper+Vector3(.18,1.20,0),Vector3(.28,2.4,.28))
	# Elevated service gallery from the control room into the near gate. From
	# the shore its seaward parapet draws the long diagonal across the skyline.
	var stations:=[Vector3(728.,161.,304.),Vector3(752.,144.,237.),
		Vector3(783.,122.,195.),Vector3(818.,91.,153.)]
	var gallery_points:=PackedVector3Array()
	for station:Vector3 in stations:
		gallery_points.append(point(Vector2(station.x,station.y),station.z))
	for i in gallery_points.size()-1:
		var a:=gallery_points[i]
		var b:=gallery_points[i+1]
		var outward:=Vector3.LEFT
		var slab:=Vector3.DOWN*1.95
		var inland:=Vector3.RIGHT*6.9
		_quad("quay_caisson",a,b,b+slab,a+slab,outward)
		_quad("old_casting",a+inland,b+inland,b,a,Vector3.UP)
		_quad("tower_steel",a+slab,b+slab,b+inland+slab,a+inland+slab,Vector3.DOWN)
		_quad("quay_caisson",a+inland,b+inland,b+inland+slab,a+inland+slab,Vector3.RIGHT)
		if i==0:
			_quad("tower_steel",a,a+slab,a+slab+inland,a+inland,Vector3.FORWARD)
		if i==gallery_points.size()-2:
			_quad("tower_steel",b,b+slab,b+slab+inland,b+inland,Vector3.BACK)
		for n in 5:
			var low_a:=a.lerp(b,n/5.)+slab
			var low_b:=a.lerp(b,(n+1)/5.)+slab
			_beam("old_casting",low_a+Vector3.DOWN*3.9,low_b,.38)
			_beam("old_casting",low_a+Vector3.DOWN*3.9,low_b+Vector3.DOWN*3.9,.47)
			_beam("iron",low_a+Vector3.UP*2.55,low_b+Vector3.UP*2.55,.105)
			_beam("iron",low_a+Vector3.UP*1.96,low_a+Vector3.UP*2.65,.12)
	# Distant machinery silhouettes occupy the slots between the end tower
	# and the gate. Their individual tops still show through those openings.
	for chimney:Vector4 in [Vector4(756.,115.,540.,4.0),Vector4(776.,84.,515.,4.8),
		Vector4(791.,69.,486.,4.0),Vector4(802.,62.,470.,6.2)]:
		var hat:=point(Vector2(chimney.x,chimney.y),chimney.z)
		var ground:=Vector3(hat.x,0.,hat.z)
		var w:=chimney.w
		_loft(ground,[Vector4(-1.,w*1.8,w*1.7,0),Vector4(hat.y*.61,w*1.25,w*1.3,0),
			Vector4(hat.y*.84,w*1.10,w*1.1,-.32),Vector4(hat.y,w,w,-.5)],
			["facade_enamel","facade_cladding","tower_steel"],8,true)
		_beam("iron",hat,hat+Vector3.UP*(w*1.28),.32)
	# The magazine roof breaks the distant diagonal before the dispatch gallery.
	var top:=point(Vector2(691.,180.),393.)
	var core:=Vector3(top.x,0.,top.z)
	_loft(core,[Vector4(-2.,21.,14.,-1.),Vector4(top.y*.55,19.,14.,-1.),
		Vector4(top.y*.75,13.,10.,-3.),Vector4(top.y,6.,8.,-4.)],
		["wet_sea_wall","facade_brick","facade_roof"],8,true)
	var booth:=point(Vector2(686.,151.),385.)
	var base:=Vector3(booth.x,0.,booth.z)
	var bh:=booth.y
	_loft(base,[Vector4(-2,18.,16.,6.),Vector4(bh*.53,13.,13.,3.8),
		Vector4(bh*.73,6.4,8.,1.6),Vector4(bh*.79,10.8,10.8,.9),
		Vector4(bh*.96,10.5,10.1,.2),Vector4(bh,8.1,8.25,-.7)],
		["shadow_masonry","facade_stack_brick","facade_enamel","facade_glazing","facade_roof"],10)
	for i in 4:
		var foot:=base+Vector3(-6.+i*2.84,bh-.3,-1.8+i*.58)
		_beam("old_casting",foot,foot+Vector3.UP*(1.6+fmod(i*2.6,3.7)),.21)
	for i in 11:
		var angle:=float(i)*PI/10.
		if i in [2,3,9]:
			_porthole(base,bh*.9,10.68,angle,.64,.36,"window_amber",10)
	for n in 3:
		var pipe:=core+Vector3(8.+n*1.7,top.y*.76,-3.+n*.65)
		_box("iron",pipe,Vector3(1.1,top.y*.55,1.6))

func _headworks(mark:Vector3) -> void:
	var top:=point(Vector2(mark.x,mark.y),mark.z)
	var site:=Vector3(top.x,0.,top.z)
	var h:=top.y-2.2
	_loft(site,[Vector4(-2.,21.3,18.,6.6),Vector4(h*.35,17.,15.,5.8),
		Vector4(h*.58,8.9,9.6,4.0),Vector4(h*.70,9.5,10.,3.3)],
		["shadow_masonry","shadow_masonry","facade_enamel"],8,true)
	PORT_TOWERS.dispatch(structures,site,h)
	var inland:=site+Vector3(20.4,h*.80,-4.3)
	_box("facade_cladding",inland,Vector3(16.7,h*.28,18.5))
	_box("dark_iron",inland+Vector3(1.,h*.14,0.),Vector3(17.2,1.02,18.9))
	for i in 6:
		var hatch:=inland+Vector3(-6.+2.54*i,1.,9.36)
		_box("glass",hatch,Vector3(1.80,2.4,.26))
		if i in [1,4]:
			_box("window_amber",hatch+Vector3(.1,.4,.18),Vector3(.91,.34,.10))
	var mast:=site+Vector3(-7.,h+1.5,-1.)
	_truss_mast(mast,5.3,1.43)
	_beacon_mount(2,mast+Vector3.UP*5.3,.67)
	for i in 3:
		var vent:=site+Vector3(-1.8+i*3.3,h+2.26,-6.3)
		_box("facade_cladding",vent,Vector3(2.25,1.06,2.45))
	for i in 3:
		var pipe:=site+Vector3(-6.15-i*.48,h*.58,5.+i*2.2)
		_beam("iron",pipe+Vector3(-5.,-h*.36,0),pipe,.82)
		_beam("iron",pipe,pipe+Vector3(.7,h*.14,0),.82)

func _truss_mast(foot:Vector3,height:float,width:float) -> void:
	var vertices:=[Vector3(-.55,0,-.44),Vector3(.55,0,-.44),Vector3(0,0,.56)]
	for i in 3:
		var a:Vector3=foot+vertices[i]*width
		var b:Vector3=foot+vertices[(i+1)%3]*width
		_beam("iron",a,a+Vector3.UP*height,.17)
		for j in 3:
			var lower:=Vector3.UP*(height*j/3.)
			var upper:=Vector3.UP*(height*(j+1)/3.)
			_beam("iron",a+lower,b+upper,.13)
			_beam("iron",a+upper,b+upper,.13)

func _pump_works() -> void:
	# Low equipment roofs break up the waterline and conceal the tower feet.
	# Depth, eaves, and width vary independently on this descending row.
	_port_district()
	var houses := [Vector4(496,267,766,28),Vector4(555,257,572,24),
		Vector4(577,247,429,35),Vector4(605,231,391,36),
		Vector4(629,246,352,28),Vector4(647,220,322,25),
		Vector4(665,241,296,41),Vector4(692,224,248,34),
		Vector4(719,212,231,40),Vector4(750,198,207,37)]
	var anchors:=PackedVector3Array()
	for index in houses.size():
		var house:Vector4=houses[index]
		var eave:=point(Vector2(house.x,house.y),house.z)
		var w:=house.w*house.z/FOCAL
		var dep:=w*1.22
		var center:=Vector3(eave.x,eave.y*.48,eave.z)
		var wall := "facade_cladding"
		if index in [1,4,7]:
			wall = "facade_brick"
		elif index in [5,8,9]:
			wall = "red_oxide_wall"
		elif index in [2,6]:
			wall = "charcoal_wall"
		_box(wall,center,Vector3(w,eave.y+1.5,dep))
		_box("facade_roof",eave,Vector3(w+.56,1.32,dep+.75))
		var master:=eave+Vector3(-w*.08,1.7,-dep*.13)
		_box("facade_enamel",master,Vector3(w*.51,3.2,dep*.52))
		var front_z:=eave.z+dep*.50+.06
		if index in [3,5,7,8,9]:
			CIVIC.furnace_windows(self,eave,w,dep,index)
		if index==2:
			CIVIC.dock_direction(self,eave,w,dep)
		for bay in 4:
			var x:=eave.x+lerpf(-w*.4,w*.4,float(bay)/3.)
			_box("dark_iron",Vector3(x,eave.y*.49,front_z),Vector3(.46,eave.y*.86,.43))
			if (bay+index)%3!=0:
				var lit_y:=eave.y*.63
				_box("glass",Vector3(x-.72,lit_y,front_z+.25),Vector3(1.2,1.05,.2))
				_box("window_amber",Vector3(x-.72,lit_y+.28,front_z+.38),Vector3(.69,.27,.15))
		var chimney:=eave+Vector3(w*.25,0.,-dep*.15)
		_loft(chimney,[Vector4(0.,1.22,1.22,0),Vector4(4.+index*.28,.98,.98,0)],["iron"],8)
		var dock_apron:=Vector3(eave.x,1.0,eave.z+dep*.53)
		_box("wet_concrete",dock_apron,Vector3(w*1.13,2.,dep*.35))
		anchors.append(eave+Vector3(0.,-3.85,dep*.5))
	for i in anchors.size()-1:
		var a:=anchors[i]
		var b:=anchors[i+1]
		if i in [0,1,3]:
			CIVIC.access_lighting(self,a,b)
		# Continuous quayside ducts and the enclosed overhead conveyor.
		_beam("iron",a,b,.82)
		_beam("dark_iron",a-Vector3.UP*1.9,b-Vector3.UP*1.9,1.5)
		for k in 4:
			var p:=a.lerp(b,k*.25)+Vector3.BACK*.49
			var q:=a.lerp(b,(k+1)*.25)+Vector3.BACK*.49
			_beam("iron",p-Vector3.UP*1.7,q,.30)
			_beam("iron",p-Vector3.UP*1.7,p,.28)

func _port_district() -> void:
	# Each record locates a roof ridge in the skyline, its real depth, and its
	# screen-space frontage. Overlapping rows form the city, allowing openings
	# between individual gantries without opening up the entire shore.
	var works:=[Vector4(404,275,1110,40),Vector4(429,269,1080,53),
		Vector4(462,261,1090,70),Vector4(488,257,915,38),Vector4(499,250,1020,45),
		Vector4(523,248,815,55),Vector4(546,239,686,44),Vector4(563,227,733,37),
		Vector4(590,219,606,48),Vector4(611,218,688,46),Vector4(639,211,522,49),
		Vector4(665,201,498,54),Vector4(681,184,474,36),Vector4(706,179,456,49),
		Vector4(726,167,438,30),Vector4(752,153,418,61),Vector4(775,148,410,36),
		Vector4(792,130,364,38),Vector4(817,124,340,52)]
	for i in works.size():
		var survey:Vector4=works[i]
		var roof:=point(Vector2(survey.x,survey.y),survey.z)
		var w:=survey.z*survey.w/FOCAL
		var dep:=w*(.52+.14*(i%4))
		var site:=Vector3(roof.x,0,roof.z)
		var height:=roof.y
		var ridge:=height-minf(5.8,height*.29)
		_loft(site,[Vector4(-3.,w*.56,dep,0),Vector4(ridge,w*.55,dep,0),
			Vector4(height,w*(.16+.089*(i%4)),dep*.84,w*(.24 if i%2==1 else -.18))],
			["facade_brick" if i%3==1 else "facade_cladding","facade_roof"],8,true)
		var shed:=site+Vector3(w*.11,height+1.4,-dep*.17)
		if i%4 in [0,3]:
			_box("facade_enamel",shed,Vector3(w*.47,3.1,dep*.65))
		var count:=2+i%4
		for n in count:
			var foot:=site+Vector3(-w*.32+w*.63*n/count,height-1.,-dep*.14)
			if (i+n)%3!=1:
				_beam("iron",foot,foot+Vector3.UP*(2.9+fmod(i*3.1+n*1.1,7.9)),1.1)
		if i in [3,7,10,14]:
			var base:=site+Vector3(w*.34,0.,-dep*.34)
			var stack_height:=height*(1.34 if i%2==0 else 1.50)
			_loft(base,[Vector4(-2.,2.7,2.9,0),Vector4(stack_height*.81,1.9,2.4,0),
				Vector4(stack_height,1.2,1.4,.2)],["iron","dark_iron"],8)
		if i>=8:
			for j in 6:
				if (i+j)%4!=1:
					var pane:=site+Vector3(-w*.31+w*.60*j/5.,ridge*.81,dep+.03)
					_box("window_amber",pane,Vector3(.63,.34,.22))
		if i==6:
			var destination:Vector4=works[8]
			var arrival:=point(Vector2(destination.x,destination.y),destination.z)
			var arrival_width:=destination.z*destination.w/FOCAL
			CIVIC.high_gallery(self,roof+Vector3(0.,-.3,dep*.54),
				arrival+Vector3(0.,-.3,arrival_width*.30))

func _build_retaining_wall() -> void:
	# (crest station Z, toe X, crest X, crest height, toe reach towards quay entrance,
	# projecting head). Long sections are recessed curtain bays. Paired high sections
	# are the two cheeks of a solid riverward spur, joined to the same rear wall.
	_retaining_wing([
		[-1146., -398., -390., 16., 0., false],
		[-1104., -350., -337., 30., 0., false],
		[-1056., -297., -284., 32., 0., false],
		[-1002., -258., -245., 35., 0., false],
		[-980., -260., -222., 75., 42., true],
		[-856., -176., -166., 74., 43., true],
		[-851., -156., -139., 45., 0., false],
		[-677., -98., -81., 44., 0., false],
		[-515., -53., -36., 42., 0., false],
		[-483., -76.5, -44.5, 70., 73., true],
		[-327., -22.2, 0.8, 52., 62., true],
		[-324., 9., 19., 27., 0., false],
		[-264., 20., 30., 29., 0., false],
		[-246., -5.9, 18.1, 51.4, 72., true],
		[-182., 21.4, 40.7, 41.5, 54., true],
		[-179., 40.8, 49., 20.4, 0., false],
		[-158., 40.5, 49., 21.4, 0., false],
		[-151., 19.4, 37.6, 37.4, 19., true],
		[-129., 25.2, 41.8, 42.5, 12., true],
		[-125., 39.7, 50.5, 16.0, 0., false],
		[-106., 33.2, 44., 15.4, 0., false],
		[-96.4, 30.1, 41.3, 12.5, 0., false],
		[-90.3, 25.5, 37.2, 12.5, 0., false],
	], true)
	_retaining_wing([
		[-74.7, 37.9, 46.1, 13., 0., false],
		[-70.2, 40.0, 52.5, 14.2, 0., false],
		[-67.2, 27.2, 38.1, 32.5, 3.2, true],
		[-58.0, 27.1, 37.3, 36.5, 4.0, true],
		[-56.6, 42.6, 52.0, 17.5, 0., false],
		[-44., 43.0, 52.0, 18.7, 0., false],
		[-37.6, 28.7, 39.5, 45., 1.5, true],
		[-25.5, 27.4, 38.0, 45., 1.5, true],
		[-23.3, 41.0, 51.2, 23., 0., false],
		[-11.0, 38.0, 48.2, 24., 0., false],
	])

func _retaining_wing(stations: Array, meets_bend := false) -> void:
	var previous := PackedVector3Array()
	for station: Array in stations:
		var z: float = station[0]
		var toe_x: float = station[1]
		var crest_x: float = station[2]
		var height: float = station[3]
		var reach: float = station[4]
		var spur: bool = station[5]
		var toe := Vector3(toe_x, 0., z + reach)
		var head := Vector3(crest_x, 0., z)
		var step_height := clampf(height * .08, 1.6, 4.0) if spur else 1.05
		var cap := clampf(height * .05, 1.05, 3.2) if spur else 0.35
		var ring := PackedVector3Array([
			toe + Vector3.DOWN * 2.6,
			toe + Vector3.UP * step_height,
			toe.lerp(head, .052) + Vector3.UP * (step_height + .18),
			toe.lerp(head, .83) + Vector3.UP * height * .59,
			head + Vector3.RIGHT * cap + Vector3.UP * height * .79,
			head + Vector3.UP * (height * .82),
			head + Vector3.UP * height,
			head + Vector3.RIGHT * 13.5 + Vector3.UP * height,
			head + Vector3.RIGHT * 13.5 + Vector3.DOWN * 2.6,
		])
		# Carry the shore-side wing past the culvert elbow without intersecting its liner.
		if meets_bend:
			var sweep := 0.65 * smoothstep(-125.0, -90.3, z)
			for i in ring.size():
				ring[i].z -= (ring[i].x - toe_x) * sweep
		if previous.is_empty():
			_seal_retaining_wing(ring, Vector3.FORWARD)
		else:
			for i in ring.size():
				var j := (i + 1) % ring.size()
				_quad("pier_concrete", previous[i], previous[j], ring[j], ring[i], Vector3.ZERO)
		previous = ring
	_seal_retaining_wing(previous, Vector3.BACK)

func _seal_retaining_wing(ring: PackedVector3Array, outside: Vector3) -> void:
	var profile := PackedVector2Array()
	for vertex in ring:
		profile.append(Vector2(vertex.x, vertex.y))
	var triangles := Geometry2D.triangulate_polygon(profile)
	for i in range(0, triangles.size(), 3):
		_tri("pier_concrete", ring[triangles[i]], ring[triangles[i + 1]], ring[triangles[i + 2]], outside)

func _build_retaining_inspection() -> void:
	# Surveyed at the front of the two vertical crowns where the deck can bear
	# directly into the wall rather than the inclined face below.
	var facade := preload("res://scripts/story/red_sea_building_facades.gd")
	var lens := MATERIALS.get_mat("window_cyan").duplicate() as StandardMaterial3D
	lens.resource_name = "Frosted glass, quay inspection lamp"
	lens.albedo_color = Color("#486571")
	lens.albedo_texture = facade.PLASTER
	lens.emission = Color("#86abb7")
	lens.emission_energy_multiplier = .36
	lens.roughness = .66
	lens.normal_enabled = true
	lens.normal_texture = facade.GLASS_NORMAL
	lens.normal_scale = .20
	finishes["inspection_lens"] = lens
	_retaining_landing("FarInspectionMount", Vector3(-22.1404,55.9654,-406.0), Vector3(45.3,0.,156.0), 14.8,
		Vector3(-29.16,59.6854,-406.22), Vector3(-10.75242,30.00361,-333.7967), 1.7)
	_retaining_landing("NearInspectionMount", Vector3(27.2813,42.2281,-220.0), Vector3(22.6,0.,64.0), 9.6,
		Vector3(26.31008,45.9481,-219.657), Vector3(24.99091,20.44708,-180.9335), 1.1)
	_inspection_flood("WingWashMount", Vector3(27.3,30.8,-51.2), Vector3(42.4,13.8,-55.7),
		Vector3(26.91,30.72,-55.94), Vector3(26.91,28.68,-55.94), 1.22)
	_inspection_flood("GalleryInspectionMount", Vector3(15.8,65.6,-216.1), Vector3(40.,57.,-207.),
		Vector3(11.93,65.50,-217.13), Vector3(11.93,62.1,-217.13), 1.45)
	_inspection_flood("CrownInspectionMount", Vector3(36.,60.3,-137.5), Vector3(42.65,50.2,-134.8),
		Vector3(49.,60.6,-137.7), Vector3(49.1,56.9,-138.2), 1.64)
	var lamp_glass: SurfaceTool = batches["inspection_lens"]
	lamp_glass.generate_tangents()


func _retaining_landing(mount_name: String, sill: Vector3, crown_run: Vector3, span: float,
		source: Vector3, target: Vector3, lamp_size: float) -> void:
	var along := crown_run.normalized()
	var sea := along.cross(Vector3.UP)
	var frame := Basis(along, Vector3.UP, sea)
	_box("quay_caisson", sill + sea*1.24 - Vector3.UP*.32, Vector3(span,.64,2.96), frame)
	_box("facade_enamel", sill + sea*2.77 - Vector3.UP*.29, Vector3(span-.12,.39,.15), frame)

	# The outer deck sits on two diagonal braces let into the wall.
	for side: float in [-1.0,1.0]:
		var anchor := sill + along*(span*.31*side)
		_beam("facade_enamel", anchor - sea*.22 - Vector3.UP*2.46,
			anchor + sea*2.10 - Vector3.UP*.44, .49)

	# Keep both ends of the front rail closed; the wall forms the fourth side.
	for across: float in [-.47,-.16,.17,.47]:
		var post := sill + along*span*across + sea*2.59
		_box("facade_enamel", post + Vector3.UP*.53, Vector3(.16,1.16,.17), frame)
	_box("facade_enamel", sill + sea*2.59 + Vector3.UP*1.13, Vector3(span*.96,.13,.15), frame)
	_box("facade_enamel", sill + sea*2.59 + Vector3.UP*.54, Vector3(span*.96,.10,.12), frame)
	for side: float in [-1.0,1.0]:
		_box("facade_enamel", sill + along*(span*.47*side) + sea*1.2475 + Vector3.UP*1.13,
			Vector3(.14,.13,2.535), frame)

	# A fitted steel hatch and its rim sit inside the lamp's mounting points.
	var hatch := sill + Vector3.UP*1.44
	_box("charcoal_wall", hatch + sea*.070, Vector3(2.94,2.88,.29), frame)
	for side: float in [-1.0,1.0]:
		_box("facade_enamel", hatch + along*(1.57*side) + sea*.13, Vector3(.24,2.88,.29), frame)
		_box("facade_enamel", hatch + Vector3.UP*(1.55*side) + sea*.13, Vector3(3.38,.22,.29), frame)
	var station := sill+along*(source-sill).dot(along)
	_inspection_flood(mount_name,source,target,
		station+Vector3.UP*4.22-sea*.20,station+Vector3.UP*2.54-sea*.16,lamp_size)

func _inspection_flood(mount_name: String, source: Vector3, target: Vector3,
		anchor: Vector3, brace: Vector3, gauge: float) -> void:
	var forward := source.direction_to(target)
	var fit := Basis.looking_at(forward)
	var back := source-forward*(.59*gauge)
	_beam("facade_enamel",anchor,back,.32*gauge)
	_beam("facade_enamel",brace,back-forward*(.19*gauge),.23*gauge)
	_box("facade_enamel",back,Vector3(.82,.57,.73)*gauge,fit)
	_box("inspection_lens",source-forward*(.165*gauge),Vector3(.56,.37,.13)*gauge,fit)
	var mount := Marker3D.new()
	mount.name = mount_name
	mount.transform = Transform3D(fit,source)
	structures.add_child(mount)

func _build_quay_superstructure() -> void:
	finishes["quay_upper_concrete"] = _quay_upper_finish(
		"Blue-grey board-cast lock concrete", Color(.52,.565,.59), 22.1,6.75,.86)
	finishes["quay_upper_rib"] = _quay_upper_finish(
		"Dark washed aggregate on buttresses", Color(.425,.468,.465), 16.5,6.9,.32)
	var facade := preload("res://scripts/story/red_sea_building_facades.gd")
	finishes["quay_upper_steel"] = facade.coated_sheet("Dark galvanized lock eaves", Color("#414c55"))
	var glazing := MATERIALS.get_mat("window_cyan").duplicate() as StandardMaterial3D
	glazing.resource_name = "Pale night glazing, occupied control galleries"
	glazing.albedo_color = Color("#4d6875")
	glazing.albedo_texture = facade.PLASTER
	glazing.normal_enabled = true
	glazing.normal_texture = facade.GLASS_NORMAL
	glazing.normal_scale = .18
	glazing.metallic = .0
	glazing.metallic_specular = .14
	glazing.roughness = .67
	glazing.emission = Color("#8abbca")
	glazing.emission_energy_multiplier = .28
	glazing.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	finishes["quay_upper_window"] = glazing

	# The far curtain recedes into the sea fog behind the original breakwater.
	_quay_upper_bay(Vector3(-190,49,-924),Vector3(-115,35,-790),Vector2(111,94),27.,5.,[],[])
	_quay_upper_bay(Vector3(-115,35,-792),Vector3(-85,34,-690),Vector2(94,104),26.,6.,[.28],[])
	_quay_upper_bay(Vector3(-85,34,-691),Vector3(-47,34,-554),Vector2(104,114),28.,8.,[.22,.77],[])
	_quay_upper_bay(Vector3(-46,34,-555),Vector3(-35,49,-463),Vector2(114,101),29.,7.,[.50],[Vector2(.74,.68)])
	# The stepped-down bay leaves the first beacon exposed above the lock.
	_quay_upper_bay(Vector3(-34,47,-465),Vector3(-14.5,44,-407),Vector2(98,92),29.,5.,[],[])
	_quay_upper_bay(Vector3(-13,44,-409),Vector3(1.6,31,-334),Vector2(108,119),33.,5.6,[.39,.79],[Vector2(.93,.68)])
	_quay_upper_bay(Vector3(7.4,20,-336),Vector3(29.8,19,-298),Vector2(81,111),31.,8.3,[.71],[])
	# At the near gate two large faces go beyond the image boundary. The feet
	# remain in the existing wall and the battered faces retreat behind Beacon 3.
	_quay_upper_bay(Vector3(28.8,22,-253),Vector3(41.1,17,-176),Vector2(104,96),41.,22.,[.51,.83],[Vector2(.58,.38)])
	_quay_upper_bay(Vector3(37.8,14,-181),Vector3(42.8,10,-104),Vector2(89,72),35.,11.,[.26,.65],[Vector2(.40,.53)])
	var glass: SurfaceTool = batches["quay_upper_window"]
	glass.generate_tangents()

func _quay_upper_finish(label: String, tint: Color, joint_spacing: float, lift: float, formwork: float) -> ShaderMaterial:
	var concrete := finishes["pier_concrete"].duplicate() as ShaderMaterial
	concrete.resource_name = label
	concrete.set_shader_parameter("dry_cement", tint)
	concrete.set_shader_parameter("bay_length", joint_spacing)
	concrete.set_shader_parameter("lift_height", lift)
	concrete.set_shader_parameter("vertical_joint", .38+.47*formwork)
	concrete.set_shader_parameter("formwork", formwork)
	return concrete

func _quay_upper_bay(a: Vector3, b: Vector3, crest: Vector2, depth: float, rake: float, ribs: Array, glazed: Array) -> void:
	var shore_axis := Vector3(b.x-a.x, 0., b.z-a.z).normalized()
	var inland := Vector3.UP.cross(shore_axis)
	var head_a := _quay_upper_profile(a,crest.x,inland,depth,rake)
	var head_b := _quay_upper_profile(b,crest.y,inland,depth,rake)
	_quay_connect_upper_sections(head_a,head_b,shore_axis,inland,4,"quay_upper_concrete")
	for fraction: float in ribs:
		var anchor := a.lerp(b,fraction)
		var height := lerpf(crest.x,crest.y,fraction)-anchor.y
		var seat := anchor-inland*5.5
		var spread := clampf(height*.092,3.8,8.1)
		var slab_a := _quay_upper_rib_profile(seat-shore_axis*spread, height,inland,shore_axis,rake,spread*.28)
		var slab_b := _quay_upper_rib_profile(seat+shore_axis*spread, height,inland,-shore_axis,rake,spread*.28)
		_quay_connect_upper_sections(slab_a,slab_b,shore_axis,inland,3,"quay_upper_rib")
	for bank: Vector2 in glazed:
		_quay_watch_gallery(a.lerp(b,bank.x),lerpf(crest.x,crest.y,bank.x),shore_axis,inland,rake,bank.y)

func _quay_upper_profile(foot: Vector3, top: float, inland: Vector3, depth: float, rake: float) -> PackedVector3Array:
	var h := top-foot.y
	return PackedVector3Array([
		foot,
		foot+Vector3.UP*(h*.74)+inland*(rake*.70),
		foot+Vector3.UP*(h*.745)+inland*(rake*.70-1.75),
		foot+Vector3.UP*(h*.93)+inland*(rake*.92-1.4),
		foot+Vector3.UP*h+inland*(rake-.38),
		foot+Vector3.UP*h+inland*depth,
		foot+inland*depth,
	])

func _quay_upper_rib_profile(foot: Vector3, h: float, inland: Vector3, along: Vector3, rake: float, taper: float) -> PackedVector3Array:
	# The pier narrows above the seat, with a chamfered shoulder under the cap.
	var seat_recess := smoothstep(8.25,11.0,rake)
	var buried_toe := foot+inland*(2.3+seat_recess*11.4)-Vector3.UP*2.1
	var springer := foot+Vector3.UP*(h*.34)+inland*(rake*.25+seat_recess*7.6)+along*taper*.22
	var shoulder := foot+Vector3.UP*(h*.67)+inland*(rake*.48+h*.015)+along*taper*.65
	var crown := foot+Vector3.UP*(h*.93)+inland*(rake*.83+h*.025)+along*taper
	return PackedVector3Array([
		buried_toe,
		springer,
		shoulder,
		crown,
		crown+Vector3.UP*(h*.025)+inland*(rake*.17+10.-h*.025),
		foot+inland*(rake+10.)+along*taper*.20-Vector3.UP*2.1,
	])

func _quay_connect_upper_sections(a: PackedVector3Array, b: PackedVector3Array, along: Vector3, inland: Vector3, roof_index: int, concrete: String) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		var finish := "quay_upper_steel" if i == roof_index else concrete
		# The profiles are ordered up the seaward face first, then across the cap.
		_quad(finish,a[i],a[j],b[j],b[i],Vector3.ZERO)
	_quay_cap_upper_section(a,-along,inland,concrete)
	_quay_cap_upper_section(b,along,inland,concrete)

func _quay_cap_upper_section(ring: PackedVector3Array, normal: Vector3, inland: Vector3, concrete: String) -> void:
	var section := PackedVector2Array()
	for vertex: Vector3 in ring:
		section.append(Vector2(vertex.dot(inland),vertex.y))
	var triangles := Geometry2D.triangulate_polygon(section)
	for i in range(0,triangles.size(),3):
		_tri(concrete,ring[triangles[i]],ring[triangles[i+1]],ring[triangles[i+2]],normal)

func _quay_watch_gallery(foot: Vector3, crown: float, along: Vector3, inland: Vector3, rake: float, floor_level: float) -> void:
	var h := crown-foot.y
	var row := foot + Vector3.UP*(h*floor_level)+inland*(rake*floor_level*.70/.74)
	var frame := Basis(along,Vector3.UP,-inland)
	_box("quay_upper_steel",row-inland*.13,Vector3(11.6,2.25,1.05),frame)
	_box("quay_upper_rib",row-inland*.64-Vector3.UP*1.27,Vector3(12.4,.52,1.30),frame)
	_box("quay_upper_steel",row-inland*.72+Vector3.UP*1.16,Vector3(12.2,.36,2.25),frame)
	for x: float in [-3.82,-1.36,2.42,4.14]:
		_box("quay_upper_window",row+along*x-inland*.75,Vector3(1.30,.81,.23),frame)

func _build_quay_lighting_frames() -> void:
	# The inspection lifts are braced into the successive concrete crowns.
	# The first stands on the dry apron. The upper two sit on wall brackets.
	var facade := preload("res://scripts/story/red_sea_building_facades.gd")
	finishes["quay_frame_steel"] = _quay_coated_finish(
		facade,"Salt-worn blue-gray paint on rolled steel",Color("#61737e"),Color("#4d4847"),.45,Vector2(.72,.91))
	finishes["quay_frame_weathered"] = _quay_coated_finish(
		facade,"Exposed iron and oxide on gussets and straps",Color("#787367"),Color("#a56645"),.84,Vector2(.79,.96))
	finishes["quay_flood_enamel"] = _quay_coated_finish(
		facade,"Recessed porcelain enamel on floodlight cases",Color("#84908a"),Color("#575d57"),.30,Vector2(.65,.82))
	var lens := MATERIALS.get_mat("window_cyan").duplicate() as StandardMaterial3D
	lens.resource_name = "Ribbed and frosted floodlight glass"
	lens.albedo_color = Color("#7299af")
	lens.albedo_texture = facade.PLASTER
	lens.emission = Color("#d4e3ee")
	lens.emission_energy_multiplier = .86
	lens.normal_enabled = true
	lens.normal_texture = facade.GLASS_NORMAL
	lens.normal_scale = .30
	lens.roughness = .60
	lens.metallic_specular = .26
	lens.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	finishes["quay_flood_glass"] = lens

	var apron := Transform3D(Basis(Vector3.UP,-1.527), Vector3(28.87,1.28,-59.2))
	var gallery := Transform3D(Basis(Vector3.UP,-1.292), Vector3(13.55,25.2,-223.))
	var locks := Transform3D(Basis(Vector3.UP,-1.347), Vector3(-49.8,33.50,-447.5))

	_quay_lattice(apron, Vector2(6.35,4.2),36.7,8,.47)
	_quay_steel_deck(apron,9.13,6.85,4.86,-.43)
	_quay_steel_deck(apron,21.77,7.25,5.92,-.38)
	_quay_steel_deck(apron,33.81,7.72,5.88,-.35)
	_box("quay_caisson", apron * Vector3(0.,-.45,-.35),Vector3(7.1,.93,4.8),apron.basis)
	for end: float in [-1.,1.]:
		var side := end * 2.85
		var upper_anchor := minf(side,.15)
		_quay_metal_box("quay_frame_weathered",apron * Vector3(side,.025,.11),
			Vector3(1.02,.13,4.21),apron.basis)
		_quay_metal_beam("quay_frame_steel",apron * Vector3(side,7.98,-1.98),
			apron * Vector3(side,6.23,-4.72),.53)
		_quay_metal_beam("quay_frame_steel",apron * Vector3(side,19.7,-1.98),
			apron * Vector3(upper_anchor,16.8,-9.83),.64)
		_quay_metal_beam("quay_frame_weathered",apron * Vector3(side,31.75,-1.98),
			apron * Vector3(upper_anchor,28.4,-12.4),.72)
	_quay_metal_beam("quay_frame_steel",apron * Vector3(1.43,21.42,2.1),
		apron * Vector3(1.43,23.08,3.73),.35)

	_quay_lattice(gallery,Vector2(10.4,6.35),71.4,9,.65)
	_quay_steel_deck(gallery,18.92,11.5,7.45,-.38)
	_quay_steel_deck(gallery,33.18,11.82,7.94,-.44)
	_quay_steel_deck(gallery,55.43,11.49,7.34,-.40)
	_quay_wall_bracket(gallery,11.8,14.7,3.50)
	_quay_metal_box("quay_frame_steel",gallery * Vector3(0.,28.28,-10.9),
		Vector3(5.82,.48,18.7),gallery.basis)
	for side: float in [-1.,1.]:
		_quay_metal_beam("quay_frame_weathered",gallery * Vector3(side*2.52,28.05,-2.75),
			gallery * Vector3(side*2.52,21.15,-18.35),.78)

	_quay_lattice(locks,Vector2(11.65,6.2),59.15,7,.71)
	_quay_steel_deck(locks,24.85,12.5,7.82,-.29)
	_quay_steel_deck(locks,42.60,12.56,8.48,.16)
	_quay_wall_bracket(locks,13.4,21.3,4.17)
	_quay_metal_beam("quay_frame_steel",locks * Vector3(.83,38.1,3.1),
		locks * Vector3(.83,44.03,6.25),.43)
	_quay_floodlight("NearLampMount",apron * Vector3(1.43,23.08,3.73),
		Vector3(24.8,24.7,-57.6),Vector3(16.5,.35,-53.0),1.04)
	_quay_floodlight("MiddleLampMount",gallery * Vector3(.06,34.93,3.31),
		Vector3(9.2,60.5,-221.9),Vector3(-22.0,2.4,-311.0),1.42)
	_quay_floodlight("FarLampMount",locks * Vector3(.83,44.03,6.25),
		Vector3(-57.0,77.8,-445.0),Vector3(-67.0,7.0,-397.0),1.77)
	for role in ["quay_frame_steel", "quay_frame_weathered", "quay_flood_enamel", "quay_flood_glass"]:
		var surface: SurfaceTool = batches[role]
		surface.generate_tangents()

func _quay_coated_finish(facade, label: String, paint: Color, primer: Color, wear: float, roughness: Vector2) -> ShaderMaterial:
	var finish := ShaderMaterial.new()
	finish.resource_name = label
	finish.shader = load("res://shaders/preview/red_sea_quay_coated_steel.gdshader")
	finish.set_shader_parameter("steel_colour", facade.METAL_GRAIN)
	finish.set_shader_parameter("steel_normal", facade.METAL_NORMAL)
	finish.set_shader_parameter("steel_roughness", facade.METAL_ROUGHNESS)
	finish.set_shader_parameter("dry_paint", paint)
	finish.set_shader_parameter("oxide_primer", primer)
	finish.set_shader_parameter("chipped_paint", wear)
	finish.set_shader_parameter("dry_roughness", roughness)
	return finish

func _quay_metal_beam(role: String, a: Vector3, b: Vector3, width: float) -> void:
	var axis := a.direction_to(b)
	var reference := Vector3.RIGHT if absf(axis.x)<.8 else Vector3.BACK
	var side := axis.cross(reference).normalized()
	_quay_metal_box(role,(a+b)*.5,Vector3(width,a.distance_to(b),width),Basis(side,axis,side.cross(axis)))

func _quay_metal_box(role: String, at: Vector3, size: Vector3, orientation := Basis.IDENTITY) -> void:
	# Give the stock a real chamfer and roll the metal grain along its longest axis.
	var axes := orientation
	var span := size
	if size.x>size.y and size.x>=size.z:
		axes = Basis(orientation.y,orientation.x,-orientation.z)
		span = Vector3(size.y,size.x,size.z)
	elif size.z>size.y:
		axes = Basis(orientation.x,orientation.z,-orientation.y)
		span = Vector3(size.x,size.z,size.y)
	var half := span*.5
	var edge := minf(half.x,half.z)*.24
	var contour := PackedVector2Array([
		Vector2(-half.x+edge,-half.z),Vector2(half.x-edge,-half.z),
		Vector2(half.x,-half.z+edge),Vector2(half.x,half.z-edge),
		Vector2(half.x-edge,half.z),Vector2(-half.x+edge,half.z),
		Vector2(-half.x,half.z-edge),Vector2(-half.x,-half.z+edge),
	])
	var lower := at-axes.y*half.y
	var upper := at+axes.y*half.y
	var texture_shift := Vector2(fposmod(at.dot(Vector3(.12,.18,.45)),31.),fposmod(at.dot(Vector3(.26,.23,.12)),67.))
	var meter := .46
	var u := 0.
	var tool := _batch(role)
	for i in contour.size():
		var p := contour[i]
		var q := contour[(i+1)%contour.size()]
		var inset := q-p
		var face_normal := (axes.x*inset.y-axes.z*inset.x).normalized()
		var a := p.x*axes.x+p.y*axes.z
		var b := q.x*axes.x+q.y*axes.z
		var next_u := u + inset.length()*meter
		var v := span.y*meter
		var bevel := float(i%2)
		_quay_metal_vertex(tool,lower+a,face_normal,Vector2(u,0.)+texture_shift,0.,bevel)
		_quay_metal_vertex(tool,lower+b,face_normal,Vector2(next_u,0.)+texture_shift,0.,bevel)
		_quay_metal_vertex(tool,upper+b,face_normal,Vector2(next_u,v)+texture_shift,1.,bevel)
		_quay_metal_vertex(tool,lower+a,face_normal,Vector2(u,0.)+texture_shift,0.,bevel)
		_quay_metal_vertex(tool,upper+b,face_normal,Vector2(next_u,v)+texture_shift,1.,bevel)
		_quay_metal_vertex(tool,upper+a,face_normal,Vector2(u,v)+texture_shift,1.,bevel)
		u = next_u
		_quay_metal_vertex(tool,upper,axes.y,texture_shift,1.,0.)
		_quay_metal_vertex(tool,upper+a,axes.y,p*meter+texture_shift,1.,0.)
		_quay_metal_vertex(tool,upper+b,axes.y,q*meter+texture_shift,1.,0.)
		_quay_metal_vertex(tool,lower,-axes.y,texture_shift,0.,0.)
		_quay_metal_vertex(tool,lower+b,-axes.y,q*meter+texture_shift,0.,0.)
		_quay_metal_vertex(tool,lower+a,-axes.y,p*meter+texture_shift,0.,0.)

func _quay_metal_vertex(tool: SurfaceTool, at: Vector3, normal: Vector3, uv: Vector2, length: float, bevel: float) -> void:
	tool.set_normal(normal)
	tool.set_uv(uv)
	tool.set_uv2(Vector2(0.,length))
	tool.set_color(Color(bevel,0.,0.,1.))
	tool.add_vertex(at)


func _quay_lattice(frame: Transform3D, span: Vector2, height: float, tiers: int, gauge: float) -> void:
	var x := span.x * .5
	var z := span.y * .5
	var toes := [Vector3(-x,0.,-z),Vector3(x,0.,-z),Vector3(x,0.,z),Vector3(-x,0.,z)]
	var pitch := height / float(tiers)
	for toe: Vector3 in toes:
		_quay_metal_beam("quay_frame_steel",frame*toe,frame*(toe+Vector3.UP*height),gauge)
	for side in toes.size():
		var a: Vector3 = toes[side]
		var b: Vector3 = toes[(side+1)%toes.size()]
		var outside := (a+b).normalized()
		for tier in range(tiers):
			var low := Vector3.UP * (pitch*tier+.10)
			var high := Vector3.UP * (pitch*(tier+1)-.10)
			# Lapped diagonals sit at different offsets from the chord.
			var opening := (b-a).normalized() * (gauge*.35)
			var rising := (tier+side)%2 == 0
			var lower_corner := a+opening if rising else b-opening
			var upper_corner := b-opening if rising else a+opening
			_quay_metal_beam("quay_frame_steel", frame*(lower_corner+low), frame*(upper_corner+high),gauge*.63)
			if side == 2 and tier > 0:
				# The steel straps cross at two depths instead of sharing a face.
				var lap := outside * (gauge*.36)
				_quay_metal_beam("quay_frame_weathered", frame*(upper_corner+low+lap),
					frame*(lower_corner+high+lap),gauge*.51)
			_quay_metal_beam("quay_frame_steel",frame*(a+opening+high),frame*(b-opening+high),gauge*.72)
	for toe: Vector3 in toes:
		_quay_metal_box("quay_frame_weathered",frame*(toe+Vector3.UP*.075),
			Vector3(gauge*2.9,.15,gauge*2.7),frame.basis)

func _quay_steel_deck(frame: Transform3D, y: float, width: float, depth: float, seaward: float) -> void:
	var walk := Vector3(0.,y-.08,seaward)
	_quay_metal_box("quay_frame_steel",frame*walk,Vector3(width,.19,depth),frame.basis)
	var sea_edge := seaward+depth*.5-.17
	var end := width*.5-.15
	for x: float in [-end,0.,end]:
		_quay_metal_beam("quay_frame_weathered",frame*Vector3(x,y+.065,sea_edge),
			frame*Vector3(x,y+1.05,sea_edge),.12)
	var rail_y := y+1.04
	_quay_metal_box("quay_frame_steel",frame*Vector3(0.,rail_y,sea_edge),
		Vector3(width-.28,.10,.11),frame.basis)
	for x: float in [-end,end]:
		_quay_metal_box("quay_frame_steel",frame*Vector3(x,rail_y,seaward-.09),
			Vector3(.11,.084,depth-.53),frame.basis)

func _quay_wall_bracket(frame: Transform3D, span: float, depth: float, anchor_drop: float) -> void:
	_box("quay_caisson",frame*Vector3(0.,-.34,-depth*.28),Vector3(span,.68,depth),frame.basis)
	for end: float in [-1.,1.]:
		var connection := frame * Vector3(span*.34*end,-anchor_drop,-depth*.70)
		var rim := frame * Vector3(span*.34*end,-.39,depth*.165)
		_quay_metal_beam("quay_frame_weathered", connection, rim,.76)

func _quay_floodlight(station: String, weld: Vector3, source: Vector3, target: Vector3, scale_factor: float) -> void:
	var ray := source.direction_to(target)
	var fit := Basis.looking_at(ray)
	_quay_metal_beam("quay_frame_steel", weld, source-ray*(1.11*scale_factor),.26*scale_factor)
	_quay_metal_box("quay_flood_enamel",source-ray*(.81*scale_factor),Vector3(.93,.81,.66)*scale_factor,fit)
	_quay_metal_box("quay_frame_weathered",source-ray*(.43*scale_factor),Vector3(1.32,1.01,.33)*scale_factor,fit)
	_box("quay_flood_glass",source-ray*(.245*scale_factor),Vector3(1.07,.76,.09)*scale_factor,fit)
	_quay_metal_box("quay_flood_enamel",source+fit.y*(.55*scale_factor)-ray*(.26*scale_factor),
		Vector3(1.36,.16,.61)*scale_factor,fit)
	var marker := Marker3D.new()
	marker.name = station
	marker.transform = Transform3D(fit,source)
	structures.add_child(marker)

func _outfall_local(x: float, y: float, z: float) -> Vector3:
	return OUTFALL_CENTER + OUTFALL_BASIS * Vector3(x,y,z)

func _build_outfall() -> void:
	# The broken edge exposes coarse aggregate. Behind it, the lining holds
	# seepage below the springline and the old reinforcing rings have oxidized.
	var facade := preload("res://scripts/story/red_sea_building_facades.gd")
	finishes["outfall_enamel"] = facade.coated_sheet("Worn blue-enamel outfall fittings", Color("#55656a"))
	for surface in [
		["pipe_edge", "#b9b7a5", .21, 0.0],
		["pipe_lining", "#9ca6a2", .58, 0.0],
		["pipe_mid", "#6c7c77", .68, 0.0],
		["pipe_recess", "#303836", .86, 0.0],
		["rust_scale", "#98694e", .34, 1.0],
		["bare_aggregate", "#b39b7c", .29, 0.0],
	]:
		var finish := ShaderMaterial.new()
		finish.resource_name = surface[0].capitalize()
		finish.shader = preload("res://shaders/preview/red_sea_outfall_material.gdshader")
		var metal: bool = surface[3] > .5
		var chipped: bool = surface[0] in ["pipe_edge","bare_aggregate"]
		finish.set_shader_parameter("grain", facade.METAL_GRAIN if metal else (OUTLET_AGGREGATE if chipped else MATERIALS.WORN))
		finish.set_shader_parameter("grooves", facade.METAL_NORMAL if metal else (OUTLET_AGGREGATE_NORMAL if chipped else MATERIALS.WORN_NORMAL))
		finish.set_shader_parameter("roughness_map", facade.METAL_ROUGHNESS if metal else (OUTLET_AGGREGATE_ROUGHNESS if chipped else OUTLET_WORN_ROUGHNESS))
		finish.set_shader_parameter("tint", Color(surface[1]))
		finish.set_shader_parameter("barrel_origin", OUTFALL_CENTER)
		finish.set_shader_parameter("barrel_face", OUTFALL_BASIS.z)
		finish.set_shader_parameter("seepage", surface[2])
		finish.set_shader_parameter("rust", surface[3])
		finishes[surface[0]] = finish

	# From the square concrete abutment inward to the barrel, every successive
	# section shares its boundary with the next. Nothing spans the clear bore.
	var wall := PackedVector3Array()
	var back := PackedVector3Array()
	var previous := PackedVector3Array()
	for i in PIPE_SIDES:
		var dir := Vector2.from_angle(TAU*i/PIPE_SIDES)
		var corner := dir / maxf(absf(dir.x),absf(dir.y))
		var upper := maxf(0.0,corner.y)
		var lower := minf(0.0,corner.y)
		# The projecting headwall is low at its seaward edge; the roof climbs
		# back into the revetment and the sides continue under the apron.
		wall.append(_outfall_local(corner.x*(12.0-2.2*upper),upper*(8.75+corner.x*.44)+lower*8.7,0.0))
		back.append(_outfall_local(corner.x*19.0+7.5,upper*17.8+lower*9.8,-32.0))
	previous = wall
	var profiles := [Vector2(6.13,0.), Vector2(6.13,1.14),Vector2(6.24,1.38),
		Vector2(6.24,1.82),Vector2(5.94,2.35),Vector2(5.17,2.40),Vector2(5.05,2.16)]
	var shell := ["quay_caisson","wet_concrete","rust_scale","rust_scale","rust_scale","pipe_edge","pipe_lining"]
	for j in profiles.size():
		var radius: float = profiles[j].x
		var z: float = profiles[j].y
		var ring := PackedVector3Array()
		for i in PIPE_SIDES:
			var dir := Vector2.from_angle(TAU*i/PIPE_SIDES)
			var spall := 0.0
			if j in [4,5,6]:
				spall = maxf(0.,1.0-absf(i-15.0)/1.7)*.35 + maxf(0.,1.0-absf(i-32.0)/1.5)*.20
			var broken_radius := radius
			if j == 4: broken_radius -= 1.2*spall
			if j >= 5: broken_radius += .9*spall
			ring.append(_outfall_local(dir.x*broken_radius,dir.y*broken_radius,z-spall))
		for i in PIPE_SIDES:
			var k := (i+1)%PIPE_SIDES
			var radial := ((ring[i]+ring[k])*.5 - _outfall_local(0.,0.,z)).normalized()
			var outward := OUTFALL_BASIS.z
			if j > 0:
				var change: Vector2 = profiles[j] - profiles[j-1]
				outward = radial*change.y - OUTFALL_BASIS.z*change.x
			var aggregate := j in [4,5] and i in [14,15,31,32]
			_quad("bare_aggregate" if aggregate else shell[j],previous[i],previous[k],ring[k],ring[i],outward)
		previous = ring
	for i in PIPE_SIDES:
		var k := (i+1)%PIPE_SIDES
		_quad("quay_caisson",wall[i],wall[k],back[k],back[i],(wall[i]+wall[k])*.5-OUTFALL_CENTER)
		_tri("quay_caisson",back[i],back[k],_outfall_local(7.5,0,-32.),-OUTFALL_BASIS.z)

	# The culvert turns landward behind the lip. All rings are perpendicular
	# to their local centreline. The blind return keeps sky out from side views.
	var axis := [Vector3(0.,0.,2.16),Vector3(0.,0.,-.25),Vector3(0.,0.,-.42),Vector3(0.,0.,-.57),
		Vector3(0.,0.,-3.83),Vector3(0.,0.,-4.03),Vector3(0.,0.,-4.22),Vector3(0.,0.,-8.0),Vector3(.85,0.,-12.),Vector3(3.0,.18,-16.8),
		Vector3(6.1,.30,-20.5),Vector3(9.8,.55,-23.),Vector3(14.3,.8,-24.2)]
	for j in range(1,axis.size()):
		var center: Vector3 = axis[j]
		var ahead: Vector3 = axis[mini(j+1,axis.size()-1)]-axis[j-1]
		var side := Vector3(-ahead.z,0,ahead.x).normalized()
		var next := PackedVector3Array()
		var bore_radius := 4.87 if j in [2,5] else 5.05
		var inner_finish := "pipe_lining" if center.z >= -4.03 else "pipe_mid" if center.z >= -8.0 else "pipe_recess"
		if j in [3,6]: inner_finish = "rust_scale"
		for i in PIPE_SIDES:
			var dir := Vector2.from_angle(TAU*i/PIPE_SIDES)
			next.append(OUTFALL_CENTER + OUTFALL_BASIS*(center+side*(dir.x*bore_radius)+Vector3.UP*(dir.y*bore_radius)))
		var mid: Vector3 = OUTFALL_CENTER+OUTFALL_BASIS*((axis[j-1]+center)*.5)
		for i in PIPE_SIDES:
			var k := (i+1)%PIPE_SIDES
			var to_void := mid-(next[i]+previous[k])*.5
			_quad(inner_finish,previous[i],previous[k],next[k],next[i],to_void)
		previous = next
	var end:Vector3 = OUTFALL_CENTER + OUTFALL_BASIS*axis[-1]
	for i in PIPE_SIDES:
		_tri("pipe_recess",previous[i],previous[(i+1)%PIPE_SIDES],end,OUTFALL_BASIS*(axis[-2]-axis[-1]))
	# Most of the trash rack has washed out; the few bent fingers are still
	# anchored into the inner crown and leave a clear lane on the invert.
	for hook: Vector3 in [Vector3(-3.9,3.33,1.16),Vector3(-3.0,4.16,1.28),Vector3(-1.98,4.73,.66)]:
		var top := _outfall_local(hook.x,hook.y,1.10)
		var knee := top-Vector3.UP*(hook.z*.68)
		var tip := knee+OUTFALL_BASIS*Vector3(.17,-hook.z*.32,.34)
		_beam("rust_scale",top,knee,.14)
		_beam("rust_scale",knee,tip,.14)
	# A broken outer quadrant shows the oxidised ends of the old reinforcing ring.
	for span: Vector2 in [Vector2(2.12,2.27),Vector2(2.35,2.54),Vector2(4.86,5.12)]:
		var a := Vector2.from_angle(span.x)*5.72
		var b := Vector2.from_angle(span.y)*5.70
		_beam("rust_scale",_outfall_local(a.x,a.y,2.07),_outfall_local(b.x,b.y,2.20),.10)
	# Rust runoff lies on the headwall below the failing mortar. The marks
	# taper as they reach the sloping bank instead of encircling the mouth.
	for stain: Vector3 in [Vector3(-5.06,-3.2,3.1),Vector3(-5.43,-2.7,1.8),Vector3(3.95,-4.38,3.5),Vector3(3.42,-4.94,2.3)]:
		var x := stain.x
		var y := stain.y
		var h := stain.z
		_quad("rust_scale",_outfall_local(x-.11,y,.012),_outfall_local(x+.15,y,.012),
			_outfall_local(x+.09,y-h*.62,.012),_outfall_local(x-.06,y-h*.56,.012),OUTFALL_BASIS.z)
		_tri("rust_scale",_outfall_local(x+.09,y-h*.62,.012),_outfall_local(x+.02,y-h,.012),
			_outfall_local(x-.06,y-h*.56,.012),OUTFALL_BASIS.z)

	# Sediment and old concrete fill the bottom arc up to the same grade as
	# the shore. The fill extends only 40 cm past the mouth into the ground.
	_box("wet_concrete",_outfall_local(0.0,OUTFALL_INVERT-.24,-2.1),Vector3(3.78,.48,9.8),OUTFALL_BASIS)
	# The swept sediment tapers into the round invert beyond the walkable
	# section. The cavity has a continuous floor even where the bank is cut away.
	_quad("pipe_mid",_outfall_local(-1.89,OUTFALL_INVERT,-7.0),_outfall_local(1.89,OUTFALL_INVERT,-7.0),
		_outfall_local(1.53,-4.86,-9.3),_outfall_local(-1.20,-4.86,-9.3),Vector3.UP)
	_tri("pipe_recess",_outfall_local(-1.20,-4.86,-9.3),_outfall_local(1.53,-4.86,-9.3),
		_outfall_local(.83,-5.08,-12.0),Vector3.UP)
	# One stencilled sign on the service wall. Its letters receive the local
	# light; the small lamp has a hood and does not become a second sign.
	_box("outfall_enamel",_outfall_local(-1.52,7.30,.10),Vector3(4.65,1.95,.20),OUTFALL_BASIS)
	var stencil := Label3D.new()
	stencil.name = "OHI"
	stencil.font = SIGN_FONT
	stencil.text = "OHI"
	stencil.font_size = 64
	stencil.outline_size = 0
	stencil.pixel_size = .026
	stencil.modulate = Color("#c6bfa7")
	stencil.double_sided = false
	stencil.shaded = true
	stencil.transform = Transform3D(OUTFALL_BASIS,_outfall_local(-1.52,7.30,.212))
	structures.add_child(stencil)
	_box("outfall_enamel",_outfall_local(-3.8,4.5,2.42),Vector3(.40,.48,.25),OUTFALL_BASIS)
	_beam("outfall_enamel",_outfall_local(-3.8,4.53,2.48),_outfall_local(-3.8,4.53,3.40),.15)
	_box("outfall_enamel",_outfall_local(-3.8,4.48,3.39),Vector3(.70,.31,.60),OUTFALL_BASIS)
	_box("window_amber",_outfall_local(-3.8,4.29,3.38),Vector3(.46,.10,.41),OUTFALL_BASIS)
	for socket in [["OutfallWorkLightMount",Vector3(-3.8,4.06,3.65)],
			["OutfallLanding",Vector3(0,OUTFALL_INVERT,2.8)],["OutfallLip",Vector3(0,OUTFALL_INVERT,2.4)],
			["OutfallInside",Vector3(0,OUTFALL_INVERT,-7.)]]:
		var marker := Marker3D.new()
		marker.name = socket[0]
		marker.transform = Transform3D(OUTFALL_BASIS,OUTFALL_CENTER+OUTFALL_BASIS*socket[1])
		structures.add_child(marker)
