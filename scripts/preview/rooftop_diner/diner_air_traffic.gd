extends "res://scripts/levels/chapter_01/exterior_air_traffic.gd"
## Fixed cross streets. The north lane emerges from the annex, the south lane passes below the dining deck.

const SEDAN := preload("res://resources/preview/rooftop_diner/traffic/hover_sedan.res")
const TAXI := preload("res://resources/preview/rooftop_diner/traffic/flying_taxi.res")
const VAN := preload("res://resources/preview/rooftop_diner/traffic/hover_van.res")
const CITY_CAR := preload("res://resources/preview/rooftop_diner/traffic/hover_citycar.res")
const SUV := preload("res://resources/preview/rooftop_diner/traffic/hover_suv.res")
const FASTBACK := preload("res://resources/preview/rooftop_diner/traffic/hover_fastback.res")
const PICKUP := preload("res://resources/preview/rooftop_diner/traffic/hover_pickup.res")
const METAL_NORMAL := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Normal.png")
const METAL_ROUGH := preload("res://art/Dream/ReceptionLobby/brushed_iron_01/BrushedIron01_1K_Roughness.png")
const DISPATCH := {SEDAN:[SEDAN,CITY_CAR], TAXI:[TAXI,FASTBACK,PICKUP], VAN:[VAN,SUV]}
const STREET_LANES := [
	[SEDAN, Vector3(4.64,-4.85,-12.28), Vector3(13,-4.85,-12.28), Vector3(32,-4.85,-12.28), Vector3(46,-4.85,-12.28), 12.9,2.08],
	[TAXI, Vector3(44,-2.42,7.89), Vector3(24,-2.42,7.89), Vector3(-5,-2.42,7.89), Vector3(-40,-2.42,7.89), 18.4,9.05],
	[VAN, Vector3(4.64,-4.85,-12.28), Vector3(13,-4.85,-12.28), Vector3(32,-4.85,-12.28), Vector3(46,-4.85,-12.28), 12.9,8.65],
]
var elapsed := 0.0

static func calibrate_vehicle_mesh(model: Mesh) -> void:
	if model == null or model.has_meta(&"_hover_pbr_calibrated"):
		return
	model.set_meta(&"_hover_pbr_calibrated", true)
	for i in model.get_surface_count():
		var s := model.surface_get_material(i) as StandardMaterial3D
		if s == null or s.emission_enabled:
			continue
		var label := s.resource_name.to_lower()
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		if label.contains("glazing") or label.contains("glass"):
			s.metallic = 0.14
			s.roughness = 0.10
			s.metallic_specular = 0.74
			s.clearcoat_enabled = true
			s.clearcoat = 0.86
			s.clearcoat_roughness = 0.05
		elif label.contains("rubber") or label.contains("gasket") or label.contains("seal") or label.contains("liner") or label.contains("upholstery") or label.contains("leather"):
			s.metallic = 0.0
			s.roughness = maxf(s.roughness, 0.86)
			s.metallic_specular = 0.12
		elif label.contains("seam"):
			s.metallic = 0.12
			s.roughness = 0.84
			s.metallic_specular = 0.16
		elif label.contains("enamel") or label.contains("paint") or label.contains("livery") or label.contains("yellow") or label.contains("roof"):
			s.metallic = maxf(s.metallic, 0.30 if not label.contains("ceramic") else 0.08)
			s.roughness = clampf(minf(s.roughness, 0.42), 0.30, 0.46)
			s.metallic_specular = 0.56
			s.clearcoat_enabled = true
			s.clearcoat = 0.64
			s.clearcoat_roughness = 0.16
			if not s.normal_enabled:
				s.normal_enabled = true
				s.normal_texture = METAL_NORMAL
				s.normal_scale = 0.22
				if s.albedo_texture == null:
					s.uv1_triplanar = true
					s.uv1_scale = Vector3(1.6, 1.6, 1.6)
		elif label.contains("trim") or label.contains("alloy") or label.contains("gunmetal") or label.contains("machined") or label.contains("metal") or label.contains("housing") or label.contains("moulding") or label.contains("bumper") or label.contains("skirt") or label.contains("strip"):
			var satin := label.contains("trim") or label.contains("alloy") or label.contains("gunmetal") or label.contains("machined") or label.contains("metal")
			s.metallic = maxf(s.metallic, 0.76 if satin else 0.48)
			s.roughness = clampf(minf(s.roughness, 0.38 if satin else 0.54), 0.28, 0.58)
			s.metallic_specular = 0.56
			if not s.normal_enabled:
				s.normal_enabled = true
				s.normal_texture = METAL_NORMAL
				s.normal_scale = 0.42
				if s.albedo_texture == null:
					s.roughness_texture = METAL_ROUGH
					s.uv1_triplanar = true
					s.uv1_scale = Vector3(1.4, 1.4, 1.4)

func _ready() -> void:
	routes = STREET_LANES
	loop_routes = true
	fleet_finish = null
	var near_trail := TAIL_LIGHT.duplicate() as ShaderMaterial
	near_trail.set_shader_parameter(&"ribbon_width",.44)
	near_trail.set_shader_parameter(&"ribbon_energy",.51)
	ribbon_finish = near_trail
	trail_seconds = .36
	lamp_sockets = {}
	for pool: Array in DISPATCH.values():
		for model: ArrayMesh in pool:
			calibrate_vehicle_mesh(model)
			lamp_sockets[model] = model.get_meta(&"rear_lamp")
	super()

func _body_for_pass(route: Array, trip: int) -> Mesh:
	var pool: Array = DISPATCH[route[0]]
	return pool[posmod(trip,pool.size())]

func _process(delta: float) -> void:
	if is_visible_in_tree():
		elapsed += delta
		set_time(elapsed)
