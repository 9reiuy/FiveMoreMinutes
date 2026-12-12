extends RefCounted
## Shared optical and metal finishes for the lift, its track and the city.
const STEELWORK := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const DIFFUSER_COLOR := preload("res://art/h06_lift_exterior/guide_lens_color.tres")
const DIFFUSER_NORMAL := preload("res://art/h06_lift_exterior/guide_lens_normal.tres")

static var _beam_cone_shader: Shader

static func _get_beam_cone_shader() -> Shader:
	if _beam_cone_shader == null:
		_beam_cone_shader = Shader.new()
		_beam_cone_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 beam_color : source_color = vec3(0.55, 0.82, 0.94);
uniform float beam_opacity : hint_range(0.0, 1.0) = 0.14;
uniform float beam_length = 480.0;
uniform float phase = 0.0;

varying float beam_t;

void vertex() {
	beam_t = clamp((VERTEX.y + beam_length * 0.5) / max(beam_length, 0.001), 0.0, 1.0);
}

void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 3.25);
	float near_fade = smoothstep(0.0, 0.08, beam_t);
	float far_fade = pow(1.0 - beam_t, 1.75);
	float mist = 0.86 + 0.14 * sin(beam_t * 11.0 - TIME * 0.55 + phase);
	ALBEDO = beam_color;
	ALPHA = clamp(fresnel * near_fade * far_fade * mist * beam_opacity, 0.0, 1.0);
}
"""
	return _beam_cone_shader

static func attach_beam_cone(parent: Node3D, tint: Color, length_m: float, r_near: float, r_far: float,
		opacity: float, phase: float) -> void:
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = r_near
	cyl.top_radius = r_far
	cyl.height = length_m
	cyl.radial_segments = 24
	cyl.rings = 8
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = _get_beam_cone_shader()
	mat.set_shader_parameter(&"beam_color", tint)
	mat.set_shader_parameter(&"beam_opacity", opacity)
	mat.set_shader_parameter(&"beam_length", length_m)
	mat.set_shader_parameter(&"phase", phase)
	var cone := MeshInstance3D.new()
	cone.name = &"VolumetricBeamCone"
	cone.mesh = cyl
	cone.material_override = mat
	cone.position = Vector3(0.0, 0.0, -length_m * 0.5)
	cone.rotation.x = -PI * 0.5
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(cone)

static func brushed_steel(tint: Color, relief: float, roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = STEELWORK.materials().steel_mid.duplicate()
	material.albedo_color = tint
	material.normal_scale = relief
	material.roughness = minf(roughness, 0.66)
	# Damp outdoor industrial steel catches cool night-sky specular glints along edges and trusses.
	material.roughness_texture = null
	material.metallic = .24
	material.metallic_specular = .36
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3.ONE*.03125
	return material

static func diffuser(tint: Color, strength: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint.darkened(.38)
	material.albedo_texture = DIFFUSER_COLOR
	material.normal_enabled = true
	material.normal_texture = DIFFUSER_NORMAL
	material.normal_scale = .26
	material.roughness = .88
	material.metallic_specular = .03
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = strength
	material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission_texture = DIFFUSER_COLOR
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE*.25
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	return material
