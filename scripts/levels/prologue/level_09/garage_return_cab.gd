extends Node3D
## Shared rescue cab for 0-9 with independent left/right gullwing doors,
## Employee_men_32x32 co-pilot sprite, continuous hover-bobbing, and smooth
## seat-to-sill-to-floor anchors for both driver (P2) and passenger (Employee).

const RescueTaxi := preload("res://scripts/levels/prologue/rescue_taxi.gd")
const Driver := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd")
const SheetActor := preload("res://scripts/story/sheet_actor_3d.gd")

const HOVER_CLEARANCE := 0.20
const DOOR_OPEN_POSE := 1.60
const SIT_SECONDS := 0.64
const HOVER_BOB_AMPLITUDE := 0.068
const HOVER_BOB_FREQ := 2.35

var art: RescueTaxi
var driver: Driver
var employee: SheetActor
var passenger_stand: Vector3
var passenger_sill: Vector3
var passenger_seat: Vector3
var driver_stand: Vector3
var driver_sill: Vector3
var driver_seat_local: Vector3
var employee_seated := false

var hover_enabled := true
var hover_dip := 0.0
var drift_roll := 0.0
var drift_pitch := 0.0
var steering_input := 0.0

var _door: AnimationPlayer
var _driver_door: AnimationPlayer
var _door_fraction := -1.0
var _driver_door_fraction := -1.0
var _seat_start: Vector3
var _seat_age := 0.0
var _previous_drive := 0.0
var _headlights: SpotLight3D
var _hover_underglow: OmniLight3D
var _base_art_y := 0.0
var _hover_clock := 0.0
var _hover_offset_y := 0.0


func _ready() -> void:
	art = RescueTaxi.new()
	art.name = "TaxiArt"
	add_child(art)
	_base_art_y = HOVER_CLEARANCE - art.hull_bounds.position.y
	art.position.y = _base_art_y

	driver = Driver.new()
	driver.name = "Driver"
	art.add_child(driver)
	driver_seat_local = driver.seat_hip

	_door = art.model.find_children("*", "AnimationPlayer", true, false).front() as AnimationPlayer
	_setup_independent_driver_door()
	_door.play(&"PassengerDoor")
	set_passenger_door(0.0)
	_door.pause()
	set_driver_door(0.0)

	var p_foot := art.model.find_child("Passenger_Foot_Anchor", true, false) as Node3D
	passenger_sill = to_local(art.model.to_global(Vector3(-1.02, 0.38, 0.22)))
	passenger_stand = Vector3(passenger_sill.x - 0.62, 0.012, passenger_sill.z + 0.06)
	driver_sill = to_local(art.model.to_global(Vector3(1.02, 0.38, 0.22)))
	driver_stand = Vector3(driver_sill.x + 0.62, 0.018, driver_sill.z + 0.06)

	# Keep the seated 32x32 Employee aligned with P2 inside the curved passenger glazing.
	var seat_ref := art.to_local(p_foot.global_position) if p_foot != null else Vector3(-0.32, -0.14, -0.10)
	passenger_seat = Vector3(seat_ref.x + 0.08, -0.15, -0.09)

	employee = SheetActor.new()
	employee.name = "CompanyEmployee"
	employee.sheet_kind = SheetActor.SheetKind.EMPLOYEE_MEN
	employee.externally_driven = true
	employee.pixel_shadow_enabled = true
	art.add_child(employee)
	employee.top_level = true
	employee.global_position = to_global(passenger_stand)

	_headlights = SpotLight3D.new()
	_headlights.name = "HeadlightSpill"
	_headlights.transform = Transform3D(Basis.looking_at(Vector3(0.0, -0.2, 1.0)), Vector3(0.0, 0.53, 1.73))
	_headlights.light_color = Color("e3e3cb")
	_headlights.light_energy = 2.2
	_headlights.spot_range = 11.0
	_headlights.spot_angle = 32.0
	_headlights.shadow_enabled = true
	_headlights.light_volumetric_fog_energy = 0.32
	art.add_child(_headlights)

	# Subtle cyan hover-thruster spill under the hull so parked hover elevation reads clearly from top-down.
	_hover_underglow = OmniLight3D.new()
	_hover_underglow.name = "HoverUnderglow"
	_hover_underglow.position = Vector3(0.0, art.hull_bounds.position.y + 0.08, 0.0)
	_hover_underglow.light_color = Color("5ad8ff")
	_hover_underglow.light_energy = 0.72
	_hover_underglow.omni_range = 3.4
	_hover_underglow.omni_attenuation = 1.4
	art.add_child(_hover_underglow)


func _setup_independent_driver_door() -> void:
	if _door == null or not _door.has_animation(&"Gullwing"):
		return
	var source_anim := _door.get_animation(&"Gullwing")
	var left_anim := source_anim.duplicate(true) as Animation
	for idx in range(left_anim.get_track_count() - 1, -1, -1):
		var tpath := str(left_anim.track_get_path(idx))
		if "Right" in tpath:
			left_anim.remove_track(idx)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"DriverDoor", left_anim)
	_driver_door = AnimationPlayer.new()
	_driver_door.name = "DriverDoorPlayer"
	_driver_door.root_node = _door.root_node
	_door.get_parent().add_child(_driver_door)
	_driver_door.add_animation_library(&"", lib)
	_driver_door.play(&"DriverDoor")
	_driver_door.seek(0.0, true)
	_driver_door.pause()


func reset(camera: Camera3D) -> void:
	_hover_clock = 0.0
	_hover_offset_y = 0.0
	hover_dip = 0.0
	drift_roll = 0.0
	drift_pitch = 0.0
	steering_input = 0.0
	hover_enabled = true
	art.position.y = _base_art_y
	art.rotation = Vector3.ZERO
	driver.seat_hip = driver_seat_local
	driver.show()
	set_passenger_door(0.0)
	set_driver_door(0.0)
	set_employee_seated(false)
	employee.show()
	employee.face_right = false
	employee.face_away = false
	employee.eyes = SheetActor.Eyes.AUTO
	employee.global_position = to_global(passenger_stand)
	employee.reset_pose()
	employee.play(&"stand")
	_previous_drive = 0.0
	driver.reset_pose(camera)
	present(camera, 0.0, 0.0)
	reset_physics_interpolation()
	employee.reset_physics_interpolation()


func set_passenger_door(fraction: float) -> void:
	var opening := clampf(fraction, 0.0, 1.0)
	if is_equal_approx(opening, _door_fraction):
		return
	_door_fraction = opening
	if _door != null:
		_door.seek(DOOR_OPEN_POSE * opening, true)


func set_driver_door(fraction: float) -> void:
	var opening := clampf(fraction, 0.0, 1.0)
	if is_equal_approx(opening, _driver_door_fraction):
		return
	_driver_door_fraction = opening
	if _driver_door != null:
		_driver_door.seek(DOOR_OPEN_POSE * opening, true)


func get_passenger_door_fraction() -> float:
	return maxf(0.0, _door_fraction)


func get_driver_door_fraction() -> float:
	return maxf(0.0, _driver_door_fraction)


func get_hover_offset_y() -> float:
	return _hover_offset_y


func get_employee_seat_world() -> Vector3:
	return art.to_global(passenger_seat)


func get_driver_seat_world() -> Vector3:
	return art.to_global(driver_seat_local)


func set_employee_seated(seated: bool, instant: bool = false) -> void:
	if employee_seated == seated and not (seated and instant):
		return
	employee_seated = seated
	if seated and instant:
		employee.top_level = false
		employee.position = passenger_seat
		_seat_start = passenger_seat
		_seat_age = SIT_SECONDS
		employee.face_right = false
		employee.face_away = false
		employee.reset_pose()
		employee.play(&"sit")
		employee.set_cabin_clip_enabled(true)
		employee.advance(0.0)
		employee.reset_physics_interpolation()
		return
	var pose := employee.global_transform
	employee.top_level = not seated
	employee.global_transform = pose
	if seated:
		_seat_start = employee.position
		_seat_age = 0.0
		employee.play(&"sit_down", SIT_SECONDS)
		employee.set_cabin_clip_enabled(true)
	else:
		employee.set_cabin_clip_enabled(false)
		employee.reset_pose()
		employee.play(&"stand")
	employee.reset_physics_interpolation()


func present(camera: Camera3D, delta: float, drive: float) -> void:
	var throttle := clampf(drive, 0.0, 1.0)
	_hover_clock += delta
	if hover_enabled:
		var hover_scale := lerpf(1.0, 0.35, throttle)
		_hover_offset_y = (sin(_hover_clock * HOVER_BOB_FREQ) * HOVER_BOB_AMPLITUDE
			+ sin(_hover_clock * HOVER_BOB_FREQ * 2.0 + 0.6) * 0.015) * hover_scale
		var idle_pitch := sin(_hover_clock * 1.65) * 0.013 * hover_scale
		var idle_roll := cos(_hover_clock * 1.95) * 0.015 * hover_scale
		art.position.y = _base_art_y + _hover_offset_y + hover_dip
		art.rotation.x = drift_pitch + idle_pitch
		art.rotation.z = drift_roll + idle_roll
		if is_instance_valid(_hover_underglow):
			_hover_underglow.light_energy = (0.62 + 0.24 * (0.5 + 0.5 * sin(_hover_clock * HOVER_BOB_FREQ))) * (1.0 + throttle * 1.15)
	else:
		_hover_offset_y = 0.0
		art.position.y = _base_art_y + hover_dip
		art.rotation.x = drift_pitch
		art.rotation.z = drift_roll

	var acceleration := clampf((throttle - _previous_drive) * 5.0, -1.0, 1.0)
	driver.present(camera, delta, steering_input, Vector2(steering_input * 0.55, acceleration), Vector2(maxf(0.0, -acceleration), throttle))
	_previous_drive = throttle
	_headlights.light_energy = lerpf(2.2, 3.6, throttle)

	var cabin_from_world := art.global_transform.affine_inverse()
	driver.constrain_to_cabin(cabin_from_world)

	if employee_seated:
		var forward := global_basis.z.normalized()
		employee.face_right = false
		employee.face_away = camera.global_basis.z.dot(forward) < -0.45
		if _seat_age < SIT_SECONDS:
			var used := minf(delta, SIT_SECONDS - _seat_age)
			_seat_age += used
			employee.position = _seat_start.lerp(passenger_seat, smoothstep(0.0, SIT_SECONDS, _seat_age))
		employee.constrain_to_cabin(cabin_from_world)
	employee.advance(delta)
	employee.align_to_camera(camera)
