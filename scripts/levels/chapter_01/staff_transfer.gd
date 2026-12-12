extends "res://scripts/levels/chapter_01/chapter_passage.gd"
## The two workers hold the clinic shutter until one can reach the yard switch.
const YARD := preload("res://scripts/levels/chapter_01/rescue_aisle.gd")
const START_SPOT := Vector2(39.15,32.55)
const RELEASE_BOX := Vector2(36.46,40.94)
const RELEASE_BASE := Rect2(RELEASE_BOX-Vector2(.61,.37),Vector2(1.22,.83))
const RELEASE_POINT := RELEASE_BOX+Vector2(.83,.43)
const PASS_HELPER := Vector2(39.78,36.12)
const PASS_JAMB := Vector2(39.02,39.98)
const BRACE := Vector2(38.80,33.17)
const SUPPORT := Vector2(38.80,34.85)
var grip_weight := 0.
var strain := 0.
var hand_grips: Array[MeshInstance3D] = []
var support_grips: Array[MeshInstance3D] = []
var yard: YARD
var braces: Array[MeshInstance3D] = []
var alarm: OmniLight3D
var impact := 0.
var strikes := 0
var retries := 0
var rewind := 0.
var guide := START_SPOT
var returning := false
var release := 0.
const MECH := preload("res://scripts/audio/mechanical_audio.gd")
const WAREHOUSE := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const JAM := Rect2(37.96,39.01,5.04,.42)
const EXIT := Rect2(39.55,30.,3.05,.28)
const ENTRY := Rect2(37.9,32.5,.28,3.)
var panels: Array[Node3D] = []
var lamps: Array[MeshInstance3D] = []
var breached := false
var jam_shock := 0.
var release_lamp: MeshInstance3D
var release_station := Node3D.new()
var release_arm := Node3D.new()
var release_handle: MeshInstance3D
var release_lock: MeshInstance3D
var pull := 0.
var lift_lamps: Array[MeshInstance3D] = []
var leaf := Node3D.new()
var shutter := Node3D.new()
var beacon: OmniLight3D
var started := false
var crossed := false
var moving := false
var cleared := false
var travel := 0.
var door := 0.
var age := 0.


func build(host) -> void:
	area = host
	var fm := FREIGHT.materials()
	var wm := WAREHOUSE.materials()
	rail(Rect2(25,30,EXIT.position.x-25.,.28),1.75)
	rail(Rect2(EXIT.end.x,30,47.-EXIT.end.x,.28),1.75)
	rail(Rect2(37.9,30.28,.28,ENTRY.position.y-30.28),1.75)
	rail(Rect2(37.9,ENTRY.end.y,.28,39.1-ENTRY.end.y),1.75)
	rail(Rect2(28,38.88,1.7,.24))
	rail(Rect2(33.2,38.88,4.76,.24))
	rail(Rect2(33.1,39.1,2.05,1.32),1.85)
	obstacle("CrewLiftShutter",EXIT)
	obstacle("ServiceLeaf",ENTRY)
	obstacle("RescueGate",JAM)
	add_child(leaf)
	add_child(shutter)
	leaf.position = Vector3(38.04,2.12,34.)
	shutter.position = Vector3(EXIT.get_center().x,0.,EXIT.get_center().y)
	for x in [EXIT.position.x-.12,EXIT.end.x+.12]:
		M.box(self,"LiftJamb",Vector3(.235,2.63,.4),Vector3(x,1.315,30.14),fm.trench_steel)
		lift_lamps.append(WAREHOUSE.indicator(self,"LiftLight",Vector3(.18,.65,.074),Vector3(x,1.51,30.37),wm.beacon_red,Vector3.BACK))
	M.box(self,"LiftHeader",Vector3(EXIT.size.x+.49,.34,.49),Vector3(EXIT.get_center().x,2.51,30.14),fm.steel_mid)
	for z in [ENTRY.position.y-.125,ENTRY.end.y+.125]:
		M.box(self,"GuidePost",Vector3(.32,3.25,.25),Vector3(38.04,1.625,z),fm.trench_steel)
		M.box(self,"Caution",Vector3(.35,.3,.28),Vector3(38.04,2.16,z),fm.safety_yellow)
	for i in 8:
		M.box(shutter,"LiftSlat",Vector3(EXIT.size.x,.22,.24),Vector3(0.,.12+.23*i,0.),fm.steel_mid)
		M.box(leaf,"HeldSlat",Vector3(.24,.22,ENTRY.size.y),Vector3(0.,.12+.23*i,0.),fm.steel_mid)
	M.box(shutter,"Stripe",Vector3(EXIT.size.x,.14,.27),Vector3(0.,.34,0.),wm.hazard)
	M.box(leaf,"Stripe",Vector3(.28,.14,ENTRY.size.y),Vector3(0.,.34,0.),wm.hazard)
	M.box(leaf,"BottomRail",Vector3(.31,.12,3.04),Vector3(0.,.035,0.),wm.rack_orange)
	for spot: Vector2 in [BRACE,SUPPORT]:
		var grips := hand_grips if spot==BRACE else support_grips
		for dz in [-.19,.19]:
			var at := Vector3(.268,-.025,spot.y-34.+dz)
			M.box(leaf,"Bracket",Vector3(.23,.083,.074),at-Vector3(.08,0.,0.),fm.steel_mid)
			grips.append(M.box(leaf,"Grip",Vector3(.115,.103,.23),at,wm.safety_yellow))
	# Hinges are on the side jambs. Both leaves open away from the oncoming forks.
	for side: float in [-1.,1.]:
		var hinge := Node3D.new()
		hinge.position = Vector3(JAM.get_center().x+side*JAM.size.x*.5,0.,JAM.get_center().y)
		add_child(hinge)
		panels.append(hinge)
		var center := -side*1.26
		M.box(hinge,"DoorSkin",Vector3(2.51,2.64,.19),Vector3(center,1.32,0.),wm.steel_dark)
		for j in 8:
			M.box(hinge,"Rib",Vector3(2.29,.235,.26),Vector3(center,.39+.279*j,0.),wm.steel_mid)
		for dx in [-1.16,1.16]:
			M.box(hinge,"Stile",Vector3(.16,2.68,.33),Vector3(center+dx,1.34,0.),wm.rack_orange)
		for y in [.37,2.38]:
			M.box(hinge,"Stripe",Vector3(2.49,.24,.37),Vector3(center,y,0.),wm.hazard)
		M.box(hinge,"Lock",Vector3(.93,.34,.41),Vector3(center*1.62,1.37,0.),fm.trench_steel)
		lamps.append(WAREHOUSE.indicator(hinge,"Signal",Vector3(.58,.17,.085),Vector3(center*1.62,1.4,.239),wm.beacon_red,Vector3.BACK))
		lamps.append(WAREHOUSE.indicator(hinge,"TopSignal",Vector3(1.18,.144,.235),Vector3(center,2.706,0.),wm.beacon_red))
	_build_release(wm)
	light(Vector3(31.,4.2,40.),Color("a1d9f4"),4.0,10.)
	light(Vector3(36.,4.6,48.5),Color("ffca83"),5.,10.)
	light(Vector3(38.,4.6,33.),Color("ffdfae"),3.,9.)
	beacon = SIGNAL.local_spill(light(Vector3(40.48,2.39,39.86),SIGNAL.STOP,.53,2.85))

func _build_release(wm: Dictionary) -> void:
	# A fixed disconnect in the recess between the left rack and the truck lane.
	# The cargo-door interlock retracts a stop in the lever's arc.
	area._fixture_body("ReleaseHousing",RELEASE_BASE)
	add_child(release_station)
	release_station.name = "EmergencyRelease"
	release_station.position = Vector3(RELEASE_BOX.x,0.,RELEASE_BOX.y)
	M.box(release_station,"Foot",Vector3(1.22,.13,.74),Vector3(0,.065,0),wm.steel_dark)
	M.box(release_station,"Housing",Vector3(1.08,1.24,.59),Vector3(0,.74,0),wm.steel_mid)
	M.box(release_station,"Caution",Vector3(1.11,.24,.615),Vector3(0,.31,0),wm.hazard)
	M.box(release_station,"Cap",Vector3(1.18,.10,.71),Vector3(0,1.36,0),wm.steel_dark)
	M.box(release_station,"LeverPlate",Vector3(.66,.81,.052),Vector3(.17,.88,.31),wm.steel_dark)
	for i in 4:
		M.box(release_station,"Vent",Vector3(.22,.042,.056),Vector3(-.35,.75+.106*i,.31),wm.steel_dark)
	release_lamp = WAREHOUSE.indicator(release_station,"ReleaseLight",Vector3(.82,.069,.25),Vector3(0,1.445,.06),wm.beacon_red)
	release_lock = M.box(release_station,"Interlock",Vector3(.18,.15,.26),Vector3(.365,1.02,.389),wm.rack_orange)
	release_station.add_child(release_arm)
	release_arm.position = Vector3(.08,.80,.425)
	M.box(release_arm,"Rod",Vector3(.094,.42,.10),Vector3(0,.21,0),wm.steel_bright)
	release_handle = M.box(release_arm,"PullGrip",Vector3(.4,.16,.175),Vector3(0,.42,0),wm.safety_yellow)
	var base := release_station.position
	light(base+Vector3(.42,2.24,1.17),Color("ffdda6"),1.06,2.84)
	const HUB := preload("res://scripts/levels/chapter_01/logistics_hub_art.gd")
	HUB._cable_chain(area,self,[base+Vector3(0,.63,-.23),base+Vector3(0,.10,-.52),
		Vector3(base.x,.10,39.38),Vector3(37.82,.10,39.38),Vector3(37.82,1.23,39.12)],.066,wm.safety_yellow)

func connect_yard() -> void:
	yard = YARD.new()
	yard.name = "RescueAisle"
	add_child(yard)
	yard.build(area)
	for i in 4:
		braces.append(WAREHOUSE.indicator(self,"GateFuse",Vector3(.155,.23,.63),Vector3(46.54,2.22,32.65+.9*i),WAREHOUSE.materials().beacon_green,Vector3.LEFT))
	alarm = SIGNAL.local_spill(light(Vector3(46.11,2.50,34.),SIGNAL.STOP,.19,2.64))
	alarm.shadow_enabled = false

func activate(resume_west: bool, solved: bool) -> void:
	if started: return
	started = true
	crossed = resume_west
	door = 1. if crossed else 0.
	block("CrewLiftShutter",true)
	block("RescueGate",true)
	if not crossed:
		beacon.light_color = SIGNAL.WAIT
		for lamp in lamps: lamp.material_override = WAREHOUSE.materials().safety_yellow
	block("ServiceLeaf",crossed)
	yard.arm(solved)
	if solved:
		breached = true
		travel = 1.
		_unlock_release()
		pull = 1.
		release = 1.
		_finish(false)
	elif crossed:
		_warn()
	_pose()

func _warn() -> void:
	jam_shock = 1.
	beacon.light_color = SIGNAL.STOP
	for lamp in lamps: lamp.material_override = WAREHOUSE.materials().beacon_red
	# A single impact jams the doors. Waiting never wears out the seal.
	strikes = 1
	impact = 1.
	var source := Vector2(47.,34.)
	var feet: Vector2 = area.world._feet()
	area.world.SFX.play_world_sfx_3d(&"h06_gate_buckle",to_global(Vector3(47.,1.,34.)),-1.,72.)
	area.world.request_camera_impulse(&"heavy",source.direction_to(feet))
	area.aftershock.hit(source,feet,1.24)
	area.aftershock.dust_at(Vector3(40.48,2.38,39.13),true)
	MECH.cue(self,&"GateJam",MECH.LOCK,Vector3(40.48,1.35,39.2),-6.,22.,.76)

func _pose() -> void:
	# The second worker keeps the rail up when the guide goes for the handle.
	strain = clampf(impact*.78+.12+.09*cos(age*5.8)+.08*sin(age*13.),0.,1.)
	var held := lerpf(1.21,.83,door)-strain*.19
	leaf.position.y = lerpf(held,2.25,release)
	leaf.visible = release<1.
	for slat in leaf.get_children():
		slat.visible = door>.03 or slat.position.y<.94
	shutter.position.y = 2.2*release
	shutter.visible = not cleared
	release_lock.position.z = lerpf(.389,.15,smoothstep(.8,1.,travel))
	release_arm.rotation.z = lerpf(-.18,-1.99,smoothstep(0.,1.,pull))
	for i in panels.size():
		var side := -1. if i==0 else 1.
		var bent := .058+jam_shock*.115*sin(age*32.) if crossed else 0.
		panels[i].rotation.z = side*bent*(1.-travel)
		panels[i].rotation.y = -side*lerpf(bent,1.44,1.-pow(1.-travel,3.))
	beacon.light_energy = .18 if breached else .54+.40*jam_shock
	var gate: Node3D = area.gates.refuge[1]
	gate.position.x = 47.-.095*float(strikes)-.23*impact
	gate.rotation.z = .028*float(strikes)+.14*impact
	alarm.light_energy = .05 if cleared else .17+.64*impact
	for i in braces.size():
		var failed: bool = i<strikes and not area.world.staff_story.reserve_power
		braces[i].material_override = WAREHOUSE.materials().beacon_red if failed else WAREHOUSE.materials().beacon_green

func _unlock_release() -> void:
	if not breached or travel<1. or not barriers.RescueGate.blocked: return
	block("RescueGate",false)
	release_lamp.material_override = SIGNAL.lens(SIGNAL.WAIT)
	for lamp in lamps: lamp.material_override = WAREHOUSE.materials().beacon_green

func _break_gate(speed_into_door: float,point: Vector2) -> void:
	if breached or cleared or rewind>0.: return
	breached = true
	yard._strike(point,area.world._feet())
	area.world.SFX.play_world_sfx_3d(&"h06_gate_buckle",to_global(Vector3(point.x,1.,point.y)),-1.,35.)
	area.aftershock.dust_at(Vector3(38.5,1.8,39.3),true)
	area.aftershock.dust_at(Vector3(42.6,1.8,39.3),true)
	beacon.light_color = SIGNAL.READY
	travel = clampf(speed_into_door*.013,.04,.15)

func _retry() -> void:
	retries += 1
	yard.stop_crane()
	yard.prompt(false)
	yard.update_hint(0.)
	yard.reset_truck()
	area.world._place_feet(YARD.SEAT)

func tick(delta: float, feet: Vector2) -> void:
	if not started or cleared: return
	if area.world.player.phone_input_locked or area.world.floor_transition_in_progress:
		yard.stop_crane()
		yard.prompt(false)
		return
	age += delta
	if not crossed and feet.x<37.2:
		crossed = true
		block("ServiceLeaf",true)
		MECH.cue(self,&"Catch",MECH.LOCK,leaf.position,-15.,19.,.92)
		_warn()
		age = 0.
	if not crossed:
		_pose()
		return
	door = move_toward(door,1.,delta*2.8)
	jam_shock = move_toward(jam_shock,0.,delta*1.25)
	impact = move_toward(impact,0.,delta*2.65)
	if rewind>0.:
		rewind -= delta
		if rewind<=0. and not area.world.player.dashing and not area.world.player.vault_active:
			_retry()
		elif rewind<=0.: rewind = .02
		_pose()
		return
	if yard.raised and is_instance_valid(yard.truck) and yard.truck.destroyed and not breached:
		yard.stop_crane()
		rewind = .8
		yard.update_hint(0.,"叉车损毁",true)
		_pose()
		return
	yard.run(delta,feet)
	if breached and not moving:
		travel = move_toward(travel,1.,delta*2.3)
		if travel>=1.:
			_unlock_release()
			if not is_instance_valid(yard.truck.driver) or yard.truck.try_exit():
				moving = true
				yard.route([Vector3(40.45,38.15,0),Vector3(40.4,35.,0)])
	if moving:
		if not returning and not barriers.RescueGate.blocked and guide.distance_to(RELEASE_POINT)<.04:
			pull = move_toward(pull,1.,delta*1.85)
		if not returning and pull>=1.:
			returning = true
			release_lamp.material_override = WAREHOUSE.materials().beacon_green
			beacon.light_color = SIGNAL.READY
			MECH.cue(self,&"Latch",MECH.LOCK,release_station.position+Vector3.UP*.7,-8.,18.)
		if returning:
			release = move_toward(release,1.,delta*.72)
			if release>=1. and guide.distance_to(START_SPOT)<.04:
				_finish(true)
	_pose()

func _finish(audible: bool) -> void:
	cleared = true
	release_lamp.material_override = WAREHOUSE.materials().beacon_green
	block("RescueGate",false)
	for lamp in lift_lamps: lamp.material_override = WAREHOUSE.materials().beacon_green
	block("ServiceLeaf",false)
	block("CrewLiftShutter",false)
	beacon.light_color = SIGNAL.READY
	yard.route([])
	yard.update_hint(0.)
	if audible:
		MECH.cue(self,&"Clear",MECH.LOCK,shutter.position,-11.,25.,1.13)
		area.world.staff_story.cart_cleared = true
		area.world.queue_story_checkpoint()