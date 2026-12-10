extends RefCounted
## Material and fixture overrides for the original 0-5 packed station.

const FLOOR_MAPS := [
	preload("res://art/Dream/MetroStation/Finish05/Tiles043_Color.res"),
	preload("res://art/Dream/MetroStation/Finish05/Tiles043_NormalGL.res"),
	preload("res://art/Dream/MetroStation/Finish05/Tiles043_Roughness.res"),
]
const CERAMIC_MAPS := [
	preload("res://art/Dream/MetroStation/Finish05/Tiles107_Color.res"),
	preload("res://art/Dream/MetroStation/Finish05/Tiles107_NormalGL.res"),
	preload("res://art/Dream/MetroStation/Finish05/Tiles107_Roughness.res"),
]
const CONCRETE_MAPS := [
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Diffuse.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_nor_gl.res"),
	preload("res://art/Dream/CC0/PolyHavenResearch/concrete_floor_worn_001_Rough.res"),
]
const STEEL_MAPS := [
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Color.png"),
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_NormalGL.png"),
	preload("res://art/Dream/ReceptionLobby/metro_metal012/Metal012_1K-PNG_Roughness.png"),
]
const CHECKPOINT := preload("res://shaders/dream3d/lower_harbor_checkpoint.gdshader")
const FLOOR_PERIOD := Vector2(4.8, 4.8)
const WALL_PERIOD := Vector2(11.2, 5.8)
const FLOOR_COLOR := Color("c8cdd5")
const WALL_COLOR := Color("4c596c")
const WHITE_LIGHT := Color("f1f5ff")

## The packed ceiling joins lighting and structural surfaces. Extract the
## dedicated diffuser surface so the fixture switch can leave the cutaway intact.
static func separate_ceiling_diffusers(station: Node3D) -> MeshInstance3D:
	var ceiling := station.get_node(^"StationCeiling_Cutaway/CeilingBeamsAndLuminaires") as MeshInstance3D
	var structure := ArrayMesh.new()
	var diffusers := ArrayMesh.new()
	for index in ceiling.mesh.get_surface_count():
		var material := ceiling.get_active_material(index)
		var target := diffusers if material != null and material.resource_name == &"CeilingLightDiffuser" else structure
		target.add_surface_from_arrays(ceiling.mesh.surface_get_primitive_type(index), ceiling.mesh.surface_get_arrays(index))
		target.surface_set_material(target.get_surface_count() - 1, material)
	if diffusers.get_surface_count() == 0:
		return null
	ceiling.mesh = structure
	var lamps := MeshInstance3D.new()
	lamps.name = &"PlatformCeilingDiffusers"
	lamps.mesh = diffusers
	lamps.transform = ceiling.transform
	lamps.layers = ceiling.layers
	lamps.cast_shadow = ceiling.cast_shadow
	lamps.set_meta(&"surface_blood_excluded", true)
	ceiling.get_parent().add_child(lamps)
	preload("res://scripts/dream/ceiling_fixture_visibility.gd").register_visuals(lamps)
	return lamps


static func apply(station: Node3D) -> void:
	var finishes: Dictionary = {}
	for visual: MeshInstance3D in station.find_children("*", "MeshInstance3D", true, false):
		for surface in visual.mesh.get_surface_count():
			var original := visual.get_active_material(surface) as StandardMaterial3D
			if original == null:
				continue
			if not finishes.has(original):
				finishes[original] = _station_material(original)
			if finishes[original] != original:
				visual.set_surface_override_material(surface, finishes[original])
	for light: OmniLight3D in station.find_children("*", "OmniLight3D", true, false):
		var at := station.to_local(light.global_position)
		if absf(at.x) > 24.0:
			# The first fixture lights the tunnel mouth. Deeper bays keep low blue fill.
			var near_mouth := absf(at.x) < 32.0
			light.light_color = Color("729de1")
			light.light_energy = .56 if near_mouth else .12
			light.omni_range = 7.2 if near_mouth else 5.6
			light.light_specular = .18
			if near_mouth:
				light.global_position = station.to_global(Vector3(signf(at.x) * 24.45, 1.65, at.z))
		elif at.y > 4.0:
			# Overlapping ceiling fixtures provide a continuous lit platform along X.
			light.light_color = WHITE_LIGHT
			light.light_energy = 1.08
			light.omni_range = 8.1
			light.omni_attenuation = 1.12
			light.light_specular = .16
		else:
			light.light_color = Color("c4dbff")
			light.light_energy = .22
			light.light_specular = .12

static func column_material(original: StandardMaterial3D) -> StandardMaterial3D:
	var ceramic := original.duplicate() as StandardMaterial3D
	# The source has eight tile rows. A column face shows four to five courses.
	_set_maps(ceramic, CERAMIC_MAPS, Color("ccd5e2"), Vector2(8.8, 4.8), .35)
	return ceramic

static func _station_material(original: StandardMaterial3D) -> StandardMaterial3D:
	var finish := original.duplicate() as StandardMaterial3D
	match original.resource_name:
		&"PBR_GlazedCeramicFloor":
			_set_maps(finish, FLOOR_MAPS, FLOOR_COLOR, FLOOR_PERIOD, .62)
			finish.clearcoat_enabled = true
			finish.clearcoat = .26
			finish.clearcoat_roughness = .24
		&"PBR_GlazedCeramicWall":
			_set_maps(finish, CERAMIC_MAPS, WALL_COLOR, WALL_PERIOD, .58)
			finish.clearcoat_enabled = true
			finish.clearcoat = .34
			finish.clearcoat_roughness = .20
		&"PBR_DarkTunnelConcrete", &"PBR_TrackBedConcrete", &"PBR_ConcretePlatformEdging":
			var color := Color("626e7d") if original.resource_name == &"PBR_ConcretePlatformEdging" else Color("475363")
			_set_maps(finish, CONCRETE_MAPS, color, Vector2(2.8, 2.8), .68)
			finish.metallic_specular = .22
		&"PBR_CoatedWallServicePanels":
			_set_maps(finish, STEEL_MAPS, Color("556275"), Vector2(2.25, 1.6), .48)
			finish.roughness = .62
			finish.metallic = .36
			finish.metallic_specular = .44
		&"PBR_PaintedStructuralSteel":
			_set_maps(finish, STEEL_MAPS, Color("343d4c"), Vector2(2.2, 2.2), .48)
			finish.roughness = .56
			finish.metallic = .48
			finish.metallic_specular = .48
		&"PBR_PaintedMetalBenchShells":
			_set_maps(finish, STEEL_MAPS, Color("9ba6b4"), Vector2(1.6, 1.6), .46)
			finish.metallic = .52
			finish.roughness = .52
		&"PBR_BrushedRailSteel":
			_set_maps(finish, STEEL_MAPS, Color("8e9cae"), Vector2(2.1, 1.2), .48)
			finish.metallic = .84
			finish.roughness = .36
		&"PBR_OchrePlatformSafetyBand":
			finish.albedo_color = Color("d8ba63")
			finish.normal_scale = .38
			finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		&"ColdLuminousStrip", &"CeilingLightDiffuser":
			finish.albedo_color = WHITE_LIGHT
			finish.emission = WHITE_LIGHT
			finish.emission_energy_multiplier = 1.35 if original.resource_name == &"ColdLuminousStrip" else 2.0
		_:
			return original
	return finish

static func _set_maps(material: StandardMaterial3D, maps: Array, color: Color, period: Vector2, relief: float) -> void:
	material.albedo_texture = maps[0]
	material.albedo_color = color
	material.normal_enabled = true
	material.normal_texture = maps[1]
	material.normal_scale = relief
	material.roughness_texture = maps[2]
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.roughness = 1.0
	# One unit in the original station UVs spans two metres.
	material.uv1_scale = Vector3(2.0 / period.x, 2.0 / period.y, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	material.ao_enabled = false
	material.ao_texture = null
	material.metallic_texture = null
	material.metallic = 0.0
	material.metallic_specular = .42
	material.set_meta(&"pbr_asset", maps[0].resource_path.get_file().get_basename())
	material.set_meta(&"pbr_repeat_metres", period)

static func checkpoint_material(wall: bool, south_fade: Vector2, station_origin: Vector3) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var maps := CERAMIC_MAPS if wall else FLOOR_MAPS
	material.shader = CHECKPOINT
	material.resource_name = "LowerHarborCheckpointWall" if wall else "LowerHarborCheckpointFloor"
	material.set_shader_parameter(&"albedo_map", maps[0])
	material.set_shader_parameter(&"normal_map", maps[1])
	material.set_shader_parameter(&"roughness_map", maps[2])
	material.set_shader_parameter(&"tint", Color("738093") if wall else FLOOR_COLOR)
	material.set_shader_parameter(&"repeat_metres", Vector2(6.4, 4.8) if wall else FLOOR_PERIOD)
	material.set_shader_parameter(&"station_origin", station_origin)
	material.set_shader_parameter(&"wall_surface", wall)
	material.set_shader_parameter(&"occlusion_cutout_enabled", wall)
	material.set_shader_parameter(&"south_fade", south_fade)
	return material
