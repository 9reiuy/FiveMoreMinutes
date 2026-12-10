extends RefCounted

## One fixed switch contact for each visible number. Its snap and housing come
## from the recorded flashlight switch and the tutorial CRT arm latch.
const CONTACT: AudioStreamWAV = preload("res://sfx/chapter_percent_contact.res")
const RATE := 24000
const CUT_DURATION := 0.29
static var _power_cut: AudioStreamWAV


static func power_cut() -> AudioStreamWAV:
	if _power_cut != null:
		return _power_cut
	var count := ceili(CUT_DURATION * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var envelope := minf(t * 1400.0, 1.0) * minf((CUT_DURATION - t) * 200.0, 1.0)
		data.encode_s16(i * 2, roundi(30000.0 * envelope * clampf(_power_sample(t), -1.0, 1.0)))
	_power_cut = AudioStreamWAV.new()
	_power_cut.format = AudioStreamWAV.FORMAT_16_BITS
	_power_cut.mix_rate = RATE
	_power_cut.data = data
	return _power_cut


static func _power_sample(t: float) -> float:
	# The oscillator loses voltage; falling carriers break up as the contacts separate.
	var phase := TAU * (370.0 * t + 219.0 * (1.0 - exp(-15.0 * t)))
	var contact := smoothstep(-0.65, 0.1, sin(TAU * (38.0 * t + 91.0 * t * t)))
	var signal_wave := 0.56 * sin(phase) + 0.23 * sin(phase * 1.407) + 0.13 * sin(phase * 2.09)
	var thud := sin(TAU * (70.0 * t + 2.5 * (1.0 - exp(-36.0 * t)))) * exp(-19.0 * t)
	return 0.68 * signal_wave * (0.27 + 0.73 * contact) * exp(-5.0 * t) + 0.34 * thud
