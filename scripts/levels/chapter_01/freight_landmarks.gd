extends RefCounted
## Visible landmarks at the three decisions in the freight chase.
const HUB := preload("res://scripts/levels/chapter_01/logistics_hub_art.gd")
const WH := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const FX := preload("res://scripts/dream/scene_atmosphere_fx.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")

static func _spill(root: Node3D, at: Vector3, tint: String, energy: float, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(tint)
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.light_specular = .09
	root.add_child(lamp)
	lamp.position = at

static func _gate(h,root: Node3D,m: Dictionary) -> void:
	var b := WH.MeshBuilder.new()
	var gate: Rect2 = PLAN.LOW_GATE
	var c := Vector3(gate.get_center().x,0,gate.get_center().y)
	# Keep the opening clear, including the existing cutaway over the roll.
	for s: float in [-1.,1.]:
		var p := c+Vector3(s*1.77,0,0)
		b.box(m.trench_steel,p+Vector3(0,1.29,0),Vector3(.54,2.58,.88))
		b.box(m.rack_orange,p+Vector3(0,2.55,0),Vector3(.62,.175,.96))
		b.box(m.hazard,p+Vector3(0,2.65,0),Vector3(.61,.076,.93))
		b.cylinder(m.steel_dark,p+Vector3(0,2.676,0),.21,.108)
		b.cylinder(m.amber_led,p+Vector3(0,2.79,0),.157,.232)
		for dz in [-.49,.49]:
			b.cylinder(m.steel_bright,p+Vector3(0,.25,dz),.099,2.12)
			b.cylinder(m.rack_orange,p+Vector3(0,.94,dz),.14,.97)
			for y in [.19,.93,1.9,2.33]:
				b.box(m.steel_dark,p+Vector3(0,y,dz),Vector3(.43,.089,.315))
			b.box(m.amber_led,p+Vector3(0,.38,dz*1.26),Vector3(.21,.23,.093))
		for i in 4:
			b.box(m.steel_mid,p+Vector3(.61*s,1.94,.27*(i-1.5)),Vector3(.49,.31,.156))
		_spill(root,p+Vector3(0,2.46,-.79),"ff8c33",2.65,3.7)
		b.box(m.safety_yellow,p+Vector3(s*1.48,1.46,.31),Vector3(1.68,.48,.09))
		b.box(m.hazard,p+Vector3(s*1.48,1.47,.365),Vector3(1.48,.29,.025))
	# The lower lip is all that remains visible during the dodge.
	b.box(m.hazard,c+Vector3(0,1.018,0),Vector3(2.85,.055,.588))
	for i in 8:
		b.box(m.steel_mid,c+Vector3(-1.318+i*.376,1.052,0),Vector3(.065,.071,.597))
	HUB._commit_mb(h,root,"HydraulicStops",b,Vector3.ZERO,false)
	FX.add_steam_plume(root,&"LeakingSeal",c+Vector3(2.14,.32,-.47),Vector2(.57,.62),1.66,11,Color(.83,.86,.91,.21),.32,.36,.27,764)

static func _transfer(h,root: Node3D,m: Dictionary) -> void:
	var b := WH.MeshBuilder.new()
	for x in [36.1,43.43]:
		var p := Vector3(x,1.56,86.25)
		b.box(m.charcoal,p,Vector3(2.33,2.45,.38))
		b.box(m.slate_mid,p+Vector3(0,0,.207),Vector3(2.21,2.29,.069))
		b.box(m.safety_yellow,p+Vector3(0,.316,.259),Vector3(1.84,1.21,.048))
		h.fittings.stencil(root,"02" if x<38. else "03",p+Vector3(0,.317,.296),.846)
		for i in 5:
			b.box(m.steel_dark,p+Vector3(0,-.462-i*.106,.254),Vector3(1.86,.056,.041))
		b.box(m.steel_mid,p+Vector3(0,1.29,.31),Vector3(2.43,.133,.73))
		b.box(m.amber_led,p+Vector3(0,1.22,.621),Vector3(1.46,.096,.089))
		_spill(root,p+Vector3(0,.89,1.),"ffaf50",2.53,3.87)
	# A loop of live conduit droops between the pillars, clear of falling cargo.
	for i in 3:
		var z := 86.43+i*.074
		var dip := .5+.238*i
		HUB._cable_chain(h,root,[Vector3(37.32,3.25,z),Vector3(38.17,3.26-.8*dip,z),
			Vector3(39.45,3.23-dip,z),Vector3(40.45,3.17-.72*dip,z),Vector3(41.96,3.36,z)],.055,m.cable_black if i else m.pipe_rusted)
	HUB._commit_mb(h,root,"BayVents",b,Vector3.ZERO,false)

static func _return(h,root: Node3D,m: Dictionary) -> void:
	var b := WH.MeshBuilder.new()
	# A cold return-water line on the solid wall above the rolling deck.
	for i in 3:
		var x := 68.64-i*.21
		var y := .87+i*.52
		var a := Vector3(x,y,37.32)
		var last := Vector3(x,y,54.9)
		h.m.pipe(root,a,last,.187 if i==1 else .13,m.pipe_rusted if i==1 else m.rail_metal)
		for j in 9:
			b.box(m.charcoal,a+Vector3(0,0,.45+j*2.),Vector3(.442,.433,.163))
			b.box(m.safety_yellow,a+Vector3(0,0,.467+j*2.),Vector3(.455,.448,.073))
		b.cylinder(m.steel_mid,a,.151,1.41)
	for z in [39.25,46.3,53.51]:
		b.box(m.rack_orange,Vector3(68.45,1.39,z),Vector3(.85,2.78,.33))
		b.box(m.trench_steel,Vector3(68.45,2.74,z),Vector3(1.,.19,.47))
		b.box(m.amber_led,Vector3(68.01,2.85,z),Vector3(.145,.13,.36))
		_spill(root,Vector3(67.71,2.6,z),"ff9657",1.8,3.45)
	FX.add_steam_plume(root,&"ReturnDuct",Vector3(67.87,1.56,46.56),Vector2(.77,.52),1.91,12,Color(.7,.79,.87,.24),.34,.53,.34,418)
	for s: float in [-1.,1.]:
		var p := Vector3(47.31,0,34.+s*2.24)
		b.box(m.trench_steel,p+Vector3(0,1.31,0),Vector3(.59,2.62,.42))
		WH.fixed_indicator(b,p+Vector3(.315,1.4,0),Vector3(.078,1.33,.21),m.green_led,Vector3.RIGHT)
		WH.fixed_indicator(b,p+Vector3(0,2.65,0),Vector3(.48,.083,.15),m.green_led)
		_spill(root,p+Vector3(.64,1.85,0),WH.SIGNAL.READY.to_html(false),.43,2.36)
		for i in 4:
			var v := Vector3(48.+1.23*i,.053,34.+s*1.74)
			b.box(m.steel_dark,v,Vector3(.69,.107,.175))
			WH.fixed_indicator(b,v+Vector3(0,.064,0),Vector3(.42,.033,.105),m.green_led)
	HUB._commit_mb(h,root,"ReturnLine",b,Vector3.ZERO,false)

static func build(h,root: Node3D) -> void:
	var m := HUB.materials()
	_gate(h,root,m)
	_transfer(h,root,m)
	_return(h,root,m)
