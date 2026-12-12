extends RefCounted
## Short contacts live with their scene, so camera cuts and room teardown cannot orphan them.
const MECHANICS := preload("res://scripts/audio/mechanical_audio.gd")
const SFX := preload("res://scripts/audio/sfx_manager.gd")
const STRAIN := preload("res://sfx/contacts/coupling_strain.res")
const SHIFT := preload("res://sfx/contacts/coupling_shift.res")
const PICKUP := preload("res://sfx/contacts/phone_lift.res")
const RUNG := preload("res://sfx/contacts/ladder_rung.res")
const DISMOUNT := preload("res://sfx/contacts/forklift_exit.res")
const SILL := preload("res://sfx/contacts/taxi_sill.res")
const SEAT := preload("res://sfx/contacts/taxi_seat.res")
const COUNTER_JET := preload("res://sfx/contacts/counter_jet.res")
const LID := preload("res://sfx/contacts/tailgate_stop.res")
const CASE_STOP := preload("res://sfx/contacts/case_stop.res")
const STEEL := preload("res://sfx/footsteps/footstep_steel.res")


static func steps(host: Node, label: StringName, db: float, reach: float,
		surface: AudioStream = null) -> AudioStreamPlayer3D:
	if not surface:
		surface = SFX.build_footstep_randomizer()
	return MECHANICS.voice(host, label, surface, Vector3.ZERO, db, reach, &"Characters")


static func plant(voice: AudioStreamPlayer3D, at: Vector3) -> void:
	voice.global_position = at
	voice.play()


static func floor_cue(world: Node3D, label: StringName, clip: AudioStream,
		feet: Vector2, db: float, pitch := 1.0) -> void:
	var at: Vector3 = world.get_gameplay_world_position(feet, .05)
	MECHANICS.cue(world, label, clip, world.to_local(at), db, 21.0, pitch)
