extends RefCounted
## Time is advanced once per camera tick; render/physics consumers can sample the same offset.

const PLAYBACK := preload("res://resources/story/story_playback.tres")

var _remaining := 0.0
var _duration := 0.0
var _amplitude := 0.0
var _frequency: Vector2
var _sine_axis: Vector3
var _cosine_axis: Vector3
var _settings: Node


func _init(frequency: Vector2, sine_axis: Vector3, cosine_axis: Vector3) -> void:
	_frequency = frequency
	_sine_axis = sine_axis
	_cosine_axis = cosine_axis


func play(amplitude: float, seconds: float) -> void:
	if not is_instance_valid(_settings):
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null:
			_settings = tree.root.get_node_or_null("SettingsManager")
	_amplitude = amplitude
	_duration = maxf(0.0, seconds)
	_remaining = _duration


func clear() -> void:
	_remaining = 0.0


func advance(delta: float) -> void:
	_remaining = maxf(0.0, _remaining - maxf(0.0, delta))


func offset() -> Vector3:
	if _remaining <= 0.0:
		return Vector3.ZERO
	if is_instance_valid(_settings) and not _settings.get_setting(&"screen_shake_enabled", true):
		return Vector3.ZERO
	var ratio := _remaining / maxf(0.01, _duration)
	var wave := _sine_axis * sin(_remaining * _frequency.x) + _cosine_axis * cos(_remaining * _frequency.y)
	return wave * _amplitude * ratio * ratio * PLAYBACK.shake_strength
