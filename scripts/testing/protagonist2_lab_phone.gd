extends "res://scripts/ui/game_phone.gd"
## The independent player-two bench uses the game's phone and its real actor presentation.
const CHAT_SAVE := "user://protagonist2_phone.cfg"
var _hud_was_visible := false
var _lab_profile: Dictionary = {}


func _ready() -> void:
	var store := ConfigFile.new()
	if store.load(CHAT_SAVE) == OK:
		var saved: Variant = store.get_value("phone", "profile", {})
		if saved is Dictionary:
			_lab_profile = saved
	super._ready()
	closed.connect(_restore_lab_hud)


func _phone_profile() -> Dictionary:
	return _lab_profile


func _save_profile() -> void:
	var store := ConfigFile.new()
	store.set_value("phone", "profile", _lab_profile)
	if store.save(CHAT_SAVE) != OK:
		push_error("Could not save the player-two lab phone.")


func _available_world() -> Node3D:
	var lab = get_parent()
	if not lab.ready_world or lab.busy or lab.recorder.active:
		return null
	return lab.world


func _clock_data() -> Dictionary:
	var status := super()
	var run := _value(_world, &"run_interface") as Node
	var active_profile: Variant = _value(run, &"profile")
	if active_profile is Dictionary and active_profile.has("weekday_index"):
		status["weekday_index"] = int(active_profile.weekday_index)
	return status


func open_phone() -> void:
	if not can_open():
		return
	var lab = get_parent()
	_hud_was_visible = lab.hud.visible
	lab.hud.hide()
	super.open_phone()


func _restore_lab_hud() -> void:
	var lab = get_parent()
	if is_instance_valid(lab) and is_instance_valid(lab.hud):
		lab.hud.visible = _hud_was_visible


func _input(event: InputEvent) -> void:
	if handle_event(event):
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key == KEY_TAB and can_open():
			open_phone()
			get_viewport().set_input_as_handled()
