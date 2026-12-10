extends SceneTree

const JOURNAL := preload("res://scripts/app/local_run_diagnostics.gd")

class Capture extends Node:
	signal dialog_available
	var reports: Array[Dictionary] = []
	var occupied := false

	func is_showing_problem() -> bool:
		return occupied

	func display_snapshot(summary: String, detail: String, lines: PackedStringArray, context: String) -> void:
		reports.append({"summary": summary, "detail": detail, "lines": lines, "context": context})

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var dir := OS.get_user_data_dir().path_join("diagnostics-test-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
	var current_id := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
	var previous_id := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
	var live_id := "cccccccccccccccccccccccccccccccc"
	var session := JOURNAL.new()
	root.add_child(session)
	var capture := Capture.new()
	root.add_child(capture)
	session._begin(dir, current_id)
	session._feedback = capture
	var old_log_setting: Variant = ProjectSettings.get_setting("debug/file_logging/log_path")
	ProjectSettings.set_setting("debug/file_logging/log_path", dir.path_join("godot.log"))
	var previous_file := dir.path_join("run-" + previous_id + ".jsonl")
	var live_file := dir.path_join("run-" + live_id + ".jsonl")
	var header := {"kind": "start", "pid": OS.get_process_id(), "time": "2026-01-01 12:00", "version": "test", "stage": "启动游戏"}
	_write(previous_file, JSON.stringify(header) + "\n" + JSON.stringify({"kind": "stage", "text": "测试关卡"}) + "\n" +
		JSON.stringify({"kind": "error", "text": "previous-session-error"}) + "\n{\"partial\"")
	_write(dir.path_join("godot.log"), JOURNAL.LOG_TAG + current_id + "\nERROR: unrelated-session\n")
	_write(dir.path_join("godot-old.log"), JOURNAL.LOG_TAG + previous_id + "\nERROR: only-from-previous-log\n")
	# CI can supply the process that is running this test to stand in for a live second game.
	var live_pid := OS.get_environment("FMM_TEST_LIVE_PID").to_int()
	var live_lease: FileAccess
	if live_pid > 0:
		header.pid = live_pid
		if OS.get_name() == "Windows":
			live_lease = FileAccess.open(live_file + ".live", FileAccess.WRITE)
		_write(live_file, JSON.stringify(header) + "\n")
	capture.occupied = true
	session._show_previous()
	_expect(capture.reports.is_empty() and FileAccess.file_exists(previous_file), "a current startup error keeps the older report pending")
	capture.occupied = false
	capture.dialog_available.emit()
	await process_frame
	await process_frame
	_expect(capture.reports.size() == 1, "one interrupted run shown")
	if capture.reports.size() == 1:
		var report := capture.reports[0]
		_expect(report.context.contains("测试关卡"), "previous stage retained")
		_expect(report.lines.has("previous-session-error") and report.lines.has("ERROR: only-from-previous-log"), "actual errors survive a partial final write and log rotation")
		_expect(not report.lines.has("ERROR: unrelated-session"), "no other run's errors")
	session._show_previous()
	_expect(capture.reports.size() == 1 and not FileAccess.file_exists(previous_file), "dismissed run does not recur")
	if live_pid > 0:
		_expect(FileAccess.file_exists(live_file), "another live process is untouched")
	session.set_stage("菜单")
	session._record_error("new sample error")
	var own_journal: String = session._journal
	_expect(session._read_journal(own_journal).stage == "菜单", "stage flushed before exit")
	session.free()
	_expect(not FileAccess.file_exists(own_journal), "normal exit leaves no pending report")
	ProjectSettings.set_setting("debug/file_logging/log_path", old_log_setting)
	capture.free()
	if live_lease != null:
		live_lease.close()
	for name in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
	print("LOCAL_RUN_DIAGNOSTICS failures=", failures)
	quit(1 if failures else 0)


func _write(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(contents)
	file.close()


func _expect(condition: bool, note: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + note)
