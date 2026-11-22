extends "res://scripts/dream/explosion_stylized_pool_3d.gd"
## Shared production entry for the approved explosion reference presentation.
const PIXEL_BURST := preload("res://scripts/dream/pixelfx_explosion_burst_3d.gd")
const DURATION := PIXEL_BURST.DURATION

func _init() -> void:
	burst_duration = DURATION
	set_meta(&"pixel_explosion_feedback", true)

func _make_burst() -> Node3D:
	return PIXEL_BURST.new()

func flash_energy(burst: Dictionary) -> float:
	return PIXEL_BURST.fire_energy(float(burst.age))

func configure_flash_light(light: OmniLight3D, burst: Dictionary) -> void:
	var factor := float(burst.strength) * .75
	light.position = Vector3(burst.at) + Vector3(burst.drift) + Vector3.UP * .64 * factor
	light.omni_range = 3.8 * factor
	PIXEL_BURST.configure_light(light)
