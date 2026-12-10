extends RefCounted
## Shared idempotent bindings for Main and direct-run gameplay scenes.
static func configure() -> void:
	configure_menu_navigation()
	# Input is defined in one place so controls can later move to a settings screen.
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("move_up", [KEY_W, KEY_UP])
	_add_key_action("move_down", [KEY_S, KEY_DOWN])
	_add_key_action("walk_modifier", [KEY_CTRL])
	# F remains the unarmed Kick action. Weapon Throw is explicitly bound to RMB;
	# E remains the explicit interaction/pickup key. Remove the legacy RMB Block
	# binding so a right click cannot trigger two gameplay actions at once.
	_ensure_mouse_action("throw_weapon", MOUSE_BUTTON_RIGHT)
	_remove_mouse_action("block", MOUSE_BUTTON_RIGHT)
	# Clear the retired fast dash and old time shortcuts before binding Shift.
	for action: StringName in [&"dash",&"toggle_slow_time",&"bullet_time"]:
		_add_key_action(action,[])
		InputMap.action_erase_events(action)
	# Keep dialogue/UI confirmation on Enter so the gameplay path can never
	# also submit a confirmation in the same input frame.
	_add_key_action("confirm", [KEY_ENTER])
	_remove_key_action("confirm", KEY_SPACE)
	_add_key_action("restart_demo", [KEY_R])
	_add_key_action("reload_weapon", [KEY_R])
	_remove_key_action("dash", KEY_SPACE)
	_add_key_action("roll", [KEY_SPACE])
	_add_key_action("toggle_flashlight", [KEY_L])
	# Tab now owns the shared in-game phone. Keep the former card component,
	# but do not silently relocate it to a new key or phone application.
	_add_key_action("skill_menu", [])
	_remove_key_action("skill_menu", KEY_TAB)
	_add_key_action("toggle_phone", [KEY_TAB])
	_add_key_action("toggle_console", [KEY_QUOTELEFT, KEY_F10])
	# Also remove stale/custom bindings left in a live InputMap by old entries.
	for action: StringName in InputMap.get_actions():
		_remove_key_action(action,KEY_SHIFT)
		_remove_key_action(action,KEY_T)
	_add_key_action(&"toggle_slow_time", [KEY_SHIFT])


static func _add_key_action(action: StringName, keys: Array[int]) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for keycode in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


static func _ensure_mouse_action(action: StringName, button_index: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var mouse_event := InputEventMouseButton.new()
	mouse_event.button_index = button_index
	if not InputMap.action_has_event(action, mouse_event):
		InputMap.action_add_event(action, mouse_event)


## Some desktop builds ship keyboard-only Accept/Cancel defaults. Retain any authored pad mapping.
static func configure_menu_navigation() -> void:
	for action: StringName in [&"ui_accept", &"ui_cancel"]:
		var has_pad := false
		for binding: InputEvent in InputMap.action_get_events(action):
			if binding is InputEventJoypadButton or binding is InputEventJoypadMotion:
				has_pad = true
				break
		if not has_pad:
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = JOY_BUTTON_A if action == &"ui_accept" else JOY_BUTTON_B
			InputMap.action_add_event(action, button)


static func _remove_mouse_action(action: StringName, button_index: int) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton and event.button_index == button_index:
			InputMap.action_erase_event(action, event)


static func _remove_key_action(action: StringName, keycode: int) -> void:
	if not InputMap.has_action(action):
		return
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event.physical_keycode == keycode or event.keycode == keycode):
			InputMap.action_erase_event(action, event)
