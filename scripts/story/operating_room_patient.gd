extends Node3D
## Rei uses the gameplay atlas' intact upper cel and its two original leg-and-shoe cels.

const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const KIT := preload("res://scripts/levels/operating_room/operating_room_kit.gd")
const CHAIR := preload("res://scripts/levels/operating_room/operating_room_centerpiece.gd")
const CONFIG := preload("res://resources/demo_config.tres")
const WORLD_PIXELS := 32.0
const FACE := ATLAS.Facing.DOWN
const CLOSED := 2
const HEM_ROW := 29.5
# dream_player.tscn foot anchors (-6,-9) and (-1,-9), relative to the upper cel at (-16,-35).
const FOOT_ORIGINS := [Vector2(10, 26), Vector2(15, 26)]
const FOOT_BEHIND_COAT := 0.009

var body := Sprite3D.new()
var feet: Array[Sprite3D] = []
var _pixel := float(CONFIG.player_visual_scale) / WORLD_PIXELS
var _chair: Node3D
var _rest_anchor := Vector3(0, 1.069, 0.04)
var _recline := deg_to_rad(-38.0)
var _belt_ends: Array[Node3D] = []
var _eyes_open := false


func _ready() -> void:
	position = CHAIR.CHAIR_ORIGIN
	for left: bool in [true, false]:
		var leg := Sprite3D.new()
		_add_art(leg, "LeftLegAndShoe" if left else "RightLegAndShoe", ATLAS.foot_region(false, left))
		feet.append(leg)
	_add_art(body, "ReiOriginalBody", ATLAS.upper_region(FACE, CLOSED))
	pose(-1.0)


func _add_art(part: Sprite3D, part_name: String, region: Rect2) -> void:
	part.name = part_name
	part.texture = ATLAS.ART
	part.region_enabled = true
	part.region_rect = region
	part.pixel_size = _pixel
	part.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	part.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	part.shaded = true
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(part)


## Place the painted hem on the seat and the upper back against the original inclined cushion.
func configure_chair(chair: Node3D) -> void:
	if chair == _chair:
		return
	_chair = chair
	global_transform = chair.global_transform
	var seat := chair.get_node("Seat") as Node3D
	var back := chair.get_node("Backrest") as Node3D
	var headrest := chair.get_node("Headrest") as Node3D
	var seat_top := to_local(seat.to_global(Vector3(0, -0.17, 0.078)))
	var upper_back := to_local(back.to_global(Vector3(0, 0.38, 0.115)))
	var lean := upper_back - seat_top
	_recline = atan2(lean.z, lean.y)
	var reclined := Basis(Vector3.RIGHT, _recline)
	# Row 30 is the last occupied source pixel, so its lower edge rests on the seat.
	_rest_anchor = seat_top + reclined.y * (1.5 * _pixel) + Vector3.UP * 0.006
	var under_crown := _rest_anchor + reclined.y * ((HEM_ROW - 2.0) * _pixel) - reclined.z * 0.016
	headrest.position = under_crown - headrest.basis.z * 0.070
	# Use the chair's own headrest sliders to support the pad at this setting.
	var first_post := chair.get_node("HeadrestPost") as MeshInstance3D
	for part in chair.get_children():
		if part is MeshInstance3D and part.mesh == first_post.mesh:
			var x := signf(part.position.x) * 0.10
			var start := Vector3(x, 1.72, -0.67)
			var end := headrest.position + headrest.basis * Vector3(x, -0.045, -0.045)
			var axis := (end - start).normalized()
			var height := (part.mesh as CylinderMesh).height
			part.transform = Transform3D(Basis(Vector3.RIGHT, (end - start) / height, Vector3.RIGHT.cross(axis)), (start + end) * 0.5)
	# Slide the existing tray under the short, painted shoes. Keep its two full-length pads.
	var tray := chair.get_node("HingedLegRest") as Node3D
	tray.position += Vector3(0, 0.132, -0.19)
	_build_chair_belt(chair)
	pose(-1.0)


func _build_chair_belt(chair: Node3D) -> void:
	var kit := KIT.new()
	var cloth := (kit.material(&"cloth") as ShaderMaterial).duplicate() as ShaderMaterial
	cloth.set_shader_parameter(&"base_tint", Color("514b42"))
	for side: float in [-1.0, 1.0]:
		var end := kit.group(chair, "LeftLapBelt" if side < 0 else "RightLapBelt", Vector3(side * 0.397, 1.095, 0.16))
		kit.box(end, "Webbing", Vector3(0.404, 0.034, 0.038),
			Vector3(-side * 0.198, 0.032, 0), cloth, 0.004, Vector3(0, 0, -side * 5.5))
		kit.box(end, "SideKeeper", Vector3(0.057, 0.033, 0.081),
			Vector3(-side * 0.053, 0.021, 0), &"steel", 0.006)
		_belt_ends.append(end)


## Keep the original cel rigid as it rocks off the pillow, reaches the chair edge and lands.
func pose(seconds: float) -> void:
	var awake := seconds >= 0.17
	if _eyes_open != awake:
		_eyes_open = awake
		body.region_rect = ATLAS.upper_region(FACE, 0 if awake else CLOSED)
	var sit := smoothstep(0.22, 0.90, seconds)
	var shift := smoothstep(0.80, 1.26, seconds)
	var land := smoothstep(1.24, 1.96, seconds)
	var rest := Basis(Vector3.RIGHT, _recline)
	var raised := Basis.from_euler(Vector3(deg_to_rad(-10.0), deg_to_rad(18.0) * shift, 0))
	var upright := raised
	var camera := get_viewport().get_camera_3d()
	if camera:
		var facing := global_basis.inverse() * camera.global_basis.z.normalized()
		# Turn towards the room camera and look up into the existing surgical light.
		var flat := Vector3(facing.x, 0, facing.z)
		var yaw := atan2(flat.x, flat.z) if flat.length_squared() > 0.00001 else 0.0
		var pitch := -clampf(asin(clampf(facing.y, -1, 1)), deg_to_rad(26.0), deg_to_rad(64.0))
		upright = Basis.from_euler(Vector3(pitch, yaw, 0))
	var sole_row: float = FOOT_ORIGINS[0].y + feet[0].region_rect.size.y
	var standing_height := (sole_row - HEM_ROW) * _pixel * upright.y.y + FOOT_BEHIND_COAT * upright.z.y + 0.006
	var anchor := _rest_anchor.lerp(Vector3(-0.29, 1.075, 0.15), shift)
	anchor = anchor.lerp(Vector3(-1.17, standing_height, 0.55), land)
	anchor.y += 0.07 * sin(land * PI)
	var orientation := rest.slerp(raised, sit).slerp(upright, land)
	body.transform = Transform3D(orientation, anchor + orientation.y * ((HEM_ROW - 16.0) * _pixel))
	var leg_basis := Basis(Vector3.RIGHT, deg_to_rad(-67.0)).slerp(orientation, smoothstep(0.80, 1.68, seconds))
	for i in feet.size():
		var leg := feet[i]
		var socket: Vector2 = FOOT_ORIGINS[i] + ATLAS.foot_offset(FACE) + ATLAS.standing_foot_adjustment(FACE, i == 0)
		var joint := body.transform * Vector3((socket.x + leg.region_rect.size.x * 0.5 - 16.0) * _pixel,
			(16.0 - socket.y) * _pixel, -FOOT_BEHIND_COAT)
		leg.transform = Transform3D(leg_basis, joint - leg_basis.y * (leg.region_rect.size.y * 0.5 * _pixel))
	for i in _belt_ends.size():
		var side := -1.0 if i == 0 else 1.0
		var start := 0.17 if i == 0 else 0.33
		var release := smoothstep(start, start + 0.40, seconds)
		_belt_ends[i].rotation.z = side * (1.36 * release - 0.88 * sin(release * PI))
