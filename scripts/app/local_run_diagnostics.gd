extends Node
## A short journal for the next launch. Only meaningful scene changes and errors touch disk.

const DEFAULT_DIRECTORY := "user://local_diagnostics/sessions"
const LOG_TAG := "[5MinMore session] "
const RECENT_ERRORS := 6
const MAX_JOURNAL_BYTES := 32768
const LOG_SCAN_BYTES := 16384

var _directory := ""
var _journal := ""
var _run_id := ""
var _lease: FileAccess
var _stage := "启动游戏"
var _start: Dictionary
var _errors := PackedStringArray()
var _feedback: Node


func _ready() -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	if OS.get_name() not in ["Windows", "Linux", "macOS"]:
		return
	for arg in OS.get_cmdline_args():
		if arg in ["--script", "-s", "--write-movie", "--import", "--export-release", "--export-debug", "--export-pack"]:
			return
	var directory := ProjectSettings.globalize_path(DEFAULT_DIRECTORY)
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	if OS.get_environment("FMM_DIAGNOSTIC_LAUNCHER") == "1":
		var supplied_dir := OS.get_environment("FMM_DIAGNOSTIC_SESSION_DIR").replace("\\", "/")
		var supplied_id := OS.get_environment("FMM_DIAGNOSTIC_RUN_ID")
		if _valid_id(supplied_id):
			id = supplied_id
			if supplied_dir.is_absolute_path():
				directory = supplied_dir
	_begin(directory, id)
	_feedback = get_node_or_null("/root/LocalErrorFeedback")
	if _feedback != null:
		_feedback.connect("diagnostic_error", _record_error)
		_show_previous.call_deferred()


func _begin(directory: String, id: String) -> void:
	# The supervisor can still identify early engine startup when storage is read-only.
	print(LOG_TAG + id)
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return
	_directory = directory
	_run_id = id
	_journal = directory.path_join("run-%s.jsonl" % id)
	if OS.get_name() == "Windows":
		# Windows releases the open handle even if the process is force-closed.
		_lease = FileAccess.open(_journal + ".live", FileAccess.WRITE)
		if _lease == null:
			_journal = ""
			return
	_start = {"kind": "start", "pid": OS.get_process_id(),
		"time": Time.get_datetime_string_from_system(false, true),
		"version": str(ProjectSettings.get_setting("application/config/version", "")), "stage": _stage}
	var file := FileAccess.open(_journal, FileAccess.WRITE)
	if file == null:
		_release_lease()
		_journal = ""
		return
	file.store_line(JSON.stringify(_start))
	file.close()


func get_stage() -> String:
	return _stage


func set_stage(label: String) -> void:
	var next := label.strip_edges().left(200)
	if next.is_empty() or next == _stage:
		return
	_stage = next
	_append("stage", _stage)


func _record_error(line: String) -> void:
	var message := line.strip_edges().left(500)
	if message.is_empty() or (not _errors.is_empty() and _errors[-1] == message):
		return
	_errors.append(message)
	if _errors.size() > RECENT_ERRORS:
		_errors.remove_at(0)
	_append("error", message)


func _append(kind: String, message: String) -> void:
	if _journal.is_empty():
		return
	var file := FileAccess.open(_journal, FileAccess.READ_WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(JSON.stringify({"kind": kind, "text": message}))
	var length := file.get_position()
	file.close()
	if length < MAX_JOURNAL_BYTES:
		return
	# Keep the old journal intact until its compact replacement is on disk.
	var compact_path := _journal + ".tmp"
	var compact := FileAccess.open(compact_path, FileAccess.WRITE)
	if compact != null:
		compact.store_line(JSON.stringify(_start))
		compact.store_line(JSON.stringify({"kind": "stage", "text": _stage}))
		for line in _errors:
			compact.store_line(JSON.stringify({"kind": "error", "text": line}))
		compact.close()
		DirAccess.rename_absolute(compact_path, _journal)


func _exit_tree() -> void:
	if not _journal.is_empty():
		if FileAccess.file_exists(_journal):
			DirAccess.remove_absolute(_journal)
		if FileAccess.file_exists(_journal + ".tmp"):
			DirAccess.remove_absolute(_journal + ".tmp")
		_release_lease()


func _release_lease() -> void:
	if _lease != null:
		_lease.close()
		_lease = null
		DirAccess.remove_absolute(_journal + ".live")


func _still_running(path: String, pid: int) -> bool:
	if OS.get_name() == "Windows":
		# Godot's Windows is_process_running() only tracks children launched by this engine.
		var lease := path + ".live"
		return FileAccess.file_exists(lease) and DirAccess.remove_absolute(lease) != OK
	if pid == OS.get_process_id():
		return false
	if OS.get_name() == "Linux":
		return DirAccess.dir_exists_absolute("/proc/%d" % pid)
	var output: Array = []
	return OS.execute("/bin/ps", ["-p", str(pid), "-o", "pid="], output) == 0


func _show_previous() -> void:
	if _directory.is_empty() or not is_instance_valid(_feedback):
		return
	var newest := ""
	var latest_time := -1
	var snapshot: Dictionary
	for name in DirAccess.get_files_at(_directory):
		if not name.begins_with("run-") or not name.ends_with(".jsonl"):
			continue
		var id := name.trim_prefix("run-").trim_suffix(".jsonl")
		if id == _run_id or not _valid_id(id):
			continue
		var path := _directory.path_join(name)
		var info := _read_journal(path)
		if info.is_empty():
			continue
		var pid := int(info.pid)
		if _still_running(path, pid):
			continue
		var changed := FileAccess.get_modified_time(path)
		if changed > latest_time:
			latest_time = changed
			newest = path
			snapshot = info
	if newest.is_empty():
		return
	# A current save/startup error takes the first screenshot. Preserve the older
	# record until its own dialog can actually open, even if the player exits first.
	if _feedback.has_method("is_showing_problem") and _feedback.call("is_showing_problem"):
		_feedback.connect("dialog_available", _show_previous, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
		return
	# Two simultaneous launches must not both present the same interrupted run.
	var claimed := newest + ".viewing"
	if DirAccess.rename_absolute(newest, claimed) != OK:
		return
	var id := newest.get_file().trim_prefix("run-").trim_suffix(".jsonl")
	var lines: PackedStringArray = snapshot.events
	for line in _engine_error_tail(id):
		if not lines.has(line):
			lines.append(line)
	var context := "版本 %s  ·  %s  ·  %s" % [snapshot.version, snapshot.time, snapshot.stage]
	_feedback.call("display_snapshot", "上次游戏未正常结束",
		"无法确认中断原因。以下是上次运行留下的记录。", lines, context)
	DirAccess.remove_absolute(claimed)
	if FileAccess.file_exists(newest + ".tmp"):
		DirAccess.remove_absolute(newest + ".tmp")


func _read_journal(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_line()) != OK:
		return {}
	var header: Variant = parser.data
	if not header is Dictionary or header.get("kind") != "start" or int(header.get("pid", 0)) <= 0:
		return {}
	var result := {"pid": int(header.pid), "time": str(header.get("time", "")),
		"version": str(header.get("version", "")), "stage": str(header.get("stage", "启动游戏"))}
	var lines := PackedStringArray(["游戏启动  ·  " + str(result.time)])
	# An interrupted final write can leave a partial line.
	while file.get_position() < file.get_length() and file.get_position() < MAX_JOURNAL_BYTES * 2:
		if parser.parse(file.get_line()) != OK:
			continue
		var row: Variant = parser.data
		if not row is Dictionary:
			continue
		var value := str(row.get("text", "")).left(500)
		if row.get("kind") == "stage":
			result.stage = value
			lines.append("进入  " + value)
		elif row.get("kind") == "error":
			lines.append(value)
		if lines.size() > RECENT_ERRORS:
			lines.remove_at(0)
	result.events = lines
	return result


func _engine_error_tail(id: String) -> PackedStringArray:
	var lines := PackedStringArray()
	var log_path := str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	var base := log_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(base):
		return lines
	for filename in DirAccess.get_files_at(base):
		if filename.get_extension() != log_path.get_extension() or not filename.begins_with(log_path.get_file().get_basename()):
			continue
		var log_file := FileAccess.open(base.path_join(filename), FileAccess.READ)
		if log_file == null:
			continue
		var matched := false
		while log_file.get_position() < mini(LOG_SCAN_BYTES, log_file.get_length()):
			if log_file.get_line().strip_edges() == LOG_TAG + id:
				matched = true
				break
		if not matched:
			continue
		log_file.seek(maxi(0, log_file.get_length() - LOG_SCAN_BYTES))
		if log_file.get_position() > 0:
			log_file.get_line()
		while log_file.get_position() < log_file.get_length():
			var line := log_file.get_line().strip_edges()
			if line.begins_with("ERROR:") or line.begins_with("SCRIPT ERROR:") or line.begins_with("SHADER ERROR:") or line.begins_with("CrashHandlerException:"):
				lines.append(line.left(500))
				if lines.size() > RECENT_ERRORS:
					lines.remove_at(0)
		break
	return lines


func _valid_id(id: String) -> bool:
	if id.length() != 32:
		return false
	for ch in id:
		if not "0123456789abcdef".contains(ch):
			return false
	return true
