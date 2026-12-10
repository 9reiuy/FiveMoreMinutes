extends Node

## Only shows local diagnostics. An engine that cannot draw or has already
## exited is handled by the Windows launcher or the next session.
signal diagnostic_error(line: String)
signal dialog_available

const DIALOG := preload("res://scenes/ui/local_error_dialog.tscn")
const PAUSE_REASON := &"LOCAL_ERROR_DIALOG"
const MAX_LOG_LINES := 8
const MAX_LINE_LENGTH := 360
const REPEAT_INTERVAL_MS := 30000

# Logger can be called by rendering or loading threads. Hand bounded batches
# to the main thread without touching nodes or logging inside the callback.
class LocalLogger extends Logger:
	var wake: Callable
	var _mutex := Mutex.new()
	var _pending: Dictionary[String, int] = {}
	var _last_seen: Dictionary[String, int] = {}

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, kind: int, traces: Array[ScriptBacktrace]) -> void:
		if kind == ERROR_TYPE_WARNING:
			return
		var body := rationale if not rationale.is_empty() else code
		var origin := file
		var origin_line := line
		if not origin.begins_with("res://"):
			for trace in traces:
				if trace.get_frame_count() > 0 and trace.get_frame_file(0).begins_with("res://"):
					origin = trace.get_frame_file(0)
					origin_line = trace.get_frame_line(0)
					break
		var label := "ERROR"
		if kind == ERROR_TYPE_SCRIPT:
			label = "SCRIPT"
		elif kind == ERROR_TYPE_SHADER:
			label = "SHADER"
		var entry := "%s  %s" % [label, body.left(240).strip_edges()]
		if not origin.is_empty():
			entry += "  (%s:%d)" % [origin.right(140), origin_line]
		var now := Time.get_ticks_msec()
		_mutex.lock()
		if _pending.size() >= 16 or now - _last_seen.get(entry, -REPEAT_INTERVAL_MS) < REPEAT_INTERVAL_MS:
			_mutex.unlock()
			return
		if _last_seen.size() >= 64:
			_last_seen.erase(_last_seen.keys()[0])
		_last_seen[entry] = now
		var schedule := _pending.is_empty()
		_pending[entry] = kind
		_mutex.unlock()
		if schedule:
			wake.call_deferred()

	func take_pending() -> Dictionary[String, int]:
		_mutex.lock()
		var batch := _pending
		_pending = {}
		_mutex.unlock()
		return batch


var _logger: LocalLogger
var _recent := PackedStringArray()
var _dialog: AcceptDialog
var _interactive := false
var _exiting := false
var _last_popup_ms := -REPEAT_INTERVAL_MS
var _last_explicit_key := ""
var _last_explicit_ms := -REPEAT_INTERVAL_MS
var _auto_shown: Dictionary[String, bool] = {}
var _pending_snapshot: Dictionary = {}
var _mouse_mode_before: Input.MouseMode
var _owns_modal := false
var _pause_owner: Node


func _enter_tree() -> void:
	_exiting = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_args()
	_interactive = DisplayServer.get_name() != "headless" and not Engine.is_editor_hint() and "--script" not in args and "-s" not in args
	if _interactive:
		_logger = LocalLogger.new()
		_logger.wake = _drain_logger
		OS.add_logger(_logger)


func _exit_tree() -> void:
	_begin_teardown()
	if _logger != null:
		OS.remove_logger(_logger)
		_logger = null
	_release_modal()


func show_problem(summary: String, detail: String = "") -> void:
	if _exiting or not is_inside_tree():
		return
	summary = _clean(summary)
	detail = _clean(detail)
	var key := "%s  %s" % [summary, detail]
	var now := Time.get_ticks_msec()
	if key == _last_explicit_key and (now - _last_explicit_ms < 500 or (_dialog != null and _dialog.visible)):
		_last_explicit_ms = now
		return
	_last_explicit_key = key
	_last_explicit_ms = now
	# A synchronous scene load may have logged its error earlier in this
	# very frame. Include it before freezing the panel for the screenshot.
	_drain_logger(false)
	var entry := "%s  %s" % [Time.get_time_string_from_system(), key.strip_edges()]
	print("[5MinMore] ", entry)
	_remember(entry)
	display_snapshot(summary, detail, _recent, _current_context())


func display_snapshot(summary: String, detail: String, previous_log_lines: PackedStringArray, context: String) -> void:
	if _exiting or not _interactive or not is_inside_tree():
		return
	if _dialog != null and _dialog.visible:
		# Keep the lines steady for a screenshot. Retain the next explicit
		# problem; repeated background errors are only written to the log.
		if _pending_snapshot.is_empty():
			_pending_snapshot = {"summary": summary, "detail": detail, "logs": previous_log_lines.duplicate(), "context": context}
		return
	if _dialog == null:
		_dialog = DIALOG.instantiate() as AcceptDialog
		add_child(_dialog)
		_dialog.visibility_changed.connect(_on_dialog_visibility_changed)
		_dialog.tree_exiting.connect(_begin_teardown)
	var available := Vector2i(get_viewport().get_visible_rect().size) - Vector2i(16, 40)
	var dialog_size := Vector2i(580, 286).min(available.max(Vector2i(2, 2)))
	_dialog.size = dialog_size
	_dialog.get_node("%Summary").text = _clean(summary)
	var detail_label: Label = _dialog.get_node("%Detail")
	detail_label.text = _clean(detail)
	detail_label.visible = not detail_label.text.is_empty()
	_dialog.get_node("%Context").text = _clean(context)
	var lines := PackedStringArray()
	for i in range(previous_log_lines.size() - 1, maxi(-1, previous_log_lines.size() - MAX_LOG_LINES - 1), -1):
		var clean := _clean(previous_log_lines[i])
		if not clean.is_empty():
			lines.append(clean)
	var log_view: RichTextLabel = _dialog.get_node("%Log")
	log_view.text = "\n".join(lines) if not lines.is_empty() else "这一局没有留下更详细的日志。"
	log_view.scroll_to_line(0)
	_last_popup_ms = Time.get_ticks_msec()
	_dialog.popup_centered(dialog_size)
	_dialog.get_ok_button().grab_focus()


func is_showing_problem() -> bool:
	return (_dialog != null and _dialog.visible) or not _pending_snapshot.is_empty()


func _drain_logger(show_automatic: bool = true) -> void:
	if _exiting or _logger == null or not is_inside_tree():
		return
	var batch := _logger.take_pending()
	var headline := ""
	var cause := ""
	for key in batch:
		var text := _clean(key)
		_remember("%s  %s" % [Time.get_time_string_from_system(), text])
		if headline.is_empty() and not _auto_shown.has(text) and batch[key] in [Logger.ERROR_TYPE_SCRIPT, Logger.ERROR_TYPE_SHADER]:
			headline = "游戏脚本运行出错" if batch[key] == Logger.ERROR_TYPE_SCRIPT else "画面渲染出错"
			cause = text
	var dialog_open := _dialog != null and _dialog.visible
	if show_automatic and not headline.is_empty() and not dialog_open and Time.get_ticks_msec() - _last_popup_ms >= REPEAT_INTERVAL_MS:
		if _auto_shown.size() >= 64:
			_auto_shown.erase(_auto_shown.keys()[0])
		_auto_shown[cause] = true
		display_snapshot(headline, cause, _recent, _current_context())


func _remember(line: String) -> void:
	_recent.append(line)
	if _recent.size() > MAX_LOG_LINES:
		_recent.remove_at(0)
	diagnostic_error.emit(line)


func _current_context() -> String:
	var stage := ""
	var run := get_node_or_null("/root/LocalRunDiagnostics")
	if run != null and run.has_method("get_stage"):
		stage = str(run.call("get_stage"))
	if stage.is_empty():
		var scene := get_tree().current_scene
		stage = scene.scene_file_path if scene != null else "启动中"
	var version := str(ProjectSettings.get_setting("application/config/version", "未知"))
	return "版本 %s  ·  %s  ·  %s" % [version, Time.get_datetime_string_from_system(false, true), stage]


func _clean(value: String) -> String:
	var text := value.replace("\\", "/").replace("\r", "").replace("\t", " ")
	var data_dir := OS.get_user_data_dir().replace("\\", "/").trim_suffix("/")
	if not data_dir.is_empty():
		text = text.replacen(data_dir + "/", "user://")
		if text.nocasecmp_to(data_dir) == 0:
			text = "user://"
	var profile := OS.get_environment("USERPROFILE").replace("\\", "/")
	if not profile.is_empty():
		text = text.replacen(profile + "/", "%USERPROFILE%/")
	return text.strip_edges().left(MAX_LINE_LENGTH)


func _on_dialog_visibility_changed() -> void:
	if _exiting or not is_inside_tree() or not _dialog.is_inside_tree():
		return
	if _dialog.visible:
		if _owns_modal:
			return
		_owns_modal = true
		_mouse_mode_before = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_pause_owner = get_node_or_null("/root/PauseManager")
		if is_instance_valid(_pause_owner) and _pause_owner.is_inside_tree():
			_pause_owner.call("request_pause", PAUSE_REASON)
	else:
		_release_modal()
		if not _pending_snapshot.is_empty() and is_inside_tree():
			var next := _pending_snapshot
			_pending_snapshot = {}
			display_snapshot.call_deferred(next.summary, next.detail, next.logs, next.context)
		elif is_inside_tree():
			dialog_available.emit()


func _begin_teardown() -> void:
	# Children leave before their autoload parent. A closing recovery window
	# must not announce a free dialog slot or replay a queued popup at exit.
	_exiting = true
	_pending_snapshot.clear()


func _release_modal() -> void:
	if not _owns_modal:
		return
	_owns_modal = false
	if is_instance_valid(_pause_owner) and _pause_owner.is_inside_tree():
		_pause_owner.call("release_pause", PAUSE_REASON)
	_pause_owner = null
	if not _exiting and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = _mouse_mode_before
