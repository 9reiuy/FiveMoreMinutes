extends "res://scripts/preview/screen_wall_review.gd"

const HOVER_OUTLINE := preload("res://scripts/preview/screen_wall_hover_outline.gd")

@export var floor_material: Material
var hover_outline: HOVER_OUTLINE
var _breath_displays: Array[Dictionary] = []
var _breath_time := 0.0

func _setup_camera_and_lights() -> void:
	camera = $CompositionCamera16x9
	camera.make_current()
	var floor_mesh: MeshInstance3D = model.get_node("GroundAndBackdrop/Floor")
	floor_mesh.material_override = floor_material
	# The wet concrete continues past the original front edge, beneath the camera.
	floor_mesh.scale.z *= 1.7

func _ready() -> void:
	super._ready()
	hover_outline = HOVER_OUTLINE.new()
	hover_outline.name = "TelevisionHoverOutline"
	add_child(hover_outline)
	hover_outline.configure(model.get_node("Televisions"))
	_warm_selected_screen()
	for i in displays.size():
		var display := displays[i]
		# Allow the lowest CRTs to wash the concrete and the cables at their feet.
		var near_floor := 1.0 - smoothstep(1.9, 3.5, display.screen.global_position.y)
		display.spill_light.omni_range += 2.8 * near_floor
		var housing: MeshInstance3D = display.chassis.get_node("CC0_CRT_Chassis")
		for surface in housing.mesh.get_surface_count():
			var finish := housing.get_surface_override_material(surface).duplicate() as StandardMaterial3D
			finish.roughness = 0.50
			finish.metallic_specular = 0.34
			housing.set_surface_override_material(surface, finish)
	const ATMO := preload("res://scripts/dream/scene_atmosphere_fx.gd")
	var atmo := Node3D.new()
	atmo.name = "ScreenWallAtmosphere"
	add_child(atmo)
	# Purely lit suspended dust catching ONLY the real CRT spill glow (zero emission in dark margins).
	ATMO.add_lit_dust_volume(atmo, &"ScreenWallAirDust", Vector3(0.0, 4.4, 1.8),
		Vector3(9.5, 6.2, 3.2), 64, Color(0.84, 0.93, 1.0), 4107, 1.25, 0.11)
	_breath_displays.clear()
	for idx in [1, 3, 4, 9]:
		if idx < displays.size() and is_instance_valid(displays[idx]):
			_breath_displays.append({
				"display": displays[idx],
				"base": float(displays[idx].spill_energy),
				"amp": 0.048,
				"freq": 0.42 + float(idx) * 0.03,
				"phase": float(idx) * 1.37,
			})


func _process(delta: float) -> void:
	super._process(delta)
	if _breath_displays.is_empty():
		return
	_breath_time += delta
	for item: Dictionary in _breath_displays:
		var d: Node3D = item.display
		if not is_instance_valid(d) or d.powering_off or d.powered_off:
			continue
		var wave := sin(_breath_time * TAU * float(item.freq) + float(item.phase))
		d.spill_energy = float(item.base) * (1.0 + wave * float(item.amp))


func _set_hovered(next: Node3D) -> void:
	if next == hovered:
		return
	super._set_hovered(next)
	hover_outline.show_for(next.chassis if next != null else null)


func _warm_selected_screen() -> void:
	if DisplayServer.get_name() == "headless" or displays.is_empty():
		return
	var screen: MeshInstance3D = displays[0].screen
	var warmup := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = DISPLAY.SELECTED_CRT_SHADER
	warmup.mesh = screen.mesh
	warmup.material_override = material
	warmup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warmup.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	screen.add_child(warmup)
	RenderingServer.frame_post_draw.connect(warmup.queue_free, CONNECT_ONE_SHOT)
