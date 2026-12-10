@tool
extends Node3D
## Tutorial display station: a ceiling-mounted industrial CRT or the original table set.
const ART=preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const TELEVISION=preload("res://scripts/preview/screen_wall_builder.gd")
const FEED_SHADER=preload("res://shaders/dream3d/tutorial_tv_feed.gdshader")
const TERMINAL=preload("res://scripts/levels/tutorial/tutorial_terminal.gd")
const ARM := preload("res://scripts/levels/tutorial/ceiling_display_arm.gd")
const PHOSPHOR_GREEN := Color("#28FF7A")
const SNOW_SECONDS := 0.118
const SPECTRUM_RELEASE := 0.14
enum Content { SMILE, LISTEN, SPECTRUM }
@export var table_enabled := true
@export var conversation_enabled := false
@export var ceiling_suspended := false
var interaction_target: Node2D
var collision_body: StaticBody2D
var screen_material: ShaderMaterial
var screen_light: OmniLight3D
var display_arm: ARM
var television: Node3D
var _status_led: MeshInstance3D
var _grounded := false
var screen_mesh: MeshInstance3D
var anchor_tv: Marker3D
var screen_active := false
var _screen_requested := false
var power_available := true
var speaking := false
var custom_terminal_mode := false
var _display_content := Content.SMILE
var _listening := false
var _spectrum_left := 0.0
var _snow_left := 0.0
var _switch_count := 0

func set_power_available(enabled: bool) -> void:
	if power_available == enabled:
		return
	power_available = enabled
	_sync_screen_power()

func _ready() -> void:
	var glass_size := ARM.GLASS_SIZE if ceiling_suspended else Vector2(1.4, .95)
	if ceiling_suspended:
		display_arm = ARM.new()
		display_arm.name = "CeilingGantry"
		add_child(display_arm)
		television = display_arm.terminal
		screen_mesh = display_arm.glass
	else:
		_build_fixed_television(glass_size)
	screen_material = ShaderMaterial.new()
	screen_material.shader = FEED_SHADER
	screen_material.set_meta(&"runtime_uniform_owner", true)
	screen_material.set_shader_parameter(&"glass_size", glass_size)
	screen_material.set_shader_parameter(&"glass_reflection", 0.55)
	if ceiling_suspended:
		screen_material.set_shader_parameter(&"ceiling_terminal", true)
	screen_mesh.material_override = screen_material
	screen_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	anchor_tv = Marker3D.new()
	anchor_tv.name = "Anchor_TV"
	anchor_tv.position.z = 1.43 if ceiling_suspended else 1.06
	television.add_child(anchor_tv)
	if ceiling_suspended:
		display_arm.travel_started.connect(_sync_screen_power)
		display_arm.latched.connect(_on_arm_latched)
	else:
		screen_light = OmniLight3D.new()
		screen_light.name = "ScreenLight"
		television.add_child(screen_light)
		screen_light.position = Vector3(0, -.04, .55)
		screen_light.light_cull_mask = 15
		screen_light.shadow_caster_mask = 15
		screen_light.shadow_enabled = true
		screen_light.shadow_bias = .03
		screen_light.shadow_normal_bias = .08
		_apply_light_colour()
	_sync_screen_power(true)


func _build_fixed_television(glass_size: Vector2) -> void:
	var top := ART.metal(Color("566064"), .72)
	var steel := ART.metal(Color("252e33"), .68)
	if table_enabled:
		var table := Node3D.new()
		table.name = "Table"
		add_child(table)
		ART.box(table, "Top", Vector3(3.6, .12, 1.4), Vector3(0, .91, 0), top)
		for x in [-1.55, 1.55]:
			for z in [-.55, .55]:
				ART.box(table, "Leg", Vector3(.10, .86, .10), Vector3(x, .43, z), steel)
		ART.box(table, "Crossbar", Vector3(3.2, .08, .08), Vector3(0, .27, -.55), steel)
	else:
		ART.box(self, "WallMount", Vector3(.7, .07, .32), Vector3(0, .65, -.65), steel)
		ART.box(self, "WallPlate", Vector3(.65, .45, .06), Vector3(0, .90, -.76), steel)
	television = TELEVISION._television(0, glass_size, "", Color("86c6cf"))
	television.name = "Television"
	television.position = Vector3(0, 1.54 if table_enabled else 1.25, .25)
	add_child(television)
	if not table_enabled:
		television.get_node("CC0_Antenna").hide()
	for part in television.find_children("*", "MeshInstance3D", true, false):
		if part.name != &"CC0_CRT_Chassis":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plate := television.get_node("ChassisID") as Label3D
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.shaded = true
	screen_mesh = television.get_node("Screen")
	_status_led = television.get_node("StatusLED")
	set_meta(&"menu_tv_source", TELEVISION.CRT)


func set_deployed(extend: bool) -> void:
	if is_instance_valid(display_arm):
		display_arm.set_deployed(extend)
		_update_moving_equipment()


func snap_deployed(extend: bool) -> void:
	if is_instance_valid(display_arm):
		display_arm.snap_deployed(extend)
		_sync_screen_power(true)
		_update_moving_equipment()


func _apply_light_colour() -> void:
	if custom_terminal_mode:
		screen_light.light_color = PHOSPHOR_GREEN
		screen_light.light_energy = .38
		screen_light.omni_range = 4.5
		screen_light.omni_attenuation = 1.25
	else:
		screen_light.light_color = Color("86c6cf")
		screen_light.light_energy = .48
		screen_light.omni_range = 2.7
		screen_light.omni_attenuation = 1.5


func set_camera_feed(texture: Texture2D) -> void:
	screen_material.set_shader_parameter("camera_feed",texture)

func set_terminal_feed(texture: Texture2D) -> void:
	custom_terminal_mode = texture != null
	if screen_material != null:
		screen_material.set_shader_parameter("use_terminal_feed", custom_terminal_mode)
		screen_material.set_shader_parameter("checkin_terminal", custom_terminal_mode)
		screen_material.set_shader_parameter("terminal_feed", texture)
		screen_material.set_shader_parameter("glass_reflection", 0.0 if custom_terminal_mode else 0.55)
	if is_instance_valid(screen_light):
		_apply_light_colour()
	if custom_terminal_mode:
		if ceiling_suspended and screen_material != null:
			_reset_screen_signal()
		set_screen_active(true)

func set_glass_reflection_weight(weight: float) -> void:
	set_glass_reflection(weight)

func set_glass_reflection(weight: float) -> void:
	if screen_material != null:
		screen_material.set_shader_parameter("glass_reflection", clampf(weight, 0.0, 1.0))

func get_anchor_tv_global_transform() -> Transform3D:
	if is_instance_valid(anchor_tv):
		return anchor_tv.global_transform.orthonormalized()
	var tv := get_television_node()
	if tv != null:
		return tv.global_transform.translated_local(Vector3(0.0, 0.0, 1.06)).orthonormalized()
	return global_transform

func get_television_node() -> Node3D:
	return television

func get_speaker_position() -> Vector3:
	if is_instance_valid(display_arm):
		return television.to_global(Vector3(0, -.48, .09))
	return television.global_position

func _process(delta: float) -> void:
	if is_instance_valid(display_arm) and (display_arm.motion.is_playing() or _grounded != display_arm.deployed):
		_update_moving_equipment()
	if ceiling_suspended:
		if screen_active and not custom_terminal_mode and not get_tree().paused:
			_update_screen_signal(minf(delta / maxf(Engine.time_scale, 0.001), 0.1))
	elif speaking:
		screen_material.set_shader_parameter("noise_time", float(Time.get_ticks_msec() % 120000) / 1000.0)


func look_toward_player(player_world_position: Vector3, seconds: float) -> void:
	if not ceiling_suspended or not screen_active or custom_terminal_mode:
		return
	if display_arm.track_player(player_world_position, minf(seconds, 0.1)):
		_update_moving_equipment()


func displays_spectrum() -> bool:
	return screen_active and not custom_terminal_mode and _display_content == Content.SPECTRUM


func set_frequency_bands(bands: PackedFloat32Array) -> void:
	screen_material.set_shader_parameter(&"spectrum_bands", bands)


func _update_screen_signal(seconds: float) -> void:
	_spectrum_left = SPECTRUM_RELEASE if speaking else maxf(0.0, _spectrum_left - seconds)
	var next := Content.LISTEN if _listening else Content.SMILE
	if _spectrum_left > 0.0:
		next = Content.SPECTRUM
	if next != _display_content:
		_display_content = next
		_snow_left = SNOW_SECONDS
		_switch_count += 1
		screen_material.set_shader_parameter(&"display_content", next)
	if _snow_left > 0.0:
		var age := SNOW_SECONDS - _snow_left
		var strength := 1.0 - smoothstep(0.042, SNOW_SECONDS - 0.012, age)
		screen_material.set_shader_parameter(&"signal_snow", strength)
		screen_material.set_shader_parameter(&"signal_frame", _switch_count * 11.0 + floorf(age * 48.0))
		_snow_left = maxf(0.0, _snow_left - seconds)
		if _snow_left == 0.0:
			screen_material.set_shader_parameter(&"signal_snow", 0.0)


func _reset_screen_signal() -> void:
	_display_content = Content.SMILE
	_listening = false
	_spectrum_left = 0.0
	_snow_left = 0.0
	screen_material.set_shader_parameter(&"display_content", _display_content)
	screen_material.set_shader_parameter(&"signal_snow", 0.0)


func set_speaking(enabled: bool, listening := false) -> void:
	enabled = enabled and power_available and screen_active
	_listening = listening and power_available and screen_active
	if speaking == enabled:
		return
	speaking = enabled
	if screen_material != null and not ceiling_suspended:
		screen_material.set_shader_parameter(&"speech_static", enabled)

func set_screen_active(enabled: bool) -> void:
	if _screen_requested == enabled:
		return
	_screen_requested = enabled
	_sync_screen_power()


func _sync_screen_power(force := false) -> void:
	if screen_material == null:
		return
	var enabled := _screen_requested and power_available
	if ceiling_suspended:
		enabled = enabled and display_arm.is_at_stop(true)
	if not force and screen_active == enabled:
		return
	screen_active = enabled
	screen_material.set_shader_parameter(&"screen_power", enabled)
	if not enabled:
		set_speaking(false)
		if ceiling_suspended:
			_reset_screen_signal()
	if is_instance_valid(screen_light):
		screen_light.visible = enabled
		var material := _status_led.material_override as StandardMaterial3D
		var status_col := screen_light.light_color
		material.albedo_color = status_col if enabled else Color.BLACK
		material.emission = status_col
		material.emission_enabled = enabled


func _on_arm_latched(_extended: bool) -> void:
	_sync_screen_power()
	_update_moving_equipment()


func _update_moving_equipment() -> void:
	var travel := display_arm.extension()
	_grounded = travel >= .81
	if is_instance_valid(collision_body):
		collision_body.collision_layer = 4 if _grounded else 0
		if _grounded:
			var centre := television.to_global(Vector3(0, -.12, -.18))
			collision_body.global_position = Vector2(centre.x, centre.z) * 32.0
			var forward := television.global_basis.z
			collision_body.global_rotation = -atan2(forward.x, forward.z)


func bind_gameplay(root: Node2D) -> void:
	if is_instance_valid(collision_body): return
	collision_body = StaticBody2D.new(); collision_body.name = "TelevisionDeskCollision"
	collision_body.collision_layer = 4; collision_body.collision_mask = 0
	var shape := CollisionShape2D.new(); var rectangle := RectangleShape2D.new()
	if ceiling_suspended:
		var case_scale := television.global_basis.get_scale()
		rectangle.size = Vector2(1.76 * case_scale.x, .90 * case_scale.z) * 32.0
	else:
		rectangle.size = (Vector2(3.6, 1.4) if table_enabled else Vector2(2.1, 1.0)) * 32.0
	shape.shape = rectangle; collision_body.add_child(shape); root.add_child(collision_body)
	collision_body.global_position = Vector2(global_position.x, global_position.z) * 32.0
	collision_body.rotation = -global_rotation.y
	if ceiling_suspended:
		_update_moving_equipment()
	if not conversation_enabled: return
	interaction_target = TERMINAL.new(); interaction_target.name = "TutorialTelevision"; root.add_child(interaction_target)
	var face := to_global(Vector3(0, 0, .35 if ceiling_suspended else .30))
	interaction_target.global_position = Vector2(face.x, face.z) * 32.0

func _exit_tree() -> void:
	var ancestor: Node=self
	while ancestor!=null:
		if ancestor.has_meta(&"display_reparenting"):return
		ancestor=ancestor.get_parent()
	if is_instance_valid(collision_body):collision_body.queue_free()
	if is_instance_valid(interaction_target):interaction_target.queue_free()
