@tool
extends Node3D
## A rigid, ceiling-stowed CRT. Both authored clips use the same linkage path.

signal latched(extended: bool)
signal travel_started

const CASTINGS := preload("res://art/story/tutorial/ceiling_terminal/ceiling_terminal.glb")
const ENAMEL := preload("res://art/story/tutorial/ceiling_terminal/monitor_enamel.png")
const CASTING_SHADER := preload("res://shaders/dream3d/ceiling_monitor_enamel.gdshader")
const GLASS_SIZE := Vector2(1.54, 1.065)
const YAW_LIMIT := PI * 62.0 / 180.0
const YAW_SPEED := PI * 130.0 / 180.0
const RECENTER_SECONDS := 0.34

var terminal: Node3D
var glass: MeshInstance3D
var lift: Node3D
var motion: AnimationPlayer
var deployed := false
var _moving := false
var _head_joint: Node3D
var _head_home: Transform3D
var _lift_home: Vector3
var _yaw := 0.0
var _return_from := 0.0
var _return_left := 0.0


func _ready() -> void:
	var assembly := CASTINGS.instantiate()
	add_child(assembly)
	lift = assembly.get_node("CeilingTerminal/Lift")
	terminal = lift.get_node("Shoulder/Elbow/Wrist/TiltAxle/Terminal")
	_head_joint = terminal.get_parent_node_3d()
	_head_home = terminal.transform
	motion = assembly.get_node("AnimationPlayer")
	motion.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var enamel := ShaderMaterial.new()
	enamel.shader = CASTING_SHADER
	enamel.set_shader_parameter(&"enamel", ENAMEL)
	var castings := lift.find_children("*", "MeshInstance3D", true, false)
	castings.append(lift)
	for part: MeshInstance3D in castings:
		part.material_override = enamel
	glass = MeshInstance3D.new()
	glass.name = "Screen"
	glass.mesh = _bulged_glass()
	glass.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terminal.add_child(glass)
	motion.animation_finished.connect(_on_motion_finished)
	motion.play(&"Deploy")
	motion.seek(0.0, true)
	motion.pause()
	_lift_home = lift.position
	set_process(false)


func set_deployed(extend: bool) -> void:
	if deployed == extend:
		return
	var previous := extension()
	deployed = extend
	_moving = true
	travel_started.emit()
	var clip: StringName = &"Deploy" if extend else &"Retract"
	motion.play(clip)
	motion.seek((previous if extend else 1.0 - previous) * motion.get_animation(clip).length, true)
	_lift_home = lift.position
	_return_from = _yaw
	_return_left = RECENTER_SECONDS if absf(_yaw) > 0.001 else 0.0
	_apply_head_yaw(_yaw)
	set_process(true)


func snap_deployed(extend: bool) -> void:
	deployed = extend
	_moving = false
	set_process(false)
	var clip: StringName = &"Deploy" if extend else &"Retract"
	motion.play(clip)
	motion.seek(motion.get_animation(clip).length, true)
	motion.pause()
	_lift_home = lift.position
	_return_left = 0.0
	_apply_head_yaw(0.0)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	# The briefing and its camera use real seconds, including when the player stands still.
	var seconds := delta / maxf(Engine.time_scale, .001)
	if _return_left > 0.0:
		_return_left = maxf(_return_left - seconds, 0.0)
		_apply_head_yaw(_return_from * smoothstep(0.0, RECENTER_SECONDS, _return_left))
		return
	motion.advance(seconds)


func track_player(world_position: Vector3, seconds: float) -> bool:
	if not is_at_stop(true):
		return false
	var home := _head_joint.global_transform * _head_home
	var forward := Vector3(home.basis.z.x, 0.0, home.basis.z.z).normalized()
	var right := Vector3.UP.cross(forward)
	var relative := world_position - _head_joint.global_position
	var offset := (home.origin - _head_joint.global_position).dot(right)
	var side := relative.dot(right)
	var depth := maxf(relative.dot(forward), 0.25)
	# The joint is to the right of the glass, so aim from the tilted screen's centre.
	var correction := asin(clampf(offset / Vector2(side, depth).length(), -0.95, 0.95))
	var target := clampf(atan2(side, depth) - correction, -YAW_LIMIT, YAW_LIMIT)
	var step := (target - _yaw) * (1.0 - exp(-8.0 * seconds))
	step = clampf(step, -YAW_SPEED * seconds, YAW_SPEED * seconds)
	if absf(step) < 0.0001:
		return false
	_apply_head_yaw(_yaw + step)
	return true


func _apply_head_yaw(yaw: float) -> void:
	_yaw = yaw
	# A left turn swings the CRT's deep back towards the tiled wall.
	# The carriage can slide forward just enough to keep the cabinet clear.
	var wall_clearance := 0.53 * smoothstep(deg_to_rad(16.0), YAW_LIMIT, -yaw)
	lift.position = _lift_home + Vector3(0.0, 0.0, wall_clearance)
	var local_up := _head_joint.global_basis.orthonormalized().inverse() * Vector3.UP
	terminal.transform = Transform3D(Basis(local_up, yaw), Vector3.ZERO) * _head_home


func extension() -> float:
	if not _moving:
		return 1.0 if deployed else 0.0
	var t := clampf(motion.current_animation_position / motion.current_animation_length, 0.0, 1.0)
	return t if deployed else 1.0 - t


func is_at_stop(extended: bool) -> bool:
	return not _moving and deployed == extended


func _on_motion_finished(_clip: StringName) -> void:
	_lift_home = lift.position
	_moving = false
	set_process(false)
	latched.emit(deployed)


static func _bulged_glass() -> ArrayMesh:
	const COLUMNS := 16
	const ROWS := 12
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in ROWS + 1:
		for x in COLUMNS + 1:
			var uv := Vector2(float(x) / COLUMNS, float(y) / ROWS)
			var q := 2.0 * uv - Vector2.ONE
			var bulge := 0.068 * (1.0 - q.x * q.x) * (1.0 - q.y * q.y)
			surface.set_normal(Vector3(0.272 * q.x * (1.0 - q.y * q.y) / GLASS_SIZE.x,
					-0.272 * q.y * (1.0 - q.x * q.x) / GLASS_SIZE.y, 1.0).normalized())
			surface.set_uv(uv)
			surface.add_vertex(Vector3(q.x * GLASS_SIZE.x * 0.5, -q.y * GLASS_SIZE.y * 0.5, 0.060 + bulge))
	for y in ROWS:
		for x in COLUMNS:
			var i := y * (COLUMNS + 1) + x
			for corner: int in [i, i+1, i+COLUMNS+1, i+1, i+COLUMNS+2, i+COLUMNS+1]:
				surface.add_index(corner)
	return surface.commit()
