extends Node

signal setting_changed(setting_name: StringName, value: Variant)
signal settings_loaded

const SETTINGS_PATH := "user://game_settings.cfg"
const LEGACY_SETTINGS_PATH := "user://game_settings.json"
const CONFIG := preload("res://resources/demo_config.tres")
const CEILING_FIXTURES := preload("res://scripts/dream/ceiling_fixture_visibility.gd")
const SHOW_CEILING_LIGHTS := CEILING_FIXTURES.SETTING
const CATALOG := preload("res://scripts/app/game_option_catalog.gd")
const SHADOW_QUALITIES := CATALOG.SHADOW_QUALITIES
const ANTIALIASING_MODES := CATALOG.ANTIALIASING_MODES
const ANTIALIASING_LABELS := CATALOG.ANTIALIASING_LABELS
var defaults := CATALOG.defaults()

var values: Dictionary
var _music_suppression_owners:Dictionary={}
var _gameplay_aa_defaults: Dictionary[Viewport, Vector2i] = {}
var _root_default_msaa: Viewport.MSAA
var _root_aa_owner_id := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_bus(&"Music", &"Master")
	_ensure_audio_bus(&"SFX", &"Master")
	values = defaults.duplicate(true)
	_load_settings()
	_apply_all_audio()
	_root_default_msaa = get_tree().root.msaa_3d
	track_gameplay_viewport(get_tree().root)
	settings_loaded.emit()


func get_setting(setting_name: StringName, fallback: Variant = null) -> Variant:
	if setting_name==&"pixelation_enabled":return false # Retired; old callers cannot re-enable it.
	return values.get(String(setting_name), fallback)

func suppress_music(owner:Node)->void:
	_music_suppression_owners[owner.get_instance_id()]=weakref(owner)
	_apply_bus_volume(&"Music",get_volume(&"music_volume"))

func release_music(owner:Node)->void:
	_music_suppression_owners.erase(owner.get_instance_id())
	_apply_bus_volume(&"Music",get_volume(&"music_volume"))

func is_music_suppressed()->bool:
	for id in _music_suppression_owners.keys():
		if _music_suppression_owners[id].get_ref()==null:_music_suppression_owners.erase(id)
	return not _music_suppression_owners.is_empty()


func get_volume(setting_name: StringName) -> int:
	return clampi(int(get_setting(setting_name, 100)), 0, 100)


func get_shadow_quality() -> String:
	return CATALOG.normalize(&"shadow_quality", get_setting(&"shadow_quality"))


func get_antialiasing() -> String:
	return CATALOG.normalize(&"antialiasing", get_setting(&"antialiasing"))


## Register the displayed 3D image. Auxiliary targets retain their own sampling.
func track_gameplay_viewport(viewport: Viewport) -> void:
	if _gameplay_aa_defaults.has(viewport):
		return
	_gameplay_aa_defaults[viewport] = Vector2i(viewport.msaa_3d, viewport.screen_space_aa)
	viewport.tree_exiting.connect(_forget_gameplay_viewport.bind(viewport), CONNECT_ONE_SHOT)
	_apply_viewport_antialiasing(viewport)


func set_gameplay_viewport_scene_msaa(viewport: Viewport, mode: Viewport.MSAA) -> void:
	var scene_defaults := _gameplay_aa_defaults[viewport]
	scene_defaults.x = mode
	_gameplay_aa_defaults[viewport] = scene_defaults
	_apply_viewport_antialiasing(viewport)


func set_root_scene_msaa(owner: Node, mode: Viewport.MSAA) -> void:
	_root_aa_owner_id = owner.get_instance_id()
	owner.tree_exiting.connect(_restore_root_scene_msaa.bind(_root_aa_owner_id), CONNECT_ONE_SHOT)
	set_gameplay_viewport_scene_msaa(get_tree().root, mode)


func _restore_root_scene_msaa(owner_id: int) -> void:
	if owner_id == _root_aa_owner_id:
		_root_aa_owner_id = 0
		set_gameplay_viewport_scene_msaa(get_tree().root, _root_default_msaa)


func _forget_gameplay_viewport(viewport: Viewport) -> void:
	_gameplay_aa_defaults.erase(viewport)


func _apply_viewport_antialiasing(viewport: Viewport) -> void:
	var scene_defaults := _gameplay_aa_defaults[viewport]
	var msaa := scene_defaults.x as Viewport.MSAA
	var screen_aa := scene_defaults.y as Viewport.ScreenSpaceAA
	match get_antialiasing():
		"off":
			msaa = Viewport.MSAA_DISABLED
			screen_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		"smaa":
			msaa = Viewport.MSAA_DISABLED
			screen_aa = Viewport.SCREEN_SPACE_AA_SMAA
		"msaa_2x":
			msaa = Viewport.MSAA_2X
			screen_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		"msaa_4x":
			msaa = Viewport.MSAA_4X
			screen_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	if viewport.msaa_3d != msaa:
		viewport.msaa_3d = msaa
	if viewport.screen_space_aa != screen_aa:
		viewport.screen_space_aa = screen_aa


func set_volume(setting_name: StringName, value: float) -> void:
	if not CATALOG.OPTIONS.has(setting_name) or CATALOG.OPTIONS[setting_name].section != &"audio":
		return
	_set_setting(setting_name, clampi(roundi(value), 0, 100))


## 通用设置写入（UI 正式入口）。只允许 defaults 里声明过的键，
## 持久化到 user://game_settings.cfg 并广播 setting_changed。
func set_setting(setting_name: StringName, value: Variant) -> void:
	if setting_name==&"pixelation_enabled":return
	if not defaults.has(String(setting_name)):
		push_warning("SettingsManager: unknown setting '%s'" % String(setting_name))
		return
	var normalized: Variant = CATALOG.normalize(setting_name, value)
	_set_setting(setting_name, normalized)


func _set_setting(setting_name: StringName, value: Variant) -> void:
	var key := String(setting_name)
	if values.get(key) == value:
		return
	values[key] = value
	if CATALOG.OPTIONS[setting_name].section == &"audio":
		_apply_audio_setting(setting_name)
	elif setting_name == &"antialiasing":
		for viewport: Viewport in _gameplay_aa_defaults:
			_apply_viewport_antialiasing(viewport)
	elif setting_name == SHOW_CEILING_LIGHTS and is_inside_tree():
		CEILING_FIXTURES.apply_to_scene(get_tree(), bool(value))
	# User changes and explicit settings migrations share one persistence path.
	_save_settings()
	setting_changed.emit(setting_name, value)


func _load_settings(path: String = SETTINGS_PATH) -> void:
	values = defaults.duplicate(true)
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for key: StringName in CATALOG.OPTIONS:
			var option: Dictionary = CATALOG.OPTIONS[key]
			values[String(key)] = CATALOG.normalize(key, file.get_value(option.section, String(key), option.default))
		if file.has_section_key("graphics","pixelation_enabled") or file.has_section_key("graphics","native_resolution_default_applied"):
			_save_settings(path)
	else:
		_migrate_legacy_settings()
		_save_settings(path)
	if is_inside_tree():
		CEILING_FIXTURES.apply_to_scene(get_tree(), bool(get_setting(SHOW_CEILING_LIGHTS, false)))


func _migrate_legacy_settings() -> void:
	if not FileAccess.file_exists(LEGACY_SETTINGS_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEGACY_SETTINGS_PATH))
	if not parsed is Dictionary:
		return
	var legacy: Variant = parsed.get("settings", {})
	# 已废弃的旧设置不再迁移；这里只迁移仍然有效的音量数据。
	if legacy is Dictionary:
		for key: StringName in CATALOG.OPTIONS:
			if CATALOG.OPTIONS[key].section == &"audio" and legacy.has(String(key)):
				values[String(key)] = clampi(int(legacy[String(key)]), 0, 100)


func _save_settings(path: String = SETTINGS_PATH) -> void:
	var file := ConfigFile.new()
	for key: StringName in CATALOG.OPTIONS:
		var option: Dictionary = CATALOG.OPTIONS[key]
		file.set_value(option.section, String(key), CATALOG.normalize(key, get_setting(key, option.default)))
	file.save(path)


func _ensure_audio_bus(bus_name: StringName, send_name: StringName) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		AudioServer.add_bus()
		bus_index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_index, bus_name)
	if bus_name != &"Master":
		AudioServer.set_bus_send(bus_index, send_name)


func _apply_all_audio() -> void:
	_apply_bus_volume(&"Master", get_volume(&"master_volume"))
	_apply_bus_volume(&"Music", get_volume(&"music_volume"))
	_apply_bus_volume(&"SFX", get_volume(&"sfx_volume"))


func _apply_audio_setting(setting_name: StringName) -> void:
	match setting_name:
		&"master_volume": _apply_bus_volume(&"Master", get_volume(setting_name))
		&"music_volume": _apply_bus_volume(&"Music", get_volume(setting_name))
		&"sfx_volume": _apply_bus_volume(&"SFX", get_volume(setting_name))


func _apply_bus_volume(bus_name: StringName, percent: int) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	var normalized := clampf(float(percent) / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_index, normalized <= 0.0 or (bus_name==&"Music" and is_music_suppressed()))
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(normalized, 0.0001)))
