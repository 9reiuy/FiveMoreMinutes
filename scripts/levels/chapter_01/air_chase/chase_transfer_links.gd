extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const TOWERS := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const UPPER_TRAFFIC := preload("res://scripts/levels/chapter_01/air_chase/chase_upper_traffic.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const PATRONS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gd")

enum { TRANSIT, COOLING, CUSTOMS }

# Use, parcel, west and east addresses, lower deck elevation, depth.
const PLANS := {
	1: [TRANSIT,1,48.5,64.3,9.25,6.34],
	2: [COOLING,0,18.9,25.1,9.04,5.86],
	4: [CUSTOMS,0,15.4,28.1,9.64,6.58],
	6: [TRANSIT,1,61.5,51.8,9.87,6.04],
	8: [COOLING,1,54.1,59.8,10.32,6.20],
	11: [CUSTOMS,1,50.2,64.1,9.74,6.46],
	13: [TRANSIT,0,27.9,24.4,9.44,5.70],
}
const SUPPORT_INSET := TOWERS.ARCADE_RECESS+.91

static func build(g: SET, west: Array[TOWERS.Parcel], east: Array[TOWERS.Parcel], sector: int,
		grating: Material, patrons: PATRONS) -> void:
	if not PLANS.has(sector):
		return
	var plan: Array = PLANS[sector]
	var deck_depth: float = plan[5]
	var use: int = plan[0]
	var left := bearing(west[plan[1]],sector,-1)
	var right := bearing(east[plan[1]],sector,1)
	var span := right-left
	var width := span.length()
	var axis := span.normalized()
	var frame := Transform3D(Basis(axis,Vector3.UP,axis.cross(Vector3.UP)),(left+right)*.50)
	var passage := _bridge(g,frame,width,deck_depth,use,sector,grating)
	_air_lane_signal(g,frame,deck_depth,passage,use)
	_landing(g,frame,width,deck_depth,-1.0)
	_landing(g,frame,width,deck_depth,1.0)
	match use:
		TRANSIT:
			_transfer_hall(g,frame,width,deck_depth,sector)
		COOLING:
			_cooling_loop(g,frame,width,deck_depth,sector)
		CUSTOMS:
			_inspection_booths(g,frame,width,deck_depth,sector)
	_lights(g,frame,width,deck_depth,use,sector)
	if patrons!=null:
		var z := passage.get_center().y+(.21 if sector%2==0 else -.24)
		var from := frame*Vector3(passage.position.x+.75,.109,z)
		var to := frame*Vector3(passage.end.x-.75,.109,z)
		patrons.walk(g.root,from,to,1567+sector*61,.87+float(use)*.081)

static func bearing(lot: TOWERS.Parcel, sector: int, direction: int) -> Vector3:
	var plan: Array = PLANS[sector]
	var address := sector*ROUTE.SECTOR_LENGTH+float(plan[2 if direction<0 else 3])
	var inset := TOWERS.PLANT_GALLERY_RECESS+.81 if lot.type==TOWERS.SERVICE else SUPPORT_INSET
	return lot.bridge_end(address,plan[4],float(plan[5])*.52+1.08,inset)

static func _air_lane_signal(g: SET, frame: Transform3D, depth: float, passage: Rect2, use: int) -> void:
	var inverse := frame.affine_inverse()
	var z := frame.origin.z
	var lamp := "service_lens" if use==CUSTOMS else "waymark"
	for lane in UPPER_TRAFFIC.LANES.size():
		var center := inverse*UPPER_TRAFFIC.route_transform(-z,0.0,lane).origin
		var crossing := clampf(center.z,-depth*.20,depth*.20)
		if center.x>=passage.position.x and center.x<=passage.end.x:
			crossing = clampf(center.z,passage.position.y+.56,passage.end.y-.56)
		var at := Vector3(center.x,-.60,crossing)
		_part(g,frame,"signal_steel",at,Vector3(.65,.22,1.08))
		_part(g,frame,"tower_bronze",at+Vector3.UP*.31,Vector3(.31,.76,.51))
		for inset: float in [-.32,.32]:
			_part(g,frame,lamp,at+Vector3(0,-.12,inset),Vector3(.43,.052,.226))

static func _bridge(g: SET, frame: Transform3D, width: float, depth: float, use: int, sector: int,
		grating: Material) -> Rect2:
	var throat := width*.164
	var link_depth: float = [3.18,2.67,2.92][use]
	var center := depth*(.064 if sector%2==0 else -.083)
	var passage := Rect2(-throat-.22,center-link_depth*.50,(throat+.22)*2.0,link_depth)
	var platform := width*.50-throat+.34
	for side: float in [-1.0,1.0]:
		var mid := side*(width*.50+throat)*.50
		_part(g,frame,"signal_steel",Vector3(mid,-.28,0),Vector3(platform,.61,depth-.12))
		_part(g,frame,"gallery_tread",Vector3(mid,.046,0),Vector3(platform-.055,.078,depth-.34))
		var wall := side*(width*.50-1.36)
		var rim := side*throat
		for edge: float in [-1.0,1.0]:
			var z := edge*depth*.443
			_part(g,frame,"tower_bronze",Vector3(mid,-.643,z),Vector3(platform+.03,.26,.38))
			g.rod("plant_sill",frame*Vector3(wall,-1.16,z),frame*Vector3(rim,-.435,z),.23)
			g.rail(frame*Vector3(wall,.087,z),frame*Vector3(rim,.087,z),ceili(platform/3.3))
			var gate := center+edge*link_depth*.461
			g.rail(frame*Vector3(rim,.087,z),frame*Vector3(rim,.087,gate),1)
	_open_walk(g,frame,passage,use,grating)
	return passage

static func _open_walk(g: SET, frame: Transform3D, opening: Rect2, use: int, grating: Material) -> void:
	var walk := Node3D.new()
	walk.name = "OpenTransferWalk"
	walk.transform = frame
	g.root.add_child(walk)
	FREIGHT.build_grate_deck_mesh(walk,"SteelTreads",opening,grating,.085,false,false)
	var parts := SET.new(walk,g.surfaces)
	var length := opening.size.x
	var bays := maxi(4,roundi(length/(2.76 if use==TRANSIT else 3.42)))
	var chord: float = [1.45,1.13,1.28][use]
	var center := opening.get_center().y
	var finish := "service_lens" if use==CUSTOMS else "waymark"
	for side: float in [-1.0,1.0]:
		var z := center+side*opening.size.y*.461
		parts.box("tower_bronze",Vector3(0,-.485,z),Vector3(length,.228,.27))
		parts.box("chase_steel",Vector3(0,chord,z),Vector3(length,.129,.158))
		parts.rod("plant_sill",Vector3(-length*.50,.553,z),Vector3(length*.50,.553,z),.072)
		for i in bays:
			var x := (float(i)/bays-.50)*length
			var next := x+length/bays
			var start := Vector3(x,-.467,z)
			var top := Vector3(x,chord,z)
			parts.rod("chase_steel",start,top,.128)
			if i%2==0:
				parts.rod("signal_steel",start,Vector3(next,chord,z),.132)
			else:
				parts.rod("signal_steel",top,Vector3(next,-.467,z),.132)
			if side>0.0 and (i%2==0 or use==TRANSIT):
				parts.box(finish,Vector3((x+next)*.50,-.441,z+.145),Vector3((next-x)*.59,.065,.063))
		parts.rod("chase_steel",Vector3(length*.50,-.467,z),Vector3(length*.50,chord,z),.128)
	parts.flush()

static func _landing(g: SET, frame: Transform3D, width: float, depth: float, side: float) -> void:
	# The deep ends of the deck enter the structural cores behind the arcade.
	var at := Vector3(side*(width*.50-4.22),0,0)
	for flank: float in [-.35,.35]:
		var post := at+Vector3(side*.91,1.58,depth*flank)
		_part(g,frame,"tower_slate",post,Vector3(2.15,3.58,.66))
		_part(g,frame,"plant_sill",post+Vector3(-side*1.11,0,0),Vector3(.20,3.31,.79))
	_part(g,frame,"chase_steel",at+Vector3(side*.90,3.35,0),Vector3(2.25,.52,depth*.79))
	_part(g,frame,"service_lens",at+Vector3(-side*.26,3.33,0),Vector3(.12,.14,1.89))
	var aperture := frame*(at+Vector3(side*.34,1.45,0))
	var outward := -side*frame.basis.x
	var door := Transform3D(Basis.looking_at(outward,Vector3.UP,true),aperture)
	_part(g,door,"signal_steel",Vector3(0,0,-.11),Vector3(depth*.59,2.87,.31))
	g.piece(g.pane_mesh,"plant_glass",door*Vector3(0,.381,.054),Vector3(depth*.47,1.26,1),door.basis)
	_part(g,door,"plant_sill",Vector3(0,.12,.138),Vector3(.10,2.44,.096))

static func _transfer_hall(g: SET, frame: Transform3D, width: float, depth: float, sector: int) -> void:
	# A narrower room at each end leaves a clear sightline over the middle of the bridge.
	var sign := -1.0 if sector%2==0 else 1.0
	for i in 2:
		var length := width*(.269 if i==0 else .238)
		var center := width*(-.328 if i==0 else .326)*sign
		var from := Vector3(center,.085,depth*(-.095 if i==0 else .052))
		var hall := frame.translated_local(from)
		var height := 4.62 if i==0 else 3.53
		var front := depth*.29
		_part(g,hall,"tower_slate",Vector3(0,.33,0),Vector3(length,.66,front*2.0))
		_part(g,hall,"signal_steel",Vector3(0,height*.50,-front+.155),Vector3(length,height,.36))
		for flank: float in [-1.0,1.0]:
			_part(g,hall,"tower_limestone",Vector3(flank*length*.493,height*.5,0),Vector3(.31,height,front*2.0))
		var roof := hall.translated_local(Vector3(0,height+.12,-.13))
		roof.basis *= Basis(Vector3.RIGHT,-.13 if i==0 else .075)
		_part(g,roof,"roof_zinc",Vector3.ZERO,Vector3(length+.62,.28,depth*.69))
		_part(g,hall,"tower_bronze",Vector3(0,height-.18,front+.062),Vector3(length+.12,.474,.37))
		var bays := clampi(roundi(length/3.62),3,7)
		var pitch := length/float(bays)
		for j in bays:
			var x := (float(j)+.50-float(bays)*.50)*pitch
			var centerline := Vector3(x,height*.525,front-.09)
			_part(g,hall,"chase_steel",centerline,Vector3(pitch-.068,height*.67,.176))
			var glass := "passage_glass_ice" if (j+i+sector)%4==0 else "passage_glass_amber"
			if j==0 or (i==0 and j==bays-2):
				var panel := centerline+Vector3.BACK*.135
				_part(g,hall,"plant_enamel",panel,Vector3(pitch-.29,height*.56,.17))
				for strip in 4:
					var seam := panel+Vector3(0,(float(strip)-1.5)*height*.10,.113)
					_part(g,hall,"tower_bronze",seam,Vector3((pitch-.32)*.78,.080,.13))
			elif i==1:
				_pane(g,hall,centerline+Vector3(0,height*.131,.097),Vector2(pitch-.26,height*.325),glass)
				_part(g,hall,"tin_gray",centerline+Vector3(0,-height*.138,.113),
					Vector3(pitch-.235,height*.267,.18))
			else:
				_pane(g,hall,centerline+Vector3.BACK*.097,Vector2(pitch-.255,height*.59),glass)
			_part(g,hall,"plant_sill",centerline+Vector3(0,height*.298,.145),Vector3(pitch-.16,.082,.12))
			_part(g,hall,"waymark",Vector3(x,height-.31,front+.259),Vector3(pitch*.37,.095,.053))

static func _cooling_loop(g: SET, frame: Transform3D, width: float, depth: float, sector: int) -> void:
	for side: float in [-1.0,1.0]:
		var x := width*(.287*side + (.018 if sector==2 else -.021))
		var height := 4.63+side*.72
		var diameter := minf(3.86,depth*.68)
		var base := Vector3(x,.112,-depth*.045)
		var top := base+Vector3.UP*height
		g.rod("tower_slate",frame*(base-Vector3.UP*.066),frame*(base+Vector3.UP*.18),diameter+.48)
		g.rod("signal_steel",frame*base,frame*top,diameter)
		for collar: float in [.135,.735,.892]:
			var rim := base.lerp(top,collar)
			g.rod("plant_oxide",frame*(rim-Vector3.UP*.18),frame*(rim+Vector3.UP*.18),diameter+.27)
		var housing := base+Vector3(0,height*.47,diameter*.36)
		_part(g,frame,"tower_bronze",housing,Vector3(diameter*.89,2.17,.53))
		_part(g,frame,"chase_steel",housing+Vector3.BACK*.318,Vector3(diameter*.78,1.85,.193))
		for fin in 6:
			var strip := housing+Vector3(0,(float(fin)-2.5)*.258,.435)
			_part(g,frame,"plant_sill",strip,Vector3(diameter*.723,.133,.210))
		_part(g,frame,"waymark",housing+Vector3(0,1.15,.499),Vector3(diameter*.54,.11,.080))
		var inlet := Vector3(side*width*.50,height*.61,-depth*.314)
		var elbow := inlet+Vector3(-side*width*.118,0,0)
		FRONTAGES._bent_pipe(g,frame,PackedVector3Array([inlet,elbow,Vector3(x,inlet.y,inlet.z),
			Vector3(x,inlet.y,base.z)]),"tower_bronze",.86)
		var tie := Vector3(x,height*.826,depth*.317)
		var foot := Vector3(x+side*diameter*.61,.10,depth*.373)
		g.rod("plant_sill",frame*foot,frame*tie,.24)
	var riser := Vector3(width*(-.411 if sector==2 else .411),1.17,-depth*.196)
	_part(g,frame,"signal_steel",riser,Vector3(width*.115,2.21,depth*.29))
	for i in 5:
		var side := float(i-2)*width*.022
		_part(g,frame,"neon_blue",riser+Vector3(side,.46,depth*.158),Vector3(.135,.912,.058))

static func _inspection_booths(g: SET, frame: Transform3D, width: float, depth: float, sector: int) -> void:
	var step := width*.231
	for side: float in [-1.0,1.0]:
		var point := Vector3(side*width*.317,.14,side*.68)
		var booth := frame.translated_local(point)
		var height := 4.95+side*.77
		_part(g,booth,"tower_slate",Vector3(0,.063,-.22),Vector3(step+.24,.29,depth*.54))
		_part(g,booth,"plant_oxide",Vector3(0,height*.40,-.22),Vector3(step,height*.79,depth*.50))
		var hood := booth.translated_local(Vector3(0,height*.81,.028))
		hood.basis *= Basis(Vector3.BACK,side*.131)
		_part(g,hood,"roof_flashing",Vector3.ZERO,Vector3(step+.56,.29,depth*.66))
		for i in 3:
			var x := float(i-1)*step*.28
			var at := Vector3(x,height*.529,depth*.27-.19)
			_part(g,booth,"signal_steel",at,Vector3(step*.246,1.88,.349))
			_pane(g,booth,at+Vector3.BACK*.182,Vector2(step*.208,1.48),
				"plant_glass" if i==0 else "passage_glass_amber")
		_part(g,booth,"service_lens",Vector3(0,1.07,depth*.281-.13),Vector3(step*.72,.099,.056))
		for i in 3:
			var offset := Vector3(float(i-1)*.73,height*.76,depth*.25-.21)
			_part(g,booth,"chase_steel",offset,Vector3(.65,.238,.28))
			_part(g,booth,"ad_coral" if i==(sector%3) else "waymark",offset+Vector3.BACK*.158,
				Vector3(.343,.129,.074))
		var foot := Vector3(side*width*.180,0,-depth*.38)
		var upper := Vector3(side*width*.267,3.31,-depth*.38)
		g.rod("chase_steel",frame*foot,frame*upper,.26)

static func _lights(g: SET, frame: Transform3D, width: float, depth: float, use: int, sector: int) -> void:
	# A recessed fixture lights the back of the shaft through the opening between the landings.
	var well_side := 1.0 if sector in [1,8,13] else -1.0
	for side: float in [-1.0,1.0]:
		var nose := Vector3(side*width*.245,-.73,depth*.411)
		var shaft := side==well_side
		if shaft:
			nose.z = -depth*.38
		_part(g,frame,"chase_steel",nose,Vector3(1.57,.34,.85))
		var lens := "waymark" if shaft or use==COOLING else "service_lens"
		_part(g,frame,lens,nose+Vector3(0,-.178,.03),Vector3(1.22,.090,.55))
		var color := Color("abc9de") if shaft else (Color("7fbad5") if use==COOLING else Color("fbc19b"))
		var point := frame*(nose-Vector3.UP*.254)
		var target := Vector3(side*width*.092,-12.45,depth*.34+7.31)
		if shaft:
			target = Vector3(side*width*.13,-31.40-float(sector%3)*1.8,-19.45)
		var label := "TransferLinkShaftLight" if shaft else "TransferLinkServiceLight"
		var light := LIGHTING._wash(g.root,label,point,frame*target,color,
			27.2 if shaft else 18.4,51.0 if shaft else 32.0,23.0 if shaft else 42.0,1.48 if shaft else 1.04)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 169.0
		light.distance_fade_length = 38.0

static func _pane(g: SET, frame: Transform3D, at: Vector3, size: Vector2, finish: String) -> void:
	g.piece(g.pane_mesh,finish,frame*at,Vector3(size.x,size.y,1.0),frame.basis)

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
