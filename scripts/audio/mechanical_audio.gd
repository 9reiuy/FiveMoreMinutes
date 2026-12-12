extends RefCounted
## Mechanisms own their voices, including during a subviewport transition.
const ROLLER_UP := preload("res://sfx/mechanics/roller_up.res")
const ROLLER_DOWN := preload("res://sfx/mechanics/roller_down.res")
const RAIL_OPEN := preload("res://sfx/mechanics/rail_open.res")
const RAIL_CLOSE := preload("res://sfx/mechanics/rail_close.res")
const HANDLE_OPEN := preload("res://sfx/mechanics/handle_open.res")
const HANDLE_CLOSE := preload("res://sfx/mechanics/handle_close.res")
const CATCH := preload("res://sfx/mechanics/catch.res")
const LOCK := preload("res://sfx/mechanics/rail_lock.res")


static func ear(host: Node) -> Node3D:
	var view := host.get_viewport()
	var listener := view.get_audio_listener_3d()
	return listener if listener != null else view.get_camera_3d()


static func voice(host: Node, label: StringName, clip: AudioStream, offset: Vector3,
		db: float, reach := 22.0, channel: StringName = &"SFX") -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.name = label
	v.stream = clip
	v.bus = channel
	v.position = offset
	v.volume_db = db
	v.max_db = db
	# Linear range falloff without a gain spike at the handle or inside the cab.
	v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	v.max_distance = reach
	v.panning_strength = 1.22
	v.max_polyphony = 1
	host.add_child(v)
	return v


## One reusable transport per moving part. Reversing cuts the previous end stop.
static func cue(host: Node3D, label: StringName, clip: AudioStream, offset: Vector3,
		db: float, reach := 22.0, pitch := 1.0) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree() or not host.is_visible_in_tree():
		return
	var v := host.get_node_or_null(NodePath(label)) as AudioStreamPlayer3D
	if v == null:
		v = voice(host, label, clip, offset, db, reach)
	else:
		v.stop()
		v.stream = clip
		v.position = offset
		v.volume_db = db
		v.max_db = db
		v.max_distance = reach
	v.pitch_scale = pitch
	v.play()


static func rail(frame: Node3D, opening: bool, at: Vector3, seconds: float, db: float) -> void:
	if seconds <= 0.05:
		return
	var clip := RAIL_OPEN if opening else RAIL_CLOSE
	cue(frame, &"DoorRail", clip, at, db, 24.0, clampf(0.34 / seconds, 0.75, 1.25))
