class_name WorldExpressionFx3D
extends Sprite3D

## Reusable 3D billboard comic FX overlay sampling res://art/Dream/效果.png
## using the same 4-frame ping-pong cadence and authored offsets as PlayerExpressionEffect.

const FX := preload("res://scripts/entities/player_expression_effect.gd")
const PIXEL_SIZE := 1.0 / 32.0

static var _cell_cache: Dictionary = {}

var fx_row := -1
var outboard_side := 0
var _loops := true
var _elapsed := 0.0
var _frame := -1
var _base_local_pos := Vector3.ZERO
var _pop_age := 0.0
var _base_scale := Vector3.ONE


static func _cell_texture(row: int, col: int, single_side_crop: bool = false) -> AtlasTexture:
	var key := row * 64 + col * 2 + (1 if single_side_crop else 0)
	if not _cell_cache.has(key):
		var at := AtlasTexture.new()
		at.atlas = FX.DEFAULT_EFFECTS
		var w := 16 if (single_side_crop and row == 4) else FX.CELL
		at.region = Rect2(FX.EFFECT_X + col * FX.CELL, row * FX.CELL, w, FX.CELL)
		at.filter_clip = true
		_cell_cache[key] = at
	return _cell_cache[key] as AtlasTexture


func configure(base_local_pos: Vector3, sprite_scale: float = 1.0, render_prio: int = 4, side: int = 0) -> void:
	_base_local_pos = base_local_pos
	_base_scale = Vector3.ONE * sprite_scale
	outboard_side = side
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pixel_size = PIXEL_SIZE
	centered = true
	shaded = false
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	render_priority = render_prio
	no_depth_test = false
	modulate = Color(1.0, 1.0, 1.0, 0.98)
	hide()
	set_process(false)


func set_anchor_base(base_local_pos: Vector3) -> void:
	_base_local_pos = base_local_pos
	if fx_row >= 0:
		_apply_row_position()


func play_effect(effect_key: Variant, loop: bool = true) -> void:
	var resolved := FX.resolve_fx_row(effect_key)
	if resolved < 0:
		stop_effect()
		return
	var same_row := resolved == fx_row and visible
	fx_row = resolved
	_loops = loop
	_elapsed = 0.0
	_frame = -1
	if not same_row:
		_pop_age = 0.0
	_update_orientation()
	_apply_row_position()
	_show_frame(0)
	show()
	set_process(true)


func stop_effect() -> void:
	fx_row = -1
	_frame = -1
	_elapsed = 0.0
	flip_h = false
	hide()
	set_process(false)


func is_effect_active() -> bool:
	return fx_row >= 0 and visible


func _process(delta: float) -> void:
	if fx_row < 0:
		stop_effect()
		return
	_elapsed += delta
	_pop_age += delta
	var duration: float = FX.FRAME_END_TIMES.back()
	if not _loops and _elapsed >= duration:
		stop_effect()
		return
	var t := fposmod(_elapsed, duration)
	var step := FX.FRAME_END_TIMES.bsearch(t, false)
	step = clampi(step, 0, FX.FRAME_ORDER.size() - 1)
	_show_frame(FX.FRAME_ORDER[step])

	var pop_t := clampf(_pop_age / 0.16, 0.0, 1.0)
	var overshoot := 1.0 + 0.22 * sin(pop_t * PI) * (1.0 - pop_t)
	scale = _base_scale * overshoot
	_apply_row_position()


func _update_orientation() -> void:
	if outboard_side == 0 or fx_row < 0 or fx_row >= FX.EFFECT_ANCHORS.size():
		flip_h = false
		return
	if fx_row == 4:
		flip_h = outboard_side > 0
	else:
		var orig_x := FX.EFFECT_ANCHORS[fx_row].x
		flip_h = (outboard_side > 0 and orig_x < 0.0) or (outboard_side < 0 and orig_x > 0.0)


func _resolved_anchor() -> Vector2:
	var orig := FX.EFFECT_ANCHORS[fx_row]
	if outboard_side == 0:
		return orig
	if fx_row == 4:
		return Vector2(12.5 * float(outboard_side), -9.0)
	return Vector2(clampf(absf(orig.x), 11.5, 15.0) * float(outboard_side), orig.y)


func _apply_row_position() -> void:
	if fx_row < 0 or fx_row >= FX.EFFECT_ANCHORS.size():
		return
	var anchor := _resolved_anchor()
	var bob := sin(_pop_age * 7.2) * 0.45 * PIXEL_SIZE
	position = _base_local_pos + Vector3(anchor.x * PIXEL_SIZE * _base_scale.x, -anchor.y * PIXEL_SIZE * _base_scale.y + bob, 0.0)


func _show_frame(index: int) -> void:
	if _frame != index:
		_frame = index
		texture = _cell_texture(fx_row, index, outboard_side != 0)
