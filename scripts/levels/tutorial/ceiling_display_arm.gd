@tool
extends Node3D
## A rigid, ceiling-stowed CRT. Both authored clips use the same linkage path.

signal latched(extended: bool)
signal travel_started

const CASTINGS := preload("res://art/story/tutorial/ceiling_terminal/ceiling_terminal.glb")
const ENAMEL := preload("res://art/story/tutorial/ceiling_terminal/monitor_enamel.png")
const CASTING_SHADER := preload("res://shaders/dream3d/ceiling_monitor_enamel.gdshader")
const GLASS_SIZE := Vector2(1.54, 1.065)

var terminal: Node3D
var glass: MeshInstance3D
var lift: Node3D
var motion: AnimationPlayer
var deployed := false
var _moving := false


func _ready() -> void:
	var assembly := CASTINGS.instantiate()
	add_child(assembly)
	lift = assembly.get_node("CeilingTerminal/Lift")
	terminal = lift.get_node("Shoulder/Elbow/Wrist/TiltAxle/Terminal")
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
	set_process(true)


func _process(delta: float) -> void:
	if not get_tree().paused:
		# The briefing and its camera use real seconds, including when the player stands still.
		motion.advance(delta / maxf(Engine.time_scale, .001))


func extension() -> float:
	if not _moving:
		return 1.0 if deployed else 0.0
	var t := clampf(motion.current_animation_position / motion.current_animation_length, 0.0, 1.0)
	return t if deployed else 1.0 - t


func is_at_stop(extended: bool) -> bool:
	return not _moving and deployed == extended


func _on_motion_finished(_clip: StringName) -> void:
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
