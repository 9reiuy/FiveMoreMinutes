extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const PIPES := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")

enum { COMMERCIAL, MECHANICAL, RESIDENTIAL }

const OPEN_LEVELS := [
	[Vector2(.084,.355),Vector2(.507,.747)],
	[Vector2(.095,.549),Vector2(.681,.868)],
	[Vector2(.071,.242),Vector2(.347,.518),Vector2(.636,.812)],
]
const REVEAL := [3.65,4.32,2.28]
const LIGHT_TINT := [Color("f5bb83"),Color("92b8ce"),Color("e6cda7")]

static func build(g: SET, front: Transform3D, footprint: Vector2, levels: Vector2,
		finish: String, use: int, seed: int) -> void:
	var rise := levels.y-levels.x
	var half := footprint.x*.50-.075
	var back := -footprint.y+.115
	var reveal := minf(REVEAL[use],-back*.63)
	var near := signf(front.basis.x.z)
	var halls: Array = OPEN_LEVELS[use]
	var occupied_top := minf(levels.y,levels.x+[22.4,19.8,18.6][use])
	var cursor := levels.x-.06
	var whole := Vector2(-half,half)
	# The rear wall and floor plates are continuous. Openings occupy the
	# original frontage, with no new mass projecting into the flight lane.
	_solid(g,front,finish,whole,Vector2(cursor,levels.y),Vector2(back,-reveal+.043))
	for index in halls.size():
		var fraction: Vector2 = halls[index]
		var story := Vector2(lerpf(levels.x,occupied_top,fraction.x),lerpf(levels.x,occupied_top,fraction.y))
		var wrap := index==0 and use!=RESIDENTIAL
		var width := (footprint.x-.31)*(.78 if wrap else (.68 if index%2==0 else .60))
		var offset := near*(half-width*.50-(.0 if wrap else footprint.x*.13))
		var mouth := Vector2(offset-width*.50,offset+width*.50)
		_solid(g,front,finish,whole,Vector2(cursor,story.x+.016),Vector2(-reveal,-.02))
		_solid(g,front,finish,Vector2(whole.x,mouth.x),story,Vector2(-reveal,-.02))
		_solid(g,front,finish,Vector2(mouth.y,whole.y),story,Vector2(-reveal,-.02))
		var bay := front.translated_local(Vector3(offset,story.x,0))
		var clear_height := story.y-story.x
		_threshold(g,bay,width,clear_height,reveal,wrap,near,use)
		match use:
			COMMERCIAL:
				_commercial(g,bay,Vector3(width,clear_height,reveal),index,near)
			MECHANICAL:
				_mechanical(g,bay,Vector3(width,clear_height,reveal),index,near)
			RESIDENTIAL:
				_residential(g,bay,Vector3(width,clear_height,reveal),index,seed)
		if index==0 or (use==COMMERCIAL and rise>20.0):
			_light(g,bay,Vector3(width,clear_height,reveal),use,index,near)
		cursor = story.y-.016
	_solid(g,front,finish,whole,Vector2(cursor,levels.y),Vector2(-reveal,-.02))
	SKYLINE.build(g,front,footprint.x-.31,Vector2(occupied_top+.59,levels.y-.92),
		[SKYLINE.RIBBON,SKYLINE.MECHANICAL,SKYLINE.APARTMENTS][use],seed)
	var end := front.translated_local(Vector3(near*half,0,-reveal))
	end.basis = Basis(Vector3.UP,PI*.5*near)*front.basis
	_return_face(g,end,footprint.y-reveal-.35,levels,use,near)

static func _threshold(g: SET, bay: Transform3D, width: float, height: float, depth: float,
		wrap: bool, near: float, use: int) -> void:
	_part(g,bay,"gallery_tread",Vector3(0,.036,-depth*.51),Vector3(width-.09,.076,depth*.98))
	_part(g,bay,"chase_steel",Vector3(0,.15,-.161),Vector3(width-.07,.31,.28))
	_part(g,bay,"tower_bronze",Vector3(0,height-.155,-.28),Vector3(width-.07,.32,.54))
	for side: float in [-1.0,1.0]:
		if wrap and side==near:
			continue
		_part(g,bay,"tower_bronze",Vector3(side*(width*.50-.127),height*.50,-.19),
			Vector3(.253,height,.352))
		if use==MECHANICAL:
			g.rod("signal_steel",bay*Vector3(side*width*.41,height*.53,-depth*.85),
				bay*Vector3(side*width*.41,height-.32,-.32),.26)
	g.rail(bay*Vector3(-width*.50+.124,.10,-.206),bay*Vector3(width*.50-.124,.10,-.206),maxi(1,ceili(width/2.11)))
	if wrap:
		var rim := near*(width*.50-.174)
		g.rail(bay*Vector3(rim,.10,-.206),bay*Vector3(rim,.10,-depth+.26),maxi(1,ceili(depth/2.11)))

static func _commercial(g: SET, bay: Transform3D, size: Vector3, index: int, near: float) -> void:
	var window_height := minf(size.y*.70,4.72)
	var middle := Vector3(-near*size.x*.04,window_height*.5+.38,-size.z+.36)
	_glass(g,bay,middle,Vector2(size.x*.94,window_height),"arcade_glass_amber",maxi(2,roundi(size.x/1.27)))
	var beam := Vector3(middle.x,window_height+.50,-size.z+.80)
	_part(g,bay,"signal_steel",beam,Vector3(size.x*.96,.41,.91))
	_part(g,bay,"service_lens",beam+Vector3(0,-.12,.47),Vector3(size.x*.56,.109,.06))
	# A staggered lintel and two storefront bays catch the facing street's light.
	var hood := Vector3(-near*size.x*.17,minf(size.y-.45,window_height+.68),-size.z*.50)
	_part(g,bay,"tin_red_roof" if index==0 else "roof_zinc",hood,
		Vector3(size.x*.56,.19,minf(1.64,size.z*.48)),Basis(Vector3.RIGHT,.12))
	_part(g,bay,"plant_sill",Vector3(near*size.x*.29,.51,-size.z*.57),Vector3(size.x*.29,.92,.63))
	if size.y>6.4:
		var clerestory := Vector3(0,size.y-.96,-size.z+.35)
		_glass(g,bay,clerestory,Vector2(size.x*.80,1.17),"passage_glass_ice",maxi(2,roundi(size.x/1.31)))

static func _mechanical(g: SET, bay: Transform3D, size: Vector3, index: int, near: float) -> void:
	var duct_height := minf(size.y*.77,5.9)
	var plenum := Vector3(-near*size.x*.11,duct_height*.5+.31,-size.z*.76)
	_part(g,bay,"plant_oxide",plenum,Vector3(size.x*.74,duct_height+.24,.52))
	_part(g,bay,"black",plenum+Vector3.BACK*.28,Vector3(size.x*.62,duct_height*.85,.10))
	var count := clampi(roundi(duct_height/.46),4,11)
	for row in count:
		var y := duct_height*((float(row)+.50)/float(count)-.50)*.87
		_part(g,bay,"tower_bronze",plenum+Vector3(0,y,.371),
			Vector3(size.x*.63,.153,.224),Basis(Vector3.RIGHT,-.42))
	if index!=0:
		return
	var diameter := clampf(size.x*.138,.36,.72)
	for run in 2:
		var x := near*size.x*(.19+.191*float(run))
		var pipe_y := size.y*(.60+.15*float(run))
		var path := PackedVector3Array([Vector3(x,-.09,-size.z*.46),Vector3(x,pipe_y,-size.z*.46),
			Vector3(x,pipe_y,-size.z+.024)])
		PIPES.for_section(g.root).add_pipe(path,bay,g.surfaces.signal_steel,diameter)
		for level: float in [.29,.72]:
			var at := Vector3(x,pipe_y*level,-size.z*.46)
			var foot := Vector3(x,at.y,-size.z+.021)
			g.rod("plant_sill",bay*at,bay*foot,.206)
			g.rod("tower_bronze",bay*(at-Vector3.UP*.092),bay*(at+Vector3.UP*.092),diameter+.11)

static func _residential(g: SET, bay: Transform3D, size: Vector3, index: int, seed: int) -> void:
	var height := minf(4.25,size.y*.74)
	var at := Vector3(0,height*.5+.29,-size.z+.31)
	_glass(g,bay,at,Vector2(size.x*.93,height),"tower_domestic",maxi(1,roundi(size.x/2.30)))
	var flank := -1.0 if posmod(index+seed,2)==0 else 1.0
	var shutter := at+Vector3(flank*size.x*.35,.069,.179)
	_part(g,bay,"signal_steel",shutter,Vector3(size.x*.20,height*.83,.174))
	for row in 4:
		_part(g,bay,"plant_sill",shutter+Vector3(0,height*(float(row)-1.5)*.185,.10),
			Vector3(size.x*.184,.101,.095))
	var unit := Vector3(-flank*size.x*.31,size.y*.28,-size.z*.53)
	_part(g,bay,"tower_bronze",unit,Vector3(size.x*.21,.58,.44))
	_part(g,bay,"chase_steel",unit+Vector3.BACK*.246,Vector3(size.x*.187,.39,.063))

static func _return_face(g: SET, back_corner: Transform3D, depth: float, levels: Vector2,
		use: int, hand: float) -> void:
	# The end facing approaching traffic is a second, deeper plane. Keep
	# its housing behind the corner and away from the adjacent lot.
	var center := back_corner.translated_local(Vector3(hand*depth*.5,0,.037))
	var enclosure := Vector2(depth*.66,(levels.y-levels.x)*.74)
	var y := lerpf(levels.x,levels.y,.47)
	_glass(g,center,Vector3(0,y,0),enclosure,
		"tower_service" if use==MECHANICAL else ("tower_office" if use==COMMERCIAL else "tower_domestic"),
		maxi(2,roundi(enclosure.x/2.59)))
	for ratio: float in [.31,.62,.845]:
		_part(g,center,"tower_bronze",Vector3(0,lerpf(levels.x,levels.y,ratio),.091),
			Vector3(enclosure.x+.58,.37,.183))

static func _glass(g: SET, bay: Transform3D, at: Vector3, size: Vector2, finish: String, divisions: int) -> void:
	_part(g,bay,"tower_bronze",at-Vector3.BACK*.076,Vector3(size.x+.071,size.y+.17,.148))
	_part(g,bay,"black",at,Vector3(size.x,size.y,.07))
	g.piece(g.pane_mesh,finish,bay*(at+Vector3.BACK*.055),Vector3(size.x-.082,size.y-.09,1),bay.basis)
	for division in range(1,divisions):
		var x := size.x*(float(division)/float(divisions)-.5)
		_part(g,bay,"tower_bronze",at+Vector3(x,0,.091),Vector3(.10,size.y,.117))
	_part(g,bay,"plant_sill",at+Vector3(0,-size.y*.5,.097),Vector3(size.x+.083,.12,.174))

static func _light(g: SET, bay: Transform3D, size: Vector3, use: int, index: int, near: float) -> void:
	var fixture := Vector3(near*size.x*.19,size.y-.404,-size.z*.318)
	_part(g,bay,"signal_steel",fixture+Vector3.UP*.094,Vector3(minf(1.95,size.x*.61),.25,.59))
	_part(g,bay,"waymark" if use==MECHANICAL else "service_lens",fixture,
		Vector3(minf(1.74,size.x*.56),.091,.44))
	var label := "InfillWorkLight_%d_%d_%d" % [int(near),roundi(-bay.origin.z*100.0),index]
	var light := LIGHTING._wash(g.root,label,bay*(fixture-Vector3.UP*.084),
		bay*Vector3(-near*size.x*.27,.29,-size.z*.79),LIGHT_TINT[use],
		[22.0,18.8,14.2][use]*(1.0 if index==0 else .69),15.8,41.0,.76)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 149.0
	light.distance_fade_length = 35.0

static func _solid(g: SET, front: Transform3D, finish: String, x: Vector2,
		y: Vector2, z: Vector2) -> void:
	var size := Vector3(x.y-x.x,y.y-y.x,z.y-z.x)
	if minf(size.x,minf(size.y,size.z))>.001:
		_part(g,front,finish,Vector3(x.x,y.x,z.x)+size*.50,size)

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3,
		size: Vector3, tilt := Basis.IDENTITY) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis*tilt)
