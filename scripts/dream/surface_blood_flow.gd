extends RefCounted
## Liquid is stored in the existing receiver's UV space. A retired tile owns
## all its outstanding runs, so a reset, unload or eviction cancels them too.
const MAX_RUNS_PER_TILE := 6
const MAX_LENGTH := 48
const MIN_SPACING := 3.0
const MAX_NORMAL_Y := 0.42

var _spray_rng := RandomNumberGenerator.new()
var _run_rng := RandomNumberGenerator.new()
var _floor_rng := RandomNumberGenerator.new()
var _landings: Array[Dictionary] = []
var uploaded_bytes := 0


## Repeated uploads only need the part of the padded tile occupied by the
## receiver. Round outwards to even texel coordinates to preserve its UV grid.
static func fitted_tile(bounds: AABB, u: Vector3, v: Vector3, tile: Rect2i, density: float) -> Rect2i:
	var center := Vector2(u.dot(bounds.get_center()), v.dot(bounds.get_center())) * density
	var extent := Vector2(u.abs().dot(bounds.size), v.abs().dot(bounds.size)) * (0.5 * density)
	var lo := Vector2i(((center - extent) * 0.5).floor()) * 2 - Vector2i(2, 2)
	var hi := Vector2i(((center + extent) * 0.5).ceil()) * 2 + Vector2i(2, 2)
	var fitted := tile.intersection(Rect2i(lo, hi - lo))
	return fitted if fitted.has_area() else tile


func shape_spray(drops: Array[Dictionary], count: int, lethal: bool, seed_value: int) -> void:
	if seed_value >= 0:
		_spray_rng.seed = seed_value ^ 0x17c5
		_run_rng.seed = seed_value ^ 0xb100d
		_floor_rng.seed = seed_value ^ 0xf100
	# Reserve a low, wide fan in the same batch. Near a wall the entire
	# original forward cone could hit the wall before reaching the ground.
	var first := drops.size() - count
	var crest := _spray_rng.randf_range(-0.16, 0.16)
	for i in count:
		var drop := drops[first + i]
		var velocity: Vector3 = drop.v
		var heading := Vector3(velocity.x, 0, velocity.z).normalized()
		if i % 3 == 0:
			var angle := _floor_rng.randf_range(-1.32, 1.32)
			if i == 0 or i == 6:
				angle = _floor_rng.randf_range(1.8, 2.5) * (-1.0 if i == 0 else 1.0)
			var low_speed := _floor_rng.randf_range(1.4, 3.9)
			drop.v = heading.rotated(Vector3.UP, angle) * low_speed + Vector3.DOWN * _floor_rng.randf_range(0.25, 1.55)
			drop.life = maxf(drop.life, 0.82)
			continue
		if drop.large: continue
		var high := i % 3 == 1
		var spread := 0.66 if high else 0.44
		heading = heading.rotated(Vector3.UP, crest + _spray_rng.randf_range(-spread, spread))
		var speed := _spray_rng.randf_range(1.75, 3.1) if high else maxf(velocity.length() * 0.72, 2.5)
		var lift := _spray_rng.randf_range(5.35, 6.9) if high else _spray_rng.randf_range(3.65, 5.05)
		drop.v = heading * speed + Vector3.UP * (lift + (0.30 if lethal else 0.0))
		drop.life = maxf(drop.life, 1.80 if high else 1.35)
		drop.stamp = minf(drop.stamp, _spray_rng.randf_range(1.05, 2.0))
		drop.size *= _spray_rng.randf_range(1.30, 1.74)
		drop.streak = 1.95 if high else 1.48


func imprint(host: Node3D, face: Dictionary, owner: Node3D, hit: Dictionary, pixel: Vector2i,
		radius: float, elapsed: float, density: float) -> void:
	var normal: Vector3 = hit.normal
	var image: Image = face.image
	if not Rect2i(Vector2i.ZERO, face.dimensions).has_point(pixel): return
	var pigment := image.get_pixelv(pixel)
	if pigment.a < 0.5: return
	var heavy := bool(hit.get("large_drop", false))
	var wound := bool(hit.get("wound_spray", false))
	if normal.y > 0.85:
		if not wound and hit.has("spray_velocity"):
			_flicks(host, face, owner, hit, pixel, pigment, heavy, _floor_rng)
		return
	if not wound and hit.has("spray_velocity"):
		_flicks(host, face, owner, hit, pixel, pigment, heavy, _run_rng)
	var runs: Array = face.get_or_add("runs", [])
	if runs.size() >= MAX_RUNS_PER_TILE: return
	var chance := 0.76 if heavy else 0.44
	if not runs.is_empty() and _run_rng.randf() > chance: return
	# Transform *world* gravity, including the inverse scale of a rotated panel.
	var gravity := owner.global_basis.inverse() * Vector3.DOWN.slide(normal)
	var uv_gravity := Vector2(gravity.dot(face.u), gravity.dot(face.v))
	if uv_gravity.is_zero_approx(): return
	var down := uv_gravity.normalized()
	for run: Dictionary in runs:
		var offset := Vector2(pixel) - Vector2(run.start)
		if absf(offset.cross(down)) < MIN_SPACING and absf(offset.dot(down)) < run.length:
			return
	# Start at the lower edge of a contiguous wet spot, never across a dry gap.
	var start := pixel
	for i in range(1, ceili(radius * 1.6) + 1):
		var p := pixel + Vector2i((down * i).round())
		if not Rect2i(Vector2i.ZERO, face.dimensions).has_point(p) or image.get_pixelv(p).a < 0.5: break
		start = p
	var long_run := heavy or _run_rng.randf() < 0.52
	var metres := _run_rng.randf_range(0.64, 1.27) if long_run else _run_rng.randf_range(0.23, 0.61)
	if wound: metres *= 0.72
	var length := clampi(roundi(metres * density * uv_gravity.length()), 2, MAX_LENGTH)
	var duration := 0.52 + metres * _run_rng.randf_range(1.15, 2.00)
	runs.append({"start": start, "down": down, "length": length, "drawn": 0,
		"begin": elapsed + _run_rng.randf_range(0.09, 0.55), "duration": duration,
		"pigment": pigment, "wide": heavy and radius >= 2.0,
		"side": Vector2i((down.orthogonal() * (-1.0 if _run_rng.randf() < 0.5 else 1.0)).round())})


## Short, broken tangential strokes and a few flecks inherit the incoming
## motion. Reuse the stamp's receiver and visibility rules at seams and trim.
func _flicks(host: Node3D, face: Dictionary, owner: Node3D, hit: Dictionary,
		pixel: Vector2i, pigment: Color, heavy: bool, random: RandomNumberGenerator) -> void:
	var velocity: Vector3 = hit.spray_velocity
	var tangent := owner.global_basis.inverse() * velocity.slide(hit.normal)
	var direction := Vector2(tangent.dot(face.u), tangent.dot(face.v))
	if direction.length_squared() < 0.3: return
	var context := {"owner": owner, "normal": hit.normal, "receiver": face.receiver,
		"anchor": hit.position + hit.normal * 0.08, "cache": {}}
	var reach := random.randi_range(5, 12) if heavy else random.randi_range(3, 9)
	var axis := direction.normalized().rotated(random.randf_range(-0.32, 0.32))
	var side := axis.orthogonal()
	var bend := random.randf_range(-1.8, 1.8)
	for i in range(1, reach + 1):
		var t := float(i) / reach
		if t > 0.45 and random.randf() < 0.38: continue
		var p := pixel + Vector2i((axis * i + side * (bend * t * t)).round())
		if not host._put_mixed_pixel(face, p, pigment, context): break
	for i in random.randi_range(2, 5):
		var away := axis.rotated(random.randf_range(-1.25, 1.25))
		var p := pixel + Vector2i((away * random.randf_range(3.0, reach + 5.0)).round())
		host._put_mixed_pixel(face, p, pigment, context)


func advance_runs(host: Node3D, faces: Array[Dictionary], elapsed: float, density: float) -> void:
	for face in faces:
		if face.has("runs") and is_instance_valid(face.ref.get_ref()):
			_advance(host, face, elapsed, density)
	# Depositing on a new floor tile may recycle a face. Wait until iteration ends.
	for hit in _landings:
		host.deposit(hit, _floor_rng.randf_range(1.7, 2.8))
	_landings.clear()


func _advance(host: Node3D, face: Dictionary, elapsed: float, density: float) -> void:
	var runs: Array = face.runs
	if runs.is_empty(): return
	var owner: Node3D = host.receivers[face.receiver].owner.get_ref()
	if not is_instance_valid(owner) or not owner.is_visible_in_tree():
		face.erase("runs")
		return
	var normal := (owner.global_basis.inverse().transposed() * Vector3(face.v).cross(face.u)).normalized()
	var image: Image = face.image
	for index in range(runs.size() - 1, -1, -1):
		var run: Dictionary = runs[index]
		var t := clampf((elapsed - run.begin) / run.duration, 0.0, 1.0)
		var target := floori(run.length * t * (1.6 - 0.6 * t))
		if target <= run.drawn: continue
		var uv := (Vector2(run.start) - Vector2(face.dimensions) * 0.5) / density
		var anchor := owner.to_global(face.origin + Vector3(face.u) * uv.x + Vector3(face.v) * uv.y)
		var context := {"owner": owner, "normal": normal, "receiver": face.receiver, "anchor": anchor + normal * 0.08}
		var stopped := false
		for step in range(run.drawn + 1, target + 1):
			var p: Vector2i = run.start + Vector2i((Vector2(run.down) * step).round())
			if not Rect2i(Vector2i.ZERO, face.dimensions).has_point(p) or not host._surface_stamp_point_visible(face, p, context):
				stopped = true
				break
			if image.get_pixelv(p).a < 0.5:
				image.set_pixelv(p, run.pigment)
				face.dirty = true
				if (run.wide and step <= 3) or (step == run.length and run.length >= 16):
					var edge: Vector2i = p + run.side
					if Rect2i(Vector2i.ZERO, face.dimensions).has_point(edge) and image.get_pixelv(edge).a < 0.5 and host._surface_stamp_point_visible(face, edge, context):
						image.set_pixelv(edge, run.pigment)
			run.drawn = step
		if stopped or target >= run.length:
			# Look only immediately below the last wet texel on the exposed side.
			# No floor below a mid-wall stop or a gap means no secondary stain.
			var offset := Vector2((Vector2(run.down) * run.drawn).round()) / density
			var foot := anchor + owner.global_basis * (Vector3(face.u) * offset.x + Vector3(face.v) * offset.y) + normal * 0.065
			var landing: Dictionary = host.trace(foot + Vector3.UP * 0.025, foot + Vector3.DOWN * 0.09)
			if not landing.is_empty() and landing.normal.y > 0.85:
				landing.runoff = true
				landing.spray_velocity = normal * 0.9 + Vector3.DOWN
				_landings.append(landing)
			runs.remove_at(index)
	if runs.is_empty():
		face.erase("runs")
