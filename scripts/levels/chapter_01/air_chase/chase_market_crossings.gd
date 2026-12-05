extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum Trade { SOUP, PRODUCE, REPAIR }

# Stagger the markets among the lower structures so the upper pipes do not
# routinely cross the counter fascia in the driving camera.
const BRIDGE_BAYS := {0:5,3:2,4:2,5:2,6:5,7:4,10:4,11:5,13:4}

# West or east end, near or far edge, and the trade at each enlarged landing.
const LANDINGS := {
	0: [Vector3i(-1,-1,Trade.SOUP),Vector3i(1,1,Trade.PRODUCE)],
	3: [Vector3i(-1,-1,Trade.SOUP)],
	4: [Vector3i(-1,1,Trade.REPAIR),Vector3i(1,-1,Trade.PRODUCE)],
	5: [Vector3i(1,-1,Trade.SOUP)],
	6: [Vector3i(-1,-1,Trade.PRODUCE)],
	7: [Vector3i(-1,-1,Trade.PRODUCE),Vector3i(1,-1,Trade.SOUP)],
	10: [Vector3i(1,-1,Trade.REPAIR)],
	11: [Vector3i(-1,1,Trade.PRODUCE),Vector3i(1,-1,Trade.SOUP)],
	13: [Vector3i(-1,-1,Trade.SOUP),Vector3i(1,1,Trade.REPAIR)],
}
const TINTS := [Color("ffd0a0"),Color("ecd9ae"),Color("b6dce2")]
const TITLES := ["湯  /  SOPA","青果市","下層配件"]
const ROOFS := ["tin_red_roof","canvas_wheat","roof_zinc"]

static func edge(g: SET, deck: SET.BUILDER.MeshBuilder, west: Vector3, east: Vector3,
		outward: Vector3, sector: int, stall: Callable, passerby: Callable) -> void:
	var openings: Array[Vector2] = []
	for plan: Vector3i in LANDINGS.get(sector,[]):
		if plan.y!=int(outward.z):
			continue
		var extent := Vector2(.074,.431) if plan.x<0 else Vector2(.569,.926)
		openings.append(extent)
		var left := west.lerp(east,extent.x)
		var right := west.lerp(east,extent.y)
		var reach := 2.54 if plan.z==Trade.REPAIR else (2.66 if plan.z==Trade.SOUP else 2.45)
		_landing(g,deck,left,right,outward,reach)
		var frame := Transform3D(Basis.looking_at(-outward,Vector3.UP,true),(left+right)*.50)
		_booth(g,frame,minf(left.distance_to(right)-.91,5.28),reach,plan.z,
			sector*7+plan.x,stall,passerby)
	if openings.is_empty():
		g.rail(west,east,maxi(3,roundi((west.distance_to(east)+.5)/2.8)))
		return
	openings.sort()
	var start := 0.0
	for opening: Vector2 in openings:
		_rail(g,west.lerp(east,start),west.lerp(east,opening.x))
		start = opening.y
	_rail(g,west.lerp(east,start),east)

static func _landing(g: SET, deck: SET.BUILDER.MeshBuilder, left: Vector3, right: Vector3,
		outward: Vector3, reach: float) -> void:
	var a := left+outward*reach+Vector3.RIGHT*.36
	var b := right+outward*reach-Vector3.RIGHT*.36
	deck.quad(g.surfaces.market_paving,left,right,b,a,Vector3.UP)
	var fascia := Vector3.DOWN*.37
	deck.quad(g.surfaces.signal_steel,left+fascia,right+fascia,b+fascia,a+fascia,Vector3.DOWN)
	var outline := PackedVector3Array([right,b,a,left])
	for i in range(outline.size()-1):
		var p := outline[i]
		var q := outline[i+1]
		var normal := (q-p).cross(Vector3.UP).normalized()*-outward.z
		deck.quad(g.surfaces.chase_steel,p,q,q+fascia,p+fascia,normal)
		g.rod("tower_bronze",p+fascia*.37,q+fascia*.37,.18)
		_rail(g,p,q)
	# The short steel knees seat on the crossing girder below the original deck edge.
	for fraction: float in [.18,.50,.82]:
		var heel := left.lerp(right,fraction)
		var seat := heel+Vector3.DOWN*1.35
		var end := heel+outward*(reach-.21)+fascia
		g.rod("signal_steel",heel+fascia,end,.26)
		g.rod("chase_steel",seat,end,.31)
		g.box("plant_sill",seat+Vector3.UP*.10,Vector3(.49,.48,.34))

static func _booth(g: SET, frame: Transform3D, width: float, reach: float, use: Trade,
		seed: int, stall: Callable, passerby: Callable) -> void:
	var stand := frame.translated_local(Vector3(0,0,-.46))
	stall.call(g,stand,Vector2(width-.32,1.49),[0,1,3][use],seed,true)
	var near := -.06
	var back := -reach+.45
	var top := 2.66 if use==Trade.PRODUCE else 2.70
	var front_top := top-(.25 if use==Trade.PRODUCE else .12)
	var slant := atan2(top-front_top,near-back)
	var roof := frame.translated_local(Vector3(0,(front_top+top)*.50,(near+back)*.50))
	roof.basis *= Basis(Vector3.RIGHT,slant)
	_part(g,roof,ROOFS[use],Vector3.ZERO,Vector3(width+.15,.142,Vector2(near-back,top-front_top).length()))
	for edge_x: float in [-width*.467,width*.467]:
		_part(g,frame,"signal_steel",Vector3(edge_x,front_top*.50,-.21),Vector3(.114,front_top,.14))
		_part(g,frame,"tower_bronze",Vector3(edge_x,top*.50,back+.08),Vector3(.096,top,.13))
		var at := Vector3(edge_x,front_top-.07,-.209)
		g.rod("plant_sill",frame*(at-Vector3.UP*.40),frame*(at+Vector3.BACK*-.37),.117)
		if use!=Trade.PRODUCE:
			_part(g,roof,"roof_flashing",Vector3(edge_x,.096,0),Vector3(.061,.056,near-back-.035))
	var header := Vector3(0,front_top-.255,-.057)
	var casing := "tin_red" if use==Trade.SOUP else ("plant_oxide" if use==Trade.PRODUCE else "signal_steel")
	_part(g,frame,casing,header,Vector3(width+.17,.34,.203))
	_part(g,frame,"service_lens" if use!=Trade.REPAIR else "waymark",header+Vector3(0,-.173,.13),
		Vector3(width-.14,.048,.094))
	var glass := "arcade_glass_amber" if use==Trade.SOUP else "arcade_glass_ice"
	if use!=Trade.PRODUCE:
		g.piece(g.pane_mesh,glass,frame*Vector3(width*.182,1.60,back-.015),Vector3(width*.47,.76,1),
			frame.basis.rotated(Vector3.UP,PI))
		_part(g,frame,"signal_steel",Vector3(width*.182,1.205,back-.075),Vector3(width*.51,.143,.127))
		_part(g,frame,"signal_steel",Vector3(width*.182,2.008,back-.075),Vector3(width*.51,.125,.127))
	for side: float in [-1.0,1.0]:
		var sign_at := Vector3(-width*.08,header.y,header.z+.112) if side>0 else Vector3(0,top-.16,back-.086)
		if side<0.0:
			_part(g,frame,casing,sign_at+Vector3.BACK*.070,Vector3(width+.03,.38,.187))
			_part(g,frame,"service_lens" if use!=Trade.REPAIR else "waymark",sign_at+Vector3(0,-.185,-.092),
				Vector3(width*.91,.044,.072))
		var pf := frame.translated_local(sign_at) if side>0 else Transform3D(frame.basis.rotated(Vector3.UP,PI),frame*(sign_at+Vector3.FORWARD*.032))
		STREET_SIGNS.place_face(g,pf,Vector3.ZERO,Vector2(minf(width*.84,3.1),.32),"s",int(use)+roundi(width*10.0))
	if use==Trade.SOUP:
		for offset: float in [-.35,.34]:
			var lamp := Vector3(width*offset,front_top-.59,-.082)
			g.rod("plant_sill",frame*(lamp+Vector3.UP*.41),frame*lamp,.038)
			g.globe("paper_lantern",frame*lamp,Vector3(.249,.292,.249))
	var at := Vector3(-width*.17,front_top-.27,-.34)
	_part(g,frame,"plant_sill",at+Vector3.UP*.11,Vector3(.62,.214,.22))
	_part(g,frame,"service_lens" if use!=Trade.REPAIR else "waymark",at,Vector3(.51,.065,.172))
	var light := LIGHTING._wash(g.root,"MarketCrossingLight",frame*(at-Vector3.UP*.077),
		frame*Vector3(.18,.26,.27),TINTS[use],12.2,6.75,66.0,.65)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 84.0
	light.distance_fade_length = 29.0
	passerby.call(g,frame*Vector3(width*.27,.028,.18),seed+367)

static func _rail(g: SET, a: Vector3, b: Vector3) -> void:
	g.rail(a,b,maxi(1,ceili(a.distance_to(b)/2.35)))

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
