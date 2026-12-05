extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const FORMS := preload("res://scripts/levels/chapter_01/air_chase/chase_overhead_equipment.gd")
const HUBS := preload("res://scripts/levels/chapter_01/air_chase/chase_signal_hubs.gd")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")

enum Instrument { WEATHER, CARGO, TIDE, TRANSFER }

# Approach from the route center, elevation and offset in front of the supporting bridge.
const PLANS := {
	1: Vector4(3.4,14.55,13.0,Instrument.WEATHER),
	5: Vector4(-4.0,11.65,4.8,Instrument.CARGO),
	8: Vector4(4.6,14.80,8.8,Instrument.TIDE),
	13: Vector4(-4.0,15.5,13.0,Instrument.TRANSFER),
}
const TITLES := ["風切監測","貨運導引","潮汐基準","航路分流"]
const TINTS := ["74bddd","edba88","82e0d9","a998dd"]
const INSERTS := ["ad_aqua","service_lens","ad_aqua","ad_orchid"]

static func build(g: SET, bridge: Transform3D, span: float, depth: float, sector: int) -> void:
	if not PLANS.has(sector):
		return
	var plan: Vector4 = PLANS[sector]
	var address := -bridge.origin.z-plan.z
	var kind := int(plan.w)
	var heading := ROUTE.heading(address,true)
	var face := Basis.looking_at(Vector3(-heading.x,0,-heading.z),Vector3.UP,true)
	var rig := Node3D.new()
	rig.name = "AirwayLandmark"
	rig.transform = Transform3D(face,Vector3(ROUTE.axis(address,true)+plan.x,plan.y,-address))
	g.root.add_child(rig)
	var parts := SET.new(rig,g.surfaces)
	var insert := INSERTS[kind] as String
	match kind:
		Instrument.WEATHER:
			HUBS.wind_station(parts)
		Instrument.CARGO:
			_cargo(parts,insert)
		Instrument.TIDE:
			HUBS.tide_station(parts)
		Instrument.TRANSFER:
			_transfer(parts,insert)
	_anchor(parts,bridge,span,depth,rig.transform,kind)
	_lighting(parts,kind)
	parts.flush()
	if HUBS.SHAFT_STATIONS.has(sector):
		HUBS.build_shaft_station(g,sector)

static func _cargo(g: SET, insert: String) -> void:
	# Tall left louvres and a split lower service gantry give cargo control a distinct silhouette.
	HUBS.beam(g,Vector3(-4.37,1.63,-.41),Vector3(4.28,1.63,-.41),.67,.65,"tower_slate")
	var shell := SET.BUILDER.MeshBuilder.new()
	var profile := PackedVector2Array([Vector2(-.40,-1.55),Vector2(-.57,-1.16),Vector2(-.57,1.06),
		Vector2(-.31,1.36),Vector2(.57,1.36),Vector2(.55,-1.33),Vector2(.28,-1.55)])
	for panel in 5:
		var x := -3.16+float(panel)*1.58
		var y := .12 if panel<2 else -.39+float(panel-2)*.21
		var z := .12 if panel<2 else -.19
		var at := Vector3(x,y,z)
		FORMS._housing(shell,g.surfaces.signal_steel,profile,.53,at)
		g.box("plant_sill",at+Vector3(0,.077,.545),Vector3(.83,2.16,.108))
		g.box(insert,at+Vector3(-.254,.26,.636),Vector3(.21,1.64,.096))
		for row in 3:
			var pin := at+Vector3(.165,-.44+.412*float(row),.624)
			g.box(insert if row==panel%3 else "tower_bronze",pin,Vector3(.35,.20,.106))
		g.rod("chase_steel",at+Vector3(0,1.20,-.27),Vector3(x,1.66,-.41),.273)
		if panel<2:
			g.rod("plant_sill",at+Vector3(0,-1.457,-.21),Vector3(-3.18,-2.30,-.10),.347)
	FORMS._mount_mesh(g,Transform3D.IDENTITY,shell,&"CargoLouvres")
	g.box("tower_bronze",Vector3(-2.38,-2.30,-.10),Vector3(2.63,.38,.69))
	g.box("plant_sill",Vector3(2.57,-1.52,-.29),Vector3(2.92,.30,.65))

static func _transfer(g: SET, insert: String) -> void:
	# The head splits into a pair of stacked dampers and a powered directional vane.
	var shell := SET.BUILDER.MeshBuilder.new()
	var outline := PackedVector2Array([Vector2(-1.05,-1.22),Vector2(-1.73,-.56),Vector2(-1.63,1.04),
		Vector2(-.97,1.41),Vector2(1.40,1.12),Vector2(1.78,.52),Vector2(1.47,-.92),Vector2(.98,-1.19)])
	for i in 2:
		var at := Vector3(-1.94+float(i)*3.19,.78-float(i)*1.41,-.43+float(i)*.46)
		FORMS._housing(shell,g.surfaces.chase_steel,outline,.57,at)
		g.box("plant_sill",at+Vector3(.09,.13,.61),Vector3(2.55,1.44,.18))
		for slat in 4:
			var rib := at+Vector3(0,-.34+float(slat)*.313,.794)
			g.box("signal_steel",rib,Vector3(2.43,.129,.217))
			g.box(insert,rib+Vector3(.32,.084,.151),Vector3(1.57,.146,.096))
		g.rod("tower_bronze",at+Vector3(.04,1.10,-.39),Vector3(at.x,2.34,-.59),.546)
	FORMS._mount_mesh(g,Transform3D.IDENTITY,shell,&"TransferDampers")
	HUBS.beam(g,Vector3(-3.84,2.20,-.60),Vector3(3.92,2.20,-.60),.61,.63,"tower_slate")
	var vane := Vector3(2.45,-.81,.23)
	HUBS.beam(g,vane+Vector3(-.16,1.36,0),vane+Vector3(1.43,.14,0),.69,.69,"plant_sill")
	HUBS.beam(g,vane+Vector3(1.43,.14,.35),vane+Vector3(.22,-1.17,.35),.29,.197,insert)

static func _anchor(g: SET, bridge: Transform3D, span: float, depth: float, base: Transform3D, kind: int) -> void:
	var place := bridge.affine_inverse()*base.origin
	var into_model := base.affine_inverse()*bridge
	var seat := [Vector2(4.61,3.18),Vector2(2.72,1.63),Vector2(4.56,3.62),Vector2(2.72,2.20)][kind] as Vector2
	var major := kind in [Instrument.WEATHER,Instrument.TIDE]
	for side: float in [-1.0,1.0]:
		var x := clampf(place.x+side*(seat.x+.33),-span*.42,span*.42)
		var key := Vector3(x,-1.10,depth*.46)
		var tail := Vector3(x+side*.84,-1.10,-depth*.46)
		var lower := Vector3(side*seat.x,seat.y,-.50)
		HUBS.beam(g,into_model*key,lower,.68 if major else .48,.76 if major else .61,"chase_steel")
		HUBS.beam(g,into_model*tail,lower,.34 if major else .27,.38 if major else .32,"plant_sill")
		g.piece(g.box_mesh,"tower_slate",into_model*key,Vector3(.86,.49,.81),into_model.basis)
		g.box("tower_bronze",lower,Vector3(.79,.59,.83))

static func _lighting(g: SET, kind: int) -> void:
	var tint := Color(TINTS[kind])
	var insert := INSERTS[kind] as String
	var major := kind in [Instrument.WEATHER,Instrument.TIDE]
	var fixture := [Vector3(0,-3.08,.69),Vector3(-2.53,-2.24,-.125),
		Vector3(.1,-3.72,.44),Vector3(1.21,-1.84,-.125)][kind] as Vector3
	g.box("plant_sill",fixture,Vector3(1.66,.253,.63))
	g.box(insert,fixture+Vector3.DOWN*.126,Vector3(1.12,.068,.39))
	var direction := -8.0 if kind in [0,1] else 9.0
	var target := Vector3(direction,fixture.y-(42.0 if major else 26.5),-18.0 if major else -14.5)
	var light := LIGHTING._wash(g.root,"DownstreamSignalLight",fixture+Vector3.DOWN*.18,
		target,tint,52.0 if major else 37.0,59.0 if major else 47.0,27.0,1.85 if major else 1.48)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 157.0
	light.distance_fade_length = 60.0
	var mist_center := fixture.lerp(target,.52)
	var fog_depth := 32.6 if major else 26.5
	var fog := LIGHTING._fog(g.root,"SignalLightScatter",mist_center,Vector3(18.1,fog_depth,31.1),
		.020 if major else .021,Color("c1cbd4"),Color.BLACK,Vector3(.55,.47,.53),.064)
	(fog.material as ShaderMaterial).set_shader_parameter(&"world_repeat_z",ROUTE.LOOP_LENGTH)
	STREET_SIGNS.place_face(g,Transform3D(Basis.IDENTITY,fixture),Vector3(0,.14,.325),Vector2(1.56,.42),"s",kind)

