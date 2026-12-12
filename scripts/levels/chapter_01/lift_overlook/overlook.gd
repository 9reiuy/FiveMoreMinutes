extends RefCounted
## This camera is anchored to CivicPlateau. The whole deck moves under it.
const INCLINE := preload("res://scripts/levels/chapter_01/lift_overlook/incline.gd")
const HARBOUR := preload("res://scripts/levels/chapter_01/lift_overlook/harbour.gd")
const NIGHT_SHIFT := preload("res://scripts/levels/chapter_01/lift_overlook/night_traffic.gd")
const FINISH := preload("res://scripts/levels/chapter_01/lift_overlook/interchange.gd")
const LETTERBOX := preload("res://scripts/ui/dialogue/cinematic_letterbox.gd")
const EYE := Vector3(425, 541, 942)
const TARGET := Vector3(120, 64, 487)
const FAR := 3430.0
# Off-axis projection preserves the vertical bounds of the uphill view.
const REFERENCE_FOV := 50.0
const REFERENCE_HEIGHT := 552.0 / 720.0
const RISE := 75.0 / 720.0

var bridge: INCLINE
var movement: NIGHT_SHIFT
var mount: Transform3D
var bars: CanvasLayer

func preparation(exterior: Node3D) -> Array[Callable]:
	# Split the build across the chapter's existing loading steps. Do not
	# instantiate loose Node3Ds before the loader reaches the relevant step.
	var streets := HARBOUR.new()
	return [
		streets.add_west_bank.bind(exterior.city),
		_connect_bridge.bind(exterior),
		_build_streets.bind(streets),
		_start_traffic.bind(streets),
		_light_city.bind(exterior, streets),
	]

func _connect_bridge(exterior: Node3D) -> void:
	bridge = INCLINE.new()
	bridge.build(exterior)
	mount = bridge.tower.transform * Transform3D(Basis.IDENTITY, EYE).looking_at(TARGET, Vector3.UP)

func _build_streets(streets: HARBOUR) -> void:
	streets.install(bridge.tower)

func _start_traffic(streets: HARBOUR) -> void:
	movement = NIGHT_SHIFT.new()
	movement.install(bridge.tower, streets.road_decks)

func _light_city(exterior: Node3D, streets: HARBOUR) -> void:
	FINISH.new().install(exterior, bridge, streets, movement)

func configure_camera(camera: Camera3D) -> void:
	camera.attributes = null
	camera.far = FAR
	var h := 2.0 * camera.near * tan(deg_to_rad(REFERENCE_FOV * 0.5))
	var inset := LETTERBOX.DEFAULT_STYLE.bar_height
	var visible_height := 1.0 - 2.0 * inset / 360.0
	camera.set_frustum(h * REFERENCE_HEIGHT / visible_height, Vector2(0, h * RISE), camera.near, FAR)

func enter(exterior: Node3D) -> void:
	# Anchor the Control to the window itself. A custom_viewport only redirects
	# drawing, leaving its anchors relative to the native gameplay viewport.
	bars = CanvasLayer.new()
	bars.name = "CityLetterbox"
	bars.layer = 87
	bars.set_meta(&"world_post_effect", true)
	exterior.get_window().add_child(bars)
	var frame := LETTERBOX.new()
	frame.set_framed(true, 0.0)
	bars.add_child(frame)
	advance(0.0, 0.0)

func advance(age: float, distance: float) -> void:
	bridge.move_gate(distance)
	movement.advance(age)

func leave() -> void:
	# The pillar is fully opaque when the dock takes over the window.
	if is_instance_valid(bars):
		bars.hide()
		bars.queue_free()
		bars = null
