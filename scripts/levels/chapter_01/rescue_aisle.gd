extends "res://scripts/levels/chapter_01/chapter_passage.gd"
## The player operates the bridge crane at a fixed desk, then drives back to the jammed door.
const BREAK_ROOM := preload("res://scripts/levels/chapter_01/staff_break_room.gd")
const CONTROL_HINT := preload("res://scripts/ui/tutorial_control_hint.gd")
const MECH := preload("res://scripts/audio/mechanical_audio.gd")
const MOTOR := preload("res://sfx/h06/lift_motor.res")
const TRUCK := preload("res://scripts/levels/chapter_01/rescue_forklift.gd")
const FORK := Vector2(21.05,24.7)
const SEAT := FORK+Vector2(1.13,0.)
const ROAD := preload("res://scripts/levels/chapter_01/rescue_road.gd")
const CREW := preload("res://scripts/levels/chapter_01/hangar_crew_actor.gd")
const CREW_SCENE := preload("res://scenes/entities/employee_enemy.tscn")
const ENGINEER := preload("res://art/Dream/enemy/Engineer.png")
var casualties: Array[CREW] = []
var injured: CREW
var road: ROAD
const HOOK_X := 21.05
const CARGO := Rect2(18.4,40.775,5.3,2.55)
const DESK := Vector2(24.44,44.7)
const PARK := 5.52
var truck: TRUCK
var hoist := Node3D.new()
var load_mesh: MeshInstance3D
var magnet: MeshInstance3D
var magnet_pilot: MeshInstance3D
var chain: MeshInstance3D
var spool: AudioStreamPlayer3D
var lever := Node3D.new()
var buttons: Array[MeshInstance3D] = []
var rail_lamps: Array[MeshInstance3D] = []
var rack: Node3D
var falling := -1.
var dropped := false
var raised := false
var engaged := false
var hoisted := 0.
var crate_x := HOOK_X
var attack_before := false
var driving := false
var tilt := 0.

func build(host) -> void:
	area = host
	worn_floor()
	var mat := RACK_ART.materials()
	var seal := Rect2(33.1,40.42,2.05,14.58)
	obstacle("SpilledRack",seal)
	rack = RACK_ART.build_giant_rack(self,seal,0.,2.28,310,host.cutout)
	rack.hide()
	obstacle("Jam",CARGO)
	host._fixture_body("BreakBooth",Rect2(12.55,44.54,3.8,6.95))
	host._fixture_body("CraneDesk",Rect2(DESK.x-.68,DESK.y-.42,1.36,.84))
	host._fixture_body("PowerDock",Rect2(19.91,20.85,2.28,.9))
	for r: Rect2 in [Rect2(12.16,25.,3.41,9.68),Rect2(12.24,35.62,4.47,3.98),
			Rect2(51.55,44.,1.77,11.7),Rect2(50.86,59.25,2.5,8.25),Rect2(35.3,43.2,1.6,5.1),
			Rect2(47.2,43.65,4.2,2.16),Rect2(22.1,63.67,3.66,3.83)]:
		crate(r,2.16,r.size.y>6. or r.size.x>7.)
	BREAK_ROOM.furnish(self,host)
	var mid := CARGO.get_center()
	load_mesh = RACK_ART.build_cargo_stack(self,CARGO,0.,1.5,431,host.cutout)
	M.box(load_mesh,"LiftBand",Vector3(5.32,.23,2.58),Vector3(0.,.27,0.),mat.hazard)
	M.box(load_mesh,"Plate",Vector3(1.9,.14,1.1),Vector3(0.,1.52,0.),mat.rack_orange)
	add_child(hoist)
	hoist.position = Vector3(HOOK_X,3.1,mid.y)
	for x in [HOOK_X-8.45,HOOK_X+8.45]:
		M.box(self,"Gantry",Vector3(.34,3.18,.36),Vector3(x,1.59,mid.y),mat.rack_orange)
	M.box(self,"Gantry",Vector3(17.2,.23,.35),Vector3(HOOK_X,3.42,mid.y),mat.steel_mid)
	M.box(hoist,"Winch",Vector3(1.3,.42,.65),Vector3.ZERO,mat.safety_yellow)
	chain = M.box(hoist,"Cable",Vector3(.11,1.,.11),Vector3(0.,-.6,0.),mat.steel_bright)
	magnet = M.box(hoist,"Magnet",Vector3(1.46,.14,.81),Vector3(0.,-1.4,0.),SIGNAL.casing())
	for side: float in [-1.,1.]:
		M.box(magnet,"PoleShoe",Vector3(.18,.19,.84),Vector3(side*.606,0.,0.),mat.steel_dark)
		M.box(magnet,"Pin",Vector3(.09,.055,.19),Vector3(side*.606,.103,0.),mat.steel_bright)
	magnet_pilot = RACK_ART.indicator(magnet,"MagnetPilot",Vector3(.58,.069,.149),Vector3(0,.084,.26),mat.beacon_red)
	for side: float in [-1.,1.]:
		for j in 5:
			var lamp_x := HOOK_X+side*(1.3+j*1.17)
			M.box(self,"TrackContact",Vector3(.64,.088,.32),Vector3(lamp_x,3.71,mid.y),mat.steel_dark)
			rail_lamps.append(RACK_ART.indicator(self,"TravelSignal",Vector3(.39,.069,.154),Vector3(lamp_x,3.78,mid.y),SIGNAL.lens(SIGNAL.DARK,0.)))
	spool = MECH.voice(self,&"OverheadWinch",MOTOR,hoist.position,-15.,16.)
	for pt: Vector3 in [Vector3(20.,4.1,24.9),Vector3(21.,4.,31.),Vector3(18.,4.,37.),
			Vector3(21.,4.6,42.3),Vector3(25.,4.2,46.),Vector3(18.,4.,49.),Vector3(24.,4.6,52.4),
			Vector3(27.,4.6,58.5),Vector3(29.,4.,64.),Vector3(34.,4.2,61.),Vector3(40.,4.,64.),
			Vector3(46.,4.5,59.7),Vector3(49.,4.5,64.8),Vector3(45.,4.,51.),Vector3(39.,4.,55.65),Vector3(41.,4.,45.)]:
		var lamp := light(pt,Color("ffc887") if int(pt.x)%2==0 else Color("9ccddd"),3.45,8.4)
		lamp.shadow_enabled = pt in [Vector3(18.,4.,49.),Vector3(21.,4.6,42.3),Vector3(20.,4.1,24.9)]
	for point: Vector3 in [Vector3(16.,32.,90),Vector3(24.18,34.,-90),Vector3(13.,45.1,90),
			Vector3(31.8,54.38,180),Vector3(28.,67.18,180),Vector3(44.,67.18,180),Vector3(51.24,52.9,-90),Vector3(46.1,44.13,0)]:
		host.aftershock.shelf(point.x,point.y,point.z)
	BREAK_ROOM.rig(self,host)
	_prepare_truck()
	road = ROAD.new()
	add_child(road)
	road.build(self)
	_build_aftermath()
	_pose_crane()

func _build_aftermath() -> void:
	# These workers belong to the wreckage, separate from the evacuation roster.
	var sources := Node2D.new()
	sources.name = "YardCasualties"
	sources.process_mode = Node.PROCESS_MODE_DISABLED
	area.physics_root.add_child(sources)
	# Keep the bend before the gantry and both yellow lane lines clear.
	_fallen_worker(sources,Vector2(16.71,29.25),-1.85)
	_fallen_worker(sources,Vector2(37.36,46.61),1.32)
	_fallen_worker(sources,Vector2(46.06,45.30),0.)
	var wm := RACK_ART.materials()
	_broken_rack(Vector2(16.98,28.74),-.53,wm.olive_crate)
	_broken_rack(Vector2(37.34,46.05),.20,wm.tan_carton)
	_broken_rack(Vector2(46.66,44.90),-.38,wm.tote_white)

func _broken_rack(at: Vector2, yaw: float, case_finish: Material) -> void:
	var wm := RACK_ART.materials()
	var wreck := Node3D.new()
	wreck.name = "BrokenRackEnd"
	add_child(wreck)
	wreck.position = Vector3(at.x,0.,at.y)
	wreck.rotation.y = yaw
	M.box(wreck,"Case",Vector3(.68,.54,.65),Vector3(0,.27,0),case_finish)
	M.box(wreck,"Band",Vector3(.09,.56,.67),Vector3(.16,.28,0),wm.steel_mid)
	# A broken crossbar rests on the edge of the case and slopes to the floor.
	var beam := M.box(wreck,"Crossbar",Vector3(.24,.20,1.65),Vector3(0,.43,.76),wm.rack_orange)
	beam.rotation.x = .42
	M.box(beam,"Lip",Vector3(.27,.044,1.66),Vector3(0,.095,0),wm.steel_mid)
	M.box(beam,"Label",Vector3(.28,.049,.41),Vector3(0,.10,.43),wm.hazard)

func _fallen_worker(sources: Node2D, at: Vector2, angle: float) -> void:
	var instance := CREW_SCENE.instantiate()
	instance.set_script(CREW)
	var actor := instance as CREW
	actor.name = "FallenWorker%d"%casualties.size()
	actor.portrait_atlas = ENGINEER
	actor.engineer = true
	actor._cached_dream_world = area.world
	actor.position = at*area.world.CELL_PIXELS
	sources.add_child(actor)
	if angle!=0.:
		actor.pose_corpse(angle,casualties.size())
		actor.ragdoll_left_hand_pos = Vector2(3,2)
		actor.ragdoll_right_hand_pos = Vector2(-2,-1)
		actor._apply_ragdoll_transforms()
	else:
		# Sample the existing prone breathing pose without movement or bleed-out.
		injured = actor
		actor.body_pivot.hide()
		actor.left_leg.hide()
		actor.right_leg.hide()
		actor.wounded_crawl = CREW.WOUNDED_CRAWL.new(actor,Vector2.LEFT,area.world)
		actor.wounded_crawl.hold_at_end = true
		actor.wounded_crawl.age = CREW.WOUNDED_CRAWL.DURATION
		actor.wounded_crawl.advance(actor,area.world,0.)
	casualties.append(actor)
	var bridge: Node3D = area.world._spawn_depth_bridge(actor,[^"CharacterVisual"])
	bridge.reparent(self,true)
	bridge.ground_surface_height = .025

func _process(delta: float) -> void:
	if is_instance_valid(injured) and is_visible_in_tree():
		injured.wounded_crawl.advance(injured,area.world,delta)

func arm(solved: bool) -> void:
	# Arm runs once on entry, never from a forklift retry.
	for actor in casualties:
		var side := Vector2.RIGHT if actor.character_visual.rotation>0. else Vector2.LEFT
		var under_coat := side*7.+Vector2.UP*(13. if actor.dead else 5.)
		area.world.spawn_death_blood_pool(actor.global_position+under_coat,0,.50 if actor.dead else .35,false,side)
	road.reset(0)
	block("Jam",not solved)
	if solved:
		truck.visual.hide()
		raised = true
		crate_x = HOOK_X+PARK
		hoisted = 1.
		dropped = true
		rack.show()
		block("SpilledRack",true)
		_pose_crane()
		return
	route([Vector3(34.3,34,90),Vector3(31.4,37.7,180),Vector3(31.51,42.,180),Vector3(30.72,45.8,90),Vector3(26.1,45.8,90)])

# Construct the real truck with the region. The parked and occupied finishes can
# both be rendered behind the chapter loading screen without a live driver.
func _prepare_truck() -> void:
	var model := TRUCK.MODEL.new()
	model.apply_service_finish()
	model.rotation.y = -PI*.5
	model.position = Vector3(FORK.x,0.,FORK.y)
	area.floor_root.add_child(model)
	area.cutout.register_tree(model,true)
	truck = TRUCK.new()
	truck.name = "RescueForklift"
	truck.configure(area.world,model,0.)
	area.physics_root.add_child(truck)
	var bay = get_parent()
	truck.target = bay.barriers.RescueGate.body
	truck.struck.connect(bay._break_gate)
	truck.set_active(false)

func reset_truck() -> void:
	area.forklift = truck
	road.reset(get_parent().retries)
	truck.reset_at(FORK)
	driving = false
	route([Vector3(21.05,45.2,0),Vector3(21.05,39.,0),Vector3(21.05,31.,0)])

func _strike(point: Vector2,feet: Vector2) -> void:
	area.aftershock.hit(point,feet,1.28)
	area.aftershock.dust_at(Vector3(point.x,.3,point.y),false)
	area.world.request_camera_impulse(&"heavy",point.direction_to(feet))
	area.world.SFX.play_world_sfx_3d(&"container_impact",to_global(Vector3(point.x,.25,point.y)),-4.,32.)

func run(delta: float,feet: Vector2) -> void:
	if not dropped and feet.y>36.85:
		dropped = true
		rack.show()
		block("SpilledRack",true)
		falling = 0.
	if falling>=0.:
		falling += delta
		var f := minf(1.,falling/.52)
		rack.position.y = 3.1*(1.-f*f)
		rack.rotation.z = -.19*(1.-f)
		if f>=1.:
			falling = -1.
			_strike(Vector2(33.8,42.8),feet)
	if not raised:
		_crane(delta,feet)
		return
	if not is_instance_valid(truck) or truck.parked: return
	if driving!=is_instance_valid(truck.driver):
		driving = not driving
		if driving:
			route([Vector3(17.63,31.4,180),Vector3(18.3,38.3,-140),Vector3(22.1,45.4,-135),
				Vector3(25.25,53.6,180),Vector3(40.4,45.7,0)])
	road.advance(delta,feet)

func _pose_crane() -> void:
	load_mesh.position.x = crate_x
	var lift := .89 if raised else 1.05*hoisted
	hoist.position.x = crate_x
	spool.position = hoist.position
	load_mesh.position.y = lift
	magnet.position.y = -1.42+lift
	chain.position.y = magnet.position.y*.5
	chain.scale.y = -magnet.position.y
	var m := RACK_ART.materials()
	magnet_pilot.material_override = m.beacon_green if engaged or raised else m.beacon_red
	for led in rail_lamps:
		var offset := led.position.x-HOOK_X
		var lit := signf(crate_x-HOOK_X)==signf(offset) and absf(crate_x-HOOK_X)+.54>absf(offset)
		led.material_override = m.beacon_green if lit else SIGNAL.lens(SIGNAL.DARK,0.)
	lever.rotation.z = -tilt*.65
	for i in buttons.size():
		buttons[i].material_override = m.beacon_green if raised or tilt*(i*2.-1.)>.025 else SIGNAL.lens(SIGNAL.WAIT,.57)

func stop_crane() -> void:
	if not engaged: return
	engaged = false
	spool.stop()
	tilt = 0.
	_pose_crane()
	if is_instance_valid(area.world) and is_instance_valid(area.world.player):
		area.world.player.clear_scripted_locomotion()
		area.world.player.set_attacking_enabled(attack_before)

func _present_handle(head: Vector2, _continuous: bool) -> void:
	if not is_instance_valid(key_hint):
		key_hint = CONTROL_HINT.new()
		key_hint.name = "PassageHandle"
		area.world.ui_layer.add_child(key_hint)
	(key_hint as CONTROL_HINT).present_crane_above(head,pressed(),Input.get_axis(&"move_left",&"move_right"))

func _crane(delta: float,feet: Vector2) -> void:
	var near := feet.y>DESK.y+.4 and feet.distance_to(DESK+Vector2(0,1.))<1.24
	var holding := prompt(near) and pressed()
	if not holding:
		stop_crane()
		return
	if not engaged:
		engaged = true
		attack_before = area.world.player.attacking_enabled
		area.world.player.set_attacking_enabled(false)
		area.world.player.set_scripted_locomotion(Vector2.UP,0.)
		MECH.cue(self,&"Control",MECH.LOCK,lever.position,-12.,15.)
	tilt = Input.get_axis(&"move_left",&"move_right")
	var moving := hoisted<1. or absf(tilt)>.01
	if moving and not spool.playing: spool.play()
	elif not moving: spool.stop()
	hoisted = move_toward(hoisted,1.,delta*2.65)
	if hoisted>=1.:
		crate_x = clampf(crate_x+tilt*delta*4.05,HOOK_X-PARK,HOOK_X+PARK)
	if absf(crate_x-HOOK_X)>=PARK-.001:
		raised = true
		stop_crane()
		prompt(false)
		block("Jam",false)
		_strike(Vector2(crate_x,CARGO.get_center().y),feet)
		reset_truck()
	else:
		_pose_crane()

func _exit_tree() -> void:
	stop_crane()
	super._exit_tree()
