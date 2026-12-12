extends RefCounted

const FIREARM_RULES := preload("res://scripts/dream/dream_firearm_rules.gd")
const LAUNCHER_TEXTURE := preload("res://art/Dream/weapons/Guns/44.png")
const REAR_CAPTURE := preload("res://shaders/dream3d/held_weapon_rear_capture.gdshader")
const REAR_GRIP_CAPTURE := preload("res://shaders/dream3d/held_weapon_rear_grip_capture.gdshader")
const MP5 := &"mp5"
const RELOAD_SECONDS := 2.4
const MP5_MUZZLE := Vector2(9.0, -3.0)
const LAUNCHER_MUZZLE := Vector2(27.0, 0.0)
const MP5_GRIP := Vector2(-5.0, 3.5)
const LAUNCHER_GRIP := Vector2(-12.0, 7.0)
const LAUNCHER_SUPPORT_GRIP := Vector2(17.0, 6.0)
const MP5_WRIST_OFFSET := 6.5


class HeldGun:
	var sprite := Sprite2D.new()
	var grip: Sprite2D
	var support_grip: Sprite2D
	var muzzle := Marker2D.new()
	var muzzle_pixel: Vector2
	var grip_pixel: Vector2
	var grip_material: Material

	func _init(parent: Node2D, label: String, texture: Texture2D, glove: Sprite2D, barrel: Vector2, handle: Vector2) -> void:
		sprite.name = label
		sprite.texture = texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		parent.add_child(sprite)
		grip = add_hand("Grip", glove)
		grip_material = grip.material
		muzzle.name = "Muzzle"
		sprite.add_child(muzzle)
		muzzle_pixel = barrel
		grip_pixel = handle
		set_flipped(false)

	func add_hand(label: String, glove: Sprite2D) -> Sprite2D:
		var hand := Sprite2D.new()
		hand.name = label
		hand.texture = glove.texture
		hand.material = glove.material
		hand.z_index = 1
		sprite.add_child(hand)
		return hand

	func set_flipped(flipped: bool) -> void:
		var mirror := Vector2(1.0, -1.0 if flipped else 1.0)
		sprite.flip_v = flipped
		grip.position = grip_pixel * mirror
		muzzle.position = muzzle_pixel * mirror
		if support_grip != null:
			support_grip.position = LAUNCHER_SUPPORT_GRIP * mirror

	func trigger_grip() -> Vector2:
		return sprite.transform * grip.position

	func set_rear_capture(material: ShaderMaterial, hand_material: ShaderMaterial = null) -> void:
		sprite.material = material
		grip.material = grip_material if hand_material == null else hand_material
		# The nearest gun still owns a texel where the gun and its partner overlap.
		sprite.z_index = 0 if material == null else -2


var _world: Node3D
var _boss: EmployeeEnemy
var _mp5_pair := Node2D.new()
var _guns: Array[HeldGun] = []
var _rear_gun_index := -1
var _rear_capture_material := ShaderMaterial.new()
var _rear_grip_capture_material := ShaderMaterial.new()
var _rear_grip_flipped := false
var _launcher: HeldGun
var _launcher_active := false
var _parameters: Dictionary
var _interval: float
var _shot_wait := 0.0
var _muzzle_ray: PhysicsRayQueryParameters2D
var reload_seconds_left := 0.0


func _init(world: Node3D, boss: EmployeeEnemy) -> void:
	_world = world
	_boss = boss
	_parameters = FIREARM_RULES.parameters(boss.feedback_config, MP5)
	_interval = maxf(0.03, float(_parameters.interval) / maxf(boss._cfg("weapon_fire_rate_multiplier", 1.0), 0.001))
	_rear_capture_material.shader = REAR_CAPTURE
	_rear_grip_capture_material.shader = REAR_GRIP_CAPTURE
	_muzzle_ray = PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO, 1 | 4 | 8, [boss.get_rid()])
	_muzzle_ray.hit_from_inside = true

	_mp5_pair.name = "DualMP5"
	boss.reload_visual_pivot.add_child(_mp5_pair)
	var texture := boss.held_weapon_sprite.texture
	_rear_grip_capture_material.set_shader_parameter(&"gun_texture", texture)
	_rear_grip_capture_material.set_shader_parameter(&"grip_offset", MP5_GRIP)
	_guns.append(HeldGun.new(_mp5_pair, "LeftMP5", texture, boss.left_hand, MP5_MUZZLE, MP5_GRIP))
	_guns.append(HeldGun.new(_mp5_pair, "RightMP5", texture, boss.right_hand, MP5_MUZZLE, MP5_GRIP))
	_launcher = HeldGun.new(boss.weapon_root, "TrainLauncher", LAUNCHER_TEXTURE, boss.right_hand, LAUNCHER_MUZZLE, LAUNCHER_GRIP)
	_launcher.support_grip = _launcher.add_hand("SupportGrip", boss.left_hand)
	_launcher.sprite.scale = Vector2.ONE * 0.8
	_launcher.sprite.hide()

	# Near weapon pixels use the existing body order. The further gun marks
	# its own texels inside this same capture, keeping cover depth on both guns.
	boss.weapon_root.set_meta(&"held_weapon_owner_order", 1.0)
	boss.weapon_root.set_meta(&"held_weapon_has_rear_texels", true)
	boss.held_weapon_sprite.hide()
	boss.hand_presentation.refresh_visibility()
	_update_pose(boss.global_position + boss.last_facing_direction * 160.0)


func advance(delta: float, target: Vector2, fire: bool = true) -> void:
	if not is_instance_valid(_boss) or _boss.dead or _boss.held_weapon_id != String(MP5):
		return
	if reload_seconds_left > 0.0:
		reload_seconds_left = maxf(0.0, reload_seconds_left - delta)
		if reload_seconds_left <= 0.00001:
			reload_seconds_left = 0.0
			_boss.current_ammo = _boss.magazine_capacity
	if _shot_wait > 0.0:
		_shot_wait -= delta
	if _boss.state in [EmployeeEnemy.State.KNOCKED_DOWN, EmployeeEnemy.State.GETTING_UP] or _boss.sky_drop_active or _boss.burning_panic or _boss.is_bleeding_out():
		return

	_boss._remember_target_position(target, _world.get_current_room_id())
	_boss.state = EmployeeEnemy.State.ATTACK_PLAYER
	_boss._update_weapon_aim()
	_update_pose(target)
	if not fire or _launcher_active or reload_seconds_left > 0.0 or _shot_wait > 0.00001:
		return
	_fire_pair(target)


func set_launcher_active(active: bool) -> void:
	if _launcher_active == active or not is_instance_valid(_boss) or _boss.dead:
		return
	_launcher_active = active
	_mp5_pair.visible = not active
	_launcher.sprite.visible = active


func launcher_muzzle_world() -> Vector3:
	if not is_instance_valid(_boss) or _launcher == null:
		return Vector3.INF
	var origin := _launcher.muzzle.global_position
	var snapshot: Dictionary = _world._weapon_visual_snapshot(_boss, origin)
	if snapshot.has("world_origin"):
		return snapshot.world_origin
	return _world.get_gameplay_world_position(origin, 0.72)


func clear() -> void:
	if is_instance_valid(_boss):
		_boss.weapon_root.remove_meta(&"held_weapon_owner_order")
		_boss.weapon_root.remove_meta(&"held_weapon_grip_pixels")
		_boss.weapon_root.remove_meta(&"held_weapon_has_rear_texels")
	if is_instance_valid(_mp5_pair):
		_mp5_pair.hide()
		_mp5_pair.queue_free()
	if _launcher != null and is_instance_valid(_launcher.sprite):
		_launcher.sprite.hide()
		_launcher.sprite.queue_free()
	_launcher = null
	_guns.clear()
	_boss = null
	_world = null
	reload_seconds_left = 0.0


func _update_pose(target: Vector2) -> void:
	var aim := _boss.last_facing_direction
	var screen_aim: Vector2 = _boss.hand_presentation.project_direction(aim)
	var flip := screen_aim.x < 0.0
	# Space the wrists outward. A diagonal aim should not split them between
	# the face and waist just because the projected gun plane has rotated.
	var across := screen_aim.orthogonal() * Vector2(1.0, 0.5)
	var wrist_axis := across.normalized().rotated(-screen_aim.angle())
	var reach := _boss.held_weapon_sprite.position.x
	var reload_pose := sin(reload_seconds_left / RELOAD_SECONDS * PI)
	for i in _guns.size():
		var gun := _guns[i]
		var side := -1.0 if i == 0 else 1.0
		gun.sprite.position = Vector2(reach - reload_pose * 2.5 + side, 0.0)
		gun.sprite.position += wrist_axis * side * (MP5_WRIST_OFFSET + reload_pose * 1.5)
		gun.sprite.rotation = aim.angle_to(gun.sprite.global_position.direction_to(target)) + side * reload_pose * 0.32
		gun.set_flipped(flip)
	_update_weapon_depth_order(across.y, flip)
	_launcher.sprite.position = Vector2(reach + 3.0, 0.0)
	_launcher.sprite.rotation = aim.angle_to(_launcher.sprite.global_position.direction_to(target))
	_launcher.set_flipped(flip)
	# The painted trigger grips, positioned at the Boss's torso by the bridge.
	# Exclude WeaponMotion so the normal recoil still moves the visible guns.
	var held_at := _launcher.trigger_grip() if _launcher_active else (
		_guns[0].trigger_grip() + _guns[1].trigger_grip()) * 0.5
	_boss.weapon_root.set_meta(&"held_weapon_grip_pixels", held_at)


func _update_weapon_depth_order(wrist_vertical: float, flipped: bool) -> void:
	if _rear_grip_flipped != flipped:
		_rear_grip_flipped = flipped
		_rear_grip_capture_material.set_shader_parameter(&"gun_flipped", flipped)
	var rear_index := maxi(_rear_gun_index, 0)
	# The wrists share chest height. The upper one is farther into the view;
	# keep the last order where both read at nearly the same screen height.
	if absf(wrist_vertical) > 0.025:
		rear_index = 0 if wrist_vertical > 0.0 else 1
	if rear_index == _rear_gun_index:
		return
	_rear_gun_index = rear_index
	_guns[rear_index].set_rear_capture(_rear_capture_material, _rear_grip_capture_material)
	_guns[1 - rear_index].set_rear_capture(null)


func _fire_pair(target: Vector2) -> void:
	_boss.can_see_target = true
	_world.notify_gunshot(_boss.global_position, int(_boss.get_meta(&"dream_room_id", -1)))
	var spread := _boss._get_current_weapon_spread_degrees()
	for gun in _guns:
		var origin := _clamp_muzzle(gun.muzzle.global_position)
		var direction := FIREARM_RULES.directions(origin.direction_to(target), 1, spread, _boss.random)[0]
		var projectile := EmployeeEnemy.PROJECTILE_SCENE.instantiate() as Node2D
		projectile.global_position = origin
		FIREARM_RULES.setup_projectile(projectile, direction, float(_parameters.damage), float(_parameters.range), float(_parameters.speed), &"enemy", _boss, MP5)
		_world.add_projectile(projectile, _boss)
		_world.spawn_weapon_muzzle(origin, direction, MP5, _boss)
		_world.spawn_shell_ejection(origin, direction, MP5)

	_boss._play_enemy_gunshot()
	_boss._play_weapon_recoil()
	_boss.ranged_attack_shot_serial += 1
	_boss.burst_shot_count = mini(_boss.burst_shot_count + 1, int(_boss._cfg("employee_burst_spread_max_steps", 3.0)))
	_boss.burst_reset_left = _boss._cfg("employee_burst_reset_seconds", 0.55)
	_shot_wait = maxf(0.0, _interval + _shot_wait)
	_boss.current_ammo -= 1
	if _boss.current_ammo <= 0:
		reload_seconds_left = RELOAD_SECONDS
		_shot_wait = 0.0
		EmployeeEnemy.SFX.play_at_contact(_world, &"weapon_reload", _boss.global_position, .8, 24.0)


func _clamp_muzzle(muzzle: Vector2) -> Vector2:
	_muzzle_ray.from = _boss.global_position
	_muzzle_ray.to = muzzle
	var hit := _boss.get_world_2d().direct_space_state.intersect_ray(_muzzle_ray)
	if hit.is_empty():
		return muzzle
	var obstacle: Vector2 = hit.position
	var distance := _boss.global_position.distance_to(obstacle)
	return obstacle - _boss.global_position.direction_to(muzzle) * minf(1.5, distance * 0.5)
