extends CanvasLayer

signal finished

const Percent := preload("res://scripts/ui/chapter_percent_splash.gd")
const BootAudio := preload("res://scripts/ui/prologue_bios_audio.gd")
const LOCK_TIME := 1.50
# Start, end, amplitude, vertical position of each piece of interrupted signal.
const BURSTS: Array[Vector4] = [
	Vector4(0.11, 0.21, 0.73, 0.31), Vector4(0.29, 0.35, 0.41, 0.68),
	Vector4(0.42, 0.48, 0.49, 0.20), Vector4(0.53, 0.61, 0.83, 0.34),
	Vector4(0.64, 0.71, 0.55, 0.23), Vector4(0.79, 0.86, 0.72, 0.47),
	Vector4(0.93, 1.00, 0.60, 0.72), Vector4(1.03, 1.08, 0.48, 0.26),
	Vector4(1.10, 1.16, 1.00, 0.41), Vector4(1.20, 1.25, 0.45, 0.62),
	Vector4(1.33, 1.40, 0.79, 0.37), Vector4(1.43, 1.49, 0.64, 0.54),
]

var phase_name: StringName = &"acquiring"
var signal_level := 0.0
var _elapsed := 0.0
var _started_usec: int
var _burst := 0
@onready var _raster: ShaderMaterial = $Feed/Raster.material
@onready var _audio: BootAudio = $BootAudio


func _ready() -> void:
	var number: ShaderMaterial = $Incoming/Number.material
	var first: int = Percent.TRANSITIONS[&"prologue_opening"].x
	number.set_shader_parameter(&"atlas", Percent.Glyphs.get_atlas())
	number.set_shader_parameter(&"value", first)
	Percent.set_ink(number, first)
	_raster.set_shader_parameter(&"incoming_picture", $Incoming.get_texture())
	# Count from the first dark frame on the tube, even when the first draw is slow.
	set_process(false)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if not is_inside_tree() or is_queued_for_deletion():
			return
	_started_usec = Time.get_ticks_usec()
	_audio.power_on()
	set_process(true)


func _process(_delta: float) -> void:
	_elapsed = (Time.get_ticks_usec() - _started_usec) * 0.000001
	if _elapsed >= LOCK_TIME:
		_audio.set_static_level(0.0)
		set_process(false)
		finished.emit()
		return

	while _burst < BURSTS.size() - 1 and _elapsed >= BURSTS[_burst].y:
		_burst += 1
	var cut := BURSTS[_burst]
	signal_level = cut.z * smoothstep(cut.x, cut.x + 0.009, _elapsed)
	signal_level *= 1.0 - smoothstep(cut.y - 0.014, cut.y, _elapsed)
	_raster.set_shader_parameter(&"signal_time", _elapsed)
	_raster.set_shader_parameter(&"burst", _burst)
	_raster.set_shader_parameter(&"band_y", cut.w)
	_raster.set_shader_parameter(&"signal_level", signal_level)
	_audio.set_static_level(signal_level)
