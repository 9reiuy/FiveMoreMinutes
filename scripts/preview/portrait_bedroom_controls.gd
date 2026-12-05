extends "res://scripts/bedroom/bedroom.gd"
## Retired with the illustrated bedroom on 2026-12-05. The scene and art stay in the project and are not a formal entry.
## The original evening, dialogue and inventory rules remain the authority. Pick the 3D meshes.
const HOTSPOTS := {
	"Mattress":"bed", "WovenRunner":"bed", "Pillow":"bed", "Headboard":"bed", "BedFrame":"bed",
	"Medicine":"bottle", "Notebook":"computer", "Keyboard":"computer", "RomanShade":"sunshade"
}
const HINTS := {"bed":"睡觉", "bottle":"查看药瓶", "computer":"使用电脑", "sunshade":"拉动窗帘", "bedroom_chr":"查看角色", "door":"走到门口"}
const PICK_LAYER := 1 << 18
@export var use_bottom_edge_door := true
@export var pick_distance := 12.0
@onready var room: Node3D = get_parent()
@onready var portrait: Camera3D = room.get_node("PortraitCamera")
var curtain: MeshInstance3D
var awake_screen: StandardMaterial3D
@onready var hint := Label.new()
var curtain_motion: Tween
var night_ending := false


func _ready() -> void:
	# A separate evening for this standalone preview.
	persistent_state.merge({"melatonin_bottle_present":true,"melatonin_inventory":3,"sunshade_purchased":true,
		"sunshade_visible":false,"food_eaten_today":true,"balance":0,"daily_weather_type":"overcast"}, false)
	var messages := TextContent.get_initial_phone_messages().duplicate(true)
	for message in messages:
		message["is_read"] = true
	persistent_state["online_messages"] = messages
	super._ready()
	_attach_world.call_deferred()


func _attach_world() -> void:
	_attach_furniture()
	for area: Area2D in $Layout.find_children("*","Area2D",true, false):
		area.input_pickable = false
	door_interaction.reparent(self, false)
	door_interaction.visible = use_bottom_edge_door
	$Layout.process_mode = Node.PROCESS_MODE_DISABLED
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_override("font",PixelFont.get_font())
	hint.add_theme_font_size_override("font_size",12)
	hint.add_theme_constant_override("outline_size",3)
	hint.add_theme_color_override("font_outline_color",Color("#191b22"))
	$PhoneLayer.add_child(hint)
	hint.hide()
	melatonin_ui.bind_room(room)
	melatonin_ui.visibility_changed.connect(func(): phone.visible = not melatonin_ui.visible)
	confirmation_dialog.session_started.connect(_sync_dialogue_actor)
	confirmation_dialog.session_ended.connect(_sync_dialogue_actor)
	sleep_requested.connect(_end_preview_evening)


func _attach_furniture() -> void:
	var geometry := room.get_node("Room")
	for part: MeshInstance3D in geometry.find_children("*","MeshInstance3D",true, false):
		if HOTSPOTS.has(String(part.name)):
			add_pick_shape(part, HOTSPOTS[String(part.name)])
		if part.name == &"RomanShade":
			setup_curtain(part)
		elif part.name == &"Notebook":
			for i in part.mesh.get_surface_count():
				var surface := part.get_active_material(i)
				if surface.resource_name == "Sleeping LCD":
					awake_screen = surface.duplicate()
					awake_screen.emission = Color(.44, .64, .83)
					awake_screen.emission_energy_multiplier = .74
					part.set_surface_override_material(i, awake_screen)
	for part: MeshInstance3D in room.get_node("MenuAvatar").find_children("*","MeshInstance3D",true, false):
		add_pick_shape(part,"bedroom_chr")
	var handset := geometry.get_node("Handset") as MeshInstance3D
	handset.position = Vector3(-1.759, .762, 1.465)
	handset.basis = Basis.looking_at(Vector3(-.76, -.35, .56), Vector3.UP).scaled(Vector3.ONE*1.10)
	var handset_light: SpotLight3D = room.get_node("HandsetLight")
	handset_light.position = handset.position + handset.basis.z*.018
	handset_light.look_at(room.get_node("MenuAvatar/Head").position + Vector3(-.035, .015, -.020))


func _sync_dialogue_actor() -> void:
	var show_actor := not bedroom_chr_dialogue_hidden
	room.get_node("MenuAvatar").visible = show_actor
	room.get_node("Room/Handset").visible = show_actor
	room.get_node("HandsetLight").visible = show_actor


func add_pick_shape(part: MeshInstance3D, action: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PICK_LAYER
	body.collision_mask = 0
	body.set_meta("bedroom_action",action)
	var shape := CollisionShape3D.new()
	shape.shape = part.mesh.create_trimesh_shape()
	body.add_child(shape)
	part.add_child(body)


func setup_curtain(rail: MeshInstance3D) -> void:
	curtain = MeshInstance3D.new()
	curtain.name = "DrawnShade"
	var cloth := BoxMesh.new()
	cloth.size = Vector3(.014, 1.13, 1.34)
	for i in rail.mesh.get_surface_count():
		if rail.get_active_material(i).resource_name == "Roman shade linen":
			cloth.material = rail.get_active_material(i)
	curtain.mesh = cloth
	room.add_child(curtain)
	add_pick_shape(curtain,"sunshade")
	set_curtain_drop(0.0)


func set_curtain_drop(amount: float) -> void:
	var length := maxf(.018, amount)
	curtain.scale = Vector3(1, length, 1)
	curtain.position = Vector3(-.080, 1.829-length*.565, 1.88)
	curtain.visible = amount>.02
	curtain.get_child(0).get_child(0).set_deferred("disabled",not curtain.visible)


func _toggle_sunshade() -> void:
	super._toggle_sunshade()
	if curtain_motion: curtain_motion.kill()
	curtain_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var target := 1.0 if bool(persistent_state.sunshade_visible) else 0.0
	curtain_motion.tween_method(set_curtain_drop, curtain.scale.y, target, .42)


func _sync_computer_visual() -> void:
	super._sync_computer_visual()
	if awake_screen:
		var on := bool(persistent_state.get("computer_opened_today",false))
		awake_screen.emission_enabled = on
		room.get_node("ComputerBounce").visible = on


func _update_mouse_highlight() -> void:
	if not is_instance_valid(portrait) or not room.is_node_ready() or not hint.is_inside_tree(): return
	var mouse := get_viewport().get_mouse_position()
	var action := ""
	if not (hallway.visible or input_locked or confirmation_dialog.visible or melatonin_ui.visible or computer_overlay.visible or phone.blocks_bedroom_interaction()):
		action = pick_action(mouse)
	_set_highlighted(action)
	hint.visible = not action.is_empty() and (action != "door" or not use_bottom_edge_door)
	if hint.visible:
		hint.text = HINTS.get(action,"")
		hint.reset_size()
		hint.position = (mouse+Vector2(10, 10)).clamp(Vector2.ZERO, get_viewport_rect().size-hint.size)


func pick_action(point: Vector2) -> String:
	if use_bottom_edge_door and door_interaction.get_interaction_rect().has_point(point): return "door"
	# The reference lens has a vertical off-axis shift. Invert the drawn frustum for picking, too.
	var ndc := point/get_viewport_rect().size*2.0-Vector2.ONE
	var local := portrait.get_camera_projection().inverse()*Vector4(ndc.x, -ndc.y, 0.5, 1)
	var direction := (portrait.get_camera_transform().basis*Vector3(local.x, local.y, local.z)).normalized()
	var ray := portrait.get_camera_transform().origin
	var query := PhysicsRayQueryParameters3D.create(ray, ray+direction*pick_distance, PICK_LAYER)
	var result := room.get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty(): return ""
	var action := str(result.collider.get_meta("bedroom_action",""))
	if action == "bottle" and not persistent_state.get("melatonin_bottle_present",false): return ""
	return action


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if melatonin_ui.visible:
			melatonin_ui.force_cancel()
		elif not consume_escape():
			return
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not (hallway.visible or input_locked or melatonin_ui.visible or confirmation_dialog.visible or computer_overlay.visible or phone.blocks_bedroom_interaction()):
			_set_highlighted(pick_action(event.position))
	super._unhandled_input(event)


func _end_preview_evening(_count: int, _hungry: bool) -> void:
	if night_ending: return
	night_ending = true
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	$ComputerLayer.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween := create_tween()
	tween.tween_property(fade,"color:a",1.0, .55)
	tween.tween_interval(.35)
	tween.tween_callback(get_tree().reload_current_scene)
