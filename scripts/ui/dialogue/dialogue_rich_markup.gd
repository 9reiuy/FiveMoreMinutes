class_name DialogueRichMarkup
extends RefCounted

const PLAYBACK := preload("res://resources/story/story_playback.tres")

## Unified inline dialogue performance markup parser & Godot 4.7 BBCode renderer.
## Supports nestable tags inside .yarn / GDScript dialogue text:
##   [color=#ff6464]...[/color]   - local text color
##   [size=18]...[/size]          - local font size (default 14px)
##   [b]...[/b]                   - local bold emphasis
##   [blink]...[/blink]           - crisp retro rhythmic blink (via BlinkEffect)
##   [shake]...[/shake]           - local word shake
##   [pause=0.4/]                 - local typewriter pause in seconds


class BlinkEffect extends RichTextEffect:
	var bbcode := "blink"

	func _process_custom_fx(char_fx: CharFXTransform) -> bool:
		var freq := float(char_fx.env.get("freq", 4.5))
		var phase := fmod(char_fx.elapsed_time * freq, 1.0)
		char_fx.color.a = 0.14 if phase > 0.58 else 1.0
		return true


static func parse(raw_text: String, default_size: int = 14, auto_punctuation: bool = true) -> Dictionary:
	var plain := ""
	var pauses: Dictionary = {}
	var runs: Array[Dictionary] = []
	var has_style := false
	var has_pause := false
	var max_font_size := default_size

	var color_stack: Array[String] = []
	var size_stack: Array[int] = []
	var bold_depth := 0
	var blink_depth := 0
	var shake_depth := 0

	var i := 0
	var n := raw_text.length()
	var buf := ""
	var buf_start := 0

	while i < n:
		if raw_text[i] == "[":
			var close := raw_text.find("]", i + 1)
			if close > i + 1:
				var tag := raw_text.substr(i + 1, close - i - 1).strip_edges()
				var matched := false
				var new_color := ""
				var push_color := false
				var pop_color := false
				var new_size := 0
				var push_size := false
				var pop_size := false
				var delta_bold := 0
				var delta_blink := 0
				var delta_shake := 0
				var pause_sec := -1.0

				if tag.begins_with("color="):
					var cval := tag.substr(6).strip_edges()
					if not cval.is_empty():
						new_color = cval
						push_color = true
						matched = true
				elif tag == "/color":
					pop_color = true
					matched = true
				elif tag.begins_with("size="):
					var sval := tag.substr(5).strip_edges()
					if sval.is_valid_int():
						new_size = clampi(int(sval), 8, 36)
						push_size = true
						matched = true
				elif tag == "/size":
					pop_size = true
					matched = true
				elif tag == "b":
					delta_bold = 1
					matched = true
				elif tag == "/b":
					delta_bold = -1
					matched = true
				elif tag == "blink" or tag.begins_with("blink "):
					delta_blink = 1
					matched = true
				elif tag == "/blink":
					delta_blink = -1
					matched = true
				elif tag == "shake" or tag.begins_with("shake "):
					delta_shake = 1
					matched = true
				elif tag == "/shake":
					delta_shake = -1
					matched = true
				elif tag.begins_with("pause="):
					var pstr := tag.substr(6).trim_suffix("/").strip_edges()
					if pstr.is_valid_float():
						pause_sec = clampf(float(pstr), 0.02, 5.0)
						matched = true

				if matched:
					if not buf.is_empty():
						var cur_color: String = color_stack[color_stack.size() - 1] if not color_stack.is_empty() else ""
						var cur_size: int = size_stack[size_stack.size() - 1] if not size_stack.is_empty() else default_size
						runs.append({
							"text": buf,
							"start": buf_start,
							"end": plain.length(),
							"color": cur_color,
							"size": cur_size,
							"bold": bold_depth > 0,
							"blink": blink_depth > 0,
							"shake": shake_depth > 0,
						})
						buf = ""
					if pause_sec >= 0.0:
						has_pause = true
						var at_idx := plain.length()
						pauses[at_idx] = float(pauses.get(at_idx, 0.0)) + pause_sec
					if push_color:
						has_style = true
						color_stack.append(new_color)
					elif pop_color and not color_stack.is_empty():
						color_stack.pop_back()
					if push_size:
						has_style = true
						size_stack.append(new_size)
						max_font_size = maxi(max_font_size, new_size)
					elif pop_size and not size_stack.is_empty():
						size_stack.pop_back()
					if delta_bold > 0:
						has_style = true
						bold_depth += 1
					elif delta_bold < 0:
						bold_depth = maxi(0, bold_depth - 1)
					if delta_blink > 0:
						has_style = true
						blink_depth += 1
					elif delta_blink < 0:
						blink_depth = maxi(0, blink_depth - 1)
					if delta_shake > 0:
						has_style = true
						shake_depth += 1
					elif delta_shake < 0:
						shake_depth = maxi(0, shake_depth - 1)
					buf_start = plain.length()
					i = close + 1
					continue

		if buf.is_empty():
			buf_start = plain.length()
		var ch := raw_text[i]
		buf += ch
		plain += ch
		i += 1

	if not buf.is_empty():
		var cur_color2: String = color_stack[color_stack.size() - 1] if not color_stack.is_empty() else ""
		var cur_size2: int = size_stack[size_stack.size() - 1] if not size_stack.is_empty() else default_size
		runs.append({
			"text": buf,
			"start": buf_start,
			"end": plain.length(),
			"color": cur_color2,
			"size": cur_size2,
			"bold": bold_depth > 0,
			"blink": blink_depth > 0,
			"shake": shake_depth > 0,
		})

	if auto_punctuation:
		_apply_auto_punctuation_pauses(plain, pauses)
		if not pauses.is_empty():
			has_pause = true

	return {
		"plain": plain,
		"runs": runs,
		"pauses": pauses,
		"has_style": has_style,
		"has_pause": has_pause,
		"has_markup": has_style or has_pause,
		"max_font_size": max_font_size,
	}


static func _apply_auto_punctuation_pauses(plain: String, pauses: Dictionary) -> void:
	var n := plain.length()
	if n <= 1:
		return
	var closing_chars := "”」』）)》】\"'"
	var comma_chars := "，,、；;"
	var sentence_chars := "。！？!?"
	var i := 0
	while i < n:
		var ch := plain[i]
		# 1. ASCII ellipsis ("..." -> 3 dots revealed one-by-one across 0.6s, 0.2s each)
		if ch == ".":
			var j := i
			while j < n and plain[j] == ".":
				j += 1
			var count := j - i
			if count >= 2:
				var step := 0.60 / float(count)
				for k in range(i, j):
					var pos := k + 1
					if k < j - 1:
						if not pauses.has(pos):
							pauses[pos] = step
					elif j < n:
						if not pauses.has(pos):
							pauses[pos] = step
			i = j
			continue
		# 2. Chinese ellipsis ("……" -> revealed step-by-step across 0.6s, 0.3s each)
		if ch == "…":
			var j := i
			while j < n and plain[j] == "…":
				j += 1
			var count := j - i
			var step := 0.30 if count == 1 else (0.60 / float(count))
			for k in range(i, j):
				var pos := k + 1
				if k < j - 1:
					if not pauses.has(pos):
						pauses[pos] = step
				elif j < n:
					if not pauses.has(pos):
						pauses[pos] = step
			i = j
			continue
		# 3. Mid-sentence comma / pause punctuation -> 0.3s pause
		if comma_chars.contains(ch):
			var next_idx := i + 1
			if next_idx < n and not closing_chars.contains(plain[next_idx]):
				if not pauses.has(next_idx):
					pauses[next_idx] = 0.30
			i += 1
			continue
		# 4. Mid-sentence sentence-end cluster (e.g. "闭嘴。今晚..." / "B2？！那片...") -> 0.3s after cluster
		if sentence_chars.contains(ch):
			var j := i
			while j < n and (sentence_chars.contains(plain[j]) or closing_chars.contains(plain[j])):
				j += 1
			if j < n and not pauses.has(j):
				pauses[j] = 0.30
			i = j
			continue
		# 5. Mid-sentence em-dash ("——") -> 0.25s pause
		if ch == "—":
			var j := i
			while j < n and plain[j] == "—":
				j += 1
			if (j - i) >= 2 and j < n and not pauses.has(j):
				pauses[j] = 0.25
			i = j
			continue
		i += 1


static func revealed_chars_at_time(parsed: Dictionary, elapsed: float, cps: float) -> int:
	var plain := str(parsed.get("plain", ""))
	var n := plain.length()
	if n <= 0:
		return 0
	var pauses: Dictionary = parsed.get("pauses", {})
	var char_dt := 1.0 / PLAYBACK.scale_cps(maxf(4.0, cps))
	var t := float(pauses.get(0, 0.0))
	if elapsed < t:
		return 0
	var revealed := 0
	for idx in n:
		var dt := 0.0 if (idx > 0 and pauses.has(idx)) else char_dt
		t += dt
		if elapsed < t:
			break
		revealed = idx + 1
		if pauses.has(revealed):
			t += float(pauses[revealed])
			if elapsed < t:
				break
	return revealed


static func total_typing_duration(parsed: Dictionary, cps: float) -> float:
	var plain := str(parsed.get("plain", ""))
	var n := plain.length()
	if n <= 0:
		return 0.0
	var pauses: Dictionary = parsed.get("pauses", {})
	var char_dt := 1.0 / PLAYBACK.scale_cps(maxf(4.0, cps))
	var t := float(pauses.get(0, 0.0))
	for idx in n:
		t += 0.0 if (idx > 0 and pauses.has(idx)) else char_dt
		if pauses.has(idx + 1):
			t += float(pauses[idx + 1])
	return t


static func build_bbcode_prefix(
	parsed: Dictionary,
	visible_chars: int,
	default_size: int = 14,
	extra_shake_phrase: String = ""
) -> String:
	var plain := str(parsed.get("plain", ""))
	var limit := clampi(visible_chars, 0, plain.length())
	if limit <= 0:
		return ""
	var extra_start := -1
	var extra_end := -1
	if not extra_shake_phrase.is_empty():
		extra_start = plain.find(extra_shake_phrase)
		if extra_start >= 0:
			extra_end = extra_start + extra_shake_phrase.length()

	var out := ""
	for run_v in parsed.get("runs", []) as Array:
		var run := run_v as Dictionary
		var rs := int(run["start"])
		var re := int(run["end"])
		if rs >= limit:
			break
		var take := mini(re, limit) - rs
		if take <= 0:
			continue
		var slice := str(run["text"]).substr(0, take)
		var r_color := str(run.get("color", ""))
		var r_size := int(run.get("size", default_size))
		var r_bold := bool(run.get("bold", false))
		var r_blink := bool(run.get("blink", false))
		var r_shake := bool(run.get("shake", false))

		# Split slice if legacy extra_shake_phrase partially overlaps this run
		if not r_shake and extra_start >= 0 and extra_start < rs + take and extra_end > rs:
			var a := clampi(extra_start - rs, 0, take)
			var b := clampi(extra_end - rs, 0, take)
			if a > 0:
				out += _wrap_bbcode(slice.substr(0, a), r_color, r_size, default_size, r_bold, r_blink, false)
			if b > a:
				out += _wrap_bbcode(slice.substr(a, b - a), r_color, r_size, default_size, r_bold, r_blink, true)
			if b < take:
				out += _wrap_bbcode(slice.substr(b), r_color, r_size, default_size, r_bold, r_blink, false)
		else:
			out += _wrap_bbcode(slice, r_color, r_size, default_size, r_bold, r_blink, r_shake)
	return out


static func _wrap_bbcode(text: String, color_hex: String, font_size: int, default_size: int, bold: bool, blink: bool, shake: bool) -> String:
	var s := text.replace("[", "[lb]")
	if shake:
		s = "[shake rate=18 level=8 connected=0]%s[/shake]" % s
	if blink:
		s = "[blink]%s[/blink]" % s
	if bold:
		s = "[b]%s[/b]" % s
	if font_size != default_size and font_size > 0:
		s = "[font_size=%d]%s[/font_size]" % [font_size, s]
	if not color_hex.is_empty():
		var normalized := color_hex if color_hex.begins_with("#") else ("#" + color_hex)
		s = "[color=%s]%s[/color]" % [normalized, s]
	return s
