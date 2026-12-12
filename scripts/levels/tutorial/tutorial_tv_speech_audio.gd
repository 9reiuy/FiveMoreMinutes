extends AudioStreamPlayer3D
## Quiet tutorial-TV speech texture; the lesson/dialogue clocks own its timing.
const STATIC_STREAM := preload("res://sfx/tutorial/tv_speech_noise.res")
const VOLUME_DB := -27.561876
const ATTACK_SECONDS := 0.013
const RELEASE_SECONDS := 0.017
const SPECTRUM_BUS := &"TutorialTV"
const SPECTRUM_HZ := [90.0, 155.0, 235.0, 360.0, 540.0, 790.0, 1130.0,
		1610.0, 2260.0, 3130.0, 4280.0, 5780.0, 7600.0]
const SAMPLE_SECONDS := 1.0 / 30.0
var spectrum_enabled := false
var _speaking := false
var _fade: Tween
var _analyzer: AudioEffectSpectrumAnalyzerInstance
var _sample_left := 0.0
var _bands := PackedFloat32Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	attenuation_model = ATTENUATION_DISABLED
	panning_strength = 1.12
	max_distance = 26.0
	max_db = VOLUME_DB
	stream = STATIC_STREAM
	bus = &"UI"
	max_polyphony = 1
	volume_linear = 0.0
	if spectrum_enabled:
		_bands.resize(SPECTRUM_HZ.size() - 1)
		_connect_analyzer()


func _connect_analyzer() -> void:
	var channel := AudioServer.get_bus_index(SPECTRUM_BUS)
	if channel < 0:
		AudioServer.add_bus()
		channel = AudioServer.bus_count - 1
		AudioServer.set_bus_name(channel, SPECTRUM_BUS)
		AudioServer.set_bus_send(channel, &"UI")
		var effect := AudioEffectSpectrumAnalyzer.new()
		effect.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
		AudioServer.add_bus_effect(channel, effect)
	bus = SPECTRUM_BUS
	_analyzer = AudioServer.get_bus_effect_instance(channel, 0) as AudioEffectSpectrumAnalyzerInstance


func sample_spectrum(seconds: float) -> PackedFloat32Array:
	_sample_left -= seconds
	if _sample_left > 0.0 or _analyzer == null:
		return _bands
	_sample_left = SAMPLE_SECONDS
	var active := playing and not stream_paused
	for i in _bands.size():
		var level := 0.0
		if active:
			var channels := _analyzer.get_magnitude_for_frequency_range(SPECTRUM_HZ[i], SPECTRUM_HZ[i + 1],
				AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_AVERAGE)
			var energy := maxf(channels.x, channels.y)
			var decibels := linear_to_db(maxf(energy, 0.000001))
			level = clampf((decibels + 90.0) / 42.0, 0.0, 1.0)
		_bands[i] = lerpf(_bands[i], level, 0.78 if level > _bands[i] else 0.55)
	return _bands


func set_speaking(active: bool) -> void:
	if active == _speaking and (not active or playing):
		return
	if not is_inside_tree():
		stop_speaking()
		return
	_speaking = active
	if _fade != null and _fade.is_valid():
		_fade.kill()
	if active and not playing:
		volume_linear = 0.0
		_sample_left = 0.0
		_bands.fill(0.0)
		play()
	elif not playing:
		return
	_fade = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if active:
		_fade.tween_property(self, ^"volume_linear", db_to_linear(VOLUME_DB), ATTACK_SECONDS)
	else:
		_fade.tween_property(self, ^"volume_linear", 0.0, RELEASE_SECONDS)
		_fade.tween_callback(stop)


func stop_speaking() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_speaking = false
	volume_linear = 0.0
	_bands.fill(0.0)
	stop()


func _exit_tree() -> void:
	stop_speaking()
