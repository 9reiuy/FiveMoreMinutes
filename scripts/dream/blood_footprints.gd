extends Node
## Short-lived tracks use one lit batch, separate from the two sources of
## wet ground. A track cannot refill a shoe or evict a painted surface tile.
const SHADER := preload("res://shaders/dream3d/blood_footprints.gdshader")
const STRIDES := 6
const DRY_AFTER := 12.0
const PRINT_LIFETIME := 10.0
const CAPACITY := 96
const TREAD := [
	"0011100", "0111110", "1111110", "1111111", "0111011", "0011110",
	"0000110", "0000000", "0011110", "0111110", "0111110", "0011100"
]

class Walker:
	var bridge: Node3D
	var actor: Node2D
	var last := Vector3.INF
	var distance := 0.0
	var direction := Vector3.ZERO
	var phase := -1
	var side := 1
	var remaining := 0
	var dry_at := 0.0
	var striding := false

	func stop() -> void:
		last = Vector3.INF
		distance = 0.0
		phase = -1
		striding = false

var host: Node3D
var player: Node3D
var walkers: Dictionary[int, Walker] = {}
var batch: MultiMeshInstance3D
var total := 0
var pool_contacts := 0
var surface_contacts := 0
var _last_time := -INF

func configure(system: Node3D, bridges: Node3D, player_bridge: Node3D) -> void:
	host = system
	player = player_bridge
	if is_instance_valid(bridges):
		for node in bridges.get_children(): _watch(node)
		bridges.child_entered_tree.connect(_watch)
		bridges.child_exiting_tree.connect(_unwatch)
	if is_instance_valid(player): _watch(player)

func _watch(node: Node) -> void:
	if not node.has_method(&"_character_ground") or walkers.has(node.get_instance_id()): return
	# The scene attaches the bridge before configuring its source.
	if node != player and is_instance_valid(node.source_actor) and not node.source_actor is EmployeeEnemy: return
	if node != player and not is_instance_valid(node.source_actor):
		_watch_configured.call_deferred(weakref(node))
		return
	_register(node)

func _watch_configured(reference: WeakRef) -> void:
	var node := reference.get_ref() as Node3D
	if is_instance_valid(node) and node.is_inside_tree() and node.source_actor is EmployeeEnemy:
		_register(node)

func _register(node: Node3D) -> void:
	var w := Walker.new()
	w.bridge = node
	w.actor = node.source_actor
	walkers[node.get_instance_id()] = w

func _unwatch(node: Node) -> void:
	walkers.erase(node.get_instance_id())

func wet(bridge: Node3D) -> void:
	var w := walkers.get(bridge.get_instance_id()) as Walker
	if w == null: return
	w.remaining = STRIDES
	w.dry_at = host.elapsed + DRY_AFTER

func clean(bridge: Node3D) -> void:
	var w := walkers.get(bridge.get_instance_id()) as Walker
	if w != null:
		w.remaining = 0
		w.stop()

func step() -> void:
	if is_instance_valid(batch) and batch.visible:
		if host.elapsed >= _last_time + PRINT_LIFETIME:
			batch.hide()
			batch.multimesh.visible_instance_count = 0
		else:
			batch.material_override.set_shader_parameter(&"track_clock", host.elapsed)
	if walkers.is_empty(): return
	var pool_possible: bool = host.has_method(&"ground_blood_sources") and not host.ground_blood_sources().is_empty()
	var floor_possible: bool = not host.faces.is_empty() or pool_possible
	for id: int in walkers:
		var w := walkers[id]
		var bridge := w.bridge
		if not is_instance_valid(bridge) or not bridge.character_projection: continue
		var actor := bridge.source_actor as Node2D
		var hero := bridge == player
		if not is_instance_valid(actor) or (not hero and not actor is EmployeeEnemy): continue
		if w.actor != actor:
			w.actor = actor
			w.stop()
			w.remaining = 0
		if host.elapsed >= w.dry_at: w.remaining = 0
		if w.remaining <= 0 and not floor_possible:
			if w.last.is_finite(): w.stop()
			continue
		if not bridge.room_presentation_active or not bridge.is_visible_in_tree() or not bridge.actor_sprite.visible \
				or not actor.visible or actor.dead or actor.is_queued_for_deletion():
			w.stop()
			continue
		if hero:
			if actor.dashing or actor.vault_active or actor.knockback_height > 0.5 or is_instance_valid(actor.mounted_vehicle):
				w.stop()
				continue
		elif actor.sky_drop_active or actor.knockdown_inertia_active or actor.state in [EmployeeEnemy.State.KNOCKED_DOWN, EmployeeEnemy.State.GETTING_UP]:
			w.stop()
			continue
		# Both rigs plant their soles at .25 / .75 of a cycle.
		var gait: float = actor.walk_animation_time if hero else actor.walk_phase
		var rig_stride: bool = hero and actor.walk_run_pose.action in [&"walk", &"run"]
		if not hero and actor.pixel_actions != null and actor.pixel_actions.action in [&"walk", &"run"]:
			rig_stride = true
			gait = actor.pixel_actions.phase * TAU
		var phase := floori(gait / PI + (0.5 if rig_stride else 0.0)) % 2
		_advance(w, bridge._character_ground(), phase, rig_stride)

func _advance(w: Walker, foot: Vector3, phase: int, rig_stride: bool) -> void:
	var previous := w.last
	w.last = foot
	var contact := phase != w.phase and w.phase >= 0
	w.phase = phase
	if not previous.is_finite(): return
	var movement := (foot - previous).slide(Vector3.UP)
	var length := movement.length()
	if length > 0.65 or absf(foot.y - previous.y) > 0.2:
		w.distance = 0.0
		return
	if length < 0.0001:
		w.striding = false
		return
	# A shoe already standing in a pool can pick it up on the first push-off.
	if not w.striding and w.remaining == 0: _contact(w, previous, Vector3.ZERO)
	w.striding = true
	var ahead := movement / length
	if ahead.dot(w.direction) < -0.3: w.distance = 0.0
	w.direction = ahead
	w.distance += length
	# Match the rig's half-cycle. Distance also covers scripted walks with a
	# frozen animation clock. Movement is required even if the pose changes.
	if rig_stride:
		if not contact or w.distance < 0.24: return
	elif w.distance < 0.50 or (not contact and w.distance < 0.76): return
	w.distance = 0.0
	w.side = -w.side
	var right := ahead.cross(Vector3.UP)
	_contact(w, foot + right * (0.105 * w.side), ahead)

func _contact(w: Walker, sole: Vector3, ahead: Vector3) -> void:
	var hit: Dictionary = host.trace(sole + Vector3.UP * 0.12, sole - Vector3.UP * 0.18)
	if hit.is_empty() or hit.normal.y < 0.92: return
	var index := int(hit.collider.get_meta(&"blood_receiver", -1))
	if index < 0 or host.receivers[index].name != "地面": return
	var point: Vector3 = hit.position
	if _on_paint(index, point):
		surface_contacts += 1
		wet(w.bridge)
	elif _on_pool(w.bridge, point):
		pool_contacts += 1
		wet(w.bridge)
	elif w.remaining > 0 and not ahead.is_zero_approx():
		_stamp(point, hit.normal, ahead, w.side, w.remaining)
		w.remaining -= 1

func _on_paint(index: int, point: Vector3) -> bool:
	var owner := host.receivers[index].owner.get_ref() as Node3D
	if not is_instance_valid(owner): return false
	var local := owner.to_local(point)
	for face: Dictionary in host.faces:
		if face.receiver != index or not is_instance_valid(face.ref.get_ref()): continue
		var d: Vector3 = local - face.origin
		if absf(d.dot(Vector3(face.v).cross(face.u))) > 0.035: continue
		var uv := Vector2i((Vector2(d.dot(face.u), d.dot(face.v)) * host.DENSITY + Vector2(face.dimensions) * 0.5).round())
		var image: Image = face.image
		var bounds := Rect2i(Vector2i.ZERO, image.get_size())
		var count := 0
		for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var pixel: Vector2i = uv + offset
			if bounds.has_point(pixel) and image.get_pixelv(pixel).a > 0.5:
				count += 1
				if count >= 2: return true
	return false

func _on_pool(bridge: Node3D, point: Vector3) -> bool:
	if not host.has_method(&"ground_blood_sources"): return false
	var local := bridge.get_parent_node_3d().to_local(point)
	var at: Vector2 = Vector2(local.x, local.z) * host.DENSITY
	for source in host.ground_blood_sources():
		if not is_instance_valid(source) or source.is_queued_for_deletion() or not source is BlackBloodEffect: continue
		if not source.get_meta(&"blood_floor_visual", false) or source.fade_started or not source.visible: continue
		if source.global_position.distance_squared_to(at) > 160.0 * 160.0: continue
		var cell: Vector2 = (source.to_local(at) / maxf(0.01, source.ground_visual_scale)).floor()
		# The growing pool publishes only arrived, clipped cells. Merged pools
		# use the same coordinates. Never query a viewport or its GPU texture.
		if source.ground_pixels.has(cell): return true
	return false

func _tread_texture() -> ImageTexture:
	var image := Image.create(7, 12, false, Image.FORMAT_RGBA8)
	for y in 12:
		for x in 7:
			if TREAD[y][x] == "0": continue
			var wear := 0.10 + float((x * 37 + y * 17 + x * y * 11) % 89) / 100.0
			var nx := int(x == 6 or TREAD[y][x + 1] == "0") - int(x == 0 or TREAD[y][x - 1] == "0")
			var ny := int(y == 0 or TREAD[y - 1][x] == "0") - int(y == 11 or TREAD[y + 1][x] == "0")
			image.set_pixel(x, y, Color(wear, 0.5 + nx * 0.13, 0.5 + ny * 0.13, 1))
	return ImageTexture.create_from_image(image)

func _make_batch() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(7,12) / host.DENSITY
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = quad
	mesh.instance_count = CAPACITY
	mesh.visible_instance_count = 0
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"tread_texture", _tread_texture())
	material.set_shader_parameter(&"blood_albedo", host.ORANGE)
	material.set_shader_parameter(&"print_lifetime", PRINT_LIFETIME)
	batch = MultiMeshInstance3D.new()
	batch.name = "BloodFootprints"
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	batch.top_level = true
	batch.multimesh = mesh
	batch.material_override = material
	add_child(batch)

func _stamp(point: Vector3, normal: Vector3, ahead: Vector3, side: int, remaining: int) -> void:
	if not is_instance_valid(batch): _make_batch()
	_last_time = host.elapsed
	batch.show()
	batch.material_override.set_shader_parameter(&"track_clock", _last_time)
	var mesh := batch.multimesh
	var slot := total % CAPACITY
	var forward := ahead.slide(normal).normalized().rotated(normal, -side * 0.10)
	var basis := Basis(forward.cross(normal), forward, normal)
	mesh.set_instance_transform(slot, Transform3D(basis, point + normal * 0.004))
	mesh.set_instance_custom_data(slot, Color(_last_time, float(remaining) / STRIDES, float(side), 0.0))
	mesh.visible_instance_count = maxi(mesh.visible_instance_count, slot + 1)
	total += 1

func clear() -> void:
	for w: Walker in walkers.values():
		w.stop()
		w.remaining = 0
		w.side = 1
	if is_instance_valid(batch):
		batch.multimesh.visible_instance_count = 0
		batch.hide()
	total = 0
	surface_contacts = 0
	pool_contacts = 0
	_last_time = -INF
