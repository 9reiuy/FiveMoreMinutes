extends Node3D
## Stylized 3D explosion preview study with 4 same-source morphological variants.
## Preview-only VFX: asymmetric starburst flash, straight needle sparks, airy billboard
## smoke puffs with fire-lit core, ragged crack flames, and irregular Voronoi slab crater.

signal presentation_advanced(seconds: float)
signal blast_impacted(world_pos: Vector3, variant_index: int, is_starburst: bool)

enum VariantMode {
	RING_MAGMA = 0,
	DIRECTIONAL_PLUME = 1,
	HEAVY_CORE = 2,
	STARBURST_SHATTER = 3,
}

const CRACK_SHADER := preload("res://shaders/dream3d/magma_explosion_cracks.gdshader")
const SMOKE_SHADER := preload("res://shaders/dream3d/magma_explosion_smoke.gdshader")
const EMBER_SHADER := preload("res://shaders/dream3d/magma_explosion_embers.gdshader")
const FLASH_SHADER := preload("res://shaders/dream3d/magma_explosion_flash.gdshader")
const SPARK_SHADER := preload("res://shaders/dream3d/magma_explosion_sparks.gdshader")
const CAMERA_GLOW := preload("res://scripts/dream/explosion_camera_glow.gd")

const TEXTURES := {
	"smoke_sheet": preload("res://art/Dream/VFX/CC0/Kenney/SmokePuffs.png"),
	"cloud": preload("res://art/Dream/VFX/LeLuExplosion/textures/T_cloudy_noise_211c.res"),
	"perlin": preload("res://art/Dream/VFX/VefectsWind/T_VFX_Noise_Perlin_03.png"),
}

const SKIRT_PUFFS := 10
const COLUMN_PUFFS := 14
const TOTAL_SMOKE_PUFFS := SKIRT_PUFFS + COLUMN_PUFFS
const FLAME_COUNT := 8
const LANCE_COUNT := 14
const SPARK_COUNT := 56
const EMBER_COUNT := 16
const TOTAL_DURATION := 1.05

const VARIANT_CONFIGS := {
	VariantMode.RING_MAGMA: {
		"label": "变体 1 · 均衡碎岩爆破",
		"crack_scale": 1.0,
		"cell_scale": 6.4,
		"crack_width": 0.0085,
		"crater_radius": 0.34,
		"heat_duration": 0.46,
		"crack_duration": 0.78,
		"puff_scale": 1.0,
		"smoke_fade_end": 0.78,
		"heat_decay_time": 0.44,
		"directional_bias": 0.0,
		"plume_speed_scale": 1.0,
		"flash_duration": 0.085,
		"ray_count": 6.0,
		"starburst": 0.25,
		"spark_speed_scale": 1.0,
		"spark_ratio": 0.82,
		"ember_ratio": 0.75,
		"flame_scale": 1.0,
		"light_color": Color(1.0, 0.58, 0.22),
	},
	VariantMode.DIRECTIONAL_PLUME: {
		"label": "变体 2 · 定向斜冲爆破",
		"crack_scale": 1.08,
		"cell_scale": 6.1,
		"crack_width": 0.0088,
		"crater_radius": 0.35,
		"heat_duration": 0.48,
		"crack_duration": 0.80,
		"puff_scale": 1.02,
		"smoke_fade_end": 0.80,
		"heat_decay_time": 0.46,
		"directional_bias": 0.85,
		"plume_speed_scale": 1.22,
		"flash_duration": 0.085,
		"ray_count": 6.0,
		"starburst": 0.28,
		"spark_speed_scale": 1.18,
		"spark_ratio": 0.90,
		"ember_ratio": 0.78,
		"flame_scale": 1.05,
		"light_color": Color(1.0, 0.54, 0.16),
	},
	VariantMode.HEAVY_CORE: {
		"label": "变体 3 · 巨块重型爆轰",
		"crack_scale": 1.20,
		"cell_scale": 5.0,
		"crack_width": 0.0102,
		"crater_radius": 0.37,
		"heat_duration": 0.54,
		"crack_duration": 0.86,
		"puff_scale": 1.14,
		"smoke_fade_end": 0.86,
		"heat_decay_time": 0.52,
		"directional_bias": 0.14,
		"plume_speed_scale": 0.92,
		"flash_duration": 0.105,
		"ray_count": 5.0,
		"starburst": 0.15,
		"spark_speed_scale": 0.94,
		"spark_ratio": 0.78,
		"ember_ratio": 1.0,
		"flame_scale": 1.18,
		"light_color": Color(1.0, 0.48, 0.14),
	},
	VariantMode.STARBURST_SHATTER: {
		"label": "变体 4 · 多芒疾速闪爆",
		"crack_scale": 0.96,
		"cell_scale": 7.0,
		"crack_width": 0.0076,
		"crater_radius": 0.32,
		"heat_duration": 0.40,
		"crack_duration": 0.68,
		"puff_scale": 0.88,
		"smoke_fade_end": 0.68,
		"heat_decay_time": 0.38,
		"directional_bias": 0.18,
		"plume_speed_scale": 1.24,
		"flash_duration": 0.110,
		"ray_count": 8.0,
		"starburst": 0.85,
		"spark_speed_scale": 1.38,
		"spark_ratio": 1.0,
		"ember_ratio": 0.70,
		"flame_scale": 0.90,
		"light_color": Color(1.0, 0.72, 0.88),
	},
}

var age := TOTAL_DURATION
var playing := false
var active_variant: int = VariantMode.RING_MAGMA
var blast_strength := 1.0
var surface_y := 0.0
var ground_marks := true
var last_seed := 0
var _roll_serial := 0
var _manual_rng := RandomNumberGenerator.new()

var _cracks: MeshInstance3D
var _smoke: MultiMeshInstance3D
var _flames: MultiMeshInstance3D
var _flash: MeshInstance3D
var _sparks: MultiMeshInstance3D
var _embers: MultiMeshInstance3D
var _light: OmniLight3D

var _crack_mat: ShaderMaterial
var _smoke_mat: ShaderMaterial
var _flame_mat: ShaderMaterial
var _flash_mat: ShaderMaterial
var _spark_mat: ShaderMaterial
var _ember_mat: ShaderMaterial

var _smoke_puffs: Array[Dictionary] = []
var _flame_flights: Array[Dictionary] = []
var _spark_flights: Array[Dictionary] = []
var _ember_flights: Array[Dictionary] = []
var _glow_camera: WeakRef
var _last_summary: Dictionary = {}


func _ready() -> void:
	_manual_rng.randomize()
	_build_visuals()
	set_process(false)
	hide()


func _exit_tree() -> void:
	_sync_glow(false)


func _make_material(shader: Shader, priority: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	mat.set_meta(&"runtime_uniform_owner", true)
	return mat


func _make_multimesh(node_name: String, mesh: Mesh, mat: ShaderMaterial, count: int, box_size: float = 16.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var inst := MultiMeshInstance3D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-box_size, -2.0, -box_size), Vector3(box_size * 2.0, box_size, box_size * 2.0))
	inst.set_meta(&"surface_blood_excluded", true)
	add_child(inst)
	return inst


func _build_visuals() -> void:
	_crack_mat = _make_material(CRACK_SHADER, -2)
	var crack_plane := PlaneMesh.new()
	crack_plane.size = Vector2(4.2, 4.2)
	_cracks = MeshInstance3D.new()
	_cracks.name = "HotGroundFracture"
	_cracks.mesh = crack_plane
	_cracks.material_override = _crack_mat
	_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cracks.set_meta(&"surface_blood_excluded", true)
	add_child(_cracks)

	_smoke_mat = _make_material(SMOKE_SHADER, 0)
	_smoke_mat.set_shader_parameter(&"smoke_sheet", TEXTURES["smoke_sheet"])
	_smoke_mat.set_shader_parameter(&"cloud_noise", TEXTURES["cloud"])
	_smoke_mat.set_shader_parameter(&"perlin_noise", TEXTURES["perlin"])
	_smoke_mat.set_shader_parameter(&"is_flame_pass", false)
	var smoke_quad := QuadMesh.new()
	smoke_quad.size = Vector2.ONE
	_smoke = _make_multimesh("AiryBillboardSmoke", smoke_quad, _smoke_mat, TOTAL_SMOKE_PUFFS)

	_flame_mat = _make_material(SMOKE_SHADER, 1)
	_flame_mat.set_shader_parameter(&"smoke_sheet", TEXTURES["smoke_sheet"])
	_flame_mat.set_shader_parameter(&"cloud_noise", TEXTURES["cloud"])
	_flame_mat.set_shader_parameter(&"perlin_noise", TEXTURES["perlin"])
	_flame_mat.set_shader_parameter(&"is_flame_pass", true)
	var flame_quad := QuadMesh.new()
	flame_quad.size = Vector2.ONE
	_flames = _make_multimesh("CrackFlameWisps", flame_quad, _flame_mat, FLAME_COUNT)

	_flash_mat = _make_material(FLASH_SHADER, 2)
	var flash_quad := QuadMesh.new()
	flash_quad.size = Vector2.ONE
	_flash = MeshInstance3D.new()
	_flash.name = "IgnitionFlash"
	_flash.mesh = flash_quad
	_flash.material_override = _flash_mat
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.set_meta(&"surface_blood_excluded", true)
	add_child(_flash)

	_spark_mat = _make_material(SPARK_SHADER, 2)
	var streak_quad := QuadMesh.new()
	streak_quad.size = Vector2.ONE
	_sparks = _make_multimesh("NeedleSparks", streak_quad, _spark_mat, SPARK_COUNT)

	_ember_mat = _make_material(EMBER_SHADER, 2)
	var ember_quad := QuadMesh.new()
	ember_quad.size = Vector2.ONE
	_embers = _make_multimesh("RisingEmbers", ember_quad, _ember_mat, EMBER_COUNT)

	_light = OmniLight3D.new()
	_light.name = "BlastLight"
	_light.shadow_enabled = false
	_light.omni_range = 4.6
	_light.visible = false
	add_child(_light)


func set_surface_context(height: float, marks: bool = true) -> void:
	surface_y = height
	ground_marks = marks


func get_active_variant_name() -> String:
	var cfg: Dictionary = VARIANT_CONFIGS.get(active_variant, VARIANT_CONFIGS[VariantMode.RING_MAGMA])
	return String(cfg.label)


func get_last_trigger_summary() -> Dictionary:
	return _last_summary.duplicate(true)


func trigger_variant(variant_index: int = -1, custom_seed: int = 0, strength: float = 1.0) -> Dictionary:
	_roll_serial += 1
	if variant_index < 0:
		variant_index = (_roll_serial - 1) % VARIANT_CONFIGS.size()
	active_variant = clampi(variant_index, 0, VARIANT_CONFIGS.size() - 1)
	blast_strength = clampf(strength, 0.35, 2.5)

	last_seed = custom_seed if custom_seed != 0 else int(_manual_rng.randi())
	if last_seed == 0:
		last_seed = _roll_serial * 73856093

	var rng := RandomNumberGenerator.new()
	rng.seed = last_seed
	var cfg: Dictionary = VARIANT_CONFIGS[active_variant]

	var bias_angle := rng.randf_range(-PI, PI)
	var bias_mag := float(cfg.directional_bias)
	var bias_dir := Vector2(cos(bias_angle), sin(bias_angle)) * bias_mag
	var seed_angle := rng.randf_range(-PI, PI)
	var slab_seed := rng.randf_range(0.5, 42.0)

	var crack_scale := float(cfg.crack_scale) * blast_strength
	_cracks.rotation.y = 0.0
	_cracks.scale = Vector3(crack_scale, 1.0, crack_scale)
	_crack_mat.set_shader_parameter(&"heat_duration", float(cfg.heat_duration))
	_crack_mat.set_shader_parameter(&"crack_duration", float(cfg.crack_duration))
	_crack_mat.set_shader_parameter(&"cell_scale", float(cfg.cell_scale))
	_crack_mat.set_shader_parameter(&"crack_width", float(cfg.crack_width))
	_crack_mat.set_shader_parameter(&"crater_radius", float(cfg.crater_radius))
	_crack_mat.set_shader_parameter(&"radial_bias", bias_dir)
	_crack_mat.set_shader_parameter(&"seed_angle", seed_angle)
	_crack_mat.set_shader_parameter(&"slab_seed", slab_seed)
	_crack_mat.set_shader_parameter(&"starburst_tint", float(cfg.starburst))

	_smoke_mat.set_shader_parameter(&"smoke_fade_end", float(cfg.smoke_fade_end))
	_smoke_mat.set_shader_parameter(&"heat_decay_time", float(cfg.heat_decay_time))
	_smoke_mat.set_shader_parameter(&"starburst_tint", float(cfg.starburst))
	_flame_mat.set_shader_parameter(&"smoke_fade_end", float(cfg.smoke_fade_end))
	_flame_mat.set_shader_parameter(&"heat_decay_time", float(cfg.heat_decay_time))
	_flame_mat.set_shader_parameter(&"starburst_tint", float(cfg.starburst))

	_flash_mat.set_shader_parameter(&"flash_duration", float(cfg.flash_duration))
	_flash_mat.set_shader_parameter(&"ray_count", float(cfg.ray_count))
	_flash_mat.set_shader_parameter(&"seed_angle", rng.randf_range(-PI, PI))
	_flash_mat.set_shader_parameter(&"seed_val", rng.randf())
	_flash_mat.set_shader_parameter(&"starburst_amount", float(cfg.starburst))

	_spark_mat.set_shader_parameter(&"starburst_tint", float(cfg.starburst))
	_ember_mat.set_shader_parameter(&"starburst_tint", float(cfg.starburst))
	_light.light_color = Color(cfg.light_color)

	_smoke_puffs.clear()
	_flame_flights.clear()
	_spark_flights.clear()
	_ember_flights.clear()

	var puff_scale := float(cfg.puff_scale) * blast_strength
	var plume_speed := float(cfg.plume_speed_scale)

	# 1. Low horizontal ground-skimming smoke skirt (drawn first behind column core).
	for i in SKIRT_PUFFS:
		var ang := seed_angle * 0.5 + (float(i) / float(SKIRT_PUFFS)) * TAU + rng.randf_range(-0.34, 0.34)
		var start_r := rng.randf_range(0.28, 0.56) * blast_strength
		var origin := Vector3(
			cos(ang) * start_r + bias_dir.x * 0.22,
			rng.randf_range(0.24, 0.38) * blast_strength,
			sin(ang) * start_r + bias_dir.y * 0.22
		)
		var h_spd := rng.randf_range(3.2, 4.8) * plume_speed * blast_strength
		var vel := Vector3(
			cos(ang) * h_spd + bias_dir.x * 1.45,
			rng.randf_range(0.45, 1.05) * blast_strength,
			sin(ang) * h_spd + bias_dir.y * 1.45
		)
		var delay := rng.randf_range(0.035, 0.085)
		var local_life := clampf(float(cfg.smoke_fade_end) * rng.randf_range(0.74, 0.90), 0.44, 0.80)
		var puff_seed := rng.randf()
		var base_sz := rng.randf_range(0.72, 1.05) * puff_scale
		var max_sz := rng.randf_range(1.02, 1.40) * puff_scale
		_smoke_puffs.append({
			"is_skirt": true,
			"origin": origin,
			"velocity": vel,
			"delay": delay,
			"life": local_life,
			"base_size": base_sz,
			"max_size": max_sz,
			"seed": puff_seed,
		})
		_smoke.multimesh.set_instance_custom_data(_smoke_puffs.size() - 1, Color(puff_seed, 1.0, delay, local_life))

	# 2. Central rising fire-lit puff burst -> sheer mushroom smoke veil.
	var column_velocities: Array[Vector3] = []
	for i in COLUMN_PUFFS:
		var prog := float(i) / float(maxi(COLUMN_PUFFS - 1, 1))
		var theta := rng.randf_range(-PI, PI)
		var r_off := (0.06 + 0.30 * sqrt(rng.randf())) * puff_scale
		var origin := Vector3(
			cos(theta) * r_off + bias_dir.x * 0.16,
			lerpf(0.32, 0.72, prog) * blast_strength,
			sin(theta) * r_off + bias_dir.y * 0.16
		)
		var lat_spd := rng.randf_range(0.18, 0.56) * blast_strength
		var vy := lerpf(1.75, 4.15, prog) * plume_speed * blast_strength * rng.randf_range(0.88, 1.12)
		var vel := Vector3(
			cos(theta) * lat_spd + bias_dir.x * 1.15,
			vy,
			sin(theta) * lat_spd + bias_dir.y * 1.15
		)
		column_velocities.append(vel)
		var delay := maxf(0.02, lerpf(0.025, 0.095, prog) + rng.randf_range(-0.01, 0.015))
		var local_life := clampf(float(cfg.smoke_fade_end) * rng.randf_range(0.86, 1.06), 0.54, 0.90)
		var puff_seed := rng.randf()
		var base_sz := rng.randf_range(0.82, 1.16) * puff_scale
		var max_sz := rng.randf_range(1.10, 1.50) * puff_scale
		_smoke_puffs.append({
			"is_skirt": false,
			"origin": origin,
			"velocity": vel,
			"delay": delay,
			"life": local_life,
			"base_size": base_sz,
			"max_size": max_sz,
			"seed": puff_seed,
		})
		_smoke.multimesh.set_instance_custom_data(_smoke_puffs.size() - 1, Color(puff_seed, prog * 0.75, delay, local_life))

	# 3. Low ragged perimeter flame splashes hugging the ground cracks (not tall candles).
	var flame_scale := float(cfg.flame_scale) * blast_strength
	for i in FLAME_COUNT:
		var ang := seed_angle + (float(i) / float(FLAME_COUNT)) * TAU + rng.randf_range(-0.36, 0.36)
		var r := rng.randf_range(0.50, 1.08) * crack_scale
		var base_pos := Vector3(
			cos(ang) * r + bias_dir.x * 0.24,
			0.10,
			sin(ang) * r + bias_dir.y * 0.24
		)
		var dir := Vector3(cos(ang) * 0.74, rng.randf_range(0.55, 0.85), sin(ang) * 0.74).normalized()
		var is_lingering := (i % 4) == 0
		var delay := rng.randf_range(0.12, 0.24) if is_lingering else rng.randf_range(0.045, 0.10)
		var life := rng.randf_range(0.38, 0.48) if is_lingering else rng.randf_range(0.24, 0.38)
		var length := (rng.randf_range(0.30, 0.44) if is_lingering else rng.randf_range(0.40, 0.68)) * flame_scale
		var width := (rng.randf_range(0.36, 0.50) if is_lingering else rng.randf_range(0.44, 0.76)) * flame_scale
		var flame_seed := rng.randf()
		_flame_flights.append({
			"base_pos": base_pos,
			"dir": dir,
			"delay": delay,
			"life": life,
			"length": length,
			"width": width,
		})
		_flames.multimesh.set_instance_custom_data(i, Color(flame_seed, 0.5, delay, life))

	# 4. Straight radial burst lances + fine flying spark needles.
	var active_sparks := int(round(SPARK_COUNT * float(cfg.spark_ratio)))
	for i in SPARK_COUNT:
		var is_lance := i < LANCE_COUNT
		var enabled := i < active_sparks
		var theta := rng.randf_range(-PI, PI)
		if bias_mag > 0.35 and rng.randf() < 0.72:
			theta = bias_angle + rng.randf_range(-0.75, 0.75)
		var elev := rng.randf_range(0.08, 0.85) if is_lance else (rng.randf_range(0.06, 0.28) if i < 32 else rng.randf_range(0.30, 1.05))
		var direction := Vector3(cos(theta), elev, sin(theta)).normalized()
		var birth := rng.randf_range(0.015, 0.045) if is_lance else rng.randf_range(0.02, 0.065)
		var life := rng.randf_range(0.14, 0.22) if is_lance else rng.randf_range(0.24, 0.48)
		var speed := rng.randf_range(5.8, 9.8) if is_lance else rng.randf_range(5.2, 11.2)
		speed *= float(cfg.spark_speed_scale) * blast_strength
		_spark_flights.append({
			"enabled": enabled,
			"is_lance": is_lance,
			"velocity": direction * speed,
			"birth": birth,
			"life": life,
			"width": (rng.randf_range(0.065, 0.11) if is_lance else rng.randf_range(0.022, 0.048)) if enabled else 0.0,
			"base_len": rng.randf_range(1.15, 1.95) if is_lance else rng.randf_range(0.45, 0.88),
		})
		_sparks.multimesh.set_instance_custom_data(i, Color(rng.randf(), birth, life, 1.0))

	# 5. Clean post-smoke glowing embers above Voronoi cracks.
	var active_embers := int(round(EMBER_COUNT * float(cfg.ember_ratio)))
	for i in EMBER_COUNT:
		var enabled := i < active_embers
		var ang := rng.randf_range(-PI, PI)
		var r := sqrt(rng.randf()) * 1.15 * crack_scale
		var birth := rng.randf_range(0.18, 0.44)
		var life := rng.randf_range(0.40, 0.56)
		var origin := Vector3(cos(ang) * r + bias_dir.x * 0.2, rng.randf_range(0.04, 0.12), sin(ang) * r + bias_dir.y * 0.2)
		_ember_flights.append({
			"enabled": enabled,
			"origin": origin,
			"velocity": Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(0.55, 1.15), rng.randf_range(-0.22, 0.22)),
			"birth": birth,
			"life": life,
			"size": rng.randf_range(0.05, 0.095),
			"seed": rng.randf(),
		})
		_embers.multimesh.set_instance_custom_data(i, Color(rng.randf(), birth, life if enabled else 0.0, 1.0))

	age = 0.0
	playing = true
	show()
	set_process(true)
	_sync_glow(true)
	set_age(0.0)
	blast_impacted.emit(global_position, active_variant, float(cfg.starburst) > 0.5)

	_last_summary = {
		"variant": active_variant,
		"label": String(cfg.label),
		"seed": last_seed,
		"seed_angle": seed_angle,
		"slab_seed": slab_seed,
		"cell_scale": float(cfg.cell_scale),
		"crack_duration": float(cfg.crack_duration),
		"radial_bias": bias_dir,
		"main_plume_velocity": column_velocities[COLUMN_PUFFS - 1],
		"active_sparks": active_sparks,
		"active_embers": active_embers,
	}
	return _last_summary.duplicate(true)


func stop() -> void:
	playing = false
	set_process(false)
	_light.visible = false
	_sync_glow(false)
	hide()


func _process(delta: float) -> void:
	if not playing:
		return
	var next_age := age + delta
	if next_age >= TOTAL_DURATION:
		stop()
		return
	set_age(next_age)


func set_age(seconds: float) -> void:
	age = clampf(seconds, 0.0, TOTAL_DURATION)
	if not is_node_ready():
		return

	var cfg: Dictionary = VARIANT_CONFIGS[active_variant]
	var local_floor_y := surface_y - global_position.y + 0.026
	_cracks.position = Vector3(0.0, local_floor_y, 0.0)

	_crack_mat.set_shader_parameter(&"age", age)
	_smoke_mat.set_shader_parameter(&"age", age)
	_flame_mat.set_shader_parameter(&"age", age)
	_flash_mat.set_shader_parameter(&"age", age)
	_spark_mat.set_shader_parameter(&"age", age)
	_ember_mat.set_shader_parameter(&"age", age)

	var flash_dur := float(cfg.flash_duration)
	var crack_end := float(cfg.crack_duration)
	var smoke_end := float(cfg.smoke_fade_end) + 0.14
	_cracks.visible = ground_marks and age >= 0.008 and age < crack_end + 0.01
	_flash.visible = age >= 0.001 and age < flash_dur
	_smoke.visible = age >= 0.015 and age < smoke_end
	_flames.visible = age >= 0.04 and age < 0.78
	_sparks.visible = age >= 0.01 and age < 0.56
	_embers.visible = age >= 0.18 and age < 1.02

	var light_env := exp(-age * 7.5) * (1.0 - smoothstep(0.28, 0.58, age))
	_light.visible = light_env > 0.02
	_light.light_energy = 5.0 * blast_strength * light_env
	_light.position = Vector3(0.0, 0.55 * blast_strength, 0.0)

	# Airy billboard smoke puffs: skirt glides outward low, central column rises smoothly.
	for i in _smoke_puffs.size():
		var p: Dictionary = _smoke_puffs[i]
		var delay := float(p.delay)
		var life := float(p.life)
		var t := maxf(age - delay, 0.0)
		if age < delay or t >= life:
			_smoke.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3.ZERO))
			continue
		var vel: Vector3 = p.velocity
		var pos: Vector3
		if bool(p.is_skirt):
			var drag_t := (1.0 - exp(-t * 3.8)) / 3.8
			var life_n := clampf(t / life, 0.0, 1.0)
			pos = Vector3(p.origin) + Vector3(vel.x * drag_t, vel.y * t * (1.0 - 0.35 * life_n), vel.z * drag_t)
		else:
			var rise_t := (1.0 - exp(-t * 2.1)) / 2.1
			pos = Vector3(p.origin) + vel * rise_t
		var grow_w := smoothstep(0.0, 0.24, t) * (1.0 + 0.14 * t)
		var sz := lerpf(float(p.base_size) * 0.72, float(p.max_size), minf(grow_w, 1.15))
		pos.y = maxf(pos.y, sz * 0.24)
		_smoke.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(sz, sz, 1.0)), pos))

	for i in _ember_flights.size():
		var e: Dictionary = _ember_flights[i]
		if not bool(e.enabled):
			_embers.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3.ZERO))
			continue
		var t := maxf(age - float(e.birth), 0.0)
		var pos := Vector3(e.origin) + Vector3(e.velocity) * t
		pos.x += sin(t * 5.0 + float(e.seed) * 18.0) * 0.07
		pos.z += cos(t * 4.2 + float(e.seed) * 14.0) * 0.07
		var sz := float(e.size) if age >= float(e.birth) and t < float(e.life) else 0.0001
		_embers.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sz), pos))

	sync_transform()
	presentation_advanced.emit(age)


func sync_transform() -> void:
	if not is_inside_tree():
		return
	var blast_world := to_global(Vector3(0.0, 0.22 * blast_strength, 0.0))
	_smoke_mat.set_shader_parameter(&"blast_origin", blast_world)
	_flame_mat.set_shader_parameter(&"blast_origin", blast_world)

	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var cam_local := to_local(camera.global_position)
	var cfg: Dictionary = VARIANT_CONFIGS[active_variant]
	var flash_dur := float(cfg.flash_duration)
	var flash_size := (2.6 + 1.4 * float(cfg.starburst)) * blast_strength * (0.45 + 0.85 * smoothstep(0.0, flash_dur * 0.40, age))
	var cam_basis := global_basis.inverse() * camera.global_basis
	_flash.transform = Transform3D(cam_basis.scaled(Vector3.ONE * flash_size), Vector3(0.0, 0.34 * blast_strength, 0.0))

	# Camera-aligned crack flame tongues.
	for i in _flame_flights.size():
		var fl: Dictionary = _flame_flights[i]
		var delay := float(fl.delay)
		var life := float(fl.life)
		var t := maxf(age - delay, 0.0)
		if age < delay or t >= life:
			_flames.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.00001), Vector3.ZERO))
			continue
		var dir: Vector3 = fl.dir
		var grow := sin(clampf(t / life, 0.0, 1.0) * PI * 0.85 + 0.20)
		var len_now := float(fl.length) * lerpf(0.65, 1.05, grow)
		var wid_now := float(fl.width) * lerpf(0.75, 1.05, grow)
		var center := Vector3(fl.base_pos) + dir * (len_now * 0.38)
		var face := (cam_local - center).normalized()
		var x_axis := dir.cross(face).normalized()
		if x_axis.length_squared() < 0.01:
			x_axis = Vector3.RIGHT
		var z_axis := x_axis.cross(dir).normalized()
		_flames.multimesh.set_instance_transform(i, Transform3D(Basis(x_axis * wid_now, dir * len_now, z_axis), center))

	for i in _spark_flights.size():
		var s: Dictionary = _spark_flights[i]
		var t := maxf(age - float(s.birth), 0.0)
		if not bool(s.enabled) or age < float(s.birth) or t > float(s.life):
			_sparks.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.00001), Vector3.ZERO))
			continue
		var vel: Vector3 = s.velocity
		var gravity := 0.8 if bool(s.is_lance) else 3.2
		var center := Vector3(0.0, 0.20, 0.0) + vel * t + Vector3(0.0, -gravity * t * t, 0.0)
		var local_floor := surface_y - global_position.y + 0.025
		if ground_marks:
			center.y = maxf(local_floor, center.y)
		var dir := (vel + Vector3(0.0, -2.0 * gravity * t, 0.0)).normalized()
		var face := (cam_local - center).normalized()
		var x_axis := dir.cross(face).normalized()
		if x_axis.length_squared() < 0.01:
			x_axis = Vector3.RIGHT
		var z_axis := x_axis.cross(dir).normalized()
		var length := float(s.base_len) * (lerpf(1.25, 0.35, t / float(s.life))) * blast_strength
		var width := float(s.width) * blast_strength
		_sparks.multimesh.set_instance_transform(i, Transform3D(Basis(x_axis * width, dir * length, z_axis), center))


func _sync_glow(enabled: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var old: Camera3D = _glow_camera.get_ref() if _glow_camera != null else null
	var camera: Camera3D = get_viewport().get_camera_3d() if enabled and is_inside_tree() else null
	if old != null and old != camera:
		CAMERA_GLOW.request(old, self, false)
	if camera != null and camera != old:
		CAMERA_GLOW.request(camera, self, true)
		_glow_camera = weakref(camera)
	elif camera == null:
		_glow_camera = null
