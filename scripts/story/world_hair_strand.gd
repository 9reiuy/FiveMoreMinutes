extends MeshInstance3D
## A painted hair strip in a camera-facing plane, with the same spring and
## source-pixel curve as the walking actor. The parent owns the scalp anchor.
const DYNAMICS := preload("res://scripts/entities/player_hair_dynamics.gd")

var _spring := DYNAMICS.new()
var _strip := ImmediateMesh.new()
var _region := Rect2()
var _atlas_size := Vector2.ONE
var _mirrored := false
var _pixel_size := 1.0
var _drawn_angles := Vector3.INF

func _init() -> void:
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_art(region: Rect2, atlas_size: Vector2, mirrored: bool, pixel_size: float) -> void:
	_region = region
	_atlas_size = atlas_size
	_mirrored = mirrored
	_pixel_size = pixel_size
	_drawn_angles = Vector3.INF
	_draw_curve()

func reset_motion() -> void:
	_spring = DYNAMICS.new()
	_draw_curve()

func advance(delta: float, motion: Vector2, aim: float) -> void:
	if delta > 0.0:
		_spring.advance(delta, motion, aim, 1.0, false, true, true)
		_draw_curve()

func _draw_curve() -> void:
	if not _region.has_area() or _drawn_angles == _spring.segment_angles:
		return
	_drawn_angles = _spring.segment_angles
	var vertices := _spring.ribbon(_drawn_angles, _region.size)
	_strip.clear_surfaces()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	_strip.surface_set_color(Color.WHITE)
	_strip.surface_set_normal(Vector3.BACK)
	for row in DYNAMICS.RENDER_STEPS + 1:
		var v := lerpf(_region.position.y, _region.end.y, float(row) / DYNAMICS.RENDER_STEPS)
		for edge in 2:
			var right := (edge == 1) != _mirrored
			var u := _region.end.x if right else _region.position.x
			_strip.surface_set_uv(Vector2(u, v) / _atlas_size)
			var point := vertices[2 * row + edge] * _pixel_size
			_strip.surface_add_vertex(Vector3(point.x, -point.y, 0.0))
	_strip.surface_end()
