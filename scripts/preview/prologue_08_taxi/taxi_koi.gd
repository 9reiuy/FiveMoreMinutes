extends Node3D

const MODEL := preload("res://art/chapter18_air_chase/models/holo_01.glb")
const SHADER := preload("res://scripts/levels/chapter_01/air_chase/chase_hologram.gdshader")
const START_X := 39.0
const END_X := -27.0
const APPROACH_X := 57.0
const SPEED := 5.15
const SIZE := Vector3(14.6,3.76,3.52)
const ELEVATION := -9.0
const FADE_DISTANCE := 5.8

var figure: MeshInstance3D
var spill: OmniLight3D
var _elapsed := -1.0
var _previous_taxi_x := INF

func _ready() -> void:
	var source := MODEL.instantiate()
	var model := source.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var surface := ShaderMaterial.new()
	surface.shader = SHADER
	surface.set_shader_parameter(&"is_3d_mesh",true)
	surface.set_shader_parameter(&"swim_mode",1)
	surface.set_shader_parameter(&"wave_amp",.29)
	surface.set_shader_parameter(&"tint_primary",Color("ffc980"))
	surface.set_shader_parameter(&"tint_secondary",Color("ffe2a5"))
	surface.set_shader_parameter(&"body_fill",.12)
	surface.set_shader_parameter(&"emission_gain",1.28)
	figure = MeshInstance3D.new()
	figure.name = "Projection"
	figure.mesh = model.mesh
	figure.material_override = surface
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bounds := figure.mesh.get_aabb()
	figure.scale = SIZE/bounds.size
	figure.position = -bounds.get_center()*figure.scale
	figure.extra_cull_margin = .85
	add_child(figure)
	source.free()
	spill = OmniLight3D.new()
	spill.light_color = Color("f7bc79")
	spill.omni_range = 8.5
	spill.light_volumetric_fog_energy = .28
	add_child(spill)
	reset()

func reset() -> void:
	_elapsed = -1.0
	_previous_taxi_x = INF
	hide()

func present(taxi_x: float, delta: float, daytime: bool) -> void:
	if taxi_x>_previous_taxi_x+180.0:
		reset()
	_previous_taxi_x = taxi_x
	if _elapsed<0.0:
		if taxi_x>APPROACH_X or taxi_x<END_X:
			return
		_elapsed = 0.0
	_elapsed += delta
	var reach := _elapsed*SPEED
	var remaining := START_X-END_X-reach
	visible = not daytime and remaining>0.0
	if not visible:
		return
	var phase := reach*.14
	position = Vector3(START_X-reach,ELEVATION+.24*sin(reach*.21),-1.72+.27*sin(phase))
	# The sculpt is authored along +X. Turn its head toward the westbound route.
	rotation.y = PI+atan2(.27*.14*cos(phase),1.0)
	var opacity := smoothstep(0.0,FADE_DISTANCE,minf(reach,remaining))
	figure.set_instance_shader_parameter(&"projection_coverage",opacity)
	spill.light_energy = 1.44*opacity
