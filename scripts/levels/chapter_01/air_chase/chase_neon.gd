extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")
const TUBES := ["ad_aqua","ad_coral","ad_honey","ad_orchid"]
const INK := [Color("acfff1"),Color("ffb4af"),Color("ffe6a8"),Color("e0c8ff")]
const SPILL := [Color("46d3c9"),Color("ff5363"),Color("ffad58"),Color("9b7dfa")]
const VERTICAL := ["潮汐","修表","空港","夜湯","珊瑚","夜刊","青燈","海市","電波","曙光","甜品","夜讀","紙鶴","渡船","露天","銀線"]
const HORIZONTAL := ["潮聲唱片","KASUMI","燈塔雜貨","NIGHT FERRY","浮島百貨","深夜咖喱","KITE RADIO","夜航旅店"]
const SMALL := ["薬局","配件","冷飲","茶社","書房","魚市","乾貨","寄賣"]

static func add_frontage(g: SET, edge: Vector3, approach: Vector3, side: float,
		frontage: float, width: float, id: int, gallery_bands: PackedVector2Array) -> void:
	var color := posmod(id+int(side>0.0)*2,TUBES.size())
	var upper := edge+Vector3(0,-4.3-.52*float(id%4),-frontage*(.23 if side>0.0 else .31))
	var lower := edge+Vector3(0,-14.8-.9*float(id%3),frontage*(.34 if side>0.0 else .13))
	upper.y = _clear_gallery(upper.y,2.13,gallery_bands)
	lower.y = _clear_gallery(lower.y,.72,gallery_bands)
	_blade(g,upper,side,color,id)
	_lantern_box(g,lower,side,(color+2)%TUBES.size(),id)
	if posmod(id,3)==1 and (id%2==0)==(side<0.0):
		var mount := approach+Vector3(-side*(width*.26),-13.75,.02)
		_marquee(g,mount,side,color,id)

static func _clear_gallery(height: float, half_sign: float, gallery_bands: PackedVector2Array) -> float:
	for i in range(gallery_bands.size()-1,-1,-1):
		var gallery := gallery_bands[i]
		if height+half_sign>=gallery.x and height-half_sign<=gallery.y:
			height = gallery.x-half_sign-.18
	return height

static func _blade(g: SET, at: Vector3, side: float, color: int, id: int) -> void:
	var center := at+Vector3(-side*1.42,0,0)
	var core := TUBES[color] as String
	var ink := INK[color] as Color
	var words := VERTICAL[posmod(id,VERTICAL.size())] as String
	var variant := posmod(id+int(side>0.0),3)
	var span := Vector2(2.57,3.55) if variant==0 else Vector2(2.03,4.26)
	var lens: MeshInstance3D
	for y: float in [-.94,.95]:
		var bracket := Vector3(0,y,0)
		g.rod("plant_sill",at+bracket+Vector3(side*.19,0,0),center+bracket,.136)
		g.box("signal_steel",at+bracket,Vector3(.20,.37,.36))
	if variant==0:
		g.piece(g.drum_mesh,"plant_oxide",center,Vector3(span.x,.25,span.y),
			Basis(Vector3.RIGHT,PI*.5))
		g.ellipse(core,center+Vector3(0,0,.153),Vector3(span.x*.46,0,0),Vector3.UP*(span.y*.45),.112)
		STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,center),Vector3(0,0,.145),Vector2(span.x*.58,span.y*.64),"v",id)
	else:
		g.box("signal_steel",center,Vector3(span.x,span.y,.28))
		g.box("plant_oxide",center+Vector3(0,0,.164),Vector3(span.x-.17,span.y-.18,.051))
		if variant==1:
			var strip := Vector3(.097,span.y-.28,.124)
			lens = g.fixture_lens(g.box_mesh,core,center+Vector3(-side*.89,0,.20),strip)
			g.box(core,center+Vector3(side*.89,0,.20),strip)
			g.box(core,center+Vector3(0,span.y*.5-.24,.204),Vector3(1.74,.091,.126))
		else:
			var strip := Vector3(1.79,.11,.131)
			lens = g.fixture_lens(g.box_mesh,core,center+Vector3(0,1.97,.202),strip)
			g.box(core,center+Vector3(0,-1.97,.202),strip)
			g.box(core,center+Vector3(-side*.861,.43,.212),Vector3(.11,2.83,.13))
		STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,center),Vector3(0,.02,.198),Vector2(span.x-.38,span.y-.42),"v",id)
	# Each tube sign paints the nearby wall and projects into the 3D haze in front of it.
	var light := at+Vector3(-side*3.48,.41,1.56)
	var target := at+Vector3(-side*.31,-6.2,-1.7)
	var spill := LIGHTING._wash(g.root,"NeonBladeSpill",light,target,SPILL[color],9.0,15.8,48.0,3.25)
	if lens != null:
		SET.OPTICS.mark_fixture(g.root,spill,[lens],-INF,Vector3.BACK)

static func _lantern_box(g: SET, at: Vector3, side: float, color: int, id: int) -> void:
	var core := TUBES[color] as String
	var center := at+Vector3(-side*1.02,0,0)
	g.rod("iron",at+Vector3(side*.12,.10,0),center+Vector3(0,.10,0),.124)
	g.box("plant_sill",center,Vector3(1.88,1.41,.21))
	g.box("signal_steel",center+Vector3(0,0,.139),Vector3(1.73,1.25,.078))
	var edge := center+Vector3(0,.56,.191)
	var strip := Vector3(1.73,.086,.058)
	g.box(core,center+Vector3(0,-.50,.191),Vector3(1.59,.063,.059))
	STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,center),Vector3(0,.02,.184),Vector2(1.62,.88),"s",id)
	if id%2==0:
		var lens := g.fixture_lens(g.box_mesh,core,edge,strip)
		var spill := g.lamp(center+Vector3(-side*.32,-.53,.41),SPILL[color],3.75,7.4)
		spill.name = "NeonShopSpill"
		spill.light_volumetric_fog_energy = 1.4
		SET.OPTICS.mark_fixture(g.root,spill,[lens],-INF,Vector3.BACK)
	else:
		g.box(core,edge,strip)

static func _marquee(g: SET, at: Vector3, side: float, color: int, id: int) -> void:
	var core := TUBES[color] as String
	var center := at+Vector3(0,0,.37)
	var size := Vector2(6.82,1.81)
	g.box("signal_steel",center,Vector3(size.x,size.y,.65))
	g.box("plant_oxide",center+Vector3(0,.027,.337),Vector3(size.x-.19,size.y-.184,.064))
	var lenses: Array[MeshInstance3D] = []
	for y: float in [-.76,.78]:
		lenses.append(g.fixture_lens(g.box_mesh,core,center+Vector3(0,y,.389),Vector3(size.x-.25,.105,.138)))
	for x: float in [-3.18,3.18]:
		g.box(core,center+Vector3(x,.145,.389),Vector3(.09,1.27,.092))
	STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,center),Vector3(0,.01,.376),Vector2(size.x-.68,size.y-.44),"h",id)
	var head := center+Vector3(-side*1.53,.05,1.28)
	var focus := center+Vector3(-side*4.4,-8.7,5.5)
	var spill := LIGHTING._wash(g.root,"NeonMarqueeSpill",head,focus,SPILL[color],14.0,22.0,42.0,6.3)
	SET.OPTICS.mark_fixture(g.root,spill,lenses,-INF,Vector3.BACK)
	LIGHTING._fog(g.root,"SignAir",head.lerp(focus,.47),Vector3(18,23,26),.036,
		Color("bac5d5"),Color.BLACK,Vector3(.46,.40,.40))
