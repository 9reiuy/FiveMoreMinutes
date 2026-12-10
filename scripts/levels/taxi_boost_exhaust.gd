class_name TaxiBoostExhaust
extends Node3D
## Rear grille exhaust for the shared rescue taxi. The owning vehicle supplies
## boost power without coupling the effect to its driving or story state.

const PLUME_SHADER := preload("res://shaders/dream3d/garage_thruster_plume.gdshader")
const DEFAULT_REAR_OUTLET := Vector3(0.25, -0.50, -1.71)
const FLIGHT_SPILL_RANGE := 1.45
const GARAGE_SPILL_RANGE := 3.4
const VOLUME_SIZE := Vector3(0.70, 0.58, 1.76)
const MIN_VISIBLE_POWER := 0.025

var _rear_outlet := DEFAULT_REAR_OUTLET
var _spill_range := GARAGE_SPILL_RANGE
var _plume_material: ShaderMaterial
var _spill: OmniLight3D
var _power := 0.0
var _target_power := 0.0
var _flow_time := 0.0


static func mount(parent: Node3D, rear_outlet: Vector3 = DEFAULT_REAR_OUTLET,
	spill_range: float = GARAGE_SPILL_RANGE) -> TaxiBoostExhaust:
	var existing := parent.get_node_or_null(^"TaxiBoostExhaust") as TaxiBoostExhaust
	if existing != null:
		return existing
	var exhaust := (load("res://scripts/levels/taxi_boost_exhaust.gd") as GDScript).new() as TaxiBoostExhaust
	exhaust.name = "TaxiBoostExhaust"
	exhaust._rear_outlet = rear_outlet
	exhaust._spill_range = spill_range
	parent.add_child(exhaust)
	return exhaust


func _ready() -> void:
	_plume_material = ShaderMaterial.new()
	_plume_material.shader = PLUME_SHADER
	_plume_material.set_shader_parameter(&"half_bounds", VOLUME_SIZE * 0.5)
	var volume := BoxMesh.new()
	volume.size = VOLUME_SIZE
	for index in 2:
		var plume := MeshInstance3D.new()
		plume.name = "PlumeLeft" if index == 0 else "PlumeRight"
		plume.mesh = volume
		plume.material_override = _plume_material
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side := -1.0 if index == 0 else 1.0
		plume.position = Vector3(_rear_outlet.x * side, _rear_outlet.y, _rear_outlet.z - VOLUME_SIZE.z * 0.5)
		add_child(plume)
		plume.set_instance_shader_parameter(&"flow_phase", float(index) * 5.73)

	_spill = OmniLight3D.new()
	_spill.name = "ThrusterSpill"
	_spill.position = Vector3(0.0, _rear_outlet.y, _rear_outlet.z - 0.25)
	_spill.light_color = Color("78cffa")
	_spill.omni_range = _spill_range
	_spill.omni_attenuation = 1.45
	add_child(_spill)
	reset()


func set_power(value: float) -> void:
	_target_power = clampf(value, 0.0, 2.0)
	if _target_power >= MIN_VISIBLE_POWER and not is_processing():
		set_process(true)


func current_power() -> float:
	return _power


func reset() -> void:
	_target_power = 0.0
	_flow_time = 0.0
	_hide_exhaust()


func _process(delta: float) -> void:
	var rate := 26.0 if _target_power > _power else 14.0
	_power = move_toward(_power, _target_power, rate * delta)
	if _power < MIN_VISIBLE_POWER:
		if _target_power < MIN_VISIBLE_POWER:
			_hide_exhaust()
		return
	_flow_time += delta
	show()
	_plume_material.set_shader_parameter(&"power", _power)
	_plume_material.set_shader_parameter(&"flow_time", _flow_time)
	_spill.light_energy = _power * (0.78 + 0.045 * sin(_flow_time * 19.0))


func _hide_exhaust() -> void:
	_power = 0.0
	hide()
	set_process(false)
	if is_instance_valid(_spill):
		_spill.light_energy = 0.0
		_plume_material.set_shader_parameter(&"power", 0.0)
