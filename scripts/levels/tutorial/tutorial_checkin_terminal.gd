extends Node
## Retro 640x360 OHI (OSHIMA HEAVY IND.) industrial BIOS terminal rendered inside Room 1's CRT tube.
## Uses zero-antialiasing Fusion Pixel 12px bitmap typography, full-frame top/bottom BIOS chrome,
## blinking terminal block cursor, and 1:1 pixel-matched embedded green cursor with 5-frame trails.

signal hdd_tick_requested
signal boot_finished
signal logo_revealed
signal greet_line_revealed(line_index: int)
signal cursor_activated
signal button_hover_changed(hovered: bool)
signal sign_in_clicked

const STYLE := preload("res://scripts/ui/ohi_terminal_style.gd")

const VIEWPORT_SIZE := STYLE.SIZE
const COLOR_BG := Color(0.0, 0.0, 0.0, 1.0)
const COLOR_GREEN_CORE := STYLE.CORE
const COLOR_GREEN_BRIGHT := STYLE.BRIGHT
const COLOR_GREEN_FILL := STYLE.FILL
const COLOR_GREEN_DIM := STYLE.DIM
const COLOR_BLACK := Color(0.0, 0.0, 0.0, 1.0)

const OHI_BLOCK_LOGO := STYLE.LOGO

const GREET_TEXTS: Array[String] = [
	"> 你好，员工 OHI-4092。",
	"> 今天是您的全勤第 2792 天。",
	"> 距离法定退休还有 11,428 天。",
	"> 感谢您为大岛重工效力。",
]

const SYNC_STEPS: Array = [
	[14, 0.14, false],
	[30, 0.12, false],
	[42, 0.42, true],
	[60, 0.12, false],
	[76, 0.14, false],
	[89, 0.50, true],
	[100, 0.35, false],
]

const CHAR_INTERVAL := 0.008
const BLINK_PERIOD := 1.0
const CURSOR_TRAIL_COUNT := 5
const MOUSE_SENSITIVITY := 0.58
const CURSOR_SAFE_MIN := Vector2(54.0, 30.0)
const CURSOR_SAFE_MAX := Vector2(572.0, 312.0)
const CURSOR_SPAWN_POS := Vector2(276.0, 266.0)

const PIXEL_CURSOR_ART: Array[String] = [
	"##............",
	"#C#...........",
	"#GC#..........",
	"#GGC#.........",
	"#GGGC#........",
	"#GGGGC#.......",
	"#GGGGGC#......",
	"#GGGGGGC#.....",
	"#GGGGGGGC#....",
	"#GGGGGGGG#....",
	"#GGGGGG####...",
	"#GGGCGGG#.....",
	"#GGC#GGG#.....",
	"#GC.##GGG#....",
	"##..#GGGG#....",
	"....#GGG#.....",
	".....#GG#.....",
	".....###......",
]

enum SeqState {
	BOOT_WAIT,
	BOOT_TYPE,
	BOOT_OK_WAIT,
	BOOT_SYNC,
	BOOT_CLEAR,
	MAIN_LOGO_WAIT,
	MAIN_GREET_WAIT,
	MAIN_BTN_WAIT,
	MAIN_INTERACTIVE,
	DONE_OK,
}

var viewport: SubViewport
var _root: Control
var _pixel_font: FontFile

var _top_left_lbl: Label
var _top_right_lbl: Label
var _bottom_left_lbl: Label
var _bottom_right_lbl: Label

var _boot_log: RichTextLabel
var _boot_log_raw := ""
var _main_screen: VBoxContainer
var _logo_group: HBoxContainer
var _logo_label: Label
var _logo_meta_labels: Array[Label] = []
var _data_box: PanelContainer
var _greet_labels: Array[Label] = []
var _action_row: HBoxContainer
var _status_labels: Array[Label] = []
var _checkin_btn: PanelContainer
var _checkin_btn_label: Label

var _ok_screen: CenterContainer
var _ok_badge_label: Label
var _ok_sub_label: Label
var _ok_chevron_label: Label

var _cursor_layer: Control
var green_cursor: TextureRect
var _trail_nodes: Array[TextureRect] = []
var _pos_history: Array[Vector2] = []
var _cursor_pos := CURSOR_SPAWN_POS
var _cursor_active := false
var _is_hovering_btn := false
var _has_signed_in := false
var _freeze_viewport_frames := -1

var _seq_state: int = SeqState.BOOT_TYPE
var _seq_timer := 0.0
var _blink_clock := 0.0
var _last_blink_on := true
var _boot_segments: Array[Dictionary] = []
var _boot_seg_idx := 0
var _boot_char_idx := 0
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
var _voice := BLIPS.new()
var _boot_base_text := ""
var _sync_step_idx := 0
var _boot_progress_pct := 0
var _greet_idx := -1


func _ready() -> void:
	add_child(_voice)
	_pixel_font = STYLE.pixel_font()
	_build_boot_segments()
	_build_viewport_ui()


func _build_boot_segments() -> void:
	_boot_segments = [
		{"text": "OHI-BIOS v4.2.1 (C) OSHIMA HEAVY IND.", "pause": 0.45, "append_ok": false},
		{"text": "\nINIT TERMINAL OS...", "pause": 0.60, "append_ok": true, "ok_pause": 0.45},
		{"text": "\nEMPLOYEE ID: OHI-4092 [REI]", "pause": 0.45, "append_ok": false},
		{"text": "\nBADGE SENSOR: ONLINE", "pause": 0.45, "append_ok": false},
		{"text": "\nNETWORK MODE: RECEIVE ONLY", "pause": 0.70, "append_ok": false},
	]


func _make_label(
	text: String,
	font_size: int,
	color: Color,
	align := HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", _pixel_font)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = align
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _build_retro_cursor_texture() -> ImageTexture:
	var h := PIXEL_CURSOR_ART.size()
	var w := PIXEL_CURSOR_ART[0].length()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in h:
		var row: String = PIXEL_CURSOR_ART[y]
		for x in w:
			match row[x]:
				"#":
					img.set_pixel(x, y, COLOR_BLACK)
				"G":
					img.set_pixel(x, y, COLOR_GREEN_BRIGHT)
				"C":
					img.set_pixel(x, y, COLOR_GREEN_CORE)
	return ImageTexture.create_from_image(img)


func _build_viewport_ui() -> void:
	viewport = SubViewport.new()
	viewport.name = "CheckInTerminalViewport"
	viewport.size = VIEWPORT_SIZE
	viewport.disable_3d = true
	viewport.transparent_bg = false
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	_root = Control.new()
	_root.name = "TerminalUI"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport.add_child(_root)

	var bg := ColorRect.new()
	bg.name = "BG"
	bg.color = COLOR_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	# Margin fits cleanly inside curved glass edges while keeping chrome corners close to the CRT bezel.
	var safe_margin := MarginContainer.new()
	safe_margin.name = "SafeMargin"
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe_margin.add_theme_constant_override("margin_left", 54)
	safe_margin.add_theme_constant_override("margin_right", 54)
	safe_margin.add_theme_constant_override("margin_top", 30)
	safe_margin.add_theme_constant_override("margin_bottom", 30)
	safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(safe_margin)

	var chrome_root := VBoxContainer.new()
	chrome_root.name = "ChromeRoot"
	chrome_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chrome_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chrome_root.add_theme_constant_override("separation", 2)
	chrome_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_margin.add_child(chrome_root)

	# --- Persistent Top System Bar ---
	var top_bar := VBoxContainer.new()
	top_bar.name = "TopChromeBar"
	top_bar.add_theme_constant_override("separation", 1)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome_root.add_child(top_bar)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_row)

	_top_left_lbl = _make_label("OHI-BIOS v4.2.1 // OSHIMA HEAVY IND.", 12, COLOR_GREEN_CORE)
	_top_left_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_top_left_lbl)

	_top_right_lbl = _make_label("TERM: B2-04  [RX-ONLY]", 12, COLOR_GREEN_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	top_row.add_child(_top_right_lbl)

	var top_rule := _make_label("=".repeat(88), 12, COLOR_GREEN_DIM)
	top_rule.clip_text = true
	top_bar.add_child(top_rule)

	# --- Middle Dynamic Screen Area ---
	var screen_stack := Control.new()
	screen_stack.name = "ScreenStack"
	screen_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome_root.add_child(screen_stack)

	_boot_log = RichTextLabel.new()
	_boot_log.name = "BootLog"
	_boot_log.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_boot_log.bbcode_enabled = false
	_boot_log.scroll_active = false
	_boot_log.fit_content = false
	_boot_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boot_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_log.add_theme_font_override("normal_font", _pixel_font)
	_boot_log.add_theme_font_size_override("normal_font_size", 12)
	_boot_log.add_theme_color_override("default_color", COLOR_GREEN_CORE)
	_boot_log.add_theme_constant_override("line_separation", 2)
	_boot_log.text = ""
	screen_stack.add_child(_boot_log)

	# --- S1: Industrial BIOS Dashboard (Left-Aligned) ---
	_main_screen = VBoxContainer.new()
	_main_screen.name = "MainScreen"
	_main_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_screen.add_theme_constant_override("separation", 4)
	_main_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_screen.visible = false
	screen_stack.add_child(_main_screen)

	_logo_group = HBoxContainer.new()
	_logo_group.name = "LogoGroup"
	_logo_group.add_theme_constant_override("separation", 18)
	_logo_group.modulate.a = 0.0
	_logo_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_screen.add_child(_logo_group)

	_logo_label = _make_label(OHI_BLOCK_LOGO, 12, COLOR_GREEN_CORE)
	_logo_label.name = "LogoLabel"
	_logo_label.add_theme_constant_override("line_spacing", -3)
	_logo_group.add_child(_logo_label)

	var meta_col := VBoxContainer.new()
	meta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_col.add_theme_constant_override("separation", 2)
	meta_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo_group.add_child(meta_col)

	_logo_meta_labels.clear()
	for spec in [
		["OSHIMA HEAVY INDUSTRIES", COLOR_GREEN_CORE],
		["大岛重工集团 · 员工考勤终端", COLOR_GREEN_CORE],
		["-".repeat(38), COLOR_GREEN_DIM],
		["SYS_STATUS : NORMAL", COLOR_GREEN_BRIGHT],
		["ATTEND_LOG : SYNCED (99.4%)", COLOR_GREEN_BRIGHT],
	]:
		var ml := _make_label(spec[0], 12, spec[1])
		ml.clip_text = true
		_logo_meta_labels.append(ml)
		meta_col.add_child(ml)

	# Framed left-aligned terminal output box
	_data_box = PanelContainer.new()
	_data_box.name = "DataBox"
	_data_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_data_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var data_sb := StyleBoxFlat.new()
	data_sb.bg_color = COLOR_BLACK
	data_sb.border_color = COLOR_GREEN_DIM
	data_sb.set_border_width_all(1)
	data_sb.content_margin_left = 10
	data_sb.content_margin_right = 10
	data_sb.content_margin_top = 5
	data_sb.content_margin_bottom = 5
	_data_box.add_theme_stylebox_override("panel", data_sb)
	_main_screen.add_child(_data_box)

	var greet_vbox := VBoxContainer.new()
	greet_vbox.add_theme_constant_override("separation", 2)
	greet_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_data_box.add_child(greet_vbox)

	_greet_labels.clear()
	for i in GREET_TEXTS.size():
		var lbl := _make_label(GREET_TEXTS[i], 12, COLOR_GREEN_CORE)
		lbl.name = "Line%d" % (i + 1)
		lbl.modulate.a = 0.0
		_greet_labels.append(lbl)
		greet_vbox.add_child(lbl)

	var mid_flex := Control.new()
	mid_flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_flex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_screen.add_child(mid_flex)

	_action_row = HBoxContainer.new()
	_action_row.name = "ActionRow"
	_action_row.modulate.a = 0.0
	_action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_screen.add_child(_action_row)

	var status_col := VBoxContainer.new()
	status_col.add_theme_constant_override("separation", 2)
	status_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_row.add_child(status_col)

	_status_labels.clear()
	var st1 := _make_label("STATUS: [ 待打卡 ]", 12, COLOR_GREEN_BRIGHT)
	var st2 := _make_label("ACCESS: LOCAL CHECK-IN", 12, COLOR_GREEN_DIM)
	_status_labels.append(st1)
	_status_labels.append(st2)
	status_col.add_child(st1)
	status_col.add_child(st2)

	var row_flex := Control.new()
	row_flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_flex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_row.add_child(row_flex)

	_checkin_btn = PanelContainer.new()
	_checkin_btn.name = "CheckInBtn"
	_checkin_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_checkin_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_checkin_btn_label = _make_label("> 点击完成今日签到 [F]", 12, COLOR_GREEN_CORE, HORIZONTAL_ALIGNMENT_CENTER)
	_checkin_btn_label.name = "Label"
	_checkin_btn.add_child(_checkin_btn_label)
	_update_button_visual(false)
	_action_row.add_child(_checkin_btn)

	var bottom_gap := Control.new()
	bottom_gap.custom_minimum_size = Vector2(0, 6)
	bottom_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_screen.add_child(bottom_gap)

	# --- S2 ~ S4: Crisp 2x Bitmap Check-In Confirmation ---
	_ok_screen = CenterContainer.new()
	_ok_screen.name = "OkScreen"
	_ok_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ok_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ok_screen.visible = false
	screen_stack.add_child(_ok_screen)

	var ok_vbox := VBoxContainer.new()
	ok_vbox.add_theme_constant_override("separation", 12)
	ok_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ok_screen.add_child(ok_vbox)

	var ok_badge := PanelContainer.new()
	ok_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = COLOR_GREEN_FILL
	badge_style.border_color = COLOR_GREEN_CORE
	badge_style.set_border_width_all(1)
	badge_style.content_margin_left = 16
	badge_style.content_margin_right = 16
	badge_style.content_margin_top = 8
	badge_style.content_margin_bottom = 8
	ok_badge.add_theme_stylebox_override("panel", badge_style)
	_ok_badge_label = _make_label("[ OK ] 签到完成 // OHI-4092", 24, COLOR_BLACK, HORIZONTAL_ALIGNMENT_CENTER)
	ok_badge.add_child(_ok_badge_label)
	ok_vbox.add_child(ok_badge)

	_ok_sub_label = _make_label(">>> 请前往右侧核验区 >>>", 24, COLOR_GREEN_CORE, HORIZONTAL_ALIGNMENT_CENTER)
	ok_vbox.add_child(_ok_sub_label)

	_ok_chevron_label = _make_label("▶  ▶  ▶     ▶  ▶  ▶", 12, COLOR_GREEN_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	ok_vbox.add_child(_ok_chevron_label)

	# --- Persistent Bottom System Bar ---
	var bottom_bar := VBoxContainer.new()
	bottom_bar.name = "BottomChromeBar"
	bottom_bar.add_theme_constant_override("separation", 1)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chrome_root.add_child(bottom_bar)

	var bottom_rule := _make_label("=".repeat(88), 12, COLOR_GREEN_DIM)
	bottom_rule.clip_text = true
	bottom_bar.add_child(bottom_rule)

	var bottom_row := HBoxContainer.new()
	bottom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.add_child(bottom_row)

	_bottom_left_lbl = _make_label("[F1] 帮助不可用   [ESC] 权限锁定   MEM: 640K OK", 12, COLOR_GREEN_DIM)
	_bottom_left_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(_bottom_left_lbl)

	_bottom_right_lbl = _make_label("08:00:00  DAY-2792", 12, COLOR_GREEN_BRIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	bottom_row.add_child(_bottom_right_lbl)

	# --- Topmost 1:1 Embedded CursorLayer ---
	_cursor_layer = Control.new()
	_cursor_layer.name = "CursorLayer"
	_cursor_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cursor_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_cursor_layer)

	var cursor_tex := _build_retro_cursor_texture()
	green_cursor = TextureRect.new()
	green_cursor.name = "GreenCursor"
	green_cursor.texture = cursor_tex
	green_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	green_cursor.stretch_mode = TextureRect.STRETCH_SCALE
	green_cursor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	green_cursor.custom_minimum_size = Vector2(14, 18)
	green_cursor.size = Vector2(14, 18)
	green_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	green_cursor.visible = false
	_cursor_layer.add_child(green_cursor)

	_setup_cursor_trails()


func _setup_cursor_trails() -> void:
	_trail_nodes.clear()
	_pos_history.clear()
	for i in CURSOR_TRAIL_COUNT:
		var ghost := green_cursor.duplicate() as TextureRect
		ghost.name = "GreenCursorTrail_%d" % i
		ghost.visible = false
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ratio := 1.0 - float(i + 1) / float(CURSOR_TRAIL_COUNT + 1)
		ghost.modulate = Color(0.16, 1.0, 0.48, ratio * 0.45)
		_cursor_layer.add_child(ghost)
		_cursor_layer.move_child(ghost, 0)
		_trail_nodes.append(ghost)
		_pos_history.append(_cursor_pos)


func _update_button_visual(hovered: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.border_color = COLOR_GREEN_BRIGHT
	sb.set_border_width_all(1)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if hovered:
		sb.bg_color = COLOR_GREEN_FILL
		_checkin_btn_label.add_theme_color_override("font_color", COLOR_BLACK)
	else:
		sb.bg_color = COLOR_BLACK
		_checkin_btn_label.add_theme_color_override("font_color", COLOR_GREEN_CORE)
	_checkin_btn.add_theme_stylebox_override("panel", sb)


func _process(delta: float) -> void:
	var real_delta := maxf(delta / maxf(Engine.time_scale, 0.001), 0.0)
	_blink_clock += real_delta
	var blink_on := fmod(_blink_clock, BLINK_PERIOD) < (BLINK_PERIOD * 0.5)
	_step_sequence(real_delta)
	if blink_on != _last_blink_on:
		_last_blink_on = blink_on
		_refresh_blinking_cursors(blink_on)
	_update_cursor_trails()
	if _freeze_viewport_frames > 0:
		_freeze_viewport_frames -= 1
		if _freeze_viewport_frames == 0 and is_instance_valid(viewport):
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _refresh_blinking_cursors(blink_on: bool) -> void:
	if is_instance_valid(_boot_log) and _boot_log.visible:
		_boot_log.text = _boot_log_raw + (" █" if blink_on else "")
	if is_instance_valid(_main_screen) and _main_screen.visible and _greet_idx >= 0:
		var active_idx := mini(_greet_idx, _greet_labels.size() - 1)
		for i in _greet_labels.size():
			var base: String = GREET_TEXTS[i]
			_greet_labels[i].text = base + (" █" if i == active_idx and blink_on else "")


func _step_sequence(dt: float) -> void:
	match _seq_state:
		SeqState.BOOT_TYPE:
			_seq_timer -= dt
			while _seq_timer <= 0.0 and _seq_state == SeqState.BOOT_TYPE:
				if _boot_seg_idx >= _boot_segments.size():
					_start_boot_sync()
					break
				var seg := _boot_segments[_boot_seg_idx]
				var txt: String = seg["text"]
				if _boot_char_idx == 0:
					_voice.begin_line(BLIPS.TERMINAL, txt)
				if _boot_char_idx < txt.length():
					var ch: String = txt.substr(_boot_char_idx, 1)
					_boot_log_raw += ch
					_boot_log.text = _boot_log_raw + (" █" if _last_blink_on else "")
					_boot_char_idx += 1
					_voice.reveal(_boot_char_idx)
					_seq_timer += CHAR_INTERVAL
				else:
					if bool(seg.get("append_ok", false)):
						_seq_state = SeqState.BOOT_OK_WAIT
						_seq_timer = float(seg.get("pause", 0.60))
					else:
						_seq_state = SeqState.BOOT_WAIT
						_seq_timer = float(seg.get("pause", 0.45))
		SeqState.BOOT_OK_WAIT:
			_seq_timer -= dt
			if _seq_timer <= 0.0:
				var seg := _boot_segments[_boot_seg_idx]
				_boot_log_raw += " OK"
				_boot_log.text = _boot_log_raw + (" █" if _last_blink_on else "")
				_voice.begin_line(BLIPS.TERMINAL, "OK", true)
				_seq_state = SeqState.BOOT_WAIT
				_seq_timer = float(seg.get("ok_pause", 0.45))
		SeqState.BOOT_WAIT:
			_seq_timer -= dt
			if _seq_timer <= 0.0:
				_boot_seg_idx += 1
				_boot_char_idx = 0
				if _boot_seg_idx >= _boot_segments.size():
					_start_boot_sync()
				else:
					_seq_state = SeqState.BOOT_TYPE
					_seq_timer = 0.0
		SeqState.BOOT_SYNC:
			_seq_timer -= dt
			while _seq_timer <= 0.0 and _seq_state == SeqState.BOOT_SYNC:
				_sync_step_idx += 1
				if _sync_step_idx >= SYNC_STEPS.size():
					_boot_log.visible = false
					_seq_state = SeqState.BOOT_CLEAR
					_seq_timer = 0.25
					break
				_apply_sync_step(_sync_step_idx)
		SeqState.BOOT_CLEAR:
			_seq_timer -= dt
			if _seq_timer <= 0.0:
				boot_finished.emit()
				_enter_main_logo()
		SeqState.MAIN_LOGO_WAIT:
			_seq_timer -= dt
			if _seq_timer <= 0.0:
				_greet_idx = 0
				_reveal_next_greet_line()
		SeqState.MAIN_GREET_WAIT:
			_seq_timer -= dt
			if _seq_timer <= 0.0:
				if _greet_idx + 1 < _greet_labels.size():
					_greet_idx += 1
					_reveal_next_greet_line()
				else:
					_seq_state = SeqState.MAIN_BTN_WAIT
					_seq_timer = 0.35
		SeqState.MAIN_BTN_WAIT:
			_seq_timer -= dt
			if _seq_timer <= 0.0:
				_activate_checkin_button_and_cursor()


func _start_boot_sync() -> void:
	_boot_base_text = _boot_log_raw + "\n\nSYNCING PROFILE "
	_sync_step_idx = 0
	_seq_state = SeqState.BOOT_SYNC
	_seq_timer = 0.0
	_apply_sync_step(0)


func _apply_sync_step(idx: int) -> void:
	var step: Array = SYNC_STEPS[idx]
	var pct: int = step[0]
	var hold: float = step[1]
	var click_sfx: bool = step[2]
	_boot_progress_pct = pct
	var filled := clampi(pct / 5, 0, 20)
	var bar := "[%s%s] %d%%" % ["█".repeat(filled), "░".repeat(20 - filled), pct]
	_boot_log_raw = _boot_base_text + bar
	_boot_log.text = _boot_log_raw + (" █" if _last_blink_on else "")
	if click_sfx:
		hdd_tick_requested.emit()
	_seq_timer += hold


func _enter_main_logo() -> void:
	_boot_log.visible = false
	_main_screen.visible = true
	_logo_group.modulate.a = 1.0
	logo_revealed.emit()
	_seq_state = SeqState.MAIN_LOGO_WAIT
	_seq_timer = 0.55


func _reveal_next_greet_line() -> void:
	if _greet_idx >= 0 and _greet_idx < _greet_labels.size():
		_greet_labels[_greet_idx].modulate.a = 1.0
		_refresh_blinking_cursors(_last_blink_on)
		_voice.begin_line(BLIPS.TERMINAL, GREET_TEXTS[_greet_idx], true)
		greet_line_revealed.emit(_greet_idx)
	_seq_state = SeqState.MAIN_GREET_WAIT
	_seq_timer = 0.55


func _activate_checkin_button_and_cursor() -> void:
	_action_row.modulate.a = 1.0
	_update_button_visual(false)
	_blink_clock = 0.0
	_last_blink_on = true
	_refresh_blinking_cursors(true)
	_cursor_pos = CURSOR_SPAWN_POS
	_pos_history.clear()
	for _i in CURSOR_TRAIL_COUNT + 1:
		_pos_history.append(_cursor_pos)
	green_cursor.position = _cursor_pos
	green_cursor.visible = true
	for ghost in _trail_nodes:
		ghost.position = _cursor_pos
		ghost.visible = true
	_cursor_active = true
	_seq_state = SeqState.MAIN_INTERACTIVE
	_refresh_hover_state()
	cursor_activated.emit()


func _update_cursor_trails() -> void:
	if not is_instance_valid(green_cursor) or not green_cursor.visible:
		return
	_pos_history.push_front(_cursor_pos)
	if _pos_history.size() > CURSOR_TRAIL_COUNT + 1:
		_pos_history.pop_back()
	for i in _trail_nodes.size():
		if i + 1 < _pos_history.size():
			_trail_nodes[i].position = _pos_history[i + 1]


func _refresh_hover_state() -> void:
	var btn_rect := _checkin_btn.get_global_rect()
	var hovered := btn_rect.size != Vector2.ZERO and btn_rect.has_point(_cursor_pos)
	if hovered != _is_hovering_btn:
		_is_hovering_btn = hovered
		_update_button_visual(_is_hovering_btn)
		button_hover_changed.emit(_is_hovering_btn)


func handle_input(event: InputEvent) -> bool:
	if not _cursor_active or _has_signed_in:
		return false
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_cursor_pos += mm.relative * MOUSE_SENSITIVITY
		_cursor_pos.x = clampf(_cursor_pos.x, CURSOR_SAFE_MIN.x, CURSOR_SAFE_MAX.x)
		_cursor_pos.y = clampf(_cursor_pos.y, CURSOR_SAFE_MIN.y, CURSOR_SAFE_MAX.y)
		green_cursor.position = _cursor_pos
		_refresh_hover_state()
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _is_hovering_btn:
			trigger_sign_in()
			return true
	elif event is InputEventKey:
		var k := event as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if k.pressed and not k.echo and code == KEY_F:
			trigger_sign_in()
			return true
	return false


func trigger_sign_in() -> void:
	if _has_signed_in:
		return
	_has_signed_in = true
	_voice.clear_line()
	_cursor_active = false
	_seq_state = SeqState.DONE_OK
	_boot_log.visible = false
	_main_screen.visible = false
	_ok_screen.visible = true
	if is_instance_valid(_status_labels[0]):
		_status_labels[0].text = "STATUS: [ 已签到 ]"
	# Keep green_cursor visible and frozen at its final coordinates inside the CRT screen.
	sign_in_clicked.emit()


func schedule_viewport_freeze(frames := 14) -> void:
	_freeze_viewport_frames = maxi(frames, 1)


func get_texture() -> ViewportTexture:
	return viewport.get_texture() if is_instance_valid(viewport) else null


func is_cursor_active() -> bool:
	return _cursor_active


func is_hovering_button() -> bool:
	return _is_hovering_btn


func get_cursor_pos() -> Vector2:
	return _cursor_pos


func get_button_center() -> Vector2:
	if is_instance_valid(_checkin_btn):
		return _checkin_btn.get_global_rect().get_center()
	return Vector2(490.0, 250.0)


func get_trail_positions() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	for ghost in _trail_nodes:
		pts.append(ghost.position)
	return pts


func get_boot_progress_pct() -> int:
	return _boot_progress_pct


func get_rendered_text_snapshot() -> String:
	var parts: PackedStringArray = []
	if is_instance_valid(_top_left_lbl):
		parts.append(_top_left_lbl.text)
		parts.append(_top_right_lbl.text)
	if is_instance_valid(_boot_log) and _boot_log.visible:
		parts.append(_boot_log_raw)
	if is_instance_valid(_main_screen) and _main_screen.visible:
		if _logo_group.modulate.a > 0.5:
			parts.append(_logo_label.text)
			for ml in _logo_meta_labels:
				parts.append(ml.text)
		for lbl in _greet_labels:
			if lbl.modulate.a > 0.5:
				parts.append(lbl.text)
		if _action_row.modulate.a > 0.5:
			for sl in _status_labels:
				parts.append(sl.text)
			parts.append(_checkin_btn_label.text)
	if is_instance_valid(_ok_screen) and _ok_screen.visible:
		parts.append(_ok_badge_label.text)
		parts.append(_ok_sub_label.text)
	if is_instance_valid(_bottom_left_lbl):
		parts.append(_bottom_left_lbl.text)
		parts.append(_bottom_right_lbl.text)
	return "\n".join(parts)
