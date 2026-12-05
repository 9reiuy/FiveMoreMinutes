extends "res://scripts/dream/explosion_stylized_pool_3d.gd"
## Shared production entry for the approved stylized magma-crater explosion presentation.
const MAGMA_BURST := preload("res://scripts/dream/magma_explosion_burst_3d.gd")
const DURATION := MAGMA_BURST.DURATION

func _init() -> void:
	burst_duration = DURATION
	set_meta(&"pixel_explosion_feedback", true)

func _make_burst() -> Node3D:
	return MAGMA_BURST.new()

func flash_energy(burst: Dictionary) -> float:
	return MAGMA_BURST.fire_energy(float(burst.age))

func configure_flash_light(light: OmniLight3D, burst: Dictionary) -> void:
	var factor := float(burst.strength) * .75
	light.position = Vector3(burst.at) + Vector3(burst.drift) + Vector3.UP * .55 * factor
	light.omni_range = 4.4 * factor
	MAGMA_BURST.configure_light(light)
