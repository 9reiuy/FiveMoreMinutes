extends MeshInstance3D
## Animated CC0 density and heat, sampled by the same 3D volume renderer as the game.

const VOLUME_SHADER := preload("res://shaders/dream3d/explosion_volume.gdshader")
const GAS_BURST := preload("res://scripts/dream/explosion_gas_burst_3d.gd")
const VOLUME_LIBRARY := preload("res://scripts/dream/explosion_volume_library.gd")
const SOURCE_PATH := "res://art/Dream/VFX/CC0/JangaFX/GroundExplosion/ground_explosion_volume.res"
const BODY_START := 0.10
const BODY_END := 2.52

var _source: VOLUME_LIBRARY
var _material := ShaderMaterial.new()
var _frame_index := -1


func _init() -> void:
	# The pixel preview can launch without loading the volume animation.
	_source = load(SOURCE_PATH) as VOLUME_LIBRARY
	var box := BoxMesh.new()
	box.size = _source.world_size
	mesh = box
	scale = Vector3.ONE * 0.92
	position = (_source.world_min + _source.world_size * 0.5) * 0.92
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta(&"surface_blood_excluded", true)
	_material.shader = VOLUME_SHADER
	_material.set_meta(&"runtime_uniform_owner", true)
	_material.set_shader_parameter(&"volume_size", _source.world_size)
	_material.set_shader_parameter(&"comic_enabled", false)
	_material.set_shader_parameter(&"hot_glow_gain", 18.0)
	_material.set_shader_parameter(&"smoke_light_gain", 1.72)
	material_override = _material
	hide()


func present(seconds: float) -> void:
	visible = seconds > BODY_START and seconds < BODY_END
	if not visible:
		return
	var gas_time := (seconds - BODY_START) * 0.90 * smoothstep(BODY_START, 0.35, seconds)
	var frame := GAS_BURST.source_frame(gas_time)
	var first := clampi(floori(frame * 0.5), 0, _source.frames.size() - 2)
	if first != _frame_index:
		_material.set_shader_parameter(&"source_a", _source.frames[first])
		_material.set_shader_parameter(&"source_b", _source.frames[first + 1])
		_frame_index = first
	var blend := inverse_lerp(_source.source_frames[first], _source.source_frames[first + 1], frame)
	_material.set_shader_parameter(&"source_mix", clampf(blend, 0.0, 1.0))
	_material.set_shader_parameter(&"fire_envelope", 1.0 - smoothstep(0.58, 0.96, seconds))
	_material.set_shader_parameter(&"smoke_envelope", smoothstep(BODY_START, 0.25, seconds))
	_material.set_shader_parameter(&"overall_alpha", 1.0 - smoothstep(1.67, BODY_END, seconds))
	_material.set_shader_parameter(&"world_to_volume", global_transform.affine_inverse())
