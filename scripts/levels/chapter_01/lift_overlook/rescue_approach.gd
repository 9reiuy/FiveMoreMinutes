extends Node3D
## One inbound flight in CivicPlateau metres. Clocked by the lift, never looped.
const TAXI := preload("res://art/h06_upper_dock/rescue_taxi.res")
const DRIVER := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd")
const CARGO := preload("res://scripts/levels/chapter_01/rescue_taxi_cargo.gd")
const EXHAUST := preload("res://scripts/levels/taxi_boost_exhaust.gd")
const AIR := preload("res://scripts/levels/chapter_01/exterior_air_traffic.gd")
const FACADE := preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const HARDWARE := preload("res://scripts/levels/chapter_01/lift_overlook/hardware.gd")
const LAMP := Vector3(.3041, .6581, -1.577)
# Lift clock seconds, positions and tangents (m/s). Skim the lower edge of
# the shot, follow the viaduct, then turn behind the upper terminal.
const ROUTE := [
	[7., Vector3(439, 504, 906), Vector3(-4., .7, -1.)],
	[9., Vector3(430, 500, 903), Vector3(-5.4, -4.7, -4.)],
	[11., Vector3(415, 481, 885), Vector3(-11., -16., -16.)],
	[13., Vector3(375, 431, 841), Vector3(-30., -29., -23.)],
	[15., Vector3(290, 364, 785), Vector3(-53., -38., -36.)],
	[17., Vector3(174, 285, 695), Vector3(-59., -32., -49.)],
	[19., Vector3(59, 247, 600), Vector3(-56., -13., -43.)],
	[21.5, Vector3(-59, 228, 508), Vector3(-27., -2., -35.)],
	[23., Vector3(-80, 221, 452), Vector3(-3., -9., -37.)],
	[25., Vector3(-78, 186, 384), Vector3(0., -16., -30.)],
	[28., Vector3(-86, 155, 321), Vector3(-4., -5., -11.)],
]

var body: Node3D
var driver: DRIVER
var seat: Node3D
var plume: EXHAUST
var streak: MeshInstance3D
var roof_glint: MeshInstance3D
var last_age := -1.

func install(traffic: AIR) -> void:
	name = "InboundRescueTaxi"
	body = TAXI.instantiate()
	add_child(body)
	var doors := body.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
	CARGO.load_trunk(body, doors)
	for clip in [&"Gullwing", &"PassengerDoor"]:
		doors.play(clip)
		doors.seek(0., true)
		doors.pause()
	seat = Node3D.new()
	seat.position.y = .954
	body.add_child(seat)
	driver = DRIVER.new()
	driver.name = "Protagonist2Driver"
	seat.add_child(driver)
	driver.configure_story_seat(Vector3(.317, -.081, -.075))
	plume = EXHAUST.mount(body, Vector3(.25, .396, -1.570), EXHAUST.FLIGHT_SPILL_RANGE)
	_lights(traffic)
	hide()

func _lights(traffic: AIR) -> void:
	# The fill travels only a few metres with the cab, far from the city facades.
	var key := OmniLight3D.new()
	key.position = Vector3(2.25, 3.1, .7)
	key.light_color = Color("ffebce")
	key.light_energy = 4.6
	key.light_volumetric_fog_energy = 0.
	key.omni_range = 5.6
	add_child(key)
	for side in [-1., 1.]:
		FACADE._pinpoint_star(self, Vector3(.38 * side, .49, 1.67), .84, Color("ffedcf"), side)
		FACADE._pinpoint_star(self, Vector3(LAMP.x * side, LAMP.y, LAMP.z), 1., Color("ff4221"), side)
	var cone := Node3D.new()
	cone.position = Vector3(0., .49, 1.66)
	cone.rotation = Vector3(.07, PI, 0.)
	add_child(cone)
	HARDWARE.attach_beam_cone(cone, Color("f7e1bd"), 9., .36, 1.52, .055, 1.2)
	streak = MeshInstance3D.new()
	streak.mesh = traffic._make_light_ribbons()
	var finish := AIR.TAIL_LIGHT.duplicate() as ShaderMaterial
	finish.set_shader_parameter(&"ribbon_energy", 1.55)
	finish.set_shader_parameter(&"ribbon_width", 1.36)
	streak.material_override = finish
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak.custom_aabb = AABB(Vector3(-7, -12, -27), Vector3(14, 25, 32))
	streak.set_instance_shader_parameter(&"tail_lamp", LAMP)
	add_child(streak)
	FACADE._pinpoint_star(self, Vector3(0., 1.75, 0.), 1., Color("ffac30"), 0.)
	roof_glint = get_child(-1) as MeshInstance3D

static func _pose(t: float) -> Transform3D:
	var i := 0
	while i < ROUTE.size()-2 and t > ROUTE[i+1][0]:
		i += 1
	var a: Array = ROUTE[i]
	var b: Array = ROUTE[i+1]
	var dt: float = b[0]-a[0]
	var u := clampf((t-a[0])/dt, 0., 1.)
	var p: Vector3 = a[1]
	var q: Vector3 = b[1]
	var c1: Vector3 = p + a[2] * (dt/3.)
	var c2: Vector3 = q - b[2] * (dt/3.)
	var forward := p.bezier_derivative(c1, c2, q, u)
	forward.y *= .26
	var turn := smoothstep(18.5, 21.6, t) - smoothstep(21.6, 24.8, t)
	var roll := .08 * (smoothstep(9., 10.8, t) - smoothstep(10.8, 13.3, t)) + .21 * turn
	var basis_fwd := Basis.looking_at(forward, Vector3.UP, true)
	return Transform3D(basis_fwd.rotated(basis_fwd.z, roll), p.bezier_interpolate(c1, c2, q, u))

func advance(age: float) -> void:
	if age < ROUTE[0][0] or age > ROUTE[-1][0]:
		if visible:
			hide()
			plume.reset()
		last_age = -1.
		return
	if age == last_age:
		return
	var dt := clampf(age-last_age, 0., .05)
	transform = _pose(age)
	if last_age < 0.:
		show()
		reset_physics_interpolation()
	last_age = age
	plume.set_power(.24 + .61 * smoothstep(11.5, 14., age) - .61 * smoothstep(18., 23., age))
	var inv := transform.inverse()
	var middle := inv * _pose(age - .116)
	var previous := inv * _pose(age - .232)
	var stern := Vector3(0., LAMP.y, LAMP.z)
	streak.set_instance_shader_parameter(&"half_offset", middle * stern)
	streak.set_instance_shader_parameter(&"end_offset", previous * stern)
	streak.set_instance_shader_parameter(&"half_axle", middle.basis.x * LAMP.x)
	streak.set_instance_shader_parameter(&"end_axle", previous.basis.x * LAMP.x)
	var camera := get_viewport().get_camera_3d()
	if camera:
		# Hold a tiny glint on the amber roof light as the taxi recedes.
		var width := .42 + .032 * camera.global_position.distance_to(global_position)
		roof_glint.scale = Vector3(width, width, 1.)
		driver.constrain_to_cabin(seat.global_transform.affine_inverse())
		driver.present(camera, dt, -transform.basis.x.y * 3., Vector2.ZERO, Vector2(.7, 0.))
		driver._body.global_basis = driver._body.global_basis.scaled(Vector3.ONE * .786)
