extends Node3D

class Emitter extends AudioStreamPlayer3D:
	var gain_db := 0.0

const SFX := preload("res://scripts/audio/sfx_manager.gd")
const STREAMS := {
	&"0-1": preload("res://sfx/level_ambience/level_0_1.res"),
	&"0-2": preload("res://sfx/level_ambience/level_0_2.res"),
	&"0-3": preload("res://sfx/level_ambience/level_0_3.res"),
	&"0-4": preload("res://sfx/level_ambience/level_0_4.res"),
	&"0-5": preload("res://sfx/level_ambience/level_0_5.res"),
	&"0-6": preload("res://sfx/level_ambience/level_0_6.res"),
	&"1-1": preload("res://sfx/level_ambience/level_1_1.res"),
	&"1-2": preload("res://sfx/level_ambience/level_1_2.res"),
	&"1-3": preload("res://sfx/level_ambience/level_1_3.res"),
	&"1-4": preload("res://sfx/level_ambience/level_1_4.res"),
}
const BED_DB := -19.0
const DUCK_DB := -8.0
const CROSSFADE_SECONDS := 0.45

var active_level := &""
var _sources: Array = []
var _emitters: Array[Array] = [[], []]
var _fades: Array[float] = [0.0, 0.0]
var _slot := 0
var _transition: Tween
var _duck_hold := 0.0
var _duck_gain := 0.0

func _ready() -> void:
	name = "LevelAmbience"
	var manager := get_tree().root.get_node_or_null("SFXManager")
	if manager != null:
		manager.sfx_played.connect(_on_sfx_played)
	set_process(false)

func _exit_tree() -> void:
	stop_immediately()

func play_fixed_level(level: StringName, sources: Array, offset := Vector2i.ZERO) -> void:
	var layout := sources.duplicate(true)
	var region_origin := Vector3(offset.x, 0.0, offset.y)
	for source: Dictionary in layout:
		source["position"] = to_global(region_origin + (source["position"] as Vector3))
	play_level(level, layout)

# Positions are world coordinates unless an anchor is supplied.
func play_level(level: StringName, sources: Array = []) -> void:
	if level == active_level and sources == _sources:
		return
	active_level = level
	_sources = sources.duplicate(true)
	if _transition != null and _transition.is_valid():
		_transition.kill()
	var outgoing := _slot
	_slot = 1 - _slot
	var incoming := _slot
	_clear_emitters(incoming)
	_fades[incoming] = 0.0
	var stream := STREAMS.get(level) as AudioStream
	if stream != null:
		for index in sources.size():
			_add_emitter(incoming, sources[index], stream, index)
	var outgoing_gain := _fades[outgoing]
	_transition = create_tween().set_ignore_time_scale(true)
	_transition.tween_method(func(blend: float) -> void:
		_fades[incoming] = blend
		_fades[outgoing] = outgoing_gain * (1.0 - blend)
		_apply_mix()
	, 0.0, 1.0, CROSSFADE_SECONDS)
	_transition.tween_callback(_clear_emitters.bind(outgoing))

func _add_emitter(slot: int, source: Dictionary, stream: AudioStream, index: int) -> void:
	var emitter := Emitter.new()
	emitter.name = source["label"]
	emitter.bus = &"SFX"
	emitter.area_mask = 0
	emitter.stream = stream
	emitter.gain_db = source.get("gain_db", 0.0)
	emitter.unit_size = source["unit_size"]
	emitter.max_distance = source["radius"]
	emitter.panning_strength = 1.45
	emitter.attenuation_filter_cutoff_hz = 4600.0
	emitter.attenuation_filter_db = -6.0
	emitter.volume_db = -100.0
	emitter.max_db = emitter.volume_db
	var anchor := source.get("anchor") as Node3D
	if is_instance_valid(anchor):
		anchor.add_child(emitter, true)
		emitter.position = source["position"]
	else:
		add_child(emitter, true)
		emitter.global_position = source["position"]
	_emitters[slot].append(emitter)
	# Stagger nearby copies of the same loop to avoid phase-locked playback.
	emitter.play(stream.get_length() * fposmod(index * 0.381966, 1.0))

func _clear_emitters(slot: int) -> void:
	for candidate in _emitters[slot]:
		if is_instance_valid(candidate):
			var emitter: Emitter = candidate
			emitter.stop()
			emitter.queue_free()
	_emitters[slot].clear()

func stop_immediately() -> void:
	if _transition != null and _transition.is_valid():
		_transition.kill()
	_clear_emitters(0)
	_clear_emitters(1)
	_fades[0] = 0.0
	_fades[1] = 0.0
	active_level = &""
	_sources.clear()
	_duck_hold = 0.0
	_duck_gain = 0.0
	set_process(false)

func duck(hold: float = 0.8) -> void:
	if active_level.is_empty():
		return
	_duck_hold = maxf(_duck_hold, hold)
	set_process(true)

func _on_sfx_played(event_id: StringName) -> void:
	if event_id in [&"text_blip", &"dialogue_blip"]:
		duck(1.1)
	elif event_id in SFX.COMBAT_DUCK_EVENTS or event_id == &"explosion":
		duck()

func _process(delta: float) -> void:
	var seconds := delta / maxf(Engine.time_scale, 0.001)
	_duck_hold = maxf(0.0, _duck_hold - seconds)
	var target := DUCK_DB if _duck_hold > 0.0 else 0.0
	var rate := 200.0 if target < _duck_gain else 13.0
	var gain := move_toward(_duck_gain, target, seconds * rate)
	if gain != _duck_gain:
		_duck_gain = gain
		_apply_mix()
	if _duck_hold == 0.0 and _duck_gain == 0.0:
		set_process(false)

func _apply_mix() -> void:
	for index in _emitters.size():
		var level_db := BED_DB + _duck_gain + linear_to_db(maxf(_fades[index], 0.0001))
		for candidate in _emitters[index]:
			if is_instance_valid(candidate):
				var emitter: Emitter = candidate
				emitter.volume_db = level_db + emitter.gain_db
				emitter.max_db = emitter.volume_db
