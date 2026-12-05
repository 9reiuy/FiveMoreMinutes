extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const SKYLINE := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_facades.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")

enum { CONCOURSE, LIFT_TOWERS, INTAKE }

# District, bank and parcel. Position along the first tier, inboard reach
# measured from the podium, fraction of frontage and use.
const SITES := {
	Vector3i(1,1,1): Vector4(.59,8.3,.60,LIFT_TOWERS),
	Vector3i(3,1,0): Vector4(.58,11.2,.68,CONCOURSE),
	Vector3i(4,-1,1): Vector4(.61,8.9,.62,INTAKE),
	Vector3i(5,1,0): Vector4(.55,10.5,.64,LIFT_TOWERS),
	Vector3i(6,-1,1): Vector4(.37,9.6,.64,CONCOURSE),
	Vector3i(7,-1,0): Vector4(.60,10.6,.58,INTAKE),
	Vector3i(9,1,1): Vector4(.38,9.1,.59,LIFT_TOWERS),
	Vector3i(10,1,0): Vector4(.57,11.1,.68,CONCOURSE),
	Vector3i(12,1,0): Vector4(.61,9.4,.65,INTAKE),
	Vector3i(13,1,0): Vector4(.58,10.7,.69,LIFT_TOWERS),
}

static func build(g: SET, tier: Transform3D, frontage: float, elevation: Vector2,
		podium_setback: float, plan: Vector4, seed: int) -> void:
	var width := frontage*plan.z
	var reach := plan.y+podium_setback
	var offset := (plan.x-.50)*frontage
	var direction := -1.0 if tier.basis.x.z>0.0 else 1.0
	var sill := maxf(30.9,elevation.x+3.6)
	var deck := sill+reach*.71
	var top := minf(elevation.y-1.83,deck+27.5+float(seed%5)*1.85)
	var shell := Node3D.new()
	shell.name = "UpperTowerAnnex"
	shell.transform = tier.translated_local(Vector3(offset*direction,deck,0))
	g.root.add_child(shell)
	var parts := SET.new(shell,g.surfaces)
	var at := Transform3D.IDENTITY
	var use := int(plan.w)
	_bearings(parts,at,width,reach,sill-deck,use)
	match use:
		CONCOURSE:
			_concourse(parts,at,width,reach,top-deck,seed)
		LIFT_TOWERS:
			_lift_towers(parts,at,width,reach,top-deck,direction,seed)
		INTAKE:
			_intake(parts,at,width,reach,top-deck,seed)
	parts.flush()

static func _bearings(g: SET, at: Transform3D, width: float, reach: float, foot: float, use: int) -> void:
	var mesh := SET.BUILDER.MeshBuilder.new()
	var joint := -.83
	var rim := -.50
	var a := Vector3(-width*.5,foot,joint)
	var b := Vector3(width*.5,foot,joint)
	var lip := Vector3(width*.5,rim,reach-.32)
	var heel := Vector3(-width*.5,rim,reach-.32)
	var finish := g.surfaces.tower_slate as Material
	var normal := Vector3.RIGHT.cross(lip-b).normalized()
	mesh.quad(finish,a,b,lip,heel,normal)
	mesh.quad(finish,Vector3(a.x,rim,joint),Vector3(b.x,rim,joint),lip,heel,Vector3.UP)
	mesh.quad(finish,b,Vector3(b.x,rim,joint),lip,lip,Vector3.RIGHT)
	mesh.quad(finish,heel,Vector3(a.x,rim,joint),a,a,Vector3.LEFT)
	mesh.quad(finish,a,Vector3(a.x,rim,joint),Vector3(b.x,rim,joint),b,Vector3.FORWARD)
	var corbel := MeshInstance3D.new()
	corbel.name = "TowerTransferBearing"
	corbel.transform = at
	corbel.mesh = mesh.bake()
	g.root.add_child(corbel)
	_part(g,at,"chase_steel",Vector3(0,-.11,(reach+joint)*.50),
		Vector3(width+.43,.85,reach-joint+.084))
	_part(g,at,"tower_bronze",Vector3(0,-.12,reach+.017),Vector3(width+.49,.52,.43))
	for band: float in [-.36,-.12,.13,.36]:
		var x := width*band
		var root := Vector3(x,foot-.07,-.57)
		var head := Vector3(x,-.40,reach-.19)
		var span := root.distance_to(head)
		var beam := Transform3D(Basis.looking_at(root.direction_to(head),Vector3.UP,true),(root+head)*.5)
		var rib := at*beam
		_part(g,rib,"signal_steel",Vector3.ZERO,Vector3(.46,.63,span+.26))
		_part(g,at,"plant_sill",head+Vector3.UP*.22,Vector3(.82,.62,.63))
	for side: float in [-1.0,1.0]:
		var marker := Vector3(side*width*.318,-.11,reach+.251)
		_part(g,at,"service_lens" if use==INTAKE else "waymark",marker,Vector3(width*.244,.155,.074))

static func _concourse(g: SET, at: Transform3D, width: float, reach: float, top: float, seed: int) -> void:
	var header := minf(7.16,top*.394)
	var depth := reach*.865
	var lip := reach-.31
	for side: float in [-1.0,1.0]:
		var x := side*width*.433
		_part(g,at,"tower_limestone",Vector3(x,header*.5,lip-depth*.5),Vector3(width*.142,header,depth))
		_part(g,at,"tower_bronze",Vector3(x,header*.5,lip+.057),Vector3(.46,header-.12,.32))
	_part(g,at,"arcade_paving",Vector3(0,.29,lip-depth*.5),Vector3(width-.54,.11,depth-.20))
	var interior := at.translated_local(Vector3(0,0,lip-depth+.69))
	SKYLINE.build(g,interior,width*.785,Vector2(.84,header-.58),SKYLINE.RIBBON,seed)
	g.rail(at*Vector3(-width*.355,.36,lip-.05),at*Vector3(width*.355,.36,lip-.05),5)
	var crown := Vector3(-width*.041, (header+top)*.50, reach*.35)
	_part(g,at,"tower_slate",crown,Vector3(width*.925,top-header,reach*.889))
	_part(g,at,"roof_roll",Vector3(crown.x,top+.13,crown.z),Vector3(width*.93,.29,reach*.90))
	_part(g,at,"plant_sill",Vector3(0,header,lip-.055),Vector3(width+.090,.74,.89))
	var end := at.translated_local(Vector3(crown.x,0,crown.z+reach*.889*.50))
	SKYLINE.build(g,end,width*.844,Vector2(header+.89,top-.82),SKYLINE.APARTMENTS,seed+5)
	_ends(g,at,crown,Vector2(width*.925,reach*.889),Vector2(header+.85,top-.81),SKYLINE.FINNED,seed)
	var source := Vector3(width*.135,header-.52,lip-1.02)
	_lamp(g,at,source,Vector3(-width*.16,.43,lip-2.48),true)

static func _lift_towers(g: SET, at: Transform3D, width: float, reach: float, top: float, hand: float, seed: int) -> void:
	var gap := width*.204
	var pier := (width-gap)*.50
	var z := reach*.41
	var depth := reach*1.0
	for side: float in [-1.0,1.0]:
		var x := side*(pier+gap)*.50
		var peak := top-(top*.253 if side==hand else 0.0)
		var mass := Vector3(x,peak*.50,z)
		_part(g,at,"tower_sandstone" if side==hand else "tower_slate",mass,Vector3(pier,peak,depth))
		_part(g,at,"roof_zinc",Vector3(x,peak+.12,z),Vector3(pier+.18,.31,depth+.22))
		var front := at.translated_local(Vector3(x,0,z+depth*.50))
		SKYLINE.build(g,front,pier*.91,Vector2(1.18,peak-.87),SKYLINE.FINNED,seed+int(side))
		_ends(g,at,mass,Vector2(pier,depth),Vector2(1.31,peak-.96),SKYLINE.RIBBON,seed+int(side))
	var seam := minf(8.4,top*.49)
	var link := Vector3(0,seam,reach*.815)
	_part(g,at,"signal_steel",link,Vector3(gap+.32,2.36,2.92))
	_part(g,at,"passage_glass_ice",link+Vector3.BACK*1.491,Vector3(gap-.35,1.28,.086))
	_part(g,at,"neon_blue",link+Vector3(0,-1.10,1.513),Vector3(gap-.24,.113,.108))
	_lamp(g,at,link+Vector3(0,-1.32,.72),Vector3(0,1.0,reach*.71),false)

static func _intake(g: SET, at: Transform3D, width: float, reach: float, top: float, seed: int) -> void:
	var shoulder := minf(top*.75,top-3.9)
	var peak := top
	var engine := reach*.98
	var z := reach*.44
	_part(g,at,"tower_slate",Vector3(0,shoulder*.50,z),Vector3(width,shoulder,engine))
	var second := Vector3(-width*.13,(shoulder+peak)*.50,z-engine*.12)
	_part(g,at,"signal_steel",second,Vector3(width*.72,peak-shoulder,engine*.70))
	_part(g,at,"roof_zinc",second+Vector3.UP*((peak-shoulder)*.5+.14),Vector3(width*.731,.30,engine*.72))
	var front := z+engine*.50
	var breast := Vector3(0,shoulder*.60,front+.08)
	var height := shoulder*.426
	_part(g,at,"black",breast,Vector3(width*.852,height,.263))
	for edge: float in [-.5,.5]:
		_part(g,at,"tower_bronze",breast+Vector3(0,height*edge,.306),Vector3(width*.944,.291,.64))
	for fin in 6:
		var x := (float(fin)-2.5)*width*.157
		_part(g,at,"signal_steel",breast+Vector3(x,0,.284),Vector3(width*.035,height,.65))
		_part(g,at,"plant_sill",breast+Vector3(x,height*.09,.61),Vector3(width*.017,height*.77,.155))
	for sill: float in [-.31,-.019,.28]:
		_part(g,at,"chase_steel",breast+Vector3(0,height*sill,.37),Vector3(width*.862,.194,.39))
	_ends(g,at,Vector3(0,0,z),Vector2(width,engine),Vector2(1.12,shoulder-.94),SKYLINE.MECHANICAL,seed)
	for side: float in [-1.0,1.0]:
		var aft := Vector3(side*width*.304,shoulder+.55,z-engine*.42)
		var forward := aft+Vector3.BACK*engine*.64
		g.rod("tower_bronze",at*aft,at*forward,.72)
		g.rod("chase_steel",at*aft,at*(aft-Vector3.UP*.78),.81)
		g.rod("chase_steel",at*forward,at*(forward-Vector3.UP*.78),.81)
	_lamp(g,at,Vector3(width*.236,breast.y+height*.5+.09,front+.73),
		Vector3(0,breast.y-height*.38,front+.42),true)

static func _ends(g: SET, at: Transform3D, a: Vector3, size: Vector2, heights: Vector2, kind: int, seed: int) -> void:
	for tip: float in [-1.0,1.0]:
		var end := Transform3D(at.basis*Basis(Vector3.UP,tip*PI*.50),
			at*Vector3(a.x+tip*size.x*.50,0,a.z))
		SKYLINE.build(g,end,size.y*.79,heights,kind,seed+int(tip)*7)

static func _lamp(g: SET, at: Transform3D, lens: Vector3, focus: Vector3, warm: bool) -> void:
	_part(g,at,"plant_sill",lens+Vector3.UP*.148,Vector3(1.39,.33,.84))
	_part(g,at,"service_lens" if warm else "waymark",lens,Vector3(1.22,.089,.62))
	var lamp := LIGHTING._wash(g.root,"UpperTransferLight",at*(lens-Vector3.UP*.17),at*focus,
		Color("dfb58b") if warm else Color("97bfda"),18.0,14.0,54.0,.89)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 146.0
	lamp.distance_fade_length = 45.0

static func _part(g: SET, at: Transform3D, finish: String, center: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,at*center,size,at.basis)
