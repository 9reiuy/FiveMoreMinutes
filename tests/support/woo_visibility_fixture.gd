extends RefCounted

const REFERENCE_ART = preload("res://scripts/preview/hellkind_purple_sample.gd")

static func create() -> Control:
	var sample: Control = REFERENCE_ART.new()
	sample.name = &"HellkindPurpleSample"
	sample.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sample.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sample.grow_vertical = Control.GROW_DIRECTION_BOTH
	return sample
