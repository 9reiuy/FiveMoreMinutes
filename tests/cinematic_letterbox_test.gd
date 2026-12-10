extends SceneTree

const Letterbox := preload("res://scripts/ui/dialogue/cinematic_letterbox.gd")
const Style := preload("res://scripts/ui/dialogue/cinematic_letterbox_style.gd")
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(passed: bool, label: String) -> void:
	_checks += 1
	if not passed:
		push_error(label)
		_failures += 1


func _run() -> void:
	var canvas := Control.new()
	canvas.size = Vector2(640.0, 360.0)
	root.add_child(canvas)
	var frame := Letterbox.new()
	canvas.add_child(frame)
	var top := frame.get_node("LetterboxTop") as ColorRect
	var bottom := frame.get_node("LetterboxBottom") as ColorRect
	_check(not frame.is_active() and not top.visible and not bottom.visible, "starts clear")
	_check(frame.mouse_filter == Control.MOUSE_FILTER_IGNORE and top.mouse_filter == Control.MOUSE_FILTER_IGNORE and bottom.mouse_filter == Control.MOUSE_FILTER_IGNORE, "frame and bars pass input to the game")
	_check(frame.target_safe_rect(canvas.size) == Rect2(Vector2.ZERO, canvas.size), "full dialogue area when clear")
	_check(is_equal_approx(frame.set_framed(true), frame.style.enter_seconds), "entrance reports camera timing")
	_check(frame.target_safe_rect(canvas.size) == Rect2(0, 72, 640, 216), "reserve safe area immediately")
	await create_timer(0.12).timeout
	_check(top.size.y > 0.0 and top.size.y < 72.0, "opening interpolates")
	_check(is_equal_approx(frame.set_framed(false), frame.style.exit_seconds), "release reports camera timing")
	_check(frame.is_active() and frame.target_safe_rect(canvas.size) == Rect2(Vector2.ZERO, canvas.size), "release restores layout while bars slide")
	await create_timer(0.05).timeout
	frame.set_framed(true, 0.0)
	await create_timer(frame.style.exit_seconds + 0.1).timeout
	_check(top.visible and bottom.visible and top.size.y == 72.0 and bottom.position.y == 288.0, "reversal cancels old release callback")
	frame.set_framed(false, 0.08)
	await create_timer(0.11).timeout
	_check(not frame.is_active() and not top.visible and not bottom.visible, "animated release finishes clear")

	var custom: Style = frame.style.duplicate()
	custom.bar_height = 35.0
	custom.bar_color = Color.DARK_GREEN
	custom.enter_seconds = 0.0
	frame.style = custom
	_check(frame.set_framed(true) == 0.0 and top.size.y == 35.0 and bottom.size.y == 35.0, "custom style permits an instant entrance")
	_check(top.color == custom.bar_color and bottom.color == custom.bar_color, "both bars use the shared color")
	canvas.size = Vector2(320.0, 48.0)
	await process_frame
	_check(top.size == Vector2(320, 24) and bottom.get_rect() == Rect2(0, 24, 320, 24), "resize anchors both bars and clamps their heights")
	_check(frame.target_safe_rect(canvas.size) == Rect2(0, 24, 320, 0), "extreme framing keeps a valid rectangle")
	canvas.queue_free()
	await process_frame
	print("CINEMATIC_LETTERBOX checks=", _checks, " failures=", _failures)
	quit(1 if _failures else 0)
