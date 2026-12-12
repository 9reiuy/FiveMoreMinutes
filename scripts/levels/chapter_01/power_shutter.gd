extends Node3D
## The outer shutter seals the supply corridor. WestLeaf is the separate
## roll-up door behind the generators, where the relief shift comes from.
const SIGNAL := preload("res://scripts/levels/chapter_01/equipment_signal.gd")
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const HUB := preload("res://scripts/levels/chapter_01/logistics_hub_art.gd")
const PORTAL := Rect2(-12.63,11.,.27,3.)
const CALL := Vector3(6.82,1.07,10.09)
var roof := Node3D.new()
var slats := Node3D.new()
var doors: Array[MeshInstance3D] = []
var signals: Array[MeshInstance3D] = []
var call_lamp: MeshInstance3D
var warning: OmniLight3D
var m: Dictionary
var opened := 0.

func build(bridge) -> void:
	m = HUB.materials()
	bridge.obstacle("SupplyEntrance",PORTAL)
	bridge.block("SupplyEntrance",true)
	roof.name = "SwitchroomTopBlack"
	add_child(roof)
	# Solid to the wall crown, including the short returns alongside the
	# doorway. A plate at the ceiling alone leaks floor at oblique angles.
	for key in ["power_link","power_bend","winch_well"]:
		var r: Rect2 = PLAN.LOWER[key]
		var mid := r.get_center()
		var cap := M.box(roof,"TopBlack",Vector3(r.size.x,4.58,r.size.y),Vector3(mid.x,2.24,mid.y),bridge.area.cutout.top_black)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var x := PORTAL.get_center().x+.12
	for z in [10.95,14.05]:
		M.box(self,"Runner",Vector3(.43,3.2,.22),Vector3(x,1.6,z),m.trench_steel)
		M.box(self,"Stop",Vector3(.46,.54,.25),Vector3(x,.38,z),m.hazard)
		signals.append(HUB.WAREHOUSE.indicator(self,"Beacon",Vector3(.088,.71,.21),Vector3(x+.23,1.73,z),m.beacon_red,Vector3.RIGHT))
	M.box(self,"Drum",Vector3(.52,.39,3.37),Vector3(x,3.06,12.50),m.slate_mid)
	M.box(self,"Lintel",Vector3(.048,.14,3.03),Vector3(x+.27,2.99,12.50),m.hazard)
	for i in 7:
		M.box(self,"Sill",Vector3(.59,.021,.19),Vector3(x+.52,.038,11.27+i*.41),m.safety_yellow)
	add_child(slats)
	for i in 12:
		var row := M.box(slats,"RollingSlat",Vector3(.18,.231,3.01),Vector3(x,.12+.24*i,12.50),m.hazard if i==0 or i==6 else m.steel_mid)
		doors.append(row)
		M.box(row,"WearStrip",Vector3(.04,.035,2.96),Vector3(.096,-.09,0.),m.steel_dark)
	warning = SIGNAL.local_spill(bridge.light(Vector3(x+.57,2.34,12.48),SIGNAL.STOP,.34,2.4))
	warning.shadow_enabled = false
	# The call column faces the player on the near bank of the pit.
	M.box(self,"CallPost",Vector3(.46,1.07,.48),CALL-Vector3.UP*.535,m.steel_dark)
	M.box(self,"CallHead",Vector3(.61,.40,.52),CALL,m.safety_yellow)
	M.box(self,"Switchplate",Vector3(.55,.10,.46),CALL+Vector3.UP*.234,m.charcoal)
	call_lamp = HUB.WAREHOUSE.indicator(self,"NoPower",Vector3(.4,.12,.27),CALL+Vector3.UP*.32,m.beacon_red)
	bridge.area._fixture_body("BridgeCall",Rect2(CALL.x-.28,CALL.z-.24,.56,.48))

func raise_shutter(amount: float) -> void:
	opened = clampf(amount,0.,1.)
	roof.visible = opened<.17
	slats.visible = opened<1.
	for i in doors.size():
		var y := .12+.24*i+opened*2.88
		doors[i].position.y = y
		doors[i].visible = y<2.96
	for beacon in signals:
		beacon.material_override = m.green_led if opened>=1. else SIGNAL.lens(SIGNAL.WAIT)
	warning.light_color = SIGNAL.READY if opened>=1. else SIGNAL.WAIT
	warning.light_energy = .21 if opened>=1. else .38+.21*sin(PI*opened)

func set_supply(powered: bool) -> void:
	call_lamp.material_override = m.green_led if powered else m.beacon_red
