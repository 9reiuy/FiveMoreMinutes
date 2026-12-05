extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const BOUNCE := preload("res://scripts/levels/chapter_01/air_chase/chase_street_bounce.gd")

enum { DINING, AIR_PLANT, SORTING, TRANSIT }

# Each bank specifies its parcel, address, floor level and width, followed by the two bearing insets.
const SITES := {
	4:[Vector4(0,19.4,21.08,12.82),Vector4(0,21.1,19.32,8.70),Vector2(2.38,2.38),DINING],
	6:[Vector4(1,47.3,18.48,10.22),Vector4(1,59.0,18.48,7.36),Vector2(2.317,2.314),AIR_PLANT],
	10:[Vector4(0,27.05,22.85,10.04),Vector4(1,62.6,24.48,7.52),Vector2(2.38,2.38),SORTING],
	13:[Vector4(1,63.5,17.26,11.33),Vector4(1,62.9,28.75,8.30),Vector2(3.04,2.38),TRANSIT],
}
const WINDOW := ["passage_glass_amber","upper_glass_ice","passage_glass_ice","arcade_glass_amber"]
const LENS := ["fascia_tungsten","waymark","fascia_teal","fascia_ivory"]
const TINT := [Color("f2c09b"),Color("9dc7de"),Color("afc2df"),Color("ead9b6")]
const DEPTH := [4.48,3.94,5.12,4.25]
const CROWN := [3.66,4.92,5.31,4.19]
const TITLES := ["街区空中食廊","航道换热层","高层分拨厅","城际换乘廊"]

static func build(g: SET, west: Array[TOWERS.Parcel], east: Array[TOWERS.Parcel], sector: int) -> void:
	if not SITES.has(sector):
		return
	var plan: Array = SITES[sector]
	var use: int = plan[3]
	var insets: Vector2 = plan[2]
	var depth := float(DEPTH[use])
	for bank in 2:
		var site: Vector4 = plan[bank]
		var first := bank==0
		var lot := west[int(site.x)] if first else east[int(site.x)]
		var width := site.w
		var address := sector*ROUTE.SECTOR_LENGTH+site.y
		var center := lot.upper_bearing(address,site.z+float(CROWN[use])*.61,depth*.50+.32,insets[bank])
		center.y = site.z
		var toward := Vector3.LEFT*lot.bank
		var frame := Transform3D(Basis(toward,Vector3.UP,toward.cross(Vector3.UP)),center)
		var gallery := Node3D.new()
		gallery.name = ("DepthGalleryWest" if first else "DepthGalleryEast")+str(sector)
		gallery.transform = frame
		g.root.add_child(gallery)
		var parts := SET.new(gallery,g.surfaces)
		_deck(parts,width,depth,use)
		var height := float(CROWN[use])-(.72 if not first else 0.0)
		if use==AIR_PLANT:
			_plant(parts,width,depth,height)
		else:
			_room(parts,width,depth,height,use,first)
		_light(parts,width,depth,use,first)
		parts.flush()

static func _deck(g: SET,width: float,depth: float,use: int) -> void:
	var center := width*.49
	g.box("signal_steel",Vector3(center,-.306,0),Vector3(width+.22,.61,depth))
	g.box("gallery_tread",Vector3(center,.012,0),Vector3(width,.092,depth-.099))
	for side: float in [-1.0,1.0]:
		var z := side*(depth*.50-.27)
		var a := Vector3(-.29,-2.36,z*.81)
		var b := Vector3(width*.815,-.39,z)
		g.box("chase_steel",Vector3(center,-.47,z),Vector3(width+.49,.60,.37))
		g.rod("tower_bronze",a,b,.38)
		g.rod("chase_steel",Vector3(width*.44,-1.30,z),Vector3(width*.44,-.40,z),.178)
		g.box("plant_sill",a,Vector3(.89,.88,.63))
		g.box("tower_bronze",b,Vector3(.55,.31,.72))
		var floor := z+side*.21
		for part: float in [.36,.69,.90]:
			g.box(LENS[use],Vector3(width*part,-.385,floor),Vector3(width*.139,.11,.095))
	g.box("chase_steel",Vector3(width-.03,-.25,0),Vector3(.42,.58,depth+.11))
	g.rail(Vector3(width-.13,.062,-depth*.462),Vector3(width-.13,.062,depth*.462),3)

static func _room(g: SET,width: float,depth: float,height: float,use: int,primary: bool) -> void:
	var occupancy := width*(.67 if use==TRANSIT else (.73 if use==SORTING else .78))
	var eave := depth*.423
	var wall_y := height*.50
	var material: String = ["tower_sandstone","tower_slate","tower_bronze","plant_enamel"][use]
	g.box("old_sootwall",Vector3(occupancy*.48,wall_y,-eave),Vector3(occupancy,height,.25))
	var skin: String = "roof_roll" if use==SORTING else "roof_zinc"
	g.box(skin,Vector3(occupancy*.50,height+.091,-.10),Vector3(occupancy+.37,.27,depth*.922))
	g.box("chase_steel",Vector3(occupancy*.51,height-.22,eave+.048),Vector3(occupancy+.21,.41,.31))
	var bays := clampi(roundi(occupancy/1.54),3,6)
	var beam := occupancy/float(bays)
	for i in bays:
		var x := (float(i)+.5)*beam
		var mullion := maxf(.21,beam*.13)
		g.box(material,Vector3(x-beam*.50+mullion*.50,wall_y,eave),Vector3(mullion,height,.32))
		var sill := .83 if use==DINING else 1.11
		var crown := height-.56 if (i+use)%3!=1 else height-.88
		_window(g,Transform3D(Basis.IDENTITY,Vector3(x+mullion*.35,0,eave+.181)),
			beam-mullion-.09,Vector2(sill,crown),WINDOW[use])
		g.box(material,Vector3(x,.416,eave+.016),Vector3(beam-.035,.86,.24))
		if use==SORTING and i%2==0:
			g.box("plant_sill",Vector3(x,crown+.133,eave+.199),Vector3(beam-.15,.18,.16))
	var corner := Transform3D(Basis(Vector3.UP,PI*.50),Vector3(occupancy+.018,0,0))
	_window(g,corner,depth*.727,Vector2(.85,height-.59),WINDOW[use])
	g.box(material,Vector3(occupancy+.024,.419,0),Vector3(.26,.845,depth*.824))
	if primary:
		var cap := Vector3(occupancy*.49,height+.38,eave+.17)
		g.box("signal_steel",cap,Vector3(occupancy*.77,.55,.262))
		g.box(LENS[use],cap+Vector3(0,.146,.144),Vector3(occupancy*.61,.068,.059))
		g.lettering(TITLES[use],cap+Vector3(0,-.106,.144),.29,TINT[use]*1.16,0.0,true)

static func _plant(g: SET,width: float,depth: float,height: float) -> void:
	var casing := width*.71
	g.box("signal_steel",Vector3(casing*.51,height*.30,-.16),Vector3(casing,height*.60,depth*.82))
	for i in 2:
		var x := casing*(.28+.49*float(i))
		var top := height*(1.00-.11*float(i))
		g.rod("plant_oxide",Vector3(x,1.24,-.80),Vector3(x,top,-.80),depth*.48)
		g.rod("chase_steel",Vector3(x,top-.16,-.80),Vector3(x,top+.22,-.80),depth*.55)
		var duct := Vector3(x,2.04,depth*.432)
		g.box("plant_sill",duct,Vector3(casing*.31,1.69,.43))
		g.box("black",duct+Vector3(0,0,.236),Vector3(casing*.27,1.48,.08))
		for bar in 4:
			g.box("tower_bronze",duct+Vector3(0,(float(bar)-1.5)*.287,.307),Vector3(casing*.278,.088,.096))
		g.box("waymark",duct+Vector3(0,-.653,.372),Vector3(casing*.233,.066,.071))
	for side: float in [-1.0,1.0]:
		var z := side*depth*.36
		g.rod("tower_bronze",Vector3(-.15,2.68,z),Vector3(casing*.77,2.68,z),.45)
		g.rod("plant_sill",Vector3(casing*.38,2.68,z),Vector3(casing*.45,2.68,z),.59)

static func _light(g: SET,width: float,depth: float,use: int,primary: bool) -> void:
	var fixture := Vector3(width*.734,-.62,depth*.40)
	g.box("chase_steel",fixture,Vector3(.89,.32,.61))
	g.box(LENS[use],fixture+Vector3(0,-.177,.04),Vector3(.71,.078,.52))
	var target := Vector3(width*.52,-6.7,14.32)
	var light := LIGHTING._wash(g.root,"DepthGallerySpill",fixture-Vector3.UP*.239,target,TINT[use],
		22.6 if primary else 13.2,26.4,44.0,.93 if primary else .48)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 251.0
	light.distance_fade_length = 51.0
	BOUNCE.mark(light,target,Vector2(8.1,5.3),.32 if primary else .19)

static func _window(g: SET,frame: Transform3D,width: float,height: Vector2,finish: String) -> void:
	var center := Vector3(0,(height.x+height.y)*.50,0)
	var rise := height.y-height.x
	g.piece(g.pane_mesh,finish,frame*center,Vector3(width,rise,1),frame.basis)
	for y: float in [height.x-.07,height.y+.07]:
		g.piece(g.box_mesh,"plant_sill",frame*Vector3(0,y,.022),Vector3(width+.072,.11,.15),frame.basis)
