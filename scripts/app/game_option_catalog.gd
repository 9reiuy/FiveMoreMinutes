extends RefCounted
## Player-facing settings in menu order. Section names and value identifiers are save-compatible.

const SHADOW_QUALITIES := ["low", "standard", "high"]
const ANTIALIASING_MODES := ["scene", "off", "smaa", "msaa_2x", "msaa_4x"]
const ANTIALIASING_LABELS := ["随场景", "关闭", "SMAA", "2× MSAA", "4× MSAA"]
const OPTIONS := {
	&"master_volume": {"section": &"audio", "label": "总音量", "default": 100},
	&"music_volume": {"section": &"audio", "label": "音乐", "default": 70},
	&"sfx_volume": {"section": &"audio", "label": "音效", "default": 80},
	&"shadow_quality": {
		"section": &"graphics", "label": "阴影品质", "default": "standard",
		"values": SHADOW_QUALITIES, "labels": ["低", "默认", "高"], "wrap_on_phone": false,
	},
	&"antialiasing": {
		"section": &"graphics", "label": "3D 抗锯齿", "default": "scene",
		"values": ANTIALIASING_MODES, "labels": ANTIALIASING_LABELS,
	},
	&"show_ceiling_lights": {"section": &"graphics", "label": "显示顶灯", "default": false, "strict_bool": true},
	&"auto_vault_enabled": {"section": &"accessibility", "label": "自动跳跃", "default": true},
	&"screen_shake_enabled": {"section": &"accessibility", "label": "屏幕抖动", "default": true},
	&"canned_laughter_enabled": {"section": &"accessibility", "label": "罐头笑声和掌声", "default": true},
}

static var _section_rows: Dictionary = {}


static func defaults() -> Dictionary:
	var result := {}
	for key: StringName in OPTIONS:
		result[String(key)] = OPTIONS[key].default
	return result


static func rows_for_section(section: StringName) -> Array:
	if not _section_rows.has(section):
		var rows: Array = []
		for key: StringName in OPTIONS:
			if OPTIONS[key].section == section:
				var row := [key, OPTIONS[key].label]
				row.make_read_only()
				rows.append(row)
		rows.make_read_only()
		_section_rows[section] = rows
	return _section_rows[section]


static func normalize(key: StringName, value: Variant) -> Variant:
	var option: Dictionary = OPTIONS[key]
	match typeof(option.default):
		TYPE_BOOL:
			if option.get("strict_bool", false):
				return value is bool and value
			return bool(value)
		TYPE_INT:
			return clampi(int(value), 0, 100)
		_:
			return value if value is String and value in option["values"] else option.default


static func display_value(key: StringName, value: Variant) -> String:
	var normalized: Variant = normalize(key, value)
	if normalized is bool:
		return "开" if normalized else "关"
	var option: Dictionary = OPTIONS[key]
	if option.has("values"):
		return option.labels[option["values"].find(normalized)]
	return str(normalized)


static func adjust_on_phone(key: StringName, value: Variant, direction: int) -> Variant:
	var normalized: Variant = normalize(key, value)
	if normalized is int:
		return clampi(normalized + direction * 5, 0, 100)
	if normalized is bool:
		return direction > 0
	var option: Dictionary = OPTIONS[key]
	var values: Array = option["values"]
	var index := values.find(normalized) + direction
	if option.get("wrap_on_phone", true):
		return values[posmod(index, values.size())]
	return values[clampi(index, 0, values.size() - 1)]
