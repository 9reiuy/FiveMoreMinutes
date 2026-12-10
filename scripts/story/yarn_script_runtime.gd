class_name YarnScriptRuntime
extends RefCounted

## Zero-dependency standard Yarn Spinner (.yarn) parser & runtime compiler for Godot 4.7.
## Reads standard Yarn v3 files directly from res://story/*.yarn and compiles nodes into
## PrologueStoryDialogue script dictionaries, preserving exact line IDs, expressions, FX tags,
## shake emphasis, branching shortcut options, <<set>>/<<if>> variables, and stage commands.

const REI_PROLOGUE := "res://story/00_prologue_rei.yarn"
const P2_PROLOGUE := "res://story/01_prologue_p2.yarn"
const CHAPTER_ONE := "res://story/02_chapter1_h06.yarn"
const MAIN_BOOKS := [REI_PROLOGUE, P2_PROLOGUE, CHAPTER_ONE]
const STANDALONE_BOOKS := [REI_PROLOGUE]

static var _file_cache: Dictionary = {}
static var _file_mtimes: Dictionary = {}
static var _read_nodes: Dictionary = {}
static var _read_variables: Dictionary = {}
static var variables: Dictionary = {}


static func clear_cache() -> void:
	_file_cache.clear()
	_file_mtimes.clear()
	_read_nodes.clear()
	_read_variables.clear()


static func set_var(var_name: String, value: Variant) -> void:
	var key := var_name.trim_prefix("$")
	variables[key] = value


static func get_var(var_name: String, default_value: Variant = null) -> Variant:
	var key := var_name.trim_prefix("$")
	return variables.get(key, default_value)


static func load_nodes(yarn_path: String) -> Dictionary:
	var mtime := FileAccess.get_modified_time(yarn_path) if FileAccess.file_exists(yarn_path) else 0
	if _file_cache.has(yarn_path) and int(_file_mtimes.get(yarn_path, -1)) == mtime:
		return _file_cache[yarn_path] as Dictionary
	_read_nodes.erase(yarn_path)
	var nodes: Dictionary = {}
	if not FileAccess.file_exists(yarn_path):
		push_error("YarnScriptRuntime: file not found: %s" % yarn_path)
		return nodes
	var file := FileAccess.open(yarn_path, FileAccess.READ)
	if file == null:
		push_error("YarnScriptRuntime: failed to open %s" % yarn_path)
		return nodes
	var raw := file.get_as_text().replace("\r\n", "\n").replace("\r", "\n")
	file.close()

	var lines := raw.split("\n")
	var current_headers: Dictionary = {}
	var current_body := PackedStringArray()
	var in_body := false
	for line in lines:
		var trimmed := line.strip_edges()
		if trimmed == "===":
			var title := str(current_headers.get("title", "")).strip_edges()
			if not title.is_empty():
				nodes[StringName(title)] = {
					"headers": current_headers.duplicate(true),
					"body": current_body.duplicate(),
				}
			current_headers = {}
			current_body = PackedStringArray()
			in_body = false
			continue
		if not in_body:
			if trimmed == "---":
				in_body = true
				continue
			if trimmed.is_empty() or trimmed.begins_with("//"):
				continue
			var colon := trimmed.find(":")
			if colon > 0:
				var hk := trimmed.substr(0, colon).strip_edges()
				var hv := trimmed.substr(colon + 1).strip_edges()
				current_headers[hk] = hv
		else:
			current_body.append(line)

	_file_cache[yarn_path] = nodes
	_file_mtimes[yarn_path] = mtime
	return nodes


## Returns a compiled node's line text by #id (falling back safely if missing).
static func get_line_text(yarn_path: String, node_title: StringName, line_id: StringName, fallback: String = "") -> String:
	var nodes := _lines_for_read(yarn_path, node_title)
	if nodes.has(line_id):
		return str((nodes[line_id] as Dictionary).get("text", fallback))
	return fallback


## Returns a compiled node's choice button labels attached to line_id.
static func get_line_choice_texts(yarn_path: String, node_title: StringName, line_id: StringName, fallback: Array = []) -> Array:
	var nodes := _lines_for_read(yarn_path, node_title)
	if nodes.has(line_id):
		var raw_choices: Array = (nodes[line_id] as Dictionary).get("choices", [])
		if not raw_choices.is_empty():
			var out: Array = []
			for c_v in raw_choices:
				out.append(str((c_v as Dictionary).get("text", "")))
			return out
	return fallback.duplicate()


## Caption callers only read line data. Playable sequences compile separately with their own callbacks.
static func _lines_for_read(yarn_path: String, node_title: StringName) -> Dictionary:
	var book := load_nodes(yarn_path)
	if not book.has(node_title):
		return {}
	if _read_variables != variables:
		_read_nodes.clear()
		_read_variables = variables.duplicate(true)
	var chapters: Dictionary = _read_nodes.get_or_add(yarn_path, {})
	if not chapters.has(node_title):
		chapters[node_title] = compile_node(yarn_path, node_title).nodes
	return chapters[node_title]


## Compiles a Yarn node into {"nodes": Dictionary, "start_id": StringName} suitable for
## PrologueStoryDialogue.start_script(compiled.nodes, compiled.start_id).
static func compile_node(yarn_path: String, node_title: StringName, command_handler: Callable = Callable(),
		line_revision: Callable = Callable()) -> Dictionary:
	var all_nodes := load_nodes(yarn_path)
	if not all_nodes.has(node_title):
		push_error("YarnScriptRuntime: node '%s' not found in %s" % [String(node_title), yarn_path])
		return {"nodes": {}, "start_id": &""}
	var node_data := all_nodes[node_title] as Dictionary
	var body := node_data["body"] as PackedStringArray
	var parsed := _parse_block(body, 0, 0)
	var ast := parsed["items"] as Array

	var out_nodes: Dictionary = {}
	var seq_counter := [0]
	var run_commands := _run_command_batch.bind(command_handler, line_revision)
	var compiled := _compile_items(ast, &"", String(node_title), out_nodes, seq_counter, run_commands)
	return {
		"nodes": out_nodes,
		"start_id": compiled["entry"] as StringName,
	}


## Extracts flat ordered lines from a lightweight bark node (e.g. Prologue_07_Diner_Barks).
static func load_flat_lines(yarn_path: String, node_title: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var all_nodes := load_nodes(yarn_path)
	if not all_nodes.has(node_title):
		push_error("YarnScriptRuntime: bark node '%s' not found in %s" % [String(node_title), yarn_path])
		return result
	var body := (all_nodes[node_title] as Dictionary)["body"] as PackedStringArray
	var parsed := _parse_block(body, 0, 0)
	for item_v in parsed["items"] as Array:
		var item := item_v as Dictionary
		if item.get("type", "") == "line":
			result.append(_build_line_dict(item, _run_command_batch.bind(Callable(), Callable())))
	return result


static func _indent_of(raw: String) -> int:
	var cols := 0
	for i in raw.length():
		var ch := raw[i]
		if ch == " ":
			cols += 1
		elif ch == "\t":
			cols += 4
		else:
			break
	return cols


static func _parse_block(lines: PackedStringArray, start_idx: int, min_indent: int) -> Dictionary:
	var items: Array = []
	var pending_cmds: Array[String] = []
	var i := start_idx
	var total := lines.size()

	while i < total:
		var raw := lines[i]
		var trimmed := raw.strip_edges()
		if trimmed.is_empty() or trimmed.begins_with("//"):
			i += 1
			continue
		var indent := _indent_of(raw)
		if indent < min_indent:
			break
		if (trimmed == "<<else>>" or trimmed == "<<endif>>") and indent == min_indent:
			break

		if trimmed.begins_with("->"):
			var choices: Array = []
			var opt_indent := indent
			while i < total:
				var r2 := lines[i]
				var s2 := r2.strip_edges()
				if s2.is_empty() or s2.begins_with("//"):
					i += 1
					continue
				var ind2 := _indent_of(r2)
				if ind2 != opt_indent or not s2.begins_with("->"):
					break
				var label := s2.substr(2).strip_edges()
				var hash_pos := label.find(" #")
				if hash_pos != -1:
					label = label.substr(0, hash_pos).strip_edges()
				i += 1
				var sub := _parse_block(lines, i, opt_indent + 1)
				i = int(sub["next_index"])
				choices.append({
					"label": label,
					"items": sub["items"],
				})
			items.append({
				"type": "choice_group",
				"commands": pending_cmds.duplicate(),
				"choices": choices,
			})
			pending_cmds.clear()
			continue

		if trimmed.begins_with("<<") and trimmed.ends_with(">>"):
			var cmd_inner := trimmed.substr(2, trimmed.length() - 4).strip_edges()
			if cmd_inner.begins_with("if "):
				var cond := cmd_inner.substr(3).strip_edges()
				i += 1
				var then_res := _parse_block(lines, i, indent + 1)
				i = int(then_res["next_index"])
				var else_items: Array = []
				if i < total and lines[i].strip_edges() == "<<else>>":
					i += 1
					var else_res := _parse_block(lines, i, indent + 1)
					i = int(else_res["next_index"])
					else_items = else_res["items"] as Array
				if i < total and lines[i].strip_edges() == "<<endif>>":
					i += 1
				items.append({
					"type": "if_group",
					"condition": cond,
					"then_items": then_res["items"],
					"else_items": else_items,
				})
				continue
			if cmd_inner.begins_with("on_finish "):
				if not items.is_empty() and (items[items.size() - 1] as Dictionary).get("type", "") == "line":
					var prev_line := items[items.size() - 1] as Dictionary
					var after_arr: Array = prev_line["after_commands"]
					after_arr.append(cmd_inner.substr(10).strip_edges())
				else:
					pending_cmds.append(cmd_inner)
				i += 1
				continue
			pending_cmds.append(cmd_inner)
			i += 1
			continue

		var line_item := _parse_line(trimmed)
		if not pending_cmds.is_empty():
			line_item["commands"] = pending_cmds.duplicate()
			pending_cmds.clear()
		items.append(line_item)
		i += 1

	if not pending_cmds.is_empty():
		items.append({
			"type": "command_only",
			"commands": pending_cmds.duplicate(),
		})

	return {"items": items, "next_index": i}


static func _find_tag_start(s: String) -> int:
	var depth := 0
	for i in s.length():
		var ch := s[i]
		if ch == "[":
			depth += 1
		elif ch == "]":
			depth = maxi(0, depth - 1)
		elif depth == 0 and ch == "#" and i > 0 and s[i - 1] == " ":
			return i - 1
	return -1


static func _parse_line(trimmed: String) -> Dictionary:
	var tags: Dictionary = {}
	var content := trimmed
	var tag_start := _find_tag_start(trimmed)
	if tag_start != -1:
		content = trimmed.substr(0, tag_start).strip_edges()
		var tag_blob := trimmed.substr(tag_start + 1).strip_edges()
		var idx := 0
		var blen := tag_blob.length()
		while idx < blen:
			if tag_blob[idx] != "#":
				idx += 1
				continue
			var next_hash := tag_blob.find(" #", idx + 1)
			var token := tag_blob.substr(idx + 1, (next_hash - idx - 1) if next_hash != -1 else (blen - idx - 1)).strip_edges()
			var cpos := token.find(":")
			if cpos != -1:
				var tk := token.substr(0, cpos).strip_edges()
				var tv := token.substr(cpos + 1).strip_edges()
				tags[tk] = tv
			elif not token.is_empty():
				tags[token] = true
			if next_hash == -1:
				break
			idx = next_hash + 1

	var speaker := "system"
	var text := content
	var colon := content.find(":")
	if colon > 0:
		var cand := content.substr(0, colon).strip_edges()
		if _is_speaker_ident(cand):
			speaker = cand
			text = content.substr(colon + 1).strip_edges()

	return {
		"type": "line",
		"speaker": speaker,
		"text": text,
		"tags": tags,
		"commands": [],
		"after_commands": [],
	}


static func _is_speaker_ident(s: String) -> bool:
	if s.is_empty() or s.length() > 24:
		return false
	for i in s.length():
		var code := s.unicode_at(i)
		var is_ascii_ident := (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code == 95
		var is_cjk := code >= 0x4E00 and code <= 0x9FFF
		if not is_ascii_ident and not is_cjk:
			return false
	return true


static func _compile_items(
	items: Array,
	next_after: StringName,
	node_prefix: String,
	out_nodes: Dictionary,
	seq_counter: Array,
	run_commands: Callable
) -> Dictionary:
	var tail_entry := next_after
	var pending_choices: Array = []
	var orphan_commands: Array = []

	for idx in range(items.size() - 1, -1, -1):
		var item := items[idx] as Dictionary
		var kind := str(item.get("type", ""))
		if kind == "command_only":
			var cmds: Array = item.get("commands", [])
			for ci in range(cmds.size() - 1, -1, -1):
				orphan_commands.push_front(cmds[ci])
			continue

		if kind == "if_group":
			var taken: Array = item["then_items"] if _eval_condition(str(item["condition"])) else item["else_items"]
			var sub := _compile_items(taken, tail_entry, node_prefix, out_nodes, seq_counter, run_commands)
			tail_entry = sub["entry"] as StringName
			var sub_orphans: Array = sub["orphan_commands"]
			for ci in range(sub_orphans.size() - 1, -1, -1):
				orphan_commands.push_front(sub_orphans[ci])
			continue

		if kind == "choice_group":
			var compiled_choices: Array = []
			for ch_v in item["choices"] as Array:
				var ch := ch_v as Dictionary
				var branch := _compile_items(ch["items"] as Array, tail_entry, node_prefix, out_nodes, seq_counter, run_commands)
				var choice_dict := {
					"text": str(ch["label"]),
					"next": branch["entry"] as StringName,
				}
				var b_orphans: Array = branch["orphan_commands"]
				if not b_orphans.is_empty():
					choice_dict["on_pick"] = run_commands.bind(b_orphans.duplicate())
				compiled_choices.append(choice_dict)
			pending_choices = compiled_choices
			continue

		if kind == "line":
			var line_dict := _build_line_dict(item, run_commands)
			var tags: Dictionary = item["tags"]
			var line_id: StringName
			if tags.has("id"):
				line_id = StringName(str(tags["id"]))
			else:
				seq_counter[0] = int(seq_counter[0]) + 1
				line_id = StringName("%s_l%d" % [node_prefix, int(seq_counter[0])])

			if not pending_choices.is_empty():
				line_dict["choices"] = pending_choices.duplicate(true)
				pending_choices.clear()
			else:
				line_dict["next"] = tail_entry

			if not orphan_commands.is_empty():
				var combined_after: Array = (item["after_commands"] as Array).duplicate()
				combined_after.append_array(orphan_commands)
				orphan_commands.clear()
				line_dict["on_finish"] = run_commands.bind(combined_after)

			out_nodes[line_id] = line_dict
			tail_entry = line_id

	return {
		"entry": tail_entry,
		"orphan_commands": orphan_commands,
	}


static func _build_line_dict(item: Dictionary, run_commands: Callable) -> Dictionary:
	var tags: Dictionary = item["tags"]
	var speaker_key := StringName(str(item.get("speaker", "system")))
	var d: Dictionary = {
		"speaker": speaker_key,
		"voice": StringName(str(tags.get("voice", String(speaker_key)))),
		"text": str(item.get("text", "")),
	}
	if tags.has("name"):
		d["name"] = str(tags["name"])
	if tags.has("color"):
		d["color"] = Color(str(tags["color"]))
	if tags.has("expr"):
		d["expr"] = StringName(str(tags["expr"]))
	if tags.has("fx"):
		var fx_s := str(tags["fx"])
		d["fx"] = -1 if fx_s == "none" else StringName(fx_s)
	if tags.has("l_expr"):
		d["listener_expr"] = StringName(str(tags["l_expr"]))
	if tags.has("l_fx"):
		var lfx_s := str(tags["l_fx"])
		d["listener_fx"] = -1 if lfx_s == "none" else StringName(lfx_s)
	if bool(tags.get("keep_listener", false)):
		d["keep_listener"] = true
	if bool(tags.get("keep_expr", false)):
		d["keep_expr"] = true
	if tags.has("cps"):
		d["cps"] = float(str(tags["cps"]))
	if tags.has("auto"):
		d["auto_advance"] = true
		d["hold"] = float(str(tags["auto"]))
	if tags.has("shake"):
		d["shake"] = str(tags["shake"])
	if tags.has("stomps"):
		d["stomps"] = int(str(tags["stomps"]))
	if tags.has("state"):
		d["state"] = StringName(str(tags["state"]))
	if tags.has("only"):
		d["only"] = StringName(str(tags["only"]))

	var cmds: Array = item.get("commands", [])
	if not cmds.is_empty():
		d["on_start"] = run_commands.bind(cmds.duplicate())

	var after_cmds: Array = item.get("after_commands", [])
	if not after_cmds.is_empty():
		d["on_finish"] = run_commands.bind(after_cmds.duplicate())

	return d


static func _run_command_batch(commands: Array, command_handler: Callable, line_revision: Callable) -> void:
	# A stage action may stop the scene or synchronously start another line.
	# Its old branch must not perform further actions or mutate story variables.
	var guarded := not line_revision.is_null()
	if guarded and not line_revision.is_valid():
		return
	var revision := int(line_revision.call()) if guarded else 0
	if revision < 0:
		return
	for command in commands:
		_execute_command(str(command), command_handler)
		if guarded and (not line_revision.is_valid() or int(line_revision.call()) != revision):
			return


## Scripted stage actions are explicitly registered by the scene. Their arguments are numbers.
## Variables, branching and on_finish keep their usual Yarn semantics.
static func dispatch_stage_cue(command: String, args: PackedStringArray, cues: Dictionary, node_title: StringName) -> void:
	var action: Callable = cues.get(StringName(command), Callable())
	if not action.is_valid() or action.get_argument_count() != args.size():
		push_error("Yarn [%s]: unknown stage cue or incorrect argument count: %s %s" % [node_title, command, " ".join(args)])
		return
	var values: Array[float] = []
	for arg in args:
		if not arg.is_valid_float() or not is_finite(arg.to_float()):
			push_error("Yarn [%s]: %s expects a finite number, received '%s'" % [node_title, command, arg])
			return
		values.append(arg.to_float())
	action.callv(values)


static func _execute_command(raw_cmd: String, command_handler: Callable) -> void:
	var cmd := raw_cmd.strip_edges()
	if cmd.is_empty():
		return
	if cmd.begins_with("set "):
		var assign := cmd.substr(4).strip_edges()
		var eq := assign.find("=")
		if eq > 0:
			var lhs := assign.substr(0, eq).strip_edges()
			var rhs := assign.substr(eq + 1).strip_edges()
			set_var(lhs, _parse_literal(rhs))
		return
	var parts := cmd.split(" ", false)
	if parts.is_empty():
		return
	var name := parts[0]
	var args := PackedStringArray()
	for i in range(1, parts.size()):
		args.append(parts[i])
	if command_handler.is_valid():
		command_handler.call(name, args)


static func _parse_literal(raw: String) -> Variant:
	var s := raw.strip_edges()
	if s == "true":
		return true
	if s == "false":
		return false
	if (s.begins_with("\"") and s.ends_with("\"")) or (s.begins_with("'") and s.ends_with("'")):
		return s.substr(1, s.length() - 2)
	if s.is_valid_int():
		return int(s)
	if s.is_valid_float():
		return float(s)
	return s


static func _eval_condition(cond: String) -> bool:
	var c := cond.strip_edges()
	if c.begins_with("not "):
		return not _eval_condition(c.substr(4))
	if c.begins_with("!"):
		return not _eval_condition(c.substr(1))
	if "==" in c:
		var lr := c.split("==", false, 1)
		return _resolve_expr(lr[0]) == _resolve_expr(lr[1])
	if "!=" in c:
		var lr := c.split("!=", false, 1)
		return _resolve_expr(lr[0]) != _resolve_expr(lr[1])
	return bool(_resolve_expr(c))


static func _resolve_expr(token: String) -> Variant:
	var s := token.strip_edges()
	if s.begins_with("$"):
		return get_var(s, false)
	return _parse_literal(s)
