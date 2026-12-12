extends "res://scripts/levels/chapter_01/chapter_passage.gd"
## The platform stalls below the verge. Reveal the guarded feeder, then latch
## the local breaker once. The powered lift can finish while the player runs.
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const MECH := preload("res://scripts/audio/mechanical_audio.gd")
const DRIVE := preload("res://sfx/h06/lift_motor.res")
const STEP_A := preload("res://sfx/h06/freight_steel_step_1.res")
const STEP_B := preload("res://sfx/h06/freight_steel_step_2.res")
const ROOM_X := PLAN.LOWER.winch_well.position.x+8.5
const ROOM_Z := PLAN.LOWER.winch_well.position.y-9.5
const HANDLE := Vector2(ROOM_X+5.25,ROOM_Z+20.1)
const SECONDS := 1.75
const WATCH := preload("res://scripts/levels/chapter_01/service_power_yard.gd")
var watch: WATCH
const CONTROL_LOCK := preload("res://scripts/story/story_player_control_lock.gd")
const SUPPLY := preload("res://scripts/levels/chapter_01/power_shutter.gd")
var entrance := SUPPLY.new()
var cutaway: CONTROL_LOCK
var stalled := false
var rolling := false
enum Phase { STANDBY, REVEAL, CUT, FLANK, SWITCH, LIFT, OPEN }
var phase := Phase.STANDBY
var phase_age := 0.
var advance_was_down := false
var reserve_left := 0.
const RESERVE_SECONDS := 24.
const POST := "bridge_post"
const RELIEF := "bridge_relief"
const BOUNDS := Rect2(-45.38,9.63,52.5,22.2)
const DUTY := [[Vector2(-24.25,20.8),"lucille"],[Vector2(-18.0,13.22),"basic"]]
const RESPONSE := [[Vector2(ROOM_X-6.91,ROOM_Z+17.68),"lucille",&"engineer"],[Vector2(ROOM_X-6.95,ROOM_Z+19.35),"lucille"]]
const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const VOICE := preload("res://scripts/audio/dialogue_blips.gd")
const YARN := preload("res://scripts/story/yarn_script_runtime.gd")
var guard: EmployeeEnemy
var caption: SPEECH.BUBBLE
var blips: VOICE
var shout_age := 0.
var line := ""
var motor: AudioStreamPlayer3D
var deck := Node3D.new()
var panel := Node3D.new()
var indicator: OmniLight3D
var crossing_light: OmniLight3D
var bars: Array[MeshInstance3D] = []
var shadow := Node3D.new()
var flakes: Array[MeshInstance3D] = []
var mark: MeshInstance3D
var started := false
var travel := 0.
var age := 0.
var echo := -1.
var echoed := false
var crossing := -1.
var done := false

func build(host) -> void:
	area = host
	var fm := FREIGHT.materials()
	var gap: Rect2 = PLAN.LOWER.bridge_gap
	# The bridge raises from the well. Its blocking shape covers the entire span until the pawl catches.
	obstacle("BridgeWell",gap)
	add_child(deck)
	FREIGHT.build_grate_deck_mesh(deck,"MovingSpan",gap,FREIGHT.make_grate_material(false,gap.size,.3,false),0.,true,false)
	for side in [9.74,13.78]:
		M.box(deck,"Beam",Vector3(gap.size.x,.44,.24),Vector3(gap.get_center().x,-.16,side),fm.trench_steel)
		for i in 6:
			M.box(deck,"EdgeBands",Vector3(.55,.035,.27),Vector3(gap.position.x+.42+1.12*i,.07,side),fm.safety_yellow)
	for x in [gap.position.x+.16,gap.end.x-.16]:
		for z in [9.82,13.67]:
			M.box(self,"LiftRail",Vector3(.24,6.,.21),Vector3(x,-2.1,z),fm.steel_mid)
			M.box(self,"EndStop",Vector3(.27,.2,.25),Vector3(x,.95,z),fm.safety_yellow)
	M.box(self,"Sump",Vector3(gap.size.x,.3,gap.size.y),Vector3(gap.get_center().x,-5.4,gap.get_center().y),fm.trench_steel)
	light(Vector3(10.,-2.,11.7),Color("ff7136"),1.5,5.)
	rail(Rect2(2.35,9.48,20.65,.19),1.4)
	area._fixture_body("SwitchDesk",Rect2(ROOM_X+3.65,ROOM_Z+20.82,3.25,1.05))
	add_child(panel)
	panel.position = Vector3(HANDLE.x,1.,ROOM_Z+21.32)
	M.box(panel,"Winch",Vector3(2.81,.52,.94),Vector3.ZERO,fm.trench_steel)
	M.box(panel,"SafetyBand",Vector3(2.38,.13,.04),Vector3(0.,.04,-.45),fm.safety_yellow)
	for i in 6:
		bars.append(RACK_ART.indicator(panel,"Stop",Vector3(.248,.065,.17),Vector3(-.79+i*.32,.29,0.),SIGNAL.lens(SIGNAL.DARK,0.)))
	motor = MECH.voice(self,&"WinchDrive",DRIVE,Vector3(7.,0.,11.7),-14.,20.)
	indicator = SIGNAL.local_spill(light(Vector3(HANDLE.x,1.74,ROOM_Z+20.72),SIGNAL.WAIT,.32,2.05))
	light(Vector3(4.6,4.4,12.4),Color("9fc6e2"),2.55,8.)
	crossing_light = light(Vector3(10.,5.2,11.72),Color("b2d6ff"),4.,9.)
	light(Vector3(19.8,3.5,12.),Color("ffdb9c"),1.85,7.)
	# Shadow-only silhouette under the travelling service light. Nothing is drawn over the player.
	add_child(shadow)
	for i in 3:
		var size := [Vector3(2.1,.3,1.6),Vector3(.75,.5,3.4),Vector3(1.2,.65,1.1)][i] as Vector3
		var part := M.box(shadow,"LegShadow",size,Vector3(0.,0.,i*1.7),fm.trench_steel)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.hide()
	# The pool light fades under the leg, but both rims of the raised grate stay readable.
	for x in [7.6,13.65]:
		for z in [9.84,13.62]:
			M.box(deck,"GuideLight",Vector3(.54,.045,.095),Vector3(x,.112,z),area.fittings.lamp)
		light(Vector3(x,1.65,11.72),Color("ffcf96"),1.5,4.8).shadow_enabled = false
	for i in 14:
		var chip := M.box(self,"RustChip",Vector3(.075,.04,.15),Vector3.ZERO,fm.steel_mid if i%3 else fm.safety_yellow)
		chip.hide()
		flakes.append(chip)
	host._arrow(Vector3(-9.34,.048,11.37),90)
	mark = host.floor_root.get_child(-1)
	host._arrow(Vector3(15.2,.048,11.7),-90)
	host._arrow(Vector3(19.75,.048,12.2),180)
	add_child(entrance)
	entrance.build(self)
	_pose()

func fit_watchroom() -> void:
	worn_floor()
	watch = WATCH.new()
	watch.name = "BridgeControl"
	add_child(watch)
	watch.build(self)

func _pose() -> void:
	var t := clampf(travel/SECONDS,0.,1.)
	deck.position.y = -1.39*(1.-smoothstep(0.,1.,t))
	var powered := done or phase==Phase.LIFT
	entrance.set_supply(powered)
	mark.rotation.y = -PI*.5 if powered or phase==Phase.STANDBY else PI*.5
	for i in bars.size():
		bars[i].material_override = SIGNAL.lens(SIGNAL.READY,.48) if i+1<=t*6.+.001 else SIGNAL.lens(SIGNAL.DARK,0.)

func _step(clip: AudioStream, pos: Vector3) -> void:
	MECH.cue(self,&"GantryFoot",clip,pos,-6.,35.,.9)
	area.aftershock.hit(Vector2(pos.x,pos.z),area.world._feet(),.96)
	area.world.request_camera_impulse(&"heavy",Vector2.LEFT)

func _enter(next: Phase) -> void:
	phase = next
	phase_age = 0.

func _init_post() -> void:
	var w = area.world
	started = true
	done = w.staff_story.bridge_ready
	block("BridgeWell",not done)
	if done or w.staff_story.rail_power:
		entrance.raise_shutter(1.)
		block("SupplyEntrance",false)
		watch.set_door(1.)
		if done:
			_enter(Phase.OPEN)
			travel = SECONDS
			echoed = true
		else:
			_enter(Phase.SWITCH)
			show_hint("沿黄线去西南配电间复电",3.)
	else:
		show_hint("向右前往检修桥",2.5)
		block("WestLeaf",true)
	_pose()

func _alive(key: String) -> int:
	var count := 0
	for actor in area.world.warehouse_squads.get(key,[]):
		if is_instance_valid(actor) and not actor.dead: count += 1
	return count

func camera_offset(feet: Vector2) -> Vector3:
	# Show the stalled lift, cut across on the cable, then give control back
	# only once the camera is back over Rei. The lens never goes wide.
	var right := Vector3(3.18,0.,.14)
	var left := Vector3(lerpf(-8.25,-14.54,smoothstep(1.72,2.62,phase_age))-feet.x,0.,12.8-feet.y)
	var pan := right.lerp(left,smoothstep(.78,1.48,phase_age))
	return pan.lerp(Vector3(-1.1,0.,.57),smoothstep(2.87,3.67,phase_age))

func _reveal(feet: Vector2) -> void:
	if phase_age>=.36 and not stalled:
		stalled = true
		motor.stop()
		MECH.cue(self,&"Stalled",STEP_A,entrance.CALL,-8.,22.,.71)
		area.aftershock.hit(Vector2(7.12,11.74),feet,.48)
	if phase_age>=1.65 and not rolling:
		rolling = true
		MECH.cue(self,&"SupplyRoll",MECH.RAIL_CLOSE,Vector3(-12.4,1.,12.5),-4.,36.,.83)
	if rolling and entrance.opened<1.:
		entrance.raise_shutter(smoothstep(1.74,2.70,phase_age))
		if not entrance.roof.visible and not area.world.warehouse_squads.has(POST):
			show_hint("左侧卷帘门开了　沿电缆去配电间",2.8)
			area.world._spawn_warehouse_squad(POST,DUTY,BOUNDS,true,0.)
			_order_guard()
		if entrance.opened>=1.:
			block("SupplyEntrance",false)
			MECH.cue(self,&"SupplyCatch",MECH.LOCK,Vector3(-12.44,2.9,12.5),-6.,32.)
	if phase_age<3.67: return
	cutaway.release()
	cutaway = null
	_enter(Phase.CUT)
	reserve_left = RESERVE_SECONDS
	area.world._activate_warehouse_squad(POST,BOUNDS,false)
	_pose()

func _order_guard() -> void:
	# The sentry in the doorway gives the order, even as the nearer guard rushes out.
	var watchmen: Array = area.world.warehouse_squads.get(POST,[])
	for i in range(watchmen.size()-1,-1,-1):
		var sentry = watchmen[i]
		if not is_instance_valid(sentry) or sentry.dead: continue
		guard = sentry
		var layer := CanvasLayer.new()
		layer.layer = 70
		layer.custom_viewport = get_tree().root
		add_child(layer)
		caption = SPEECH.mount(layer,&"WatchOrder")
		blips = VOICE.new()
		add_child(blips)
		line = YARN.get_line_text(YARN.CHAPTER_ONE,&"Chapter1_01_HangarReturn",&"bridge_lock","守住电闸！别让她过桥！")
		caption.begin_caption(line,_anchor())
		blips.begin_line(VOICE.EMPLOYEE,line)
		break

func _anchor() -> Vector2:
	var cam: Camera3D = area.world.camera_3d
	var at: Vector2 = guard.global_position/area.world.CELL_PIXELS
	return SPEECH.to_canvas(cam.unproject_position(Vector3(at.x,2.12,at.y)),cam.get_viewport().get_visible_rect().size,get_tree().root.get_visible_rect().size,area.world)

func _order(delta: float) -> void:
	if not is_instance_valid(caption): return
	shout_age += delta
	# Drive fading on the same gameplay clock as the glyphs, including hit-stop.
	var end := 1.65 if is_instance_valid(guard) and not guard.dead else 1.25
	caption.modulate.a = smoothstep(0.,.075,shout_age)*(1.-smoothstep(end-.12,end,shout_age))
	if shout_age>=end:
		blips.clear_line()
		caption.dismiss(0.)
		caption.get_parent().queue_free()
		blips.queue_free()
		caption = null
		return
	var printed := mini(line.length(),ceili(shout_age*24.))
	if is_instance_valid(guard): caption.set_speaker_hud_position(_anchor())
	caption.set_typing_progress(1.,printed)
	blips.reveal(printed)

func _advance_post(delta: float, feet: Vector2) -> void:
	var w = area.world
	if phase==Phase.STANDBY:
		if feet.x<3.86 or feet.y<9.46 or w.player.dashing or w.player.vault_active: return
		_enter(Phase.REVEAL)
		cutaway = CONTROL_LOCK.new(w.player)
		cutaway.hold(true)
		show_hint("检修桥无电　升降台没有响应",1.16)
		MECH.cue(self,&"Trip",MECH.LOCK,entrance.CALL,-3.,24.,.65)
		motor.play()
	if phase==Phase.REVEAL:
		_reveal(feet)
		return
	if phase in [Phase.CUT,Phase.FLANK]:
		reserve_left = maxf(0.,reserve_left-delta)
	if phase==Phase.CUT and (feet.x< -23.6 or _alive(POST)<DUTY.size() or phase_age>3.6):
		_enter(Phase.FLANK)
		MECH.cue(self,&"WatchShutter",MECH.RAIL_CLOSE,Vector3(ROOM_X-5.65,1.,ROOM_Z+18.5),-5.,30.,1.16)
	if phase==Phase.FLANK:
		if barriers.WestLeaf.blocked:
			watch.set_door(smoothstep(.21,.83,phase_age))
			if phase_age<.83: return
			block("WestLeaf",false)
			w._spawn_warehouse_squad(RELIEF,RESPONSE,BOUNDS,true,0.)
			w._activate_warehouse_squad(RELIEF,BOUNDS,false)
			area.aftershock.hit(Vector2(ROOM_X-5.65,ROOM_Z+18.5),feet,.67)
		if _alive(POST)+_alive(RELIEF)==0:
			_enter(Phase.SWITCH)
			w.staff_story.rail_power = true
			w.staff_story.reserve_power = reserve_left>0.
			w.queue_story_checkpoint()
			MECH.cue(self,&"Unlock",MECH.LOCK,panel.position,-7.,24.,1.15)
			show_hint("封锁解除　西侧配电间 · 黄灯处复电",3.)
			_pose()
	if phase==Phase.SWITCH:
		var near := prompt(feet.distance_to(HANDLE)<2.15,true)
		if near:
			hold_caption.text = "复电"
			hold_caption.position.x = -hold_caption.get_minimum_size().x-2.
		if near and pressed() and not advance_was_down:
			_enter(Phase.LIFT)
			prompt(false)
			motor.position = panel.position
			motor.play()
			show_hint("沿绿灯返回检修桥" + ("　备用电已接入防火闸" if w.staff_story.reserve_power else ""),2.3)
			MECH.cue(self,&"Breaker",MECH.LOCK,panel.position,-5.,24.,.9)
			echo = SECONDS+.14
	if phase==Phase.LIFT:
		travel = minf(SECONDS,travel+delta)
		if travel>=SECONDS:
			_enter(Phase.OPEN)
			motor.stop()
			done = true
			MECH.cue(self,&"BridgeCatch",MECH.LOCK,Vector3(7.,.2,12.),-9.,25.)
			block("BridgeWell",false)
			w.staff_story.bridge_ready = true
			w.queue_story_checkpoint()
		_pose()

func _exit_tree() -> void:
	if cutaway!=null: cutaway.release()
	super._exit_tree()

func tick(delta: float, feet: Vector2) -> void:
	if not started: _init_post()
	if area.world.player.phone_input_locked or area.world.floor_transition_in_progress:
		prompt(false)
		advance_was_down = pressed()
		return
	age += delta
	phase_age += delta
	if not done: _advance_post(delta,feet)
	advance_was_down = pressed()
	_order(delta)
	watch.refresh(self)
	update_hint(delta)
	if echo>=0.:
		echo -= delta
		if echo<0.:
			_step(STEP_B,Vector3(8.8,3.,16.))
			echoed = true
	if done:
		if crossing<0. and feet.x>7.65 and feet.x<13.7:
			crossing = 0.
			shadow.show()
			_step(STEP_A,Vector3(11.,3.4,12.6))
		if crossing>=0. and crossing<1.2:
			crossing += delta
			shadow.position = Vector3(lerpf(14.,6.,smoothstep(0.,1.2,crossing)),2.7,10.1)
			shadow.rotation.y = -.28
			crossing_light.light_energy = 4.-2.8*sin(PI*minf(crossing/1.2,1.))
			for i in flakes.size():
				var fall := (crossing-float(i)*.042)*2.0
				var chip := flakes[i]
				chip.visible = fall>0. and fall<1.
				if chip.visible:
					chip.position = Vector3(8.+.43*i,2.8-2.75*fall*fall,10.35+fmod(float(i)*1.07,2.9))
					chip.rotation = Vector3(fall*4.,float(i),fall*9.)
			if crossing>=1.2: shadow.hide()
		return