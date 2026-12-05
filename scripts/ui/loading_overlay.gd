extends CanvasLayer
class_name LoadingOverlay

const TERMINAL := preload("res://scripts/ui/ohi_loading_terminal.gd")

@onready var root_control: Control = $Root
@onready var feed: SubViewport = $Feed
@onready var terminal: TERMINAL = $Feed/Terminal
@onready var status_label: Label = $Feed/Terminal/Status

var target_ratio := 0.0
var current_ratio := 0.0
var is_active := false
var animation_token := 0
var alpha_tween: Tween
var _last_tick_usec := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func show_loading(_initial_text: String = "") -> void:
	animation_token += 1
	if alpha_tween != null and alpha_tween.is_valid():
		alpha_tween.kill()
	is_active = true
	target_ratio = 0.0
	current_ratio = 0.0
	terminal.reset_terminal()
	_last_tick_usec = Time.get_ticks_usec()
	root_control.modulate.a = 1.0
	feed.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	visible = true
	set_process(true)


func _process(_delta: float) -> void:
	# A slow-motion scene or paused simulation must not slow the terminal clock.
	var now := Time.get_ticks_usec()
	var seconds := (now - _last_tick_usec) / 1000000.0
	_last_tick_usec = now
	current_ratio = move_toward(current_ratio, target_ratio, seconds * 2.4)
	terminal.advance(seconds, current_ratio)


# Scene preparation callbacks may supply a diagnostic message. The CRT owns its captions.
func set_progress(ratio: float, _detail: String = "") -> void:
	if not is_active:
		return
	target_ratio = maxf(target_ratio, clampf(ratio, 0.0, 1.0))


func hide_loading(completed := true) -> void:
	animation_token += 1
	var token := animation_token
	if alpha_tween != null and alpha_tween.is_valid():
		alpha_tween.kill()
	is_active = false
	set_process(false)
	terminal.stop_voice()
	if completed:
		target_ratio = 1.0
		current_ratio = 1.0
		terminal.finish()
	alpha_tween = create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	alpha_tween.tween_property(root_control, "modulate:a", 0.0, 0.12)
	# A new load may replace the fade. A killed tween never emits finished.
	while token == animation_token and alpha_tween.is_running():
		await get_tree().process_frame
	if token == animation_token:
		visible = false
		feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
