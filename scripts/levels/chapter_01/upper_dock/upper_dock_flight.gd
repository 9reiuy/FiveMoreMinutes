extends RefCounted
const E = preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_escape.gd")
const A = preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_art.gd")
const TOUCH = 26.06
const REVEAL = 26.74
const CREST = 28.42
const SEAT = 27.88
const SHUT = 29.49
const REVERSE = 30.20
const LEAVE = 30.79
const CLEAR = LEAVE+1.94
const HOME = Vector3(24.89,-9.53,-9.53)
const HOVER = .255
const EDGE = Vector3(21.49,.034,-8.25)
const SILL = Vector3(-.878,.452,.225)
var e:E
var cab:Node3D
var rim_light:OmniLight3D
var vent:OmniLight3D
var last_caption = -1

func setup(source):
	e=source
	cab=e.taxi
	e._driver_mount.position=Vector3(0,.954,0)
	# Bring the seated passenger's hips back from the pedal mark.
	e._passenger_foot.position.z-=.31
	rim_light=A._omni(cab,"WindshieldRim",Vector3(1.95,2.32,-.9),Color("ffb36a"),4.,4.63)
	vent=A._omni(cab,"HoverSkirt",Vector3(0,-.12,-.72),Color("8af6ff"),1.47,2.75)
	e._laser_sound.position=Vector3(3.0,.72,-8.25)
	e._door_sound.position=Vector3(-.72,.95,.13)
	e._headlights.light_volumetric_fog_energy=1.72
	e._headlight_glare.light_energy=0.
	e._headlight_glare.hide()

func reset():
	last_caption=-1
	e._caption_index=-1
	e._caption.hide()
	e._voice.clear_line()
	cab.hide()

func boarding_fraction(t:float) -> float:
	return smoothstep(SEAT-.77,SEAT,t)

func pose(t:float):
	e.boarding=t>=23.16
	e.seated=t>=SEAT
	# The catch is off screen. No hint of the rescue in the captions or lighting.
	var call_time = -1.
	if t>=15.47 and t<20.2:call_time=minf(t-15.47,E.OPTIMIZE_END+.2)
	e._present_caption(call_time)
	cab.visible=t>=REVEAL and t<CLEAR
	var rise = smoothstep(REVEAL,CREST,t)
	var speed = 4.*rise*(1.-rise)
	var elapsed = maxf(0.,t-CREST)
	var dt = clampf(t-LEAVE,0.,CLEAR-LEAVE)
	var bank = smoothstep(0.,1.34,dt)
	var h = lerpf(HOME.y,HOVER,rise)+.18*sin(6.7*elapsed)*exp(-2.84*elapsed)+.035*sin(3.6*elapsed)
	var p = Vector3(HOME.x-.28*rise,h,HOME.z+.48*rise)
	var turn = smoothstep(SHUT+.51,LEAVE+.68,t)
	var axis = Vector3(-.048*speed,-.62+.063*rise+.58*turn,.034*speed-.017*sin(elapsed*4.9)-.052*sin(PI*turn))
	if dt>0.:
		axis.y+=.41*bank
		axis.z-=.163*sin(bank*PI)
		axis.x-=.095*bank
		p+=Vector3(1.38,.84,5.17)*dt*dt
	cab.position=p
	cab.rotation=axis
	if not cab.visible:return
	if t<=REVEAL+.04:cab.reset_physics_interpolation()
	# Keep the moving reflection on the roof instead of the driver's face.
	var swing = smoothstep(SHUT,REVERSE,t)
	rim_light.position=Vector3(1.95,2.32,-.9).lerp(Vector3(2.25,2.43,-1.25),swing)
	rim_light.light_energy=4.-.31*swing
	rim_light.light_specular=1.-.947*swing
	var opening = 1.-smoothstep(SHUT,SHUT+.61,t)
	e._door_animation.seek(1.6*opening,true)
	e._tailgate.set_lift(.82*E.TAXI_CARGO.bounce_lift(elapsed)+.54*E.TAXI_CARGO.bounce_lift(dt-.21))
	e._tailgate.set_case_shift(-.81*bank)
	e._headlights.light_energy=13.1+7.*bank
	e._exhaust.light_energy=2.1+speed*4.2+7.8*bank
	e._engine.pitch_scale=.89+.21*speed+.27*bank
	e._thrust.pitch_scale=.85+.3*bank
	e._engine.volume_db=-22.+speed*3.+bank*6.
	e._thrust.volume_db=-30.+13.*smoothstep(LEAVE,LEAVE+.44,t)
	vent.light_energy=1.28+2.34*speed+bank*3.5

func feet(t:float) -> Vector3:
	var step = cab.to_global(SILL)
	if t<TOUCH:
		var s = clampf((t-23.16)/(TOUCH-23.16),0.,1.)
		var p = EDGE+Vector3(3.321*(s+.38*s*(1.-s)),5.21*s-14.322*s*s,.166*s)
		return p.lerp(step,smoothstep(.66,1.,s))
	var inside = boarding_fraction(t)
	return step.lerp(e._passenger_foot.global_position,inside)+Vector3.UP*(sin(PI*inside)*.14)

func driver(camera,delta,t):
	if not cab.visible:return
	if e._driver._expr_row>=0:e._driver.apply_story_expression(&"neutral",-1,false)
	e.present_driver(camera,delta,E.SEATED+maxf(0.,t-LEAVE))
	e._driver._body.global_basis=e._driver._body.global_basis.orthonormalized().scaled(Vector3.ONE*.786)
	e._driver._fx.hide()
	e._driver._body.position.x+=.077
	e._driver._body.position.y+=.114

func sounds(prev:float,t:float):
	if last_caption!=e._caption_index:
		e._voice.clear_line()
		if e._caption_index>=0:
			e._voice.begin_line(E.BLIPS.EMPLOYEE,e._caption_plain,true)
		last_caption=e._caption_index
	if prev<19.39 and t>=19.39:e._laser_sound.play()
	if prev<20.9 and t>=20.9:e._laser_sound.stop()
	if prev<REVEAL and t>=REVEAL:
		e._engine.play()
		e._thrust.play()
	if prev<CREST-.38 and t>=CREST-.38:e._brake.play()
	if prev<TOUCH and t>=TOUCH:e._sill_contact.play()
	if prev<SEAT and t>=SEAT:
		e._seat_contact.play()
	if prev<SHUT and t>=SHUT:
		e._door_sound.stream=E.DOOR_CLOSE
		e._door_sound.play()
	if prev<LEAVE and t>=LEAVE:e._launch.play()
	if prev<CLEAR and t>=CLEAR:
		e._engine.stop()
		e._thrust.stop()
