extends Control

const STYLE := preload("res://scripts/ui/ohi_terminal_style.gd")
const BOOT_LINES := ["> INIT TERMINAL OS", "> EMPLOYEE ID: OHI-4092", "> SYNC WORKSTATION"]
const CHAR_SECONDS := 0.012
const LINE_PAUSE := 0.10
const WELCOME := "> 欢迎接入，员工 OHI-4092。"
const HANDOVER_STATUS := "正在移交控制器"
const FOOTAGE_STATUS := "正在调取录像画面"
const METER_WIDTH := 144
const INSET := 48
const BLIPS := preload("res://scripts/audio/dialogue_blips.gd")
@onready var _voice := BLIPS.new()
var _voice_line := ""

@onready var status: Label = $Status
@onready var logo_clip: Control = $LogoClip
@onready var logo: Label = $LogoClip/Logo

var elapsed := 0.0
var logo_elapsed := -1.0
var progress := 0.0
var font: FontFile


func _ready() -> void:
	add_child(_voice)


func reset_terminal() -> void:
	stop_voice()
	if font == null:
		font = STYLE.pixel_font()
		for label: Label in [logo, status]:
			label.add_theme_font_override("font", font)
			label.add_theme_color_override("font_color", STYLE.CORE)
		logo.text = STYLE.LOGO
		logo.reset_size()
		logo_clip.position = Vector2(roundf((size.x - logo.size.x) * 0.5), 123)
	elapsed = 0.0
	logo_elapsed = -1.0
	progress = 0.0
	status.text = HANDOVER_STATUS
	logo_clip.hide()
	queue_redraw()


func advance(seconds: float, ratio: float) -> void:
	elapsed += seconds
	progress = ratio
	if logo_elapsed >= 0.0:
		logo_elapsed += seconds
	elif elapsed >= 0.95 and ratio >= 0.62:
		logo_elapsed = 0.0
		status.text = FOOTAGE_STATUS
		logo_clip.show()
	_update_voice()
	if logo_clip.visible:
		logo_clip.size = Vector2(logo.size.x, roundf(logo.size.y * smoothstep(0.0, 0.32, logo_elapsed)))
	queue_redraw()


func _update_voice() -> void:
	if logo_elapsed >= 0.49:
		_reveal_voice(WELCOME, _welcome_count())
		return
	var remaining := elapsed
	for line: String in BOOT_LINES:
		if remaining < (line.length() * CHAR_SECONDS + LINE_PAUSE):
			_reveal_voice(line, mini(line.length(), floori(remaining / CHAR_SECONDS)))
			return
		remaining -= line.length() * CHAR_SECONDS + LINE_PAUSE


func _reveal_voice(line: String, count: int) -> void:
	if _voice_line != line:
		_voice.begin_line(BLIPS.TERMINAL, line)
		_voice_line = line
	_voice.reveal(count)


func _welcome_count() -> int:
	return clampi(floori((logo_elapsed - 0.49) * 39.0), 0, WELCOME.length())


func stop_voice() -> void:
	_voice_line = ""
	_voice.clear_line()


func finish() -> void:
	# Fast loads can go straight to the lit mark without waiting for its reveal.
	progress = 1.0
	status.text = FOOTAGE_STATUS
	logo_elapsed = maxf(logo_elapsed, 1.2)
	logo_clip.size = logo.size
	logo_clip.show()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	if font == null:
		return
	var content_width := size.x - INSET * 2
	draw_string(font, Vector2(INSET, 32), "OHI-BIOS v4.2.1", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, STYLE.CORE)
	draw_string(font, Vector2(INSET, 32), "TERM: B2-04  [RX-ONLY]", HORIZONTAL_ALIGNMENT_RIGHT, content_width, 12, STYLE.DIM)
	for y: int in [40, 303]:
		draw_dashed_line(Vector2(INSET, y), Vector2(size.x - INSET, y), STYLE.DIM.darkened(0.32), 1.0, 4.0)
	_draw_boot_log()
	if logo_elapsed < 0.0:
		if elapsed >= 0.32:
			_draw_meter()
	else:
		_draw_company_signature()
	draw_string(font, Vector2(INSET, 324), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, STYLE.BRIGHT)
	var percent := 100 if progress >= 1.0 else mini(99, roundi(progress * 100.0))
	draw_string(font, Vector2(INSET, 324), "%d%%" % percent, HORIZONTAL_ALIGNMENT_RIGHT, content_width, 12, STYLE.CORE)


func _draw_boot_log() -> void:
	var time_left := elapsed
	for i in BOOT_LINES.size():
		var line: String = BOOT_LINES[i]
		var count := mini(line.length(), floori(time_left / CHAR_SECONDS))
		var pos := Vector2(INSET, 63 + i * 15)
		var typed := line.left(count)
		draw_string(font, pos, typed, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, STYLE.DIM)
		time_left -= line.length() * CHAR_SECONDS + LINE_PAUSE
		if time_left < 0.0 or i == BOOT_LINES.size() - 1:
			if count < line.length() or fmod(elapsed, 1.0) < 0.55:
				var advance_x := font.get_string_size(typed, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				draw_rect(Rect2(pos + Vector2(advance_x + 2, -8), Vector2(5, 9)), STYLE.BRIGHT)
			break


func _draw_meter() -> void:
	var start := Vector2((size.x - METER_WIDTH) * 0.5, 187)
	draw_string(font, Vector2(0, 175), "读取中 / LOADING", HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, STYLE.CORE)
	draw_rect(Rect2(start, Vector2(METER_WIDTH, 9)), STYLE.DIM, false, 1.0)
	var fill_width := floori((METER_WIDTH - 4) * progress)
	if fill_width > 0:
		draw_rect(Rect2(start + Vector2(2, 2), Vector2(fill_width, 5)), STYLE.FILL)
		# A travelling glint stays inside the bytes already read, even on a long stall.
		var head := floori(fmod(elapsed * 42.0, float(METER_WIDTH)))
		if head < fill_width:
			draw_rect(Rect2(start + Vector2(head + 2, 2), Vector2(mini(5, fill_width - head), 5)), STYLE.CORE)


func _draw_company_signature() -> void:
	if logo_elapsed < 0.32:
		var beam_y := logo_clip.position.y + logo_clip.size.y
		draw_line(Vector2(logo_clip.position.x, beam_y), Vector2(logo_clip.position.x + logo.size.x, beam_y), STYLE.DIM)
		return
	var caption_y := logo_clip.position.y + logo.size.y + 17.0
	draw_string(font, Vector2(0, caption_y), "OSHIMA HEAVY INDUSTRIES", HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, STYLE.BRIGHT)
	var count := _welcome_count()
	# Reserve the final line width so the typewriter always writes left to right.
	var left := roundf((size.x - font.get_string_size(WELCOME, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) * 0.5)
	draw_string(font, Vector2(left, caption_y + 20.0), WELCOME.left(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, STYLE.CORE)
