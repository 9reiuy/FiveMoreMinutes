extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const SCATTER := preload("res://scripts/levels/chapter_01/air_chase/chase_light_scatter.gd")
const EQUIPMENT := preload("res://scripts/levels/chapter_01/air_chase/chase_overhead_equipment.gd")
const HUBS := preload("res://scripts/levels/chapter_01/air_chase/chase_signal_hubs.gd")

enum { CONDENSER, DISTRIBUTION, SCRUBBER, SIGNAL }

# Lateral offset from the flight lane, height, width and equipment.
const SITES := {
	1:Vector4(-12.9,20.4,8.4,CONDENSER),
	5:Vector4(13.0,26.8,7.1,DISTRIBUTION),
	8:Vector4(-20.0,17.9,7.7,SCRUBBER),
	12:Vector4(13.6,26.2,7.4,SIGNAL),
}

static func build(g: SET, bridge: Transform3D, span: float, depth: float, housing: float, sector: int) -> void:
	if not SITES.has(sector):
		return
	var site: Vector4 = SITES[sector]
	var address := -bridge.origin.z
	var site_x := ROUTE.axis(address,true)+site.x
	var bridge_x := (bridge.affine_inverse()*Vector3(site_x,bridge.origin.y,bridge.origin.z)).x
	bridge_x = clampf(bridge_x,-span*.26,span*.26)
	var relay := Node3D.new()
	relay.name = "SkylineRelay%02d" % (sector+1)
	relay.transform = bridge.translated_local(Vector3(bridge_x,housing-.21,0))
	g.root.add_child(relay)
	var parts := SET.new(relay,g.surfaces)
	var width := site.z
	var kind := int(site.w)
	var body_depth := depth*.80
	_bearings(parts,site.x,width,span,depth,bridge_x)
	match kind:
		CONDENSER:
			_condenser(parts,width,body_depth,site.y)
		DISTRIBUTION:
			_distribution(parts,width,body_depth,site.y)
		SCRUBBER:
			_scrubber(parts,width,body_depth,site.y)
		SIGNAL:
			_signal(parts,width,body_depth,site.y)
	_light(parts,width,depth,site.x,kind)
	parts.flush()

static func _bearings(g: SET, side: float, width: float, span: float, depth: float, bridge_x: float) -> void:
	# Transfer the load to both top chords and a reinforced bearing toward the bank.
	var reach := signf(side)*span*.425-bridge_x
	for z: float in [-depth*.46,depth*.46]:
		g.box("tower_bronze",Vector3(0,.25,z),Vector3(width+.64,.52,.52))
		g.box("signal_steel",Vector3(reach,.11,z),Vector3(1.91,.39,.78))
		var land := Vector3(reach,.24,z)
		var key := Vector3(signf(side)*width*.35,6.47,z*.82)
		HUBS.beam(g,land,key,.58,.61,"chase_steel")
		g.box("tower_bronze",key,Vector3(.86,1.12,.77))
	g.box("plant_oxide",Vector3(0,.622,0),Vector3(width+.38,.48,depth*.92))
	g.box("gallery_tread",Vector3(0,.927,0),Vector3(width+.13,.19,depth*.92))

static func _condenser(g: SET, width: float, depth: float, height: float) -> void:
	for flank: float in [-1.0,1.0]:
		var h := height*(.78 if flank<0.0 else 1.0)
		var x := flank*width*.286
		var cell_width := width*.354
		g.box("tower_slate",Vector3(x,1.0+h*.50,-.221),Vector3(cell_width,h,depth-.29))
		g.box("roof_roll",Vector3(x,h+1.12,-.221),Vector3(cell_width+.18,.24,depth-.19))
		g.box("plant_sill",Vector3(x,h*.57,depth*.50-.30),Vector3(cell_width-.23,h*.71,.32))
		for bank in 3:
			var at := Vector3(x,h*(.29+float(bank)*.20),depth*.50-.10)
			g.box("signal_steel",at,Vector3(cell_width-.44,h*.13,.24))
			for i in 5:
				var y := (float(i)-2.0)*h*.021
				g.box("tower_bronze",at+Vector3(0,y,.16),Vector3(cell_width-.55,.092,.098))
		for y: float in [h*.21,h*.73]:
			g.box("waymark",Vector3(x,y,depth*.50-.01),Vector3(cell_width*.63,.159,.104))
		var tap := Vector3(x,h*.90,-depth*.36)
		g.rod("plant_sill",tap,tap+Vector3.UP*3.23,.57)
		g.box("roof_flashing",tap+Vector3.UP*3.32,Vector3(.84,.23,.84))
	for y: float in [4.6,10.25,15.4]:
		g.box("chase_steel",Vector3(0,y,-depth*.26),Vector3(width*.68,.64,.59))

static func _distribution(g: SET, width: float, depth: float, height: float) -> void:
	var shell := SET.BUILDER.MeshBuilder.new()
	var panel := PackedVector2Array([Vector2(-width*.50,1.02),Vector2(-width*.50,height*.79),
		Vector2(-width*.30,height),Vector2(-width*.13,height+.22),Vector2(width*.058,height*.83),
		Vector2(width*.058,1.02)])
	EQUIPMENT._housing(shell,g.surfaces.tower_slate,panel,depth*.40,Vector3(0,0,-.10))
	EQUIPMENT._mount_mesh(g,Transform3D.IDENTITY,shell,&"DistributionFin")
	var x := width*.306
	var cap := height*.73
	g.box("tower_bronze",Vector3(x,1.0+cap*.5,-.29),Vector3(width*.295,cap,depth*.57))
	g.box("roof_roll",Vector3(x,cap+1.12,-.29),Vector3(width*.335,.24,depth*.60))
	for y: float in [4.26,11.97,17.6]:
		g.box("chase_steel",Vector3(.34,y,-depth*.13),Vector3(width*.72,.61,depth*.51))
		g.box("ad_aqua",Vector3(.36,y-.11,depth*.145),Vector3(width*.27,.132,.091))
	for fascia: float in [-depth*.43,depth*.43]:
		for slot in 4:
			var y := height*(.39+float(slot)*.122)
			g.box("signal_steel",Vector3(-width*.213,y,fascia),Vector3(width*.29,1.74,.29))
			g.box("waymark",Vector3(-width*.189,y+.56,fascia+signf(fascia)*.16),Vector3(width*.19,.15,.072))

static func _scrubber(g: SET, width: float, depth: float, height: float) -> void:
	for i in 3:
		var x := width*(float(i)*.28-.28)
		var h: float = height*[.88,1.0,.70][i]
		var z := depth*(.19 if i==1 else -.125)
		var size := width*(.29 if i==1 else .23)
		g.rod("tower_slate",Vector3(x,1.0,z),Vector3(x,h,z),size)
		g.rod("plant_oxide",Vector3(x,h-.18,z),Vector3(x,h+.34,z),size+.27)
		for f: float in [.15,.50,.82]:
			var at := Vector3(x,h*f,z)
			g.rod("tower_bronze",at-Vector3.UP*.16,at+Vector3.UP*.16,size+.16)
		var toe := Vector3(x,4.14,z+size*.47)
		g.box("plant_sill",toe,Vector3(.50,4.54,.53))
		g.box("service_lens",toe+Vector3(0,1.45,.31),Vector3(.29,.38,.074))
	g.box("chase_steel",Vector3(0,height*.65,-depth*.31),Vector3(width+.08,.50,depth*.34))
	g.box("chase_steel",Vector3(0,height*.26,-depth*.21),Vector3(width+.11,.67,depth*.58))

static func _signal(g: SET, width: float, depth: float, height: float) -> void:
	var main := width*.62
	var spine := Vector3(width*.136,height*.44,-depth*.18)
	g.box("tower_slate",spine,Vector3(main,height*.81,depth*.60))
	g.box("tower_bronze",spine+Vector3(0,height*.41,0),Vector3(main+.16,.67,depth*.64))
	g.box("roof_roll",spine+Vector3(0,height*.425,0),Vector3(main+.24,.28,depth*.67))
	for side: float in [-1.0,1.0]:
		var x := -width*.27
		var z := side*depth*.345
		var heel := Vector3(x,1.05,z)
		var tip := Vector3(x+.46,height+(.71 if side<0.0 else 0.0),z*.33)
		HUBS.beam(g,heel,tip,.56,.70,"plant_sill")
		for floor: float in [.20,.38,.57,.73]:
			var at := heel.lerp(tip,floor)
			g.box("tower_bronze",at+Vector3(main*.36,0,0),Vector3(main*.78,.37,.57))
		for floor: float in [.43,.69,.94]:
			var lamp := heel.lerp(tip,floor)+Vector3(0,0,.35)
			g.box("signal_steel",lamp,Vector3(.65,.29,.40))
			g.box("service_lens",lamp+Vector3(0,0,.21),Vector3(.24,.107,.079))
	for y: float in [6.11,12.4,19.17]:
		var door := Vector3(width*.17,y,depth*.157)
		g.box("plant_sill",door,Vector3(main*.68,2.69,.28))
		g.box("passage_glass_ice",door+Vector3(0,.48,.15),Vector3(main*.47,.61,.080))

static func _light(g: SET,width: float,depth: float,bank: float,kind: int) -> void:
	var at := Vector3(-signf(bank)*width*.37,2.7,depth*.40)
	g.box("plant_oxide",at,Vector3(.733,.754,.91))
	g.box("waymark",at+Vector3(0,-.371,.09),Vector3(.45,.091,.67))
	var target := at+Vector3(-signf(bank)*11.4,-28.5,-32.0)
	var tint := Color("afc5d4") if kind in [CONDENSER,SIGNAL] else Color("d4c0a9")
	var lamp := LIGHTING._wash(g.root,"RelayDownlight",at-Vector3.UP*.48,target,tint,24.0,63.0,33.0,1.64)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 209.0
	lamp.distance_fade_length = 55.0
	SCATTER.add(lamp,"DistanceRelayAir",target,Vector2(22.0,17.0),.015,Color("becada"),Vector2(.083,.069))
