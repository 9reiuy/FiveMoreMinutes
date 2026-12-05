extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const MOUNTS := preload("res://scripts/levels/chapter_01/air_chase/chase_overhead_equipment.gd")
const FOUNDATIONS := preload("res://scripts/levels/chapter_01/air_chase/chase_market_foundation.gd")

# Two ports extend the high-level facility into the market wells below.
const SHAFT_STATIONS := {1:Vector2(58.4,-32.35),8:Vector2(58.1,-32.12)}

static func wind_station(g: SET) -> void:
	var shells := SET.BUILDER.MeshBuilder.new()
	var cabin := PackedVector2Array([Vector2(-2.69,-1.98),Vector2(-2.77,1.61),Vector2(-1.94,3.18),
		Vector2(1.51,3.19),Vector2(2.59,2.23),Vector2(2.79,-1.66),Vector2(1.42,-2.82),
		Vector2(-1.61,-2.82)])
	MOUNTS._housing(shells,g.surfaces.chase_steel,cabin,1.46)
	var pod := PackedVector2Array([Vector2(-1.99,-1.16),Vector2(-2.53,.05),Vector2(-1.93,1.68),
		Vector2(-.52,2.03),Vector2(1.84,1.35),Vector2(2.45,.28),Vector2(1.61,-1.62),Vector2(-.94,-1.74)])
	for side: float in [-1.0,1.0]:
		var dock := Vector3(side*4.81,side*.74,.07 if side<0.0 else -.27)
		MOUNTS._housing(shells,g.surfaces.signal_steel,pod,1.23,dock)
		g.box("tower_bronze",dock+Vector3(0,-.97,1.257),Vector3(3.06,.47,.16))
		g.box("plant_sill",dock+Vector3(0,.48,1.27),Vector3(3.34,1.63,.19))
		for louvre in 4:
			var row := dock+Vector3(.12*side,1.03-float(louvre)*.346,1.41)
			g.box("chase_steel",row,Vector3(2.93,.18,.22))
			if louvre in [0,2]:
				g.box("ad_aqua",row+Vector3(-.24*side,-.113,.079),Vector3(2.05,.117,.084))
		var edge := dock+Vector3(side*1.87,-.51,1.12)
		g.box("chase_steel",edge,Vector3(.39,1.29,.71))
		g.box("service_lens",edge+Vector3(0,-.04,.37),Vector3(.22,.79,.063))
		beam(g,Vector3(side*2.20,2.50,-.92),dock+Vector3(-side*.12,1.16,-.76),.51,.72,"plant_sill")
		beam(g,Vector3(side*2.24,-1.38,-.59),dock+Vector3(-side*.72,-.94,-.79),.48,.52,"tower_bronze")
		g.box("plant_oxide",Vector3(side*4.61,3.18,-.50),Vector3(1.72,.71,1.55))
		beam(g,dock+Vector3(0,1.16,-.6),Vector3(side*4.61,3.18,-.47),.44,.56,"chase_steel")
	MOUNTS._mount_mesh(g,Transform3D.IDENTITY,shells,&"WindStationCasing")
	beam(g,Vector3(-5.72,2.94,-.62),Vector3(5.54,2.94,-.62),.88,.79,"signal_steel")
	g.box("plant_sill",Vector3(.04,1.28,1.466),Vector3(3.62,1.74,.19))
	g.box("black",Vector3(.04,1.27,1.566),Vector3(3.27,1.42,.105))
	for channel in 7:
		var x := -1.21+float(channel)*.402
		var extent := [.45,.68,.97,1.08,.86,.58,.37][channel] as float
		g.box("ad_aqua",Vector3(x,.78+extent*.5,1.635),Vector3(.176,extent,.064))
	g.box("plant_oxide",Vector3(0,-2.72,.68),Vector3(3.35,.81,1.39))

static func tide_station(g: SET) -> void:
	# A double frame and its outboard receivers leave a clear opening toward the next district.
	var opening := PackedVector3Array([Vector3(-5.51,-2.64,0),Vector3(-3.6,-3.38,0),
		Vector3(4.22,-3.31,0),Vector3(6.65,-1.72,0),Vector3(6.97,1.10,0),
		Vector3(4.17,3.58,0),Vector3(-4.65,3.58,0),Vector3(-7.0,1.60,0)])
	for i in opening.size():
		var a := opening[i]
		var b := opening[(i+1)%opening.size()]
		beam(g,a,b,1.24,1.10,"signal_steel")
		var rear_a := a*Vector3(.87,.81,1)+Vector3.FORWARD*1.79+Vector3.UP*.17
		var rear_b := b*Vector3(.87,.81,1)+Vector3.FORWARD*1.79+Vector3.UP*.17
		beam(g,rear_a,rear_b,.47,.59,"chase_steel")
		beam(g,a,rear_a,.44,.54,"plant_sill")
		var lens := Vector3.BACK*.631
		beam(g,a.lerp(b,.092)+lens,b.lerp(a,.125)+lens,.116,.324,
			"service_lens" if i in [1,5] else "ad_aqua")
		g.box("tower_slate",a,Vector3(.94,.86,1.32))
	for side: float in [-1.0,1.0]:
		var x := side*6.0
		beam(g,Vector3(x,-1.15,-1.07),Vector3(side*4.56,3.62,-.50),.69,.72,"chase_steel")
		g.box("chase_steel",Vector3(x,.07,1.08),Vector3(1.83,2.42,1.0))
		g.box("plant_sill",Vector3(x,.12,1.591),Vector3(1.49,1.88,.18))
		g.box("ad_aqua",Vector3(x,.12,1.704),Vector3(.76,1.25,.10))
		g.box("tower_bronze",Vector3(side*4.56,3.62,-.50),Vector3(1.33,.82,1.09))
	beam(g,Vector3(-5.42,-1.36,-.76),Vector3(5.28,-1.06,-.71),.41,.42,"plant_sill")
	for grade in 9:
		var x := -3.82+float(grade)*.93
		g.box("waymark",Vector3(x,-1.21+x*.027,-.492),Vector3(.31,.22,.085))
	g.box("plant_oxide",Vector3(.1,-3.42,.42),Vector3(3.31,.70,1.18))

static func build_shaft_station(g: SET, sector: int) -> void:
	var plan: Vector2 = SHAFT_STATIONS[sector]
	var address := sector*ROUTE.SECTOR_LENGTH+plan.x
	var top := plan.y
	var left := FOUNDATIONS.wall_frame(address,top,-1.0)
	var right := FOUNDATIONS.wall_frame(address+1.83,top,1.0)
	var span := right.origin-left.origin
	var width := span.length()
	var across := span.normalized()
	var rack := Node3D.new()
	rack.name = "ShaftSignalStation"
	rack.transform = Transform3D(Basis(across,Vector3.UP,across.cross(Vector3.UP)),(left.origin+right.origin)*.50)
	g.root.add_child(rack)
	var parts := SET.new(rack,g.surfaces)
	# Two chords and diagonal braces seat into both retaining walls below the market floor.
	var x := width*.5
	var lower_y := -7.9 if sector==1 else -10.2
	for depth: float in [-1.14,1.14]:
		beam(parts,Vector3(-x-.45,0,depth),Vector3(x+.45,0,depth),.73,.77,"chase_steel")
		beam(parts,Vector3(-x-.39,-2.02,depth),Vector3(x+.39,-2.02,depth),.48,.54,"signal_steel")
		for side: float in [-1.0,1.0]:
			beam(parts,Vector3(side*(x+.25),-2.05,depth),Vector3(side*x*.31,-.18,depth),.35,.42,"tower_bronze")
	for side: float in [-1.0,1.0]:
		var seat := Vector3(side*x*.82,-2.10,0)
		var toward := rack.transform*Vector3(side*x,lower_y,0)
		var wall := FOUNDATIONS.wall_frame(-toward.z,top+lower_y,side)
		var footing := rack.transform.affine_inverse()*(wall*Vector3(0,0,-.40))
		beam(parts,footing,seat,.64,.86,"signal_steel")
		parts.box("tower_slate",seat+Vector3(0,-.52,0),Vector3(1.38,1.31,2.91))
		parts.box("waymark",seat+Vector3(-side*.71,-.47,.12),Vector3(.088,.52,1.57))
		parts.box("tower_bronze",Vector3(side*x,0,0),Vector3(1.38,1.08,2.93))
	var fixture := Vector3(.18,-2.10,1.14)
	parts.box("plant_sill",fixture,Vector3(2.80,.40,.91))
	parts.box("waymark",fixture+Vector3.DOWN*.212,Vector3(2.25,.074,.65))
	var target := Vector3(-1.52,-25.5,-9.70)
	var wash := LIGHTING._wash(rack,"ShaftStationLight",fixture+Vector3.DOWN*.28,target,
		Color("90c4ee"),49.5,40.4,36.0,2.11)
	wash.distance_fade_enabled = true
	wash.distance_fade_begin = 147.0
	wash.distance_fade_length = 51.0
	var air := LIGHTING._fog(rack,"LowerServiceLightScatter",fixture.lerp(target,.45),
		Vector3(11.5,19.4,23.0),.024,Color("c0cbd8"),Color.BLACK,Vector3(.58,.53,.53),.034)
	(air.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",ROUTE.LOOP_LENGTH)
	parts.flush()

static func beam(g: SET, from: Vector3, to: Vector3, width: float, height: float, material: String) -> void:
	var span := to-from
	var axis := span.normalized()
	var up := Vector3.BACK if absf(axis.y)>.92 else Vector3.UP
	g.piece(g.box_mesh,material,(from+to)*.5,Vector3(width,height,span.length()+.10),
		Basis.looking_at(axis,up,true))
