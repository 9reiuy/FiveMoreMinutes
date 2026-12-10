extends Resource
## Shared direction for the Yarn story overlay. Authored line speeds scale together.

@export_group("Text")
@export_range(1, 120, 0.5) var default_cps := 22.0
@export_range(0.1, 5.0, 0.05) var text_speed_scale := 1.0
@export_range(1.0, 20.0, 0.1) var fast_forward_multiplier := 4.5
@export_range(0.0, 10.0, 0.05) var auto_hold_seconds := 0.35

@export_group("Camera")
@export_range(0.0, 3.0, 0.05) var shake_strength := 1.0

@export_group("Voice")
@export_range(1, 16) var characters_per_blip := 2
@export var voice_streams: Dictionary[StringName, AudioStream] = {}
@export var voice_pitches: Dictionary[StringName, float] = {}
@export_range(-60.0, 0.0, 0.5) var volume_db := -7.5
@export_range(0.0, 0.5, 0.01) var pitch_variation := 0.04
@export var confirm_voice: StringName = &"p2"
@export_range(0.1, 3.0, 0.01) var confirm_pitch := 1.18


func line_cps(line: Dictionary) -> float:
	return scale_cps(maxf(8.0, float(line.get("cps", default_cps))))


func scale_cps(authored_cps: float) -> float:
	return authored_cps * maxf(0.1, text_speed_scale)


func character_seconds(line: Dictionary, fallback_seconds: float) -> float:
	return float(line.get("typewriter_speed", fallback_seconds)) / maxf(0.1, text_speed_scale)
