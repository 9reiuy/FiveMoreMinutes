class_name DeathCrtEffect
extends CanvasLayer

const SFX := preload("res://scripts/audio/sfx_manager.gd")
const PRIMARY_FONT_FILE: FontFile = preload("res://assets/fonts/boutique_bitmap/BoutiqueBitmap9x9_Bold_1.9.ttf")
const FALLBACK_FONT_FILE: FontFile = preload("res://assets/fonts/fusion_pixel/fusion-pixel-12px-proportional-zh_hans.ttf")
const TEXT_GLITCH_SHADER: Shader = preload("res://shaders/bios_text_glitch.gdshader")
const TAKEOVER_TEXT := "按 R 重新接管"
const BROKEN_GLYPHS := "#/0░X]▒?+"
const RETRY_REVEAL_SECONDS := 0.22
const DEFAULT_DURATION := 1.85
const MOTION_HOLD_SECONDS := 0.12
const REPORT_HOLD_SECONDS := 0.15
const CLEAR_FLASH_SECONDS := 0.14
const CLEAR_TEXT_DELAY := 0.065
const LOG_START := 0.27
const LOG_COMPLETE := 0.84
const LOG_SIZE := Vector2i(640, 360)
const LOG_MARGIN := Vector2(18.0, 14.0)
const LOG_BODY_TOP := 65.0
const LOG_FONT_SIZE := 15
const LOG_LINE_HEIGHT := 18.0
const LOG_MIN_WRAP_WIDTH := 132.0
const LOG_BODY_CLEARANCE := 10.0
const RETRY_HEAD_GAP := 7.0

signal finished
signal motion_started

const BIOS_LINES := [
	{
		"text": "致命错误",
		"start": LOG_START,
		"end": 0.31,
		"mode": "stamp",
		"color": Color(0.88, 0.91, 0.98, 0.98),
	},
	{
		"text": "FATAL ERROR",
		"start": 0.286,
		"end": 0.326,
		"mode": "stamp",
		"color": Color(1.0, 0.30, 0.39, 0.98),
	},
	{
		"text": "[OHI-4.21] Emergency Reboot : 员工生命体征归零",
		"top": LOG_BODY_TOP,
		"start": 0.44,
		"end": 0.83,
		"mode": "slow_typewriter",
		"color": Color(0.88, 0.91, 0.98, 0.98),
	},
	{
		"text": "04A MITARBEITER-BETRIEBSSYSTEM (OHI-BIOS v4.2.1)",
		"start": 0.335,
		"end": 0.375,
		"mode": "burst",
		"color": Color(0.82, 0.86, 0.94, 0.96),
	},
	{
		"text": "Batch: PERSONALROTATION_Q3 [项目: 季度部门批次轮换-资产核销]",
		"start": 0.350,
		"end": 0.392,
		"mode": "burst",
		"color": Color(0.80, 0.85, 0.93, 0.95),
	},
	{
		"text": " Sachbearbeiter / 基层职员-Lv.2 / OHI-4092-ASSET",
		"start": 0.365,
		"end": 0.408,
		"mode": "burst",
		"color": Color(0.78, 0.83, 0.92, 0.94),
	},
	{
		"text": "gi-9 j Starte OHI-Backup-Log.. [正在回滚工位班次档案...]",
		"start": 0.382,
		"end": 0.625,
		"mode": "proxy_wake",
		"color": Color(0.86, 0.90, 0.97, 0.97),
	},
	{
		"text": ">> 检测到工位生命体征归零 [VITAL_FLATLINE]",
		"start": 0.428,
		"end": 0.472,
		"mode": "snap",
		"color": Color(0.84, 0.88, 0.96, 0.96),
	},
	{
		"text": ">> 触发《劳动合同补充附件-███》：遗体工时补偿协议",
		"start": 0.462,
		"end": 0.605,
		"mode": "steady",
		"color": Color(0.82, 0.87, 0.96, 0.96),
	},
	{
		"text": ">> 正在核算耗材折旧记录 (ABSCHREIBUNG_LOG)... 98%",
		"start": 0.500,
		"end": 0.685,
		"mode": "percent_count",
		"color": Color(0.82, 0.87, 0.96, 0.96),
	},
	{
		"text": ">> 冻结工号权限... 回收劳保配给... 等待批次复核...",
		"start": 0.538,
		"end": 0.745,
		"mode": "staccato_3",
		"color": Color(0.80, 0.85, 0.94, 0.94),
	},
	{
		"text": "工伤不予认定",
		"start": 0.575,
		"end": 0.600,
		"mode": "stamp",
		"color": Color(0.92, 0.88, 0.94, 0.98),
	},
	{
		"text": "ABSCHREIBUNGABSCHREIBUNGABSCHREIBUNGABSCHREIBUNG...",
		"start": 0.440,
		"end": 0.775,
		"mode": "overload_stream",
		"color": Color(0.82, 0.86, 0.95, 0.96),
	},
]

@onready var overlay: ColorRect = $CrtOverlay
@onready var material: ShaderMaterial = $CrtOverlay.material
@onready var silhouettes: Node2D = $WhiteSilhouettes
@onready var retry_prompt: Label = $DeathPromptLabel

var active := false
var effect_progress := 0.0
var effect_duration := DEFAULT_DURATION
var text_viewport: SubViewport
var text_display: TextureRect
var text_shader_material: ShaderMaterial
var terminal_canvas: _BiosTerminalCanvas
var slice_pool: Array[_ClipSliceBand] = []
var bios_font: FontVariation
var drone_player: AudioStreamPlayer
var _drone_triggered := false
var _crt_elapsed := 0.0
var _silhouette_planes: Array[Dictionary] = []
var _live_frame: Callable
var _motion_released := false
var _log_rows: Array[Dictionary] = []
var _log_exclusion := Rect2()
static var _bios_drone_streams:Dictionary={}

static func prepare_audio()->void:
	_build_bios_drone_stream(1.65)


class _ClipSliceBand extends Control:
	var font_ref: Font
	var draw_text := ""
	var font_size := 14
	var text_origin := Vector2.ZERO
	var text_scale := Vector2.ONE
	var primary_color := Color.WHITE
	var ghost_spread := 2.0
	var smear_offset := 0.0
	var cursor_bounce := false

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if font_ref == null or draw_text.is_empty():
			return
		var local_pos := text_origin - position
		var scaled_pos := Vector2(local_pos.x / maxf(text_scale.x, 0.001), local_pos.y / maxf(text_scale.y, 0.001))
		draw_set_transform(Vector2.ZERO, 0.0, text_scale)

		# Wide horizontal motion smear ONLY during the brief initial burst lock-in (like f=94..98)
		if smear_offset > 0.35:
			draw_string(
				font_ref,
				scaled_pos + Vector2(smear_offset, 0.0),
				draw_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size,
				Color(0.42, 0.62, 0.96, primary_color.a * 0.42)
			)
			draw_string(
				font_ref,
				scaled_pos + Vector2(smear_offset * 0.48, 0.0),
				draw_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size,
				Color(0.72, 0.80, 0.96, primary_color.a * 0.35)
			)
			draw_string(
				font_ref,
				scaled_pos - Vector2(smear_offset * 0.52, 0.0),
				draw_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size,
				Color(0.88, 0.28, 0.36, primary_color.a * 0.30)
			)

		# Subtle CRT double-vision shadow (keeps characters crisp and legible)
		draw_string(
			font_ref,
			scaled_pos + Vector2(ghost_spread, 0.8),
			draw_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			font_size,
			Color(0.26, 0.44, 0.88, primary_color.a * 0.34)
		)

		if cursor_bounce and draw_text.length() > 1:
			var head_count := mini(2, draw_text.length())
			var prefix_len := draw_text.length() - head_count
			var prefix_str := draw_text.substr(0, prefix_len)
			var head_str := draw_text.substr(prefix_len, head_count)
			draw_string(
				font_ref,
				scaled_pos,
				prefix_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size,
				primary_color
			)
			var prefix_w := font_ref.get_string_size(prefix_str, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
			draw_string(
				font_ref,
				scaled_pos + Vector2(prefix_w + 1.5, -2.0),
				head_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size,
				Color(0.55, 0.78, 1.0, primary_color.a * 0.68)
			)
			draw_string(
				font_ref,
				scaled_pos + Vector2(prefix_w, 1.8),
				head_str,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size,
				primary_color
			)
		else:
			draw_string(
				font_ref,
				scaled_pos,
				draw_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				font_size,
				primary_color
			)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class _BiosTerminalCanvas extends Control:
	var owner_effect: DeathCrtEffect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Follow the camera and actor bridge before placing their live white masks.
	process_priority = 1000
	_setup_font()
	_setup_terminal_pipeline()
	_setup_drone_audio()
	retry_prompt.add_theme_font_override("font", PixelFont.get_font())
	silhouettes.draw.connect(_draw_silhouettes)
	overlay.resized.connect(_on_overlay_resized)
	set_process(false)


func _setup_font() -> void:
	bios_font = FontVariation.new()
	bios_font.base_font = PRIMARY_FONT_FILE
	bios_font.fallbacks = [FALLBACK_FONT_FILE]


func _setup_terminal_pipeline() -> void:
	text_viewport = SubViewport.new()
	text_viewport.name = "BiosTextSubViewport"
	text_viewport.size = LOG_SIZE
	text_viewport.disable_3d = true
	text_viewport.gui_disable_input = true
	text_viewport.transparent_bg = true
	text_viewport.handle_input_locally = false
	text_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	text_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(text_viewport)

	terminal_canvas = _BiosTerminalCanvas.new()
	terminal_canvas.name = "BiosTerminalCanvas"
	terminal_canvas.owner_effect = self
	terminal_canvas.size = Vector2(LOG_SIZE)
	terminal_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_viewport.add_child(terminal_canvas)

	for _idx in 28:
		var band := _ClipSliceBand.new()
		band.visible = false
		band.font_ref = bios_font
		terminal_canvas.add_child(band)
		slice_pool.append(band)

	text_display = TextureRect.new()
	text_display.name = "BiosTextGlitchDisplay"
	text_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	text_display.stretch_mode = TextureRect.STRETCH_SCALE
	text_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	text_display.texture = text_viewport.get_texture()

	text_shader_material = ShaderMaterial.new()
	text_shader_material.shader = TEXT_GLITCH_SHADER
	text_shader_material.set_shader_parameter("progress", 0.0)
	text_display.material = text_shader_material
	add_child(text_display)


func _setup_drone_audio() -> void:
	drone_player = AudioStreamPlayer.new()
	drone_player.name = "BiosDronePlayer"
	drone_player.bus = &"UI"
	drone_player.volume_db = -9.0
	drone_player.stream = _build_bios_drone_stream(1.65)
	add_child(drone_player)


func play(duration: float = DEFAULT_DURATION, pose: Array[Dictionary] = [], live_frame: Callable = Callable()) -> void:
	if active or not is_inside_tree():
		return
	active = true
	effect_progress = 0.0
	effect_duration = maxf(duration, 0.25)
	_crt_elapsed = 0.0
	material.set_shader_parameter("elapsed_seconds", _crt_elapsed)
	_silhouette_planes = pose
	_live_frame = live_frame
	_motion_released = false
	_log_exclusion = Rect2()
	_log_rows.clear()
	_expand_log_exclusion()
	silhouettes.queue_redraw()
	show()
	retry_prompt.hide()
	set_process(true)
	_drone_triggered = false
	SFX.play_event(&"crt_off")
	_set_progress(0.0)


func _process(delta: float) -> void:
	if not visible or get_tree().paused:
		return
	var seconds := delta / maxf(Engine.time_scale, 0.0001)
	_crt_elapsed += seconds
	material.set_shader_parameter("elapsed_seconds", _crt_elapsed)
	if not active:
		return
	if effect_progress == 1.0:
		_update_retry_reveal()
		return
	effect_progress = minf(1.0, _crt_elapsed / effect_duration)
	if not _motion_released and _crt_elapsed >= MOTION_HOLD_SECONDS:
		_motion_released = true
		motion_started.emit()
	elif _motion_released and _live_frame.is_valid():
		_silhouette_planes = _live_frame.call()
		if _crt_elapsed < effect_duration - CLEAR_FLASH_SECONDS:
			_expand_log_exclusion()
		silhouettes.queue_redraw()
	if not _drone_triggered and effect_progress >= 0.42:
		_drone_triggered = true
		if is_instance_valid(drone_player) and DisplayServer.get_name() != "headless":
			drone_player.play()
	_set_progress(effect_progress)
	if effect_progress == 1.0:
		_live_frame = Callable()
		_update_retry_reveal()


func _set_progress(value: float) -> void:
	material.set_shader_parameter("progress", value)
	var seconds := value * effect_duration
	var flash_start := effect_duration - CLEAR_FLASH_SECONDS
	var print_seconds := flash_start - minf(REPORT_HOLD_SECONDS, flash_start * 0.45)
	var terminal_progress := lerpf(0.22, LOG_COMPLETE, minf(seconds / print_seconds, 1.0))
	var flash_age := seconds - flash_start
	# Distort the complete report, then cut every row on the same frame.
	var show_log := terminal_progress >= LOG_START and flash_age < CLEAR_TEXT_DELAY
	if text_display.visible != show_log or value == 0.0:
		text_display.visible = show_log
		text_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if show_log else SubViewport.UPDATE_DISABLED
	var fault_burst := 0.0
	if flash_age >= 0.0 and value < 1.0:
		fault_burst = 1.0 - smoothstep(0.035, CLEAR_FLASH_SECONDS, flash_age)
		text_shader_material.set_shader_parameter("elapsed_seconds", _crt_elapsed)
	material.set_shader_parameter("fault_burst", fault_burst)
	text_shader_material.set_shader_parameter("fault_burst", fault_burst)
	text_shader_material.set_shader_parameter("progress", terminal_progress)
	_sync_slice_bands(terminal_progress, show_log)
	silhouettes.visible = not _silhouette_planes.is_empty()


func _update_retry_reveal() -> void:
	var age := maxf(_crt_elapsed - effect_duration, 0.0)
	var settle := smoothstep(0.0, RETRY_REVEAL_SECONDS * 0.9, age)
	var confirmed := floori(settle * TAKEOVER_TEXT.length())
	var flicker := floori(age * 27.0)
	var text := ""
	for index in TAKEOVER_TEXT.length():
		var glyph := TAKEOVER_TEXT[index]
		text += glyph if glyph == " " or index < confirmed else BROKEN_GLYPHS[(flicker + 3 * index) % BROKEN_GLYPHS.length()]
	retry_prompt.text = text
	retry_prompt.modulate.a = lerpf(0.45, 1.0, smoothstep(0.0, RETRY_REVEAL_SECONDS * 0.66, age))
	_place_retry_prompt()
	retry_prompt.show()
	if age >= RETRY_REVEAL_SECONDS:
		active = false
		finished.emit()


func _expand_log_exclusion() -> void:
	if _silhouette_planes.is_empty() or not _silhouette_planes[0].has("bounds"):
		return
	var body: Rect2 = _silhouette_planes[0].bounds
	var canvas_size := Vector2(LOG_SIZE)
	var padded_body := Rect2(body.position * canvas_size, body.size * canvas_size).grow(LOG_BODY_CLEARANCE)
	if _log_exclusion.encloses(padded_body):
		return
	# Leave room for the rest of the fall so small movements don't reflow the
	# report. Once backspace starts, preserve the positions of the printed rows.
	var reserve := padded_body.grow(7.0)
	_log_exclusion = _log_exclusion.merge(reserve) if _log_exclusion.has_area() else reserve
	_log_rows.clear()


func _on_overlay_resized() -> void:
	silhouettes.queue_redraw()
	if retry_prompt.visible:
		_place_retry_prompt()


func _draw_silhouettes() -> void:
	var viewport_scale := Transform2D(Vector2(overlay.size.x, 0.0), Vector2(0.0, overlay.size.y), Vector2.ZERO)
	for plane in _silhouette_planes:
		var texture_to_screen: Transform2D = plane.screen
		silhouettes.draw_set_transform_matrix(viewport_scale * texture_to_screen)
		if plane.has("region"):
			var region: Rect2 = plane.region
			silhouettes.draw_texture_rect_region(plane.texture, Rect2(Vector2.ZERO, region.size), region)
		else:
			silhouettes.draw_texture(plane.texture, Vector2.ZERO)
	silhouettes.draw_set_transform_matrix(Transform2D.IDENTITY)


func _place_retry_prompt() -> void:
	var viewport_size := overlay.size
	var label_size := retry_prompt.get_minimum_size().ceil()
	var origin := (viewport_size - label_size) * 0.5
	if not _silhouette_planes.is_empty():
		var head: Vector2 = _silhouette_planes[0].get("head", Vector2.INF)
		if head.is_finite():
			origin = head * viewport_size - Vector2(label_size.x * 0.5, label_size.y + RETRY_HEAD_GAP)
	var margin := Vector2(8.0, 8.0)
	retry_prompt.size = label_size
	retry_prompt.position = origin.clamp(margin, (viewport_size - label_size - margin).max(margin)).round()


func show_retry_prompt(message: String) -> void:
	active = false
	effect_progress = 1.0
	_silhouette_planes = []
	_live_frame = Callable()
	_set_progress(1.0)
	retry_prompt.text = message
	retry_prompt.modulate.a = 1.0
	_place_retry_prompt()
	retry_prompt.show()
	show()
	set_process(true)


func _resolve_line_text(spec: Dictionary, t: float) -> String:
	var full_text := String(spec["text"])
	var start_t := float(spec["start"])
	var end_t := float(spec["end"])
	var mode := String(spec.get("mode", "steady"))
	var raw_p := clampf((t - start_t) / maxf(end_t - start_t, 0.001), 0.0, 1.0)
	var total_chars := full_text.length()

	match mode:
		"burst":
			var burst_p := 1.0 - pow(1.0 - raw_p, 2.6)
			var chars := clampi(ceili(float(total_chars) * burst_p), 1, total_chars)
			return full_text.substr(0, chars)

		"proxy_wake":
			var body_without_prefix := "     j Starte OHI-Backup-Log.. [正在回滚工位班次档案...]"
			var first_part_len := 31
			var chars := 1
			if raw_p < 0.22:
				var p1 := raw_p / 0.22
				chars = clampi(ceili(float(first_part_len) * p1), 1, first_part_len)
			elif raw_p < 0.38:
				chars = first_part_len
			else:
				var p2 := (raw_p - 0.38) / 0.62
				chars = clampi(first_part_len + ceili(float(total_chars - first_part_len) * p2), first_part_len, total_chars)
			var source_str := full_text if raw_p >= 0.54 else body_without_prefix
			return source_str.substr(0, chars)

		"snap":
			var snap_p := clampf(pow(raw_p, 0.55), 0.0, 1.0)
			var chars := clampi(ceili(float(total_chars) * snap_p), 1, total_chars)
			return full_text.substr(0, chars)

		"steady":
			var split_idx := 17
			var chars := 1
			if raw_p < 0.48:
				chars = clampi(ceili(float(split_idx) * (raw_p / 0.48)), 1, split_idx)
			elif raw_p < 0.62:
				chars = split_idx
			else:
				var p2 := (raw_p - 0.62) / 0.38
				chars = clampi(split_idx + ceili(float(total_chars - split_idx) * p2), split_idx, total_chars)
			return full_text.substr(0, chars)

		"percent_count":
			var prefix := ">> 正在核算耗材折旧记录 (ABSCHREIBUNG_LOG)... "
			var prefix_len := prefix.length()
			if raw_p < 0.42:
				var chars := clampi(ceili(float(prefix_len) * (raw_p / 0.42)), 1, prefix_len)
				return prefix.substr(0, chars)
			elif raw_p < 0.54:
				return prefix
			elif raw_p < 0.66:
				return prefix + "14%"
			elif raw_p < 0.77:
				return prefix + "39%"
			elif raw_p < 0.88:
				return prefix + "67%"
			elif raw_p < 0.96:
				return prefix + "89%"
			else:
				return full_text

		"staccato_3":
			var c1 := ">> 冻结工号权限..."
			var c2 := ">> 冻结工号权限... 回收劳保配给..."
			var len1 := c1.length()
			var len2 := c2.length()
			if raw_p < 0.24:
				var chars := clampi(ceili(float(len1) * (raw_p / 0.24)), 1, len1)
				return full_text.substr(0, chars)
			elif raw_p < 0.38:
				return c1
			elif raw_p < 0.60:
				var p2 := (raw_p - 0.38) / 0.22
				var chars := clampi(len1 + ceili(float(len2 - len1) * p2), len1, len2)
				return full_text.substr(0, chars)
			elif raw_p < 0.74:
				return c2
			else:
				var p3 := (raw_p - 0.74) / 0.26
				var chars := clampi(len2 + ceili(float(total_chars - len2) * p3), len2, total_chars)
				return full_text.substr(0, chars)

		"stamp":
			return full_text

		"overload_stream":
			var stream_p := clampf(pow(raw_p, 0.78), 0.0, 1.0)
			var chars := clampi(ceili(float(total_chars) * stream_p), 1, total_chars)
			return full_text.substr(0, chars)

		"slow_typewriter":
			var colon_idx := 28
			var chars := 1
			if raw_p < 0.58:
				chars = clampi(ceili(float(colon_idx) * (raw_p / 0.58)), 1, colon_idx)
			elif raw_p < 0.66:
				chars = colon_idx
			else:
				var p2 := (raw_p - 0.66) / 0.34
				chars = clampi(colon_idx + ceili(float(total_chars - colon_idx) * p2), colon_idx, total_chars)
			return full_text.substr(0, chars)

	var default_chars := clampi(ceili(float(total_chars) * raw_p), 1, total_chars)
	return full_text.substr(0, default_chars)


func _allocate_band(idx: int) -> _ClipSliceBand:
	if idx < 0 or idx >= slice_pool.size():
		return null
	var band := slice_pool[idx]
	band.visible = true
	return band


func _configure_band(
	band: _ClipSliceBand,
	clip_rect: Rect2,
	origin: Vector2,
	text: String,
	font_size: int,
	scale_vec: Vector2,
	color: Color,
	ghost_spread: float,
	smear: float,
	bounce: bool
) -> void:
	if band == null:
		return
	band.position = clip_rect.position
	band.size = clip_rect.size
	band.text_origin = origin
	band.draw_text = text
	band.font_size = font_size
	band.text_scale = scale_vec
	band.primary_color = color
	band.ghost_spread = ghost_spread
	band.smear_offset = smear
	band.cursor_bounce = bounce
	band.queue_redraw()


func _visible_prefix(text: String, width: float) -> int:
	var low := 0
	var high := text.length()
	while low < high:
		var middle := (low + high + 1) >> 1
		var advance := bios_font.get_string_size(text.left(middle), HORIZONTAL_ALIGNMENT_LEFT, -1.0, LOG_FONT_SIZE).x
		if advance <= width:
			low = middle
		else:
			high = middle - 1
	return low


func _log_row_rect(top: float) -> Rect2:
	var row := Rect2(LOG_MARGIN.x, top, float(LOG_SIZE.x) - LOG_MARGIN.x * 2.0, LOG_LINE_HEIGHT)
	if not row.intersects(_log_exclusion):
		return row
	var left := maxf(0.0, _log_exclusion.position.x - row.position.x)
	var right_start := maxf(row.position.x, _log_exclusion.end.x)
	var right := maxf(0.0, row.end.x - right_start)
	# Keep the left gutter when there's room to wrap there. If the player is
	# close to that gutter, put the affected rows on the other side.
	if left >= LOG_MIN_WRAP_WIDTH or left >= right:
		row.size.x = left
	else:
		row.position.x = right_start
		row.size.x = right
	return row


func _wrap_log() -> void:
	var top := LOG_MARGIN.y
	var bottom := float(LOG_SIZE.y) - LOG_MARGIN.y
	for source_index in BIOS_LINES.size():
		var spec: Dictionary = BIOS_LINES[source_index]
		var text := String(spec["text"])
		top = maxf(top, float(spec.get("top", top)))
		var offset := 0
		while offset < text.length() and top + LOG_LINE_HEIGHT <= bottom:
			var row := _log_row_rect(top)
			top += LOG_LINE_HEIGHT
			var tail := text.substr(offset)
			var count := _visible_prefix(tail, row.size.x - 5.0)
			if count <= 0:
				continue
			if count < tail.length():
				var suffix_length := tail.length() - count
				var short_suffix := suffix_length < 6
				var earliest := floori(count * (0.42 if short_suffix else 0.60))
				var separator := tail.rfind(" ", count - 1)
				if short_suffix and separator < earliest:
					separator = tail.rfind("-", count - 1)
				if separator >= earliest:
					count = separator + 1
				elif short_suffix:
					count = maxi(1, count + suffix_length - 6)
			_log_rows.append({"source": source_index, "start": offset, "count": count, "rect": row})
			offset += count
			while offset < text.length() and text[offset] == " ":
				offset += 1


func _sync_slice_bands(t: float, show_log: bool) -> void:
	if not show_log:
		for band in slice_pool:
			band.hide()
		return
	if _log_rows.is_empty():
		_wrap_log()

	var baseline := bios_font.get_ascent(LOG_FONT_SIZE)
	var pool_cursor := 0
	var source_index := -1
	var line := ""
	for row in _log_rows:
		var spec: Dictionary = BIOS_LINES[row.source]
		var start_t := float(spec["start"])
		if t < start_t:
			continue
		if row.source != source_index:
			source_index = row.source
			line = _resolve_line_text(spec, t)
		var available := mini(row.count, line.length() - int(row.start))
		if available <= 0:
			continue

		var rect: Rect2 = row.rect
		var visible_text := line.substr(row.start, available).strip_edges(false, true)
		var origin := rect.position + Vector2(0.0, baseline)

		var mode := String(spec["mode"])
		var burst := mode in ["burst", "snap", "stamp"]
		var lock_in := 1.0 - smoothstep(start_t, start_t + 0.065, t)
		var smear := 12.0 * lock_in if burst else 0.0
		var bounce := mode == "slow_typewriter" and t < float(spec["end"]) and int(row.start) + available == line.length()
		_configure_band(_allocate_band(pool_cursor), rect, origin, visible_text,
			LOG_FONT_SIZE, Vector2.ONE, spec["color"], 1.3 + 1.8 * lock_in, smear, bounce)
		pool_cursor += 1
	for index in range(pool_cursor, slice_pool.size()):
		slice_pool[index].hide()


static func _build_bios_drone_stream(duration_sec: float) -> AudioStreamWAV:
	if _bios_drone_streams.has(duration_sec):return _bios_drone_streams[duration_sec]
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	var sample_count := maxi(1, int(stream.mix_rate * duration_sec))
	var bytes := PackedByteArray()
	bytes.resize(sample_count)
	var phase_sub := 0.0
	var phase_harm := 0.0
	var phase_pulse := 0.0
	for idx in sample_count:
		var p := float(idx) / float(maxi(1, sample_count - 1))
		var freq := lerpf(110.0, 66.0, pow(p, 0.85))
		phase_sub += TAU * freq / float(stream.mix_rate)
		phase_harm += TAU * (freq * 2.0) / float(stream.mix_rate)
		var saw := 2.0 * (phase_sub / TAU - floorf(0.5 + phase_sub / TAU))
		var sq := 1.0 if sin(phase_sub) >= 0.0 else -1.0
		var sub_wave := sin(phase_sub) * 0.55 + saw * 0.28 + sq * 0.17 + sin(phase_harm) * 0.18

		var tick_signal := 0.0
		if p < 0.68:
			var tick_slot := int(p * 38.0)
			var slot_local := fposmod(p * 38.0, 1.0)
			if slot_local < 0.32 and (tick_slot % 2 == 0 or tick_slot % 3 == 0):
				var tick_freq := 680.0 + float((tick_slot * 137) % 520)
				phase_pulse += TAU * tick_freq / float(stream.mix_rate)
				tick_signal = sin(phase_pulse) * (1.0 - slot_local / 0.32) * 0.22

		var attack := clampf(p / 0.08, 0.0, 1.0)
		var release := clampf((1.0 - p) / 0.16, 0.0, 1.0)
		var swell := lerpf(0.65, 1.0, clampf(p / 0.72, 0.0, 1.0))
		var env := attack * release * swell
		var sample := (sub_wave * 0.82 + tick_signal) * env
		bytes[idx] = clampi(int(128.0 + sample * 44.0), 0, 255)
	stream.data = bytes
	if _bios_drone_streams.size()>=8:_bios_drone_streams.clear()
	_bios_drone_streams[duration_sec]=stream
	return stream
