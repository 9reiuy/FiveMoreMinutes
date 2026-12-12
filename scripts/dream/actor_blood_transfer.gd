extends Node
## Optical transfer only. Read the visible character poses and the already
## clipped droplet segments. No actor colliders, damage or inventory changes.
const MASK := preload("res://scripts/dream/actor_blood_mask.gd")
const COVERAGE := preload("res://scripts/dream/character_coverage_material.gd")
const MELEE := preload("res://scripts/dream/lucille_weapon.gd")
const MAX_NEARBY := 6
const RADIUS := 4.5
const FOOTPRINTS := preload("res://scripts/dream/blood_footprints.gd")
const BODY_HOLD := 8.0
const BODY_FADE := 4.0

class Recipient:
	var actor: Node2D
	var bridge: Node3D
	var body: MASK
	var body_since := 0.0
	var body_opacity := 1.0
	var rolling := false
	var item: MASK
	var held: Sprite2D
	var identity: Texture2D
	var bounds: Rect2
	var foot: Vector3
	var root: Vector3
	var tip: Vector3
	var last_tip: Vector3
	var equipped := false
	var until := 0.0
	var release := 0
	var previous_progress := -1.0
	var wait_for_rest := false
	var epoch := -1

	func available() -> bool:
		return is_instance_valid(actor) and is_instance_valid(bridge) and not actor.is_queued_for_deletion() \
			and actor.visible and bridge.is_visible_in_tree() and bridge.source_actor == actor \
			and bridge.room_presentation_active and bridge.actor_sprite.visible

	func forget_item() -> void:
		if item != null: item.clear()
		item = null
		identity = null
		release = 0
		previous_progress = -1.0
		wait_for_rest = false
		equipped = false

	func reset() -> void:
		if body != null: body.clear()
		body = null
		forget_item()

class Contact:
	var target: Recipient
	var body_hits := 0
	var item_hits := 0
	var bit := 0

var host: Node3D
var actors: Node3D
var player: Node3D
var random := RandomNumberGenerator.new()
var _live: Dictionary[int, Recipient] = {}
var _tick := 0
var body_hits := 0
var item_hits := 0
var released := 0
var shed_drops := 0
var footprints := FOOTPRINTS.new()

func configure(system: Node3D, bridges: Node3D, player_bridge: Node3D) -> void:
	host = system
	actors = bridges
	player = player_bridge
	add_child(footprints)
	footprints.configure(system, bridges, player_bridge)
	# Read the replica transforms after the regular pose, grip and camera sync.
	process_priority = 150
	set_process(false)

func _replica(r: Recipient, sprite: Sprite2D) -> Sprite2D:
	for i in r.bridge.source_roots.size():
		var source: Node2D = r.bridge.source_roots[i]
		if is_instance_valid(source) and source.is_ancestor_of(sprite):
			return r.bridge.clone_roots[i].get_node_or_null(source.get_path_to(sprite)) as Sprite2D
	return null

func _resolve(r: Recipient) -> void:
	r.epoch = _tick
	if not r.available(): return
	r.foot = r.bridge._character_ground()
	var held := r.held
	if not is_instance_valid(held) or not held.texture or r.actor.dead:
		r.forget_item()
		return
	if not held.visible:
		r.equipped = false
		return
	if r.identity != held.texture:
		r.forget_item()
		r.identity = held.texture
		var opaque: Rect2 = r.bridge._opaque_rect(held)
		r.bounds = Rect2(opaque.position - held.get_rect().position, opaque.size)
		if held.flip_v: r.bounds.position.y = held.get_rect().size.y - r.bounds.end.y
		if held.flip_h: r.bounds.position.x = held.get_rect().size.x - r.bounds.end.x
	r.equipped = r.bounds.has_area() and r.actor.weapon_root.visible and r.bridge.weapon_sprite.visible
	if not r.equipped: return
	var rect := held.get_rect()
	var pivot := rect.position + r.bounds.get_center()
	if held.flip_v: pivot.y = rect.position.y + rect.size.y - r.bounds.get_center().y
	var half := Vector2(r.bounds.size.x * 0.5, 0)
	r.last_tip = r.tip
	# This is the same projected horizontal plane used by the held sprite.
	r.root = r.bridge._weapon_visual_snapshot_synced(held.to_global(pivot - half), host.camera).world_origin
	r.tip = r.bridge._weapon_visual_snapshot_synced(held.to_global(pivot + half), host.camera).world_origin

func begin_burst(origin: Vector3, count: int) -> void:
	if count <= 0 or not is_instance_valid(actors) or not is_instance_valid(host.camera): return
	var nearby: Array[Recipient] = []
	var candidates := actors.get_children()
	# The player's authored carrier is a sibling of the dynamic NPC container.
	if is_instance_valid(player) and player.get_parent() != actors: candidates.append(player)
	for bridge in candidates:
		if not bridge.has_method(&"_weapon_visual_snapshot_synced") or not bridge.character_projection: continue
		var actor := bridge.source_actor as Node2D
		if not is_instance_valid(actor) or not (actor is EmployeeEnemy or bridge == player): continue
		if actor.dead or not actor.visible or not bridge.room_presentation_active or not bridge.is_visible_in_tree(): continue
		if not bridge.lit_material or COVERAGE.get_edge(bridge.lit_material) == null: continue
		var foot: Vector3 = bridge._character_ground()
		if foot.distance_squared_to(origin) > RADIUS * RADIUS: continue
		var id := bridge.get_instance_id()
		var r := _live.get(id) as Recipient
		if r == null or r.actor != actor:
			if r != null: r.reset()
			r = Recipient.new()
			r.actor = actor
			r.bridge = bridge
			r.held = actor.held_weapon_sprite
		r.foot = foot
		nearby.append(r)
	nearby.sort_custom(func(a: Recipient, b: Recipient) -> bool: return a.foot.distance_squared_to(origin) < b.foot.distance_squared_to(origin))
	var contacts: Array[Contact] = []
	for i in mini(nearby.size(), MAX_NEARBY):
		var r := nearby[i]
		_live[r.bridge.get_instance_id()] = r
		r.until = host.elapsed + 1.85
		var contact := Contact.new()
		contact.target = r
		contact.bit = 1 << i
		contacts.append(contact)
	if contacts.is_empty(): return
	set_process(true)
	for i in range(host.drops.size() - count, host.drops.size()):
		var drop: Dictionary = host.drops[i]
		drop.contacts = contacts
		drop.touched = 0

func _open(a: Vector3, b: Vector3) -> bool:
	return a.distance_squared_to(b) < 0.000001 or host.trace(a, b).is_empty()

func sample(drop: Dictionary, start: Vector3, end: Vector3) -> void:
	# An impact can transfer a fine spray while its heavier core keeps flying.
	# Check each part once per drop, and only up to a few specks per burst.
	var touched: int = drop.touched
	for contact: Contact in drop.contacts:
		var r := contact.target
		var body_ok := contact.body_hits < 3 and (touched & contact.bit) == 0
		var item_bit := contact.bit << MAX_NEARBY
		var item_ok := contact.item_hits < 3 and (touched & item_bit) == 0 and r.equipped
		if not (body_ok or item_ok) or r.epoch != _tick: continue
		if start.distance_squared_to(r.foot) > 6.25: continue
		if body_ok:
			var body := Geometry3D.get_closest_points_between_segments(start, end, r.foot + Vector3.UP * 0.18, r.foot + Vector3.UP * 1.03)
			if body[0].distance_squared_to(body[1]) <= 0.42 * 0.42 and _open(body[0], body[1]):
				if _coat_body(r, body[0]):
					touched |= contact.bit
					contact.body_hits += 1
		if item_ok:
			var close := Geometry3D.get_closest_points_between_segments(start, end, r.root, r.tip)
			var hand_plane := Vector3(r.foot.x, r.root.y, r.foot.z)
			if close[0].distance_squared_to(close[1]) <= 0.23 * 0.23 and _open(close[0], close[1]) and _open(hand_plane, close[1]):
				if _coat_item(r, close[1]):
					touched |= item_bit
					contact.item_hits += 1
	drop.touched = touched

func _coat_body(r: Recipient, at: Vector3) -> bool:
	if r.body == null or not is_instance_valid(r.body.replica):
		if r.body != null: r.body.clear()
		var head := r.actor.get_node_or_null(^"CharacterVisual/BodyPivot/Head") as Sprite2D
		if head == null: return false
		var copy := _replica(r, head)
		if not copy or not copy.texture: return false
		r.body = MASK.new(r.bridge.lit_material, copy, host.ORANGE)
	var side := (at - r.foot).dot(host.camera.global_basis.x)
	if r.body.replica.global_transform.determinant() < 0: side = -side
	var x := clampf(0.5 + side * 0.68 + random.randf_range(-0.09, 0.09), 0.24, 0.76)
	var y := clampf(1.03 - (at.y - r.foot.y) * 0.73, 0.14, 0.81)
	if y < 0.63 and y > 0.37: x = 0.27 if x < 0.5 else 0.73
	r.body.spatter(Vector2(x, y), random)
	r.body_since = host.elapsed
	if r.body_opacity < 1.0:
		COVERAGE.set_parameter(r.body.material, &"stain_pigment", host.ORANGE)
	r.body_opacity = 1.0
	footprints.wet(r.bridge)
	body_hits += 1
	return true

func _coat_item(r: Recipient, at: Vector3) -> bool:
	if r.item == null:
		var copy := _replica(r, r.held)
		if not copy or not copy.texture: return false
		r.item = MASK.new(r.bridge.weapon_material, copy, host.ORANGE, r.bounds)
		r.release = 0
		r.wait_for_rest = _swing(r) > 0.0
	var fraction := r.root.distance_to(at) / maxf(0.01, r.root.distance_to(r.tip))
	r.item.spatter(Vector2(clampf(fraction, 0.12, 0.92), random.randf_range(0.34, 0.62)), random)
	item_hits += 1
	return true

func _swing(r: Recipient) -> float:
	if r.actor is EmployeeEnemy:
		if not r.actor.melee_visual_active or not r.actor._weapon_is_melee(): return -1.0
		return clampf((r.actor.melee_visual_elapsed / r.actor.melee_visual_duration - 0.22) / 0.44, 0.0, 1.0)
	var action := r.actor.get_active_weapon() as MELEE
	if action == null or not action.melee_action_active: return -1.0
	return action.sweep_progress

func _shed(r: Recipient) -> void:
	var progress := _swing(r)
	# A dry swing that picks up a fresh splash must leave it on the artwork
	# until the next swing. Aiming, walking and the windup never clean it.
	if r.wait_for_rest:
		if progress <= 0.0: r.wait_for_rest = false
		return
	if progress < r.previous_progress: r.release = 0
	r.previous_progress = progress
	if progress <= 0.0: return
	var blade := r.tip - r.root
	var tangent := (r.tip - r.last_tip).slide(Vector3.UP)
	if tangent.length_squared() < 0.0001: tangent = blade.cross(Vector3.UP)
	var direction := (tangent.normalized() + blade.normalized() * 0.48).normalized()
	# Three packets across the strike rather than a circle on button-down.
	while r.release < 3 and progress >= 0.12 + r.release * 0.28:
		r.release += 1
		r.item.lift_outer_third()
		var count := mini(5, host.MAX_DROPS - host.drops.size())
		for j in count:
			var interval := (j + random.randf()) / 5.0
			var edge := r.last_tip.lerp(r.tip, interval)
			var from := r.root.lerp(edge, random.randf_range(0.58, 0.99))
			var barrier: Dictionary = host.trace(Vector3(r.foot.x, r.root.y, r.foot.z), from)
			if not barrier.is_empty(): from = barrier.position + barrier.normal * 0.015
			var v := direction.rotated(Vector3.UP, (0.5 - interval) * 0.97 + random.randf_range(-0.21, 0.21)) * random.randf_range(2.0, 5.8)
			v.y = random.randf_range(-0.58, 2.65)
			host.drops.append({"p":from, "origin":from, "source_ray":host._spray_source_ray(from),
				"v":v, "age":0.0, "life":1.0, "size":random.randf_range(0.13, 0.23),
				"stamp":random.randf_range(1.0, 2.1), "large":false, "streak":1.45,
				"beads":1 + j % 3, "shed":true})
		host.emitted += count
		shed_drops += count
	if r.release == 3:
		r.item.clear()
		r.item = null
		released += 1

func _age_body(r: Recipient) -> void:
	var rolled := false
	if r.bridge == player:
		# The phase dash and the dive roll share dashing. Only the latter
		# contacts the ground. Legacy ground rolls also wind down here.
		var in_roll: bool = r.actor.dashing and (r.actor.phase_dash.dive_roll if r.actor.is_phase_dash_active() else not r.actor.dash_roll_visual_offset.is_zero_approx())
		rolled = r.rolling and not r.actor.dashing
		r.rolling = in_roll
	if r.body == null: return
	var age: float = host.elapsed - r.body_since
	if rolled or age >= BODY_HOLD + BODY_FADE:
		r.body.clear()
		r.body = null
		if rolled: footprints.clean(r.bridge)
	elif age > BODY_HOLD:
		r.body_opacity = 1.0 - smoothstep(BODY_HOLD, BODY_HOLD + BODY_FADE, age)
		COVERAGE.set_parameter(r.body.material, &"stain_pigment", Color(host.ORANGE, r.body_opacity))

func step() -> void:
	footprints.step()
	if _live.is_empty(): return
	_tick += 1
	for id: int in _live.keys():
		var r := _live[id]
		if not is_instance_valid(r.actor) or not is_instance_valid(r.bridge) or r.actor.is_queued_for_deletion() or r.bridge.source_actor != r.actor:
			r.reset()
			_live.erase(id)
			continue
		_age_body(r)
		if r.item != null and (not is_instance_valid(r.held) or r.identity != r.held.texture or r.actor.dead):
			r.forget_item()
		if host.elapsed >= r.until and r.item == null and r.body == null:
			_live.erase(id)
			continue
		if not r.available(): continue
		# A resting stain only follows the rendered sprite. Project its endpoints
		# in physics while drops are in flight or a melee action is active.
		if host.elapsed < r.until or (r.item != null and (_swing(r) >= 0.0 or r.previous_progress >= 0.0 or r.wait_for_rest)):
			_resolve(r)
			if r.item != null and r.equipped: _shed(r)
	if _live.is_empty(): set_process(false)

func _process(_delta: float) -> void:
	for r: Recipient in _live.values():
		if not r.available(): continue
		if r.body != null: r.body.sync()
		if r.item != null:
			if not is_instance_valid(r.held) or r.identity != r.held.texture: r.forget_item()
			else: r.item.sync()

func clear() -> void:
	if is_instance_valid(footprints): footprints.clear()
	for r: Recipient in _live.values(): r.reset()
	_live.clear()
	set_process(false)
	body_hits = 0
	item_hits = 0
	released = 0
	shed_drops = 0

func _exit_tree() -> void:
	clear()
