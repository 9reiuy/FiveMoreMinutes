class_name GameSaveStore
extends RefCounted

const SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 1
const REQUIRED_KEYS := ["balance", "ram", "melatonin_inventory", "weekday_index", "permanent_upgrades"]


static func has_valid_save() -> bool:
	return not load_game().is_empty()


static func load_game(on_error := Callable()) -> Dictionary:
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		var code := FileAccess.get_open_error()
		if code == ERR_FILE_NOT_FOUND and not FileAccess.file_exists(SAVE_PATH) and not DirAccess.dir_exists_absolute(SAVE_PATH):
			return {}
		return _read_failure(on_error, "打开失败（%s，%d）" % [error_string(code), code])
	var length := file.get_length()
	var bytes := file.get_buffer(length)
	var read_error := file.get_error()
	file.close()
	if bytes.size() != length or (read_error != OK and read_error != ERR_FILE_EOF):
		var reason := "读取不完整，已读取 %d/%d 字节" % [bytes.size(), length]
		if read_error != OK:
			reason += "（%s，%d）" % [error_string(read_error), read_error]
		return _read_failure(on_error, reason)
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK:
		return _read_failure(on_error, "JSON 第 %d 行，%s" % [json.get_error_line() + 1, json.get_error_message()])
	var parsed: Variant = json.data
	if not parsed is Dictionary:
		return _read_failure(on_error, "存档根节点应为对象")
	var version: Variant = parsed.get("version")
	if not (version is int or version is float or version is String) or int(version) != SAVE_VERSION:
		return _read_failure(on_error, "文件格式版本 %s，当前支持 %d" % [parsed.get("version", "缺失"), SAVE_VERSION])
	var state: Variant = parsed.get("state")
	if not state is Dictionary:
		return _read_failure(on_error, "字段 state 缺失或格式错误")
	for key in REQUIRED_KEYS:
		if not state.has(key):
			return _read_failure(on_error, "缺少进度字段 %s" % key)
	if not state.permanent_upgrades is Dictionary:
		return _read_failure(on_error, "字段 permanent_upgrades 格式错误")
	return state.duplicate(true)


static func _read_failure(on_error: Callable, reason: String) -> Dictionary:
	if on_error.is_valid():
		on_error.call("savegame.json · " + reason)
	return {}


static func save_game(state: Dictionary, on_error := Callable()) -> bool:
	# Stage on the same volume so a failed write cannot truncate the previous checkpoint.
	var staged_path := ProjectSettings.globalize_path("%s.%d.%d.tmp" % [SAVE_PATH, OS.get_process_id(), Time.get_ticks_usec()])
	var file := FileAccess.open(staged_path, FileAccess.WRITE)
	var detail := ""
	if file == null:
		var code := FileAccess.get_open_error()
		detail = "无法创建临时文件（%s，%d）" % [error_string(code), code]
	else:
		var data := JSON.stringify({"version": SAVE_VERSION, "state": state}, "  ").to_utf8_buffer()
		var written := file.store_buffer(data)
		file.flush()
		var write_error := file.get_error()
		var length := file.get_length()
		file.close()
		if not written or write_error != OK or length != data.size():
			detail = "写入未完成，已写入 %d/%d 字节" % [length, data.size()]
			if write_error != OK:
				detail += "（%s，%d）" % [error_string(write_error), write_error]
		else:
			var code := DirAccess.rename_absolute(staged_path, ProjectSettings.globalize_path(SAVE_PATH))
			if code != OK:
				detail = "替换存档文件失败（%s，%d）" % [error_string(code), code]
		if not detail.is_empty():
			DirAccess.remove_absolute(staged_path)
	if not detail.is_empty() and on_error.is_valid():
		on_error.call("savegame.json · " + detail)
	return detail.is_empty()


static func clear_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return true
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH)) == OK
