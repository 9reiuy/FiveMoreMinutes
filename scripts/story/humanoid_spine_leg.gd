class_name HumanoidSpineLeg
extends Node2D
## Projects the Spine knee into the existing eight-direction trouser sprite.
## Both ends stay at the actor's hip and planted shoe. The original RGB, alpha,
## palette and lighting still pass through the actor's normal capture.
const KEY := &"spine_leg_drawing"
var art: Texture2D
var bounds: Rect2
var bend: Vector2
var boot_shear := 0.0

static func release(foot: CanvasItem) -> void:
	var leg: HumanoidSpineLeg = foot.get_meta(KEY)
	if leg.visible:
		foot.self_modulate = leg.self_modulate
		leg.hide()

static func apply(foot: Sprite2D, offset: Vector2, profile := 0.0) -> void:
	# The parent sprite shears the whole trouser strip to place the sole.
	# Absorb most of it above the ankle, leaving some pitch at toe-off.
	var shear := foot.transform.y.x * profile * .6
	var straight := offset.length_squared() < .0001 and absf(shear) < .01
	if foot.texture == null or straight or foot.flip_h or foot.flip_v or foot.region_enabled \
			or foot.hframes != 1 or foot.vframes != 1:
		if foot.has_meta(KEY):
			release(foot)
		return
	var rect := foot.get_rect()
	if rect.size.y < 6:
		return
	var leg: HumanoidSpineLeg
	if foot.has_meta(KEY):
		leg = foot.get_meta(KEY)
	else:
		leg = HumanoidSpineLeg.new()
		leg.hide()
		leg.use_parent_material = true
		foot.add_child(leg, false, Node.INTERNAL_MODE_BACK)
		foot.set_meta(KEY, leg)
	if not leg.visible:
		leg.self_modulate = foot.self_modulate
		foot.self_modulate.a = 0
		leg.show()
	if leg.art != foot.texture or leg.bounds != rect or leg.bend != offset or leg.boot_shear != shear:
		leg.boot_shear = shear
		leg.art = foot.texture
		leg.bounds = rect
		leg.bend = offset
		leg.queue_redraw()

func _draw() -> void:
	var width := bounds.size.x
	var knee_y := floorf(bounds.size.y / 3)
	var ankle_y := floorf(bounds.size.y * 2 / 3)
	var correction := boot_shear * (bounds.size.y - ankle_y)
	var knee := Vector2(correction * .5, knee_y) + bend
	var ankle := Vector2(correction, ankle_y)
	_strip(0, knee_y, Vector2.ZERO, knee, width)
	_strip(knee_y, ankle_y, knee, ankle, width)
	_strip(ankle_y, bounds.size.y, ankle, Vector2(0, bounds.size.y), width)

func _strip(row: float, end_row: float, start: Vector2, end: Vector2, width: float) -> void:
	var size := Vector2(width, end_row - row)
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, (end - start) / size.y, bounds.position + start))
	draw_texture_rect_region(art, Rect2(Vector2.ZERO, size), Rect2(Vector2(0, row), size))
