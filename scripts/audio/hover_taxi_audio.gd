extends RefCounted

# Same propulsor recordings across the night ride, garage, rescue and chase.
const LIFT := preload("res://sfx/chapter18/hover_lift.res")
const THRUST := preload("res://sfx/chapter18/hover_thrust.res")
const BURST := preload("res://sfx/chapter18/boost_burst.res")
const REAR := Vector3(0.0, .22, -1.52)
const FRONT := Vector3(0.0, .22, 1.36)


static func mount(parent: Node3D, title: StringName, stream: AudioStream, at: Vector3,
		db: float, reach := 30.0, unit := 6.0) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.name = title
	voice.stream = stream
	voice.position = at
	voice.bus = &"SFX"
	voice.volume_db = db
	voice.max_db = db
	voice.max_distance = reach
	voice.unit_size = unit
	voice.panning_strength = 1.28
	parent.add_child(voice)
	return voice


# Reuse a softer, lower air pulse for the front thrusters during deceleration.
static func brake(cab: Node3D, title: StringName, reach := 30.0, unit := 6.0) -> AudioStreamPlayer3D:
	var voice := mount(cab, title, BURST, FRONT, -17.0, reach, unit)
	voice.pitch_scale = .78
	return voice
