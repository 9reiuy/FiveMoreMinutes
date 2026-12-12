extends "res://scripts/levels/chapter_01/upper_dock/upper_dock.gd"

const QUAY = preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_gantry.gd")
const FLIGHT = preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_flight.gd")
const SPINE = preload("res://scripts/story/humanoid_spine.gd")
const MATTE = preload("res://scripts/ui/dialogue/cinematic_letterbox.gd")
const LANE = -8.25
const STAND = Vector3(3.05,.024,LANE)
const RIM = Vector3(21.49,.034,LANE)
const LAUNCH = 23.16
const WARMUP_TIMES := [FLIGHT.REVERSE + .30, FLIGHT.CREST, LAUNCH + .55, HOLD_START, SPOT_START + .25, 0.0]
var air = FLIGHT.new()
var focus := CameraAttributesPractical.new()
var shade:CanvasLayer
var screen_fade:ColorRect
var complete = false
var ready_for_take = false
var main_lamp
var night_rim
var key
var live = false
var matte_caption
var curtain

func continue_ride(incoming_speed:float,motor_position:float) -> void:
	live=true
	_switch_overlay(true)
	super.continue_ride(incoming_speed,motor_position)

func _switch_overlay(on:bool):
	for overlay in [shade,matte_caption,curtain]:
		overlay.visible=on

func _fit_type():
	var label = escape._caption
	var size_factor = maxf(get_window().get_visible_rect().size.y/360.,1.)
	escape._caption_base_size=roundi(size_factor*13)
	label.add_theme_font_size_override(&"normal_font_size",escape._caption_base_size)
	label.add_theme_font_size_override(&"bold_font_size",escape._caption_base_size)
	label.add_theme_constant_override(&"outline_size",roundi(2.*size_factor))
	label.offset_top=-52.*size_factor
	label.offset_bottom=-14.*size_factor
	if escape._caption_index>=0:escape._refresh_caption_bbcode()

func _ready() -> void:
	hall=QUAY.new()
	super._ready()
	escape._breach.hide()
	escape._breach.set_process(false)
	air.setup(escape)
	actor.selected_weapon_id=""
	actor._refresh_held_weapon_visual()
	focus.dof_blur_near_enabled=true
	focus.dof_blur_far_enabled=true
	camera.attributes=focus
	camera.far=2450
	# A window layer keeps the safe area independent of the game's render scale.
	shade=CanvasLayer.new()
	shade.set_meta(&"world_post_effect",true)
	shade.name="DockScope"
	shade.layer=97
	get_window().add_child(shade)
	var strips = MATTE.new()
	strips.set_framed(true,0.)
	shade.add_child(strips)
	var captions = escape._caption.get_parent()
	captions.reparent(shade)
	captions.layer=98
	captions.custom_viewport=get_window()
	matte_caption=captions
	_fit_type()
	get_window().size_changed.connect(_fit_type)
	if get_viewport()!=get_window():get_viewport().size_changed.connect(_fit_type)
	var fade = CanvasLayer.new()
	fade.layer=99
	curtain=fade
	shade.add_child(fade)
	screen_fade=ColorRect.new()
	screen_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fade.add_child(screen_fade)
	screen_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_fade.color=Color.BLACK
	_grading()
	live=standalone
	_switch_overlay(live)
	ready_for_take=true
	_restart()

func _exit_tree():
	if is_instance_valid(shade):
		_switch_overlay(false)
		shade.queue_free()

func _restart() -> void:
	complete=false
	super._restart()
	if ready_for_take:
		escape._breach.hide()
		air.reset()
		_apply_cue(0.)

func _grading():
	var sky = Sky.new()
	var veil = ShaderMaterial.new()
	veil.shader=preload("res://art/h06_lift_exterior/overlook_sky.gdshader")
	sky.sky_material=veil
	environment.sky=sky
	environment.background_mode=Environment.BG_SKY
	environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure=1.11
	environment.tonemap_white=6.2
	environment.ambient_light_color=Color("98b8c3")
	environment.fog_enabled=true
	environment.fog_mode=Environment.FOG_MODE_DEPTH
	environment.fog_depth_begin=42.
	environment.fog_depth_end=710.
	environment.fog_depth_curve=1.17
	environment.fog_light_color=Color("476961")
	environment.fog_light_energy=.68
	environment.fog_sky_affect=.07
	environment.volumetric_fog_sky_affect=.09
	environment.volumetric_fog_length=123.
	environment.volumetric_fog_density=.00136
	environment.volumetric_fog_temporal_reprojection_enabled=false
	environment.volumetric_fog_albedo=Color("91b8c7")
	environment.volumetric_fog_anisotropy=.49
	environment.glow_intensity=.97
	environment.glow_strength=1.12
	environment.glow_bloom=.033
	environment.glow_hdr_threshold=.91
	night_rim=DirectionalLight3D.new()
	night_rim.rotation_degrees=Vector3(-36.,143.,0.)
	night_rim.light_color=Color("98cbe1")
	night_rim.light_energy=.14
	night_rim.light_volumetric_fog_energy=.01
	night_rim.shadow_enabled=true
	night_rim.directional_shadow_max_distance=37.
	night_rim.shadow_bias=.15
	night_rim.shadow_normal_bias=1.08
	add_child(night_rim)
	var cross = ART._omni(self,"LipBounce",Vector3(22.3,2.14,-5.78),Color("ade2f5"),3.85,6.7)
	cross.light_volumetric_fog_energy=.04
	main_lamp=ART._omni(self,"ShaftRebound",Vector3.ZERO,Color("ffcc92"),1.8,7.2)
	main_lamp.light_volumetric_fog_energy=.15
	key=ART._omni(self,"SkylaneFill",Vector3.ZERO,Color("c8e5fa"),0,7.5)
	key.light_volumetric_fog_energy=.16

func _physics_process(delta:float) -> void:
	if complete:return
	if not standalone and Engine.time_scale>0: delta/=Engine.time_scale
	var prev = elapsed
	elapsed+=delta
	if prev<DOCK_LOCK-.16 and elapsed>=DOCK_LOCK-.16:
		MECHANICS.cue(hall.bridge,&"DoorRail",MECHANICS.RAIL_OPEN,Vector3.ZERO,-18.,48.,.8)
	if prev<DOCK_LOCK and elapsed>=DOCK_LOCK:_play(LATCH,-12.,.91,hall.bridge)
	if prev<DOCK_LOCK+.14 and elapsed>=DOCK_LOCK+.14:
		for gate in hall.gates:MECHANICS.rail(gate,true,Vector3.UP*.7,.36,-21.5)
	if prev<12.02 and elapsed>=12.02:
		for gate in hall.gates:MECHANICS.rail(gate,false,Vector3.UP*.7,.43,-20.)
	if prev<12.57 and elapsed>=12.57:_play(RELAY,-13.,.86,hall.wall_spots[0])
	if prev<13.53 and elapsed>=13.53:_play(RELAY,-10.5,1.1,hall.floods[0])
	_apply_cue(delta)
	air.sounds(prev,elapsed)
	if prev<LAUNCH and elapsed>=LAUNCH:_deck_steps.stop()
	if lift.speed>.01 or lift.travel_audio.playing:
		lift.update_travel_audio(0.,6.5*smoothstep(0.,1.4,elapsed))
	if prev<END_TIME and elapsed>=END_TIME:
		complete=true
		completed.emit()

func _apply_cue(delta:float) -> void:
	if not ready_for_take:return
	var t = elapsed
	var k = clampf(t/DOCK_START,0.,1.)
	var b = 1.-k
	var run = b*b*(ART.RISE_RUN*(1.+2.*k)-_entry_speed*k*DOCK_START)
	lift.speed=b*(6.*ART.RISE_RUN/DOCK_START*k+_entry_speed*(1.-3.*k))
	var shake = LIFT.shudder_offset(clampf((t-DOCK_START)/STOP_SHAKE_SECONDS,0.,1.),1.)
	var ride = Vector3(0,-run*LIFT.GUIDE_GRADE,run)
	carriage.position=ride+Vector3.UP*.17*shake
	hall.bridge.position.z=lerpf(-.99,-.186,smoothstep(DOCK_LOCK-.16,DOCK_LOCK+.31,t))
	var open = smoothstep(DOCK_LOCK+.14,WALK_START,t)*(1.-smoothstep(12.02,12.5,t))
	for i in hall.gates.size():hall.gates[i].position.x=(2.*i-1.)*(1.30+open*2.67)
	air.pose(t)
	var pos = PLAYER_ON_CAR.lerp(Vector3(-.42,.024,-2.41),smoothstep(WALK_START,11.86,t))
	pos=pos.lerp(STAND,smoothstep(11.29,13.26,t))
	if t>18.98:
		pos.x+=1.67*smoothstep(18.98,20.9,t)
		# Accelerate out of the recoil and keep forward speed into takeoff.
		var q = clampf((t-20.9)/(LAUNCH-20.9),0.,1.)
		pos.x=lerpf(pos.x,RIM.x,q*q*(1.83-.83*q))
	if t>=LAUNCH:pos=air.feet(t)
	player_position=pos+carriage.position
	hall.district.tick(t)
	hall.counterweight.position.x=22.42-3.91*smoothstep(6.,13.,t)
	_lens(t,ride,shake)
	_focus(t)
	for rider in riders:rider.align_to_camera(camera)
	_lamps(t)
	_rei(pos,t,delta)
	air.driver(camera,delta,t)
	crowd.visible=t>=12.4
	if crowd.visible:crowd.hold(delta,camera,t,player_position,escape.taxi.position)
	screen_fade.color=Color(0,0,0,maxf(1.-smoothstep(.015,.36,t),smoothstep(END_TIME-.53,END_TIME-.02,t)))

func _lamps(t):
	var dark = smoothstep(7.85,9.78,t)
	var reveal = smoothstep(13.55,14.91,t)
	var leap = smoothstep(21.,24.6,t)
	var outdoors = smoothstep(23.65,25.75,t)
	environment.ambient_light_energy=lerpf(lerpf(.136,.014,dark)+reveal*.055,.183,outdoors)
	environment.volumetric_fog_ambient_inject=.05+.05*reveal
	night_rim.light_energy=.15+outdoors*.40
	for lamp in hall.shaft_lights:lamp.light_energy=(1.-dark)*6.35
	main_lamp.position=carriage.position+Vector3(-2.46,3.27,5.8)
	main_lamp.light_energy=3.1*(1.-dark)
	main_lamp.visible=main_lamp.light_energy>.01
	var spot = smoothstep(12.57,12.72,t)
	for light in hall.wall_spots:
		light.light_energy=spot*ART.WALL_SPOT_ENERGY*(1.-.62*reveal)*(1.-leap)
		light.look_at(Vector3(minf(8.4,player_position.x),.51,LANE))
	hall.spot_lens.emission_energy_multiplier=2.4*spot*(1.-leap)
	for i in hall.floods.size():
		var lag = (2-i%3)*.24+float(i/3)*.11
		hall.floods[i].light_energy=smoothstep(13.55+lag,13.87+lag,t)*(6.3 if i%3==0 else 7.5)
	for lamp in hall.balcony:lamp.light_energy=7.25*reveal
	for i in hall.wake.size():hall.wake[i].light_energy=.28+.46*smoothstep(20.9+.21*i,21.34+.21*i,t)
	hall.light_panel.emission_energy_multiplier=1.85*reveal
	hall.monitor.emission_energy_multiplier=.26+reveal*.75
	if t<14.:
		key.light_color=Color("97bdd6")
		key.light_energy=1.17*smoothstep(7.87,9.68,t)*(1.-smoothstep(12.5,12.8,t))
		key.position=player_position+Vector3(-.9,2.37,-1.48)
	else:
		key.light_color=Color("c8e5fa")
		key.light_energy=2.9*smoothstep(FLIGHT.REVEAL,FLIGHT.CREST,t)*(1.-smoothstep(FLIGHT.LEAVE,FLIGHT.LEAVE+1.87,t))
		key.position=escape.taxi.position+Vector3(-1.43,3.8,3.4)

func _lens(t:float, ride:Vector3, shudder:float):
	var stop = smoothstep(6.7,10.53,t)
	var draw = smoothstep(10.65,13.3,t)
	var reveal = smoothstep(13.12,16.22,t)
	var compress = smoothstep(17.18,20.88,t)
	var sprint = smoothstep(21.13,23.12,t)
	var eye = ride+Vector3(5.1,9.25,18.5)
	var look = ride+Vector3(-.6,.85,5.35)
	eye=eye.lerp(Vector3(3.31,4.8,9.6),stop)
	look=look.lerp(Vector3(-.61,1.,2.9),stop)
	eye=eye.lerp(Vector3(5.30,3.4,-.26),draw)
	look=look.lerp(Vector3(2.87,1.0,LANE),draw)
	eye=eye.lerp(Vector3(9.92,11.04,10.4),reveal)
	look=look.lerp(Vector3(3.40,1.22,-10.13),reveal)
	eye=eye.lerp(Vector3(7.44,2.63,-2.54),compress)
	look=look.lerp(Vector3(4.62,.87,LANE),compress)
	var f = 47.5+reveal*6.1-compress*13.6+sprint*22.0
	if t>=20.87:
		eye.x+=sprint*12.96
		eye.y-=.77*sprint
		eye.z-=1.38*sprint
		look.x=lerpf(look.x,player_position.x+.58,smoothstep(20.87,21.54,t))
		look.x=lerpf(look.x,21.96,smoothstep(22.72,23.16,t))
		look.y+=.32*smoothstep(22.6,23.16,t)
	# Stay on the sill through free fall, the empty beat and the rising taxi.
	# Cut across the window once. The car, then the crowd, carry the shot.
	if t>=FLIGHT.REVERSE:
		eye=Vector3(34.2,3.05,-5.38)
		look=Vector3(20.4,1.70,-7.35)
		f=46.
	var cut = absf(camera.position.x-eye.x)>8.
	if not is_zero_approx(shudder) and bool(_settings.get_setting(&"screen_shake_enabled",true)):eye.y+=.124*shudder
	camera.look_at_from_position(eye,look)
	camera.fov=f
	if cut:camera.reset_physics_interpolation()

func _focus(t:float) -> void:
	# Focus distance is measured along the optical axis, including on the
	# oblique angles. The camera and its projection stay on the original path.
	var depth = -camera.to_local(player_position+Vector3.UP*.83).z
	var wide = smoothstep(13.05,15.75,t)*(1.-smoothstep(17.38,20.32,t))
	var close = smoothstep(17.65,20.41,t)
	var margin = lerpf(1.78,1.04,close)+3.55*wide
	var front = depth-margin
	var back = depth+margin*1.19
	var falloff = lerpf(14.,9.5,close)+6.*wide
	var amount = .041-.011*wide+.013*close
	if t>=FLIGHT.REVERSE:
		# Take the cut on the cabin. As the taxi clears the window, reveal
		# the first two ranks, keeping the far catwalk behind their eyeline.
		var rack = smoothstep(FLIGHT.LEAVE+.68,FLIGHT.LEAVE+1.57,t)
		var cab_depth = -camera.to_local(escape.taxi.position+Vector3.UP*1.1).z
		front=lerpf(cab_depth-1.65,11.9,rack)
		back=lerpf(cab_depth+1.37,16.15,rack)
		falloff=lerpf(10.3,14.8,rack)
		amount=lerpf(.057,.038,rack)
	elif t>22.15:
		# Do not chase Rei into the void. Hold the exit, then ease across
		# the threshold to the cabin without pulling onto the skyline.
		var lock = smoothstep(22.15,LAUNCH+.3,t)
		var boarding = smoothstep(FLIGHT.REVEAL,FLIGHT.CREST,t)
		front=lerpf(front,3.15+1.14*boarding,lock)
		back=lerpf(back,6.84+.86*boarding,lock)
		falloff=lerpf(falloff,29.,lock)
		amount=lerpf(amount,.044,lock)
	focus.dof_blur_near_distance=maxf(.2,front)
	focus.dof_blur_near_transition=maxf(3.5,front*.56)
	focus.dof_blur_far_distance=back
	focus.dof_blur_far_transition=falloff
	focus.dof_blur_amount=amount

func _rei(pos:Vector3,t:float,delta:float):
	var flying = t>=LAUNCH and t<FLIGHT.SEAT
	var jump = clampf((t-LAUNCH)/(FLIGHT.TOUCH-LAUNCH),0.,1.)
	var velocity2 = Vector2(pos.x-_last_walk.x,pos.z-_last_walk.z)*DISPLAY.PIXELS_PER_WORLD_CELL/maxf(delta,.001)
	_last_walk=pos
	if flying or escape.seated:velocity2=Vector2.ZERO
	actor.position=Vector2(player_position.x,player_position.z)*DISPLAY.PIXELS_PER_WORLD_CELL-actor.body_collision.position
	display.ground_surface_height=player_position.y+.165*air.boarding_fraction(t)
	display.actor_sprite.pixel_size=lerpf(1.,.63,smoothstep(FLIGHT.TOUCH-.4,FLIGHT.TOUCH,t))/32.
	actor.velocity=velocity2
	actor.last_move_direction=Vector2.UP
	var forward = Vector3(.1,0,-2.)
	if t>11.3: forward=forward.lerp(Vector3(-1.9,0,-.35),smoothstep(11.3,12.68,t))
	forward=forward.lerp(Vector3(1.87,0,.25),smoothstep(20.46,20.97,t))
	if t>=FLIGHT.SEAT:forward=escape.taxi.global_basis.z
	var p = player_position+Vector3.UP*.74
	var toward_camera = camera.global_position-p
	toward_camera.y=0.
	var dir = Vector2(forward.dot(camera.global_basis.x),forward.dot(toward_camera.normalized())).normalized()
	if t>=LAUNCH and t<FLIGHT.SEAT:
		dir=Vector2(1.,-.26).lerp(Vector2(1.,.48),smoothstep(25.4,26.16,t)).normalized()
	actor.set_meta(&"aim_direction_override",dir)
	actor._update_direction_animation(velocity2,delta,Vector2.INF if flying or escape.seated else velocity2)
	actor.left_leg.rotation=0.
	actor.right_leg.rotation=0.
	var tuck = smoothstep(LAUNCH-.22,LAUNCH,t)*(1.-smoothstep(LAUNCH,LAUNCH+.23,t))
	actor.body_pivot.position.y+=2.67*tuck
	if flying:
		var contact = smoothstep(FLIGHT.TOUCH-.2,FLIGHT.TOUCH+.17,t)
		var arc = sin(jump*PI)
		SPINE.sample(&"jump",SPINE.duration(&"jump")*(.27+.36*jump+.21*contact))
		var torso = SPINE.joint(&"chest")
		var left = SPINE.joint(&"foot_l")
		var right = SPINE.joint(&"foot_r")
		actor.body_pivot.position=actor.body_base_position+Vector2(torso.x,torso.y+3.18*contact)
		actor.body_pivot.rotation=torso.z+.26*arc+.15*contact
		actor.left_leg.position=actor.left_leg_base_position+Vector2(left.x-2.1*arc,left.y-arc*2.15)
		actor.right_leg.position=actor.right_leg_base_position+Vector2(right.x+2.4*arc,right.y+.84*arc)
		actor.left_leg.rotation=.65*arc
		actor.right_leg.rotation=-.37*arc
		actor.left_hand_part.position=actor.left_hand_base_position+Vector2(1.5-.33*arc,1.26-1.60*arc)
		actor.right_hand_part.position=actor.right_hand_base_position+Vector2(2.11*arc,-3.1*arc)
	elif escape.seated:
		actor._apply_driving_pose()
		# She has just landed in the passenger seat. Brace against the jamb
		# through the final lift, then settle both hands down into her lap.
		var brace = 1.-smoothstep(FLIGHT.SEAT+.09,FLIGHT.CREST+.44,t)
		actor.body_pivot.position.y+=4.55+2.65*brace
		actor.body_pivot.rotation=-.16*brace
		actor.left_hand_part.position=Vector2(-2.,7.).lerp(Vector2(-6.,1.),brace)
		actor.right_hand_part.position=Vector2(1.8,7.)
	display.shadow_proxy_enabled=t<LAUNCH
	display.visible=t<FLIGHT.CLEAR
	actor._update_player_blink(delta,delta)
	actor._update_visual_feedback()
	bangs.step_actor(delta)
