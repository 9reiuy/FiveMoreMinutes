extends Node3D
## Half-submerged pump station, listing pile and the stepped rock shore.
## Survey distances run northwards, in metres, from the lookout.
const FINISH := preload("res://scripts/story/red_sea_harbor_materials.gd")
const PRECAST_COLOR := preload("res://art/Dream/CC0/Chapter18Surfaces/precast_color.res")
const PRECAST_NORMAL := preload("res://art/Dream/CC0/Chapter18Surfaces/precast_normal.res")
const PRECAST_ROUGHNESS := preload("res://art/Dream/CC0/Chapter18Surfaces/precast_roughness.res")
# West edge of the dry foreland at still water, surveyed from the lookout.
# Each east coordinate pairs with the distance in the same column.
const DISTANCES := [8.,12.,16.,19.5,21.,24.6,28.,30.,33.4,38.,44.,51.,57.,64.,73.,79.,84.,91.,98.,106.,120.,142.,175.,215.,269.,340.,430.,555.,740.]
const EDGE_X := [-6.,-4.7,-3.,-1.39,.47,2.06,3.05,3.61,5.11,8.60,10.50,12.25,13.63,15.22,16.95,18.30,19.33,20.8,22.1,23.67,26.78,29.,31.6,33.,34.7,36.9,39.,42.,45.]
const OFFSETS := [-7.,-3.,0.,.9,2.,3.8,5.8,7.6,9.8,12.8,17.,25.,43.,74.]
const LEVELS := [-1.7,-.92,0.,.23,.62,.96,1.29,2.48,3.7,5.68,7.26,10.2,14.,17.]
const LOW_BANK := [-1.7,-.78,0.,.26,.46,.61,.71,.78,.84,.89,.95,1.03,1.12,1.25]
const INLAND_WALK_X := 25.4
const SEAWARD_WALK_X := 22.35
const OUTFALL := preload("res://scripts/story/red_sea_harbor_geometry.gd")
const WRECK_POSITION := Vector3(-59.3,-.82,-86.0)
const HULL := [Vector2(-6.75,-2.1),Vector2(-4.9,-3.05),Vector2(4.15,-2.8),Vector2(6.9,-1.56),Vector2(7.47,.7),Vector2(5.9,2.26),Vector2(-4.85,2.45),Vector2(-7.12,1.21)]
# Shore station, offshore offset, bedding strike (degrees), and span/relief/length in metres.
const REEFS := [
	[26.4,-.66,-39.,Vector3(1.85,.14,3.2)], [39.2,-.84,107.,Vector3(2.40,.18,5.3)],
	[53.1,-1.15,-81.,Vector3(3.35,.27,7.1)],
	[74.,-4.4,134.,Vector3(8.4,.51,17.2)], [111.7,-2.2,-34.,Vector3(14.,.75,21.5)]
]
var _tools: Dictionary = {}
var _rig := Transform3D.IDENTITY
static var _stations := _survey_grid(DISTANCES,70.,120.,1.05)
static var _columns := _survey_grid(OFFSETS,0.,43.,1.05)

static func _survey_grid(original:Array,low:float,high:float,spacing:float)->PackedFloat32Array:
	var grid:=PackedFloat32Array()
	for i in original.size()-1:
		var a:float=original[i]
		var b:float=original[i+1]
		var steps:=ceili((b-a)/spacing) if a<high and b>low else 1
		for j in steps:
			grid.append(lerpf(a,b,float(j)/steps))
	grid.append(original[-1])
	return grid

func build() -> void:
	if has_node("DrownedPumpStation"): return
	_build_station()
	_build_pile()
	_build_bank()
	_build_apron_panels()
	_build_gravel_bars()
	_build_strata()
	_build_reefs()
	_build_shore_wash()
	add_child(preload("res://scripts/story/red_sea_breaking_crests.gd").build())

func _toe(distance: float) -> float:
	var i := clampi(DISTANCES.bsearch(distance)-1,0,DISTANCES.size()-2)
	var along := clampf(inverse_lerp(DISTANCES[i],DISTANCES[i+1],distance),0.,1.)
	return lerpf(EDGE_X[i],EDGE_X[i+1],along)

func shoreline_segments() -> PackedVector2Array:
	var edge := PackedVector2Array()
	for i in DISTANCES.size():
		edge.append(Vector2(EDGE_X[i],-DISTANCES[i]))
	return edge

func _wreck_transform() -> Transform3D:
	return Transform3D(Basis(Vector3.UP,.30)*Basis(Vector3.FORWARD,.086)*Basis(Vector3.RIGHT,-.063), WRECK_POSITION)

func wreck_footprint() -> PackedVector2Array:
	var perimeter := PackedVector2Array()
	var pose := _wreck_transform()
	for p: Vector2 in HULL:
		var world := pose*Vector3(p.x,.65,p.y)
		perimeter.append(Vector2(world.x,world.z))
	return perimeter

func _bank_point(i: int,j: int) -> Vector3:
	var d := _stations[i]
	var offset := _columns[j]
	var x := _toe(d)+offset
	var k := clampi(OFFSETS.bsearch(offset)-1,0,OFFSETS.size()-2)
	var t := inverse_lerp(OFFSETS[k],OFFSETS[k+1],offset)
	var hills := maxf(smoothstep(108.,163.,d),smoothstep(49.,68.,x))
	var height := lerpf(lerpf(LOW_BANK[k],LOW_BANK[k+1],t),lerpf(LEVELS[k],LEVELS[k+1],t),hills)
	var relief := .10*sin(d*.27+offset*.13)+.07*cos(d*.18-offset*.42)
	height += relief*smoothstep(0.,3.,absf(offset))
	# The whole entry trench, including its buried continuation, stays below
	# the concrete invert. A broad level grading keeps triangle interpolation
	# from introducing a ridge at either side of the mouth.
	var entry := smoothstep(16.,21.,x)*(1.-smoothstep(53.,66.,x))
	entry *= smoothstep(60.,75.,d)*(1.-smoothstep(110.,122.,d))
	height = lerpf(height,.95,entry*smoothstep(2.,4.4,offset))
	# Behind the lip, excavate the full culvert bed through its landward
	# elbow. The trench stays above water and below the lowest lining.
	if d>69. and d<128. and x>18.:
		var local:=OUTFALL.OUTFALL_BASIS.transposed()*(Vector3(x,height,-d)-OUTFALL.OUTFALL_CENTER)
		var bend:=smoothstep(6.,24.,-local.z)
		var side:=smoothstep(-11.,-7.2,local.x)*(1.-smoothstep(6.8+15.*bend,10.6+15.*bend,local.x))
		var trench:=side*smoothstep(-38.,-33.,local.z)*(1.-smoothstep(-1.5,1.25,local.z))
		height=lerpf(height,.25,trench)
	return Vector3(x,height,-d)

func _surface(distance: float,offset: float) -> Vector3:
	var i := clampi(_stations.bsearch(distance)-1,0,_stations.size()-2)
	var j := clampi(_columns.bsearch(offset)-1,0,_columns.size()-2)
	var t := clampf(inverse_lerp(_stations[i],_stations[i+1],distance),0.,1.)
	var s := clampf(inverse_lerp(_columns[j],_columns[j+1],offset),0.,1.)
	var a := _bank_point(i,j)
	var b := _bank_point(i+1,j)
	var c := _bank_point(i+1,j+1)
	var e := _bank_point(i,j+1)
	if t>=s: return a*(1.-t)+b*(t-s)+c*s
	return a*(1.-s)+c*t+e*(s-t)

func walking_point(at: Vector2) -> Vector3:
	var u := clampf(at.x,828.,1120.)-600.
	var x := lerpf(INLAND_WALK_X,SEAWARD_WALK_X,clampf(at.y,0.,1.))
	var distance := x*730./u
	for step in 3:
		var p := ground_point(Vector2(x,-distance))
		distance=(730.*p.x/u-(p.y-3.)*.11834)/.99297
	return ground_point(Vector2(x,-distance))

func _build_station() -> void:
	_rig = _wreck_transform()
	_prism("wet_concrete",HULL,Vector3(0,-2,0),Vector3(0,1.18,0),.96)
	_prism("iron",HULL,Vector3(0,1.12,0),Vector3(0,1.44,0),.98)
	# The broken engine room is trapezoidal, with an exposed service entrance.
	var cabin := [Vector2(-5.25,-2.),Vector2(2.6,-1.93),Vector2(3.95,-.6),Vector2(3.65,1.6),Vector2(-4.3,1.93),Vector2(-5.65,.76)]
	_prism("wet_concrete",cabin,Vector3(0,1.34,0),Vector3(-.67,3.72,-.40),.73)
	_prism("dark_iron",cabin,Vector3(-.67,3.70,-.40),Vector3(-.70,3.94,-.42),.77,.76)
	_box("dark_iron",Vector3(-1.8,3.89,-.37),Vector3(3.3,.68,1.75))
	_box("iron",Vector3(-1.8,4.25,-.37),Vector3(3.46,.12,1.81))
	for i in 5:
		_box("glass",Vector3(-3.9+i*1.02,2.45,1.58),Vector3(.73,.56,.16))
	for x in [-4.85,2.6]:
		_bar("dark_iron",Vector3(x,.75,2.12),Vector3(x-.25,3.42,1.45),.15)
	for i in 5:
		_box("iron",Vector3(-5.22,1.32+i*.41,1.4),Vector3(.48,.07,.21))
	# Mast, cracked service aerials and the gantry's surviving upper chord.
	_tube("dark_iron",Vector3(-2.65,3.95,-.47),Vector3(-3.37,12.42,-.90),.21,.073,7)
	_bar("iron",Vector3(-2.64,7.08,-.54),Vector3(-1.85,7.08,-.54),.075)
	for i in 3:
		_bar("dark_iron",Vector3(-.95+i*.47,3.58,-.93),Vector3(-1.05+i*.54,4.54+sin(i*1.27)*.65,-.85),.08)
	_bar("dark_iron",Vector3(-2.62,7.08,-.62),Vector3(-4.35,3.4,1.0),.045)
	_bar("dark_iron",Vector3(-2.62,6.74,-.65),Vector3(-.65,3.61,-1.79),.048)
	_bar("iron",Vector3(2.4,2.27,-1.27),Vector3(6.36,4.38,-1.08),.16)
	_bar("iron",Vector3(3.42,2.39,-1.2),Vector3(6.36,4.38,-1.08),.1)
	_bar("dark_iron",Vector3(3.6,1.15,.83),Vector3(5.33,3.41,-.94),.16)
	_bar("iron",Vector3(2.34,2.28,-1.24),Vector3(2.35,.96,-1.48),.26)
	_flush("DrownedPumpStation")

func _build_pile() -> void:
	_rig=Transform3D(Basis(Vector3.UP,-.34),Vector3(-106.3,-.23,-211.))
	var shaft := [Vector2(-3.25,-2.4),Vector2(-2.65,-3.11),Vector2(2.2,-3.1),Vector2(3.26,-1.72),Vector2(3.05,2.2),Vector2(1.4,3.03),Vector2(-2.67,2.77),Vector2(-3.34,1.54)]
	_prism("wet_concrete",shaft,Vector3(0,-2.3,0),Vector3(.14,1.05,0),1.04,1.31)
	_prism("concrete",shaft,Vector3(.12,.77,.03),Vector3(2.90,14.38,.84),.86)
	_prism("wet_concrete",shaft,Vector3(2.72,13.33,.81),Vector3(2.90,14.39,.86),.87,.89)
	for side in [-1.,1.]:
		_bar("dark_iron",Vector3(side*2.54+.39,2.15,2.42),Vector3(side*2.1+1.68,12.96,2.85),.1)
	_tube("dark_iron",Vector3(.48,.48,1.21),Vector3(-5.39,.12,3.38),.34,.39,8)
	_box("iron",Vector3(3.0,14.46,.54),Vector3(1.85,.22,1.22))
	_flush("ListingOffshorePile")

func _build_bank() -> void:
	_rig=Transform3D.IDENTITY
	for i in _stations.size()-1:
		for j in _columns.size()-1:
			var a:=_bank_point(i,j)
			var b:=_bank_point(i+1,j)
			var c:=_bank_point(i+1,j+1)
			var d:=_bank_point(i,j+1)
			_tri("shore_ground",a,b,c,Vector3.UP)
			_tri("shore_ground",a,c,d,Vector3.UP)
			_side("rock",Vector3(a.x,-3.,a.z),Vector3(b.x,-3.,b.z),Vector3(c.x,-3.,c.z),Vector3(d.x,-3.,d.z),Vector3.DOWN)
	# The upper quay and submerged low end are closed in section.
	for side in [0,_stations.size()-1]:
		var normal := Vector3.BACK if side==0 else Vector3.FORWARD
		for j in _columns.size()-1:
			var a:=_bank_point(side,j)
			var b:=_bank_point(side,j+1)
			_side("rock",a,b,Vector3(b.x,-3.,b.z),Vector3(a.x,-3.,a.z),normal)
	for side in [0,_columns.size()-1]:
		var normal := Vector3.LEFT if side==0 else Vector3.RIGHT
		for i in _stations.size()-1:
			var a:=_bank_point(i,side)
			var b:=_bank_point(i+1,side)
			_side("rock",a,b,Vector3(b.x,-3.,b.z),Vector3(a.x,-3.,a.z),normal)
	_flush("RevetmentWalkSurface")

func _build_apron_panels() -> void:
	# A few surviving precast covers sit proud of the settlement joints.
	# They stay above the surf on either side of the walked lane.
	var panels := [
		[Vector2(14.5,-26.5),Vector2(3.4,4.7),-.13,.09],
		[Vector2(18.5,-26.9),Vector2(3.76,5.15),-.17,.13],
		[Vector2(15.3,-31.5),Vector2(2.74,3.94),-.24,.18],
		[Vector2(19.35,-32.3),Vector2(3.31,4.2),-.20,.08],
		[Vector2(18.15,-37.05),Vector2(3.52,4.44),-.24,.14],
		[Vector2(16.98,-41.7),Vector2(2.78,3.95),-.17,.16],
		[Vector2(19.25,-45.9),Vector2(3.26,4.48),-.20,.10],
		[Vector2(28.5,-41.5),Vector2(3.7,5.02),-.14,.18],
		[Vector2(28.32,-47.15),Vector2(3.25,5.18),-.22,.11],
	]
	for panel: Array in panels:
		var center: Vector2 = panel[0]
		var half: Vector2 = panel[1] * .5
		var yaw: float = panel[2]
		var corners := PackedVector2Array([
			Vector2(-half.x,-half.y+.35),Vector2(-half.x+.32,-half.y),
			Vector2(half.x-.17,-half.y),Vector2(half.x,-half.y+.22),
			Vector2(half.x,half.y-.35),Vector2(half.x-.47,half.y),
			Vector2(-half.x+.23,half.y),Vector2(-half.x,half.y-.29)
		])
		var height := -INF
		for i in corners.size():
			corners[i] = corners[i].rotated(yaw)
			height = maxf(height, ground_point(center+corners[i]).y)
		var base := Vector3(center.x,height,center.y)
		_prism("apron_panel",corners,base+Vector3.DOWN*.34,base+Vector3.UP*float(panel[3]),.96)
	_flush("SettledQuayPanels")

func _build_strata() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=61703
	# Broad wave-cut shelves have irregular broken edges and an undercut lip.
	# Keep their seaward faces and the higher buttress rubble clear of the path.
	for strand in 2:
		var distance:=13.+strand*1.8
		while distance<318.:
			var s:=rng.randf_range(1.7,3.3)*(1.+distance*.008)
			var offset:=rng.randf_range(-1.8,-.08) if strand==0 else rng.randf_range(-.07,.68)
			var p:=_surface(distance,offset)
			var length:=s*rng.randf_range(1.3,3.3)
			var width:=s*rng.randf_range(.45,.94)
			var h:=rng.randf_range(.23,.64)
			if distance<105.:
				length*=.62
				width*=.32
				h*=.30
			var ring:=PackedVector2Array()
			for k in 7:
				var angle:=TAU*k/7.+rng.randf_range(-.19,.19)
				var r:=rng.randf_range(.73,1.17)
				ring.append(Vector2(cos(angle)*width*r,sin(angle)*length*r))
			# The near cove is loose sand. Start exposed horizontal beds farther
			# along the coast, where they are actually part of the rock shore.
			if distance>=23.:
				_prism("wet_concrete" if strand==0 else "rock",ring,p-Vector3(0,h*.51,0),p+Vector3(.17,h*.5,.18),.97)
			distance+=length*rng.randf_range(1.1,1.82)+(3. if distance<105. else 0.)
	_flush("BrokenStrataAndWavecutLedges")

func ground_point(xz: Vector2) -> Vector3:
	var distance := clampf(-xz.y,DISTANCES[0],DISTANCES[-1])
	return _surface(distance,xz.x-_toe(distance))

func _build_gravel_bars() -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=18534
	# Broken ribbons of bed load mark old tide levels. Individual flat chips
	# have a buried foot, a chipped perimeter and one raised, off-centre ridge.
	for berm in [1.6,5.4,13.6,22.0,32.0]:
		var station:=rng.randf_range(9.,18.)
		while station<106.:
			var offset:float=berm+rng.randf_range(-1.8,1.8)
			var length:=rng.randf_range(2.3,5.2)
			for chip in rng.randi_range(5,15):
				var d:=station+rng.randf_range(-length,length)
				var xz:=Vector2(_toe(d)+offset+rng.randfn(0.,.72),-d)
				var pipe_relative:=xz-Vector2(29.,-82.)
				if pipe_relative.dot(Vector2(-.759962,.649968))<3.4 and absf(pipe_relative.dot(Vector2(.649968,.759962)))<5.7:
					continue
				var p:=ground_point(xz)
				if p.y<.12: continue
				var scale_m:=rng.randf_range(.055,.25)
				var radius:=Vector2(scale_m,scale_m*rng.randf_range(.43,.86))
				var relief:=scale_m*rng.randf_range(.16,.42)
				if xz.x>=SEAWARD_WALK_X-.4 and xz.x<=INLAND_WALK_X+.4 and d>=30. and d<=85.:
					relief=minf(relief,.022)
				var spin:=rng.randf_range(0.,TAU)
				var ridge:=p+Vector3(radius.x*.22,relief,-radius.y*.18)
				var foot:=PackedVector3Array()
				var crown:=PackedVector3Array()
				for k in 5:
					var angle:=TAU*k/5.+rng.randf_range(-.16,.17)
					var v:=(Vector2(cos(angle),sin(angle))*radius*rng.randf_range(.74,1.13)).rotated(spin)
					var y:=ground_point(xz+v).y
					foot.append(Vector3(p.x+v.x,y-.055,p.z+v.y))
					crown.append(Vector3(p.x+v.x*.93,y+relief*rng.randf_range(.09,.42),p.z+v.y*.93))
				var kind:="shingle" if rng.randf()>.63 else "rock"
				for k in 5:
					var n:=(k+1)%5
					_side(kind,foot[k],foot[n],crown[n],crown[k],foot[k]+foot[n]-2.*p)
					_tri(kind,ridge,crown[k],crown[n],Vector3.UP)
					_tri(kind,p-Vector3.UP*.06,foot[k],foot[n],Vector3.DOWN)
			station+=rng.randf_range(5.4,12.7)
	_flush("TideSortedShingle")

func _build_reefs() -> void:
	var outcrops:=Node3D.new()
	outcrops.name="TidalRockOutcrops"
	add_child(outcrops)
	var rng:=RandomNumberGenerator.new()
	rng.seed=74019
	for i in REEFS.size():
		var row:Array=REEFS[i]
		var d:float=row[0]
		var center:=Vector2(_toe(d)+float(row[1]),-d)
		var strike:=deg_to_rad(row[2])
		var span:Vector3=row[3]
		var scale_xz:=Vector2(span.x,span.z)
		# One wide bed and two detached splinters. The sea can run through the joints.
		_scarp(center,scale_xz*Vector2(.41,.31),strike,span.y,false,rng)
		_scarp(center+(scale_xz*Vector2(-.16,.34)).rotated(strike),scale_xz*Vector2(.22,.18),strike+.24,span.y*.49,false,rng)
		_scarp(center+(scale_xz*Vector2(.25,-.27)).rotated(strike),scale_xz*Vector2(.14,.22),strike-.13,span.y*.29,false,rng)
		_flush("Reef_%02d"%i,outcrops)
	# Each corner, underside and ridge sample the actual sloping terrain. Only
	# a shallow, fractured lip projects from it, even at the wettest side.
	for row in [[22.,2.3,34.,1.4],[41.,3.8,-29.,1.8],[63.,2.0,61.,2.4],[123.,11.,-41.,6.3]]:
		var d:float=row[0]
		var center:=Vector2(_toe(d)+float(row[1]),-d)
		var scale_xz:=Vector2(row[3],row[3]*.58)
		_scarp(center,scale_xz,deg_to_rad(row[2]),.32,true,rng)
		_flush("Bank_%03d"%int(d),outcrops)

func _scarp(center:Vector2,radii:Vector2,strike:float,relief:float,on_bank:bool,rng:RandomNumberGenerator) -> void:
	var outline:=[Vector2(-1.,-.29),Vector2(-.71,-.72),Vector2(-.32,-.79),Vector2(-.14,-.94),Vector2(.47,-.73),Vector2(.93,-.48),Vector2(.96,.07),Vector2(.72,.16),Vector2(.69,.53),Vector2(.12,.88),Vector2(-.43,.79),Vector2(-.85,.48)]
	var foot:=PackedVector3Array()
	var lip:=PackedVector3Array()
	var crest:=PackedVector3Array()
	for corner:Vector2 in outline:
		var local:=corner*radii*rng.randf_range(.89,1.07)
		var q:=center+local.rotated(strike)
		var bed:=ground_point(q).y
		var base:=bed-.37 if on_bank else minf(-1.,bed-.22)
		var h:float=relief*(.41+.28*corner.y+.12*corner.x+rng.randf_range(-.17,.15))
		var top:=bed+h if on_bank else h
		foot.append(Vector3(q.x,base,q.y))
		lip.append(Vector3(q.x,top-relief*.25,q.y))
		var outer:=center+(q-center)*rng.randf_range(.91,.98)
		crest.append(Vector3(outer.x,(ground_point(outer).y+h) if on_bank else top,outer.y))
	var middle:=ground_point(center)
	var ridge:=Vector3(center.x,(middle.y if on_bank else 0.)+relief,center.y)
	var floor_center:=Vector3(center.x,middle.y-.44 if on_bank else minf(-1.2,middle.y-.29),center.y)
	for i in outline.size():
		var next:=(i+1)%outline.size()
		var n:=Vector3(foot[i].x+foot[next].x-center.x*2.,0.,foot[i].z+foot[next].z-center.y*2.)
		_side("rock",foot[i],foot[next],lip[next],lip[i],n)
		_side("rock",lip[i],lip[next],crest[next],crest[i],n+Vector3.UP)
		_tri("rock",ridge,crest[i],crest[next],Vector3.UP)
		_tri("rock",floor_center,foot[next],foot[i],Vector3.DOWN)

## The water runs across these crowns and drains over their undercut lips.
## Both the wash and the stone use the same surveyed section for each ledge.
func _build_shore_wash() -> void:
	var film := SurfaceTool.new()
	film.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foam := ShaderMaterial.new()
	foam.resource_local_to_scene = true
	foam.shader = preload("res://shaders/preview/red_sea_shore_wash.gdshader")
	film.set_material(foam)
	for shelf: Vector4 in [Vector4(34, 2.7, .17, -.64), Vector4(52, 3.9, .25, -.69),
			Vector4(66, 4.1, .35, -1.3), Vector4(96, 6, .66, -1.75)]:
		var last := PackedVector3Array()
		for section in 19:
			var u := float(section) / 18.0
			var distance_along := shelf.x + (u * 2.0 - 1.0) * shelf.y
			var swell := pow(maxf(0.0, sin(u * PI)), 0.52)
			var x := _toe(distance_along) + shelf.w - .8 * swell + 0.20 * sin(u * 14.2 + shelf.x)
			var z := -distance_along
			var cap := shelf.z * swell * (0.65 + 0.17 * sin(u*14.4) + 0.11*cos(u*21.0))
			var width := (.60 + shelf.z)*swell + 0.12
			var section_points := PackedVector3Array([Vector3(x+width, cap+.16*swell, z),
				Vector3(x+.28,cap+.09*swell,z), Vector3(x,cap,z),
				Vector3(x+.09,cap-.22*swell-.04,z), Vector3(x+.26,-1.5,z), Vector3(x+width,-1.6,z)])
			if not last.is_empty():
				for j in 6:
					var k := (j+1)%6
					var outward := [Vector3.UP,Vector3.UP,Vector3.LEFT,Vector3.LEFT,Vector3.DOWN,Vector3.RIGHT]
					_side("rock",last[j],last[k],section_points[k],section_points[j],outward[j])
				var run := [0.0,0.31,0.41,0.53,1.0]
				for j in 4:
					for vert: Vector2i in [Vector2i(0,j),Vector2i(1,j),Vector2i(1,j+1),Vector2i(0,j),Vector2i(1,j+1),Vector2i(0,j+1)]:
						var top := last[vert.y] if vert.x == 0 else section_points[vert.y]
						top += Vector3(-0.019,0.023,0)
						film.set_normal(Vector3.UP)
						film.set_uv(Vector2((section-1+vert.x)/18.0,run[vert.y]))
						film.add_vertex(top)
			if section == 0 or section == 18:
				for j in range(1,5):
					_tri("rock",section_points[0],section_points[j],section_points[j+1],Vector3.BACK if section==0 else Vector3.FORWARD)
			last = section_points
	_flush("UndercutBasaltShelves")
	film.index()
	var wash := MeshInstance3D.new()
	wash.name = "BreakingSurf"
	wash.mesh = film.commit()
	wash.material_override = foam
	wash.layers = 1 << 4
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wash.set_meta("tide_decoration",true)
	add_child(wash)

func _prism(kind: String, ring, bottom: Vector3, top: Vector3, top_scale: float, bottom_scale:=1.) -> void:
	for i in ring.size():
		var p: Vector2=ring[i]
		var q: Vector2=ring[(i+1)%ring.size()]
		var u:=Vector3(p.x,0.,p.y)
		var v:=Vector3(q.x,0.,q.y)
		var a:=bottom+bottom_scale*u
		var b:=bottom+bottom_scale*v
		var c:=top+top_scale*v
		var d:=top+top_scale*u
		_side(kind,a,b,c,d,(u+v).normalized())
		_tri(kind,top,c,d,Vector3.UP)
		_tri(kind,bottom,a,b,Vector3.DOWN)

func _box(kind: String,center: Vector3,size: Vector3) -> void:
	var half:=size*.5
	var loop:=[Vector2(-half.x,-half.z),Vector2(half.x,-half.z),Vector2(half.x,half.z),Vector2(-half.x,half.z)]
	_prism(kind,loop,center-Vector3.UP*half.y,center+Vector3.UP*half.y,1.)

func _bar(kind: String,a: Vector3,b: Vector3,width: float) -> void:
	_tube(kind,a,b,width*.66,width*.66,4)

func _tube(kind: String,a: Vector3,b: Vector3,r0: float,r1: float,sides: int) -> void:
	var axis:=(b-a).normalized()
	var v:=axis.cross(Vector3.UP if absf(axis.y)<.88 else Vector3.RIGHT).normalized()
	var w:=axis.cross(v).normalized()
	for i in sides:
		var phi:=TAU*i/sides
		var theta:=TAU*(i+1)/sides
		var u:=cos(phi)*v+sin(phi)*w
		var t:=cos(theta)*v+sin(theta)*w
		_side(kind,a+u*r0,a+t*r0,b+t*r1,b+u*r1,u+t)
		_tri(kind,b,b+t*r1,b+u*r1,axis)
		_tri(kind,a,a+t*r0,a+u*r0,-axis)

func _side(kind: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3,outward: Vector3) -> void:
	_tri(kind,a,b,c,outward)
	_tri(kind,a,c,d,outward)

func _tri(kind: String,a: Vector3,b: Vector3,c: Vector3,outward: Vector3) -> void:
	var n:=(c-a).cross(b-a)
	if n.length_squared()<.00000001: return
	if n.dot(outward)<0.:
		var swap:=b
		b=c
		c=swap
		n=-n
	var st: SurfaceTool=_tools.get(kind)
	if not st:
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if kind == "shore_ground":
			var earth:=ShaderMaterial.new()
			earth.resource_local_to_scene=true
			earth.shader=preload("res://shaders/preview/red_sea_littoral_ground.gdshader")
			earth.set_shader_parameter("aggregate",preload("res://art/story/chapter1/red_sea/coast_sand/coast_sand_01_Diffuse.res"))
			earth.set_shader_parameter("grain_normal",preload("res://art/story/chapter1/red_sea/coast_sand/coast_sand_01_nor_gl.res"))
			earth.set_shader_parameter("gravel_arm",preload("res://art/story/chapter1/red_sea/coast_sand/coast_sand_01_arm.res"))
			earth.set_shader_parameter("use_apron_scan", true)
			earth.set_shader_parameter("apron_color", PRECAST_COLOR)
			earth.set_shader_parameter("apron_normal", PRECAST_NORMAL)
			earth.set_shader_parameter("apron_roughness", PRECAST_ROUGHNESS)
			earth.set_shader_parameter("swash_density",preload("res://art/story/chapter1/red_sea/swash_density.res"))
			st.set_material(earth)
		elif kind == "apron_panel":
			var panel := ShaderMaterial.new()
			panel.resource_name = "Salt-stained precast apron cover"
			panel.shader = load("res://shaders/preview/red_sea_apron_slab.gdshader")
			panel.set_shader_parameter("precast_color", PRECAST_COLOR)
			panel.set_shader_parameter("precast_normal", PRECAST_NORMAL)
			panel.set_shader_parameter("precast_roughness", PRECAST_ROUGHNESS)
			st.set_material(panel)
		elif kind=="shingle":
			var slate:=FINISH.get_mat("rock").duplicate() as ShaderMaterial
			slate.set_shader_parameter("tint",Color("#a6a79c"))
			slate.set_shader_parameter("meters_per_tile",1.2)
			st.set_material(slate)
		else:
			st.set_material(FINISH.get_mat(kind))
		_tools[kind]=st
	n=(_rig.basis*n).normalized()
	for v: Vector3 in [a,b,c]:
		var pos:=_rig*v
		var tex:=Vector2(pos.x,pos.z) if absf(n.y)>.65 else Vector2(pos.z,pos.y) if absf(n.x)>absf(n.z) else Vector2(pos.x,pos.y)
		if kind=="shore_ground":
			tex=Vector2(pos.x-_toe(-pos.z),pos.z)
		st.set_normal(n)
		st.set_uv(tex)
		st.add_vertex(pos)

func _flush(group_name: String,parent: Node3D=null) -> void:
	var shape:=ArrayMesh.new()
	for key in _tools:
		var st: SurfaceTool=_tools[key]
		if key == "apron_panel":
			st.generate_tangents()
		st.index()
		st.commit(shape)
	var instance:=MeshInstance3D.new()
	instance.name=group_name
	instance.mesh=shape
	if parent: parent.add_child(instance)
	else: add_child(instance)
	_tools.clear()
	_rig=Transform3D.IDENTITY
