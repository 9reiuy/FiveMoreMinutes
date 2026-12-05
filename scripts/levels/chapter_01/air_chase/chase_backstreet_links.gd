extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")

enum { WALK, CONCOURSE, PLANT }

const WIDTHS := [2.83,3.85,3.17]
# Use the long side streets for the inhabited crossings. The taller spans are further back.
const SIDE_STREETS := {0:CONCOURSE,3:PLANT,5:WALK,7:CONCOURSE,9:WALK,11:PLANT,13:CONCOURSE}
const REAR_LINKS := {
	0:Vector2i(1,PLANT),2:Vector2i(-1,WALK),3:Vector2i(-1,CONCOURSE),4:Vector2i(1,WALK),
	5:Vector2i(1,PLANT),7:Vector2i(1,WALK),8:Vector2i(-1,PLANT),9:Vector2i(-1,CONCOURSE),
	11:Vector2i(-1,WALK),12:Vector2i(1,CONCOURSE),13:Vector2i(1,PLANT),
}

static func build(g: SET, start: Vector3, end: Vector3, use: int, sector: int, rear: bool) -> void:
	var span := end-start
	var length := span.length()
	var frame := Transform3D(Basis.looking_at(span.normalized(),Vector3.UP,true),(start+end)*.5)
	var half := length*.5
	var width := WIDTHS[use] as float
	var warm := use==CONCOURSE or (use==WALK and sector%2==1)
	var lens := "service_lens" if warm else "waymark"
	var depth := 1.33 if use==CONCOURSE else 1.83
	_part(g,frame,"signal_steel",Vector3(0,-.275,0),Vector3(width,.56,length+.23))
	_part(g,frame,"gallery_tread",Vector3(0,.02,0),Vector3(width-.17,.056,length+.04))
	var bays := maxi(3,ceili(length/(3.9 if use==PLANT else 3.1)))
	for side: float in [-1.0,1.0]:
		var x := side*(width*.50-.095)
		if use==WALK or (use==PLANT and side>0.0):
			g.rail(frame*Vector3(x,.04,-half+.5),frame*Vector3(x,.04,half-.5),bays)
		_part(g,frame,"tower_bronze",Vector3(x,-.55,0),Vector3(.26,.37,length+.28))
		_part(g,frame,"chase_steel",Vector3(x,-depth,0),Vector3(.24,.28,length-.36))
		for slot in bays:
			var a := lerpf(-half+.17,half-.17,float(slot)/bays)
			var b := lerpf(-half+.17,half-.17,float(slot+1)/bays)
			var top := Vector3(x,-.54,a if slot%2==0 else b)
			var bottom := Vector3(x,-depth,b if slot%2==0 else a)
			g.rod("chase_steel",frame*top,frame*bottom,.223)
			if slot%3!=1:
				_part(g,frame,lens,Vector3(x+side*.156,-.48,(a+b)*.5),Vector3(.071,.105,(b-a)*.62))
		for tip: float in [-1.0,1.0]:
			var flange := Vector3(x,-depth+.05,tip*(half-.11))
			var wall := Vector3(x,-depth-1.35,tip*(half+.32))
			g.rod("chase_steel",frame*wall,frame*(flange-Vector3.BACK*tip*1.19),.295)
			_part(g,frame,"plant_sill",wall,Vector3(.65,1.14,.77))
	for tip: float in [-1.0,1.0]:
		_portal(g,frame,half,tip,width,use,lens)
	match use:
		CONCOURSE:
			_concourse(g,frame,half,width,bays)
		PLANT:
			_plant_run(g,frame,half,width)
		WALK:
			_run_pipe(g,frame,half,Vector3(-width*.39,-1.20,0),.47,"plant_oxide")
	_spill(g,frame,half,width,lens,warm,rear)

static func _portal(g: SET, frame: Transform3D, half: float, tip: float, width: float,
		use: int, lens: String) -> void:
	var height := 3.17 if use==CONCOURSE else 2.91
	var mouth := tip*(half-.28)
	_part(g,frame,"plant_sill",Vector3(0,1.38,mouth),Vector3(width-.10,2.87,.28))
	_part(g,frame,"signal_steel",Vector3(0,1.23,mouth-tip*.205),Vector3(width-.69,2.44,.23))
	for side: float in [-1.0,1.0]:
		_part(g,frame,"chase_steel",Vector3(side*(width*.50-.19),height*.50,mouth),
			Vector3(.42,height+.21,.68))
	_part(g,frame,"tower_bronze",Vector3(0,height,mouth),Vector3(width+.19,.33,.78))
	_part(g,frame,lens,Vector3(0,height-.23,mouth-tip*.36),Vector3(width*.63,.079,.19))

static func _concourse(g: SET, frame: Transform3D, half: float, width: float, bays: int) -> void:
	var length := half*2.0
	_part(g,frame,"roof_zinc",Vector3(0,3.09,0),Vector3(width+.27,.25,length))
	for side: float in [-1.0,1.0]:
		var x := side*width*.50
		_part(g,frame,"tower_bronze",Vector3(x,2.87,0),Vector3(.245,.27,length))
		_part(g,frame,"tin_gray",Vector3(x,.47,0),Vector3(.161,.86,length))
		var pane_basis := frame.basis*Basis(Vector3.UP,side*PI*.50)
		for bay in bays:
			var z := lerpf(-half,half,(float(bay)+.50)/bays)
			var step := length/bays
			var faded := posmod(bay+int(side),4)==2
			var surface := "upper_glass_ice" if faded else "passage_glass_amber"
			g.piece(g.pane_mesh,surface,frame*Vector3(x+side*.099,1.84,z),
				Vector3(step-.27,1.67,1.0),pane_basis)
			_part(g,frame,"chase_steel",Vector3(x+side*.046,1.85,z-step*.5+.058),
				Vector3(.23,2.03,.20))

static func _plant_run(g: SET, frame: Transform3D, half: float, width: float) -> void:
	_run_pipe(g,frame,half,Vector3(-width*.38,1.17,0),1.49,"signal_steel")
	_run_pipe(g,frame,half,Vector3(-width*.48,-.68,0),.78,"plant_oxide")
	for scale: float in [-.63,-.24,.36,.71]:
		var z := half*scale
		_part(g,frame,"plant_sill",Vector3(-width*.31,.38,z),Vector3(1.64,.33,.52))
		g.rod("tower_bronze",frame*Vector3(-width*.38,1.17,z-.17),
			frame*Vector3(-width*.38,1.17,z+.17),1.59)
		var at := Vector3(-width*.39,1.17,z)
		g.rod("plant_sill",frame*at,frame*(at+Vector3.UP*(.74 if scale>0.0 else .32)),.61)
		if scale in [-.24,.71]:
			_part(g,frame,"tower_bronze",at+Vector3.UP*.81,Vector3(.74,.20,.49))
			_part(g,frame,"service_lens",at+Vector3.UP*.931,Vector3(.38,.061,.22))

static func _run_pipe(g: SET, frame: Transform3D, half: float, at: Vector3,
		diameter: float, finish: String) -> void:
	# Sweep both elbows into the terminal shoulders. The collar joins stay visible outside the wall.
	var start := -half+.75
	var end := half-.75
	var lift := Vector3.UP*(diameter*.88+.63)
	var network := PIPES.for_section(g.root) as PIPES
	network.add_pipe(PackedVector3Array([
		at+Vector3.BACK*(-half-.16)+lift,
		at+Vector3.BACK*start+lift,at+Vector3.BACK*start,
		at+Vector3.BACK*end,at+Vector3.BACK*end+lift,
		at+Vector3.BACK*(half+.16)+lift,
	]),frame,g.surfaces[finish],diameter)
	for ratio: float in [-.68,-.21,.25,.67]:
		var pin := at+Vector3.BACK*(half*ratio)
		g.rod("plant_sill",frame*(pin-Vector3.BACK*.115),frame*(pin+Vector3.BACK*.115),diameter+.18)

static func _spill(g: SET, frame: Transform3D, half: float, width: float, lens: String,
		warm: bool, rear: bool) -> void:
	var source := Vector3(-width*.26,-.65,-half*.53)
	_part(g,frame,"plant_sill",source,Vector3(.72,.27,1.13))
	_part(g,frame,lens,source-Vector3.UP*.151,Vector3(.54,.081,.89))
	var tint := Color("efbd8c") if warm else Color("a2cede")
	var light := LIGHTING._wash(g.root,"BackstreetSpanLight",frame*(source-Vector3.UP*.27),
		frame*Vector3(width*.78,-5.1,half*.32),tint,22.8 if rear else 26.5,19.0,55.0,1.34)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 155.0
	light.distance_fade_length = 53.0

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
