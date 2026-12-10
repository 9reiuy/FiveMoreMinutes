extends RefCounted
## Shared atmospheric enhancement builders (Forward+ / Vulkan):
## - Real-light-driven local volumetric FogVolumes (zero emission in darkness)
## - Purely lit GPU air-dust motes (zero CPU _process overhead, zero fake emission)
## - Conservative SSIL & practical short-range color-accent lights

const SHAFT_FOG := preload("res://shaders/dream3d/atmosphere_light_shaft.gdshader")
const LIT_DUST := preload("res://shaders/dream3d/lit_air_dust.gdshader")
const RAIN_STREAKS := preload("res://shaders/dream3d/ambient_rain_streaks.gdshader")
const STEAM_PLUME := preload("res://shaders/dream3d/ambient_steam_plume.gdshader")


class LightBreather extends Node:
	var entries: Array[Dictionary] = []
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		for entry in entries:
			var light := entry.light as Light3D
			if not is_instance_valid(light) or not light.visible:
				continue
			var base: float = entry.base
			var amp: float = entry.amp
			var freq: float = entry.freq
			var phase: float = entry.phase
			var wave := 0.65 * sin(elapsed * freq + phase) + 0.35 * sin(elapsed * freq * 1.73 + phase * 2.1)
			light.light_energy = maxf(0.02, base * (1.0 + amp * wave))


## Enables volumetric fog froxel grid with zero global density so only local
## FogVolumes scatter real lights while black backgrounds stay pure black.
static func enable_local_volumetric_fog(
	env: Environment,
	anisotropy := 0.36,
	length := 38.0
) -> void:
	if env == null:
		return
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_emission_energy = 0.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_anisotropy = anisotropy
	env.volumetric_fog_length = length
	env.volumetric_fog_detail_spread = 1.5
	env.volumetric_fog_temporal_reprojection_amount = 0.78


## Enables conservative Forward+ SSIL for natural color bounce (yellow tiles,
## red carpet, neon facades, warm lamps) without muddy darks or noise.
static func enable_ssil(
	env: Environment,
	radius := 1.8,
	intensity := 0.65,
	normal_rejection := 0.88
) -> void:
	if env == null:
		return
	env.ssil_enabled = true
	env.ssil_radius = radius
	env.ssil_intensity = intensity
	env.ssil_sharpness = 0.96
	env.ssil_normal_rejection = normal_rejection


## Spawns a zero-emission local FogVolume shaped as a soft beam (mode=0) or
## feathered room/floor mist box (mode=1).
static func add_fog_volume(
	parent: Node3D,
	label: StringName,
	at: Vector3,
	size: Vector3,
	density := 0.045,
	albedo := Color(0.92, 0.96, 1.0),
	shape_mode := 0,
	vertical_bias := 0.0,
	rot_deg := Vector3.ZERO,
	feather := Vector3(0.28, 0.22, 0.28),
	drift_speed := 0.10
) -> FogVolume:
	var vol := FogVolume.new()
	vol.name = label
	vol.position = at
	vol.rotation_degrees = rot_deg
	vol.size = size
	vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	var mat := ShaderMaterial.new()
	mat.shader = SHAFT_FOG
	mat.set_shader_parameter(&"density", density)
	mat.set_shader_parameter(&"albedo", Vector3(albedo.r, albedo.g, albedo.b))
	mat.set_shader_parameter(&"edge_feather", feather)
	mat.set_shader_parameter(&"drift_speed", drift_speed)
	mat.set_shader_parameter(&"vertical_bias", vertical_bias)
	mat.set_shader_parameter(&"shape_mode", shape_mode)
	vol.material = mat
	parent.add_child(vol)
	return vol


## Spawns a single-draw-call batch of purely lit floating dust motes inside `size`.
static func add_lit_dust_volume(
	parent: Node3D,
	label: StringName,
	at: Vector3,
	size: Vector3,
	count := 48,
	tint := Color(0.92, 0.95, 1.0),
	seed_val := 101,
	mote_scale := 1.0,
	drift_speed := 0.20
) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	var half := size * 0.5
	for i in count:
		var pos := Vector3(
			rng.randf_range(-half.x, half.x),
			rng.randf_range(-half.y, half.y),
			rng.randf_range(-half.z, half.z)
		)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))
		mm.set_instance_custom_data(i, Color(
			rng.randf(), rng.randf(), rng.randf(), rng.randf()
		))
	mm.custom_aabb = AABB(-half - Vector3.ONE * 0.6, size + Vector3.ONE * 1.2)
	var mat := ShaderMaterial.new()
	mat.shader = LIT_DUST
	mat.set_shader_parameter(&"dust_tint", tint)
	mat.set_shader_parameter(&"mote_scale", mote_scale)
	mat.set_shader_parameter(&"drift_speed", drift_speed)
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.position = at
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Adds a restrained, short-range practical color-accent OmniLight3D (10% accent layer).
static func add_accent_light(
	parent: Node3D,
	label: StringName,
	at: Vector3,
	tint: Color,
	energy: float,
	range_m: float,
	attenuation := 1.65,
	fog_energy := 0.0,
	cull_mask := 15
) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = label
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = range_m
	light.omni_attenuation = attenuation
	light.light_specular = 0.55
	light.light_volumetric_fog_energy = fog_energy
	light.light_cull_mask = cull_mask
	light.shadow_enabled = false
	parent.add_child(light)
	return light


## Anchor each rain pocket to the architecture. The shader lights and moves each drop in 3D.
static func add_world_rain(
	parent: Node3D,
	label: StringName,
	at: Vector3,
	size: Vector3,
	count: int,
	streak_len: float,
	streak_width: float,
	seed_val: int
) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(
			rng.randf(), rng.randf(), rng.randf(), rng.randf()
		))
	var half := size * 0.5 + Vector3.ONE * maxf(streak_len, streak_width)
	mm.custom_aabb = AABB(-half, half * 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = RAIN_STREAKS
	mat.set_shader_parameter(&"box_size", size)
	mat.set_shader_parameter(&"streak_length", streak_len)
	mat.set_shader_parameter(&"streak_width", streak_width)
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.position = at
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(node)
	return node


## Spawns a purely lit slow-rising wispy steam plume (zero constant emission).
static func add_steam_plume(
	parent: Node3D,
	label: StringName,
	at: Vector3,
	spread_xz := Vector2(1.2, 0.9),
	rise_height := 2.2,
	count := 16,
	tint := Color(0.88, 0.94, 0.98, 0.18),
	rise_speed := 0.22,
	puff_size := 0.68,
	curl_strength := 0.22,
	seed_val := 3007
) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		var offset := Vector3(
			rng.randf_range(-spread_xz.x * 0.5, spread_xz.x * 0.5),
			0.0,
			rng.randf_range(-spread_xz.y * 0.5, spread_xz.y * 0.5)
		)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, offset))
		mm.set_instance_custom_data(i, Color(
			float(i) / maxf(1.0, float(count)) + rng.randf_range(-0.03, 0.03),
			rng.randf(),
			rng.randf(),
			rng.randf()
		))
	var pad := puff_size + curl_strength + 0.5
	mm.custom_aabb = AABB(
		Vector3(-spread_xz.x * 0.5 - pad, -0.3, -spread_xz.y * 0.5 - pad),
		Vector3(spread_xz.x + pad * 2.0, rise_height + pad * 1.5, spread_xz.y + pad * 2.0)
	)
	var mat := ShaderMaterial.new()
	mat.shader = STEAM_PLUME
	mat.set_shader_parameter(&"steam_tint", tint)
	mat.set_shader_parameter(&"rise_height", rise_height)
	mat.set_shader_parameter(&"rise_speed", rise_speed)
	mat.set_shader_parameter(&"puff_size", puff_size)
	mat.set_shader_parameter(&"curl_strength", curl_strength)
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.position = at
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


## Attaches gentle, low-frequency organic light breathing (never harsh strobe).
static func add_light_breather(parent: Node, specs: Array) -> Node:
	var breather := LightBreather.new()
	breather.name = "AmbientLightBreather"
	for i in specs.size():
		var item: Dictionary = specs[i]
		var light := item.get("light") as Light3D
		if light == null:
			continue
		breather.entries.append({
			"light": light,
			"base": float(item.get("base", light.light_energy)),
			"amp": clampf(float(item.get("amp", 0.06)), 0.01, 0.14),
			"freq": clampf(float(item.get("freq", 0.55 + float(i) * 0.17)), 0.20, 1.35),
			"phase": float(item.get("phase", float(i) * 1.93)),
		})
	parent.add_child(breather)
	return breather


## Applies restrained far-field depth of field while keeping subject & UI razor sharp.
static func apply_far_dof(
	camera: Camera3D,
	far_distance := 46.0,
	transition := 58.0,
	amount := 0.065
) -> void:
	if camera == null:
		return
	var attrs: CameraAttributesPractical
	if camera.attributes is CameraAttributesPractical:
		attrs = (camera.attributes as CameraAttributesPractical).duplicate() as CameraAttributesPractical
	else:
		attrs = CameraAttributesPractical.new()
	attrs.dof_blur_near_enabled = false
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = far_distance
	attrs.dof_blur_far_transition = transition
	attrs.dof_blur_amount = amount
	camera.attributes = attrs
