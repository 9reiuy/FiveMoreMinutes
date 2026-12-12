extends RefCounted
## One R8 mask in the moving part's own pixel grid. Never edit atlas art,
## capture an image from a live viewport or add an overlay above an occluder.
const COVERAGE := preload("res://scripts/dream/character_coverage_material.gd")
var material: ShaderMaterial
var replica: Sprite2D
var mask: Image
var texture: ImageTexture
var item := false
var opaque_in_frame: Rect2
var dirty := false
var cells := 0
var _mapping := Transform2D.IDENTITY
var _visible := false

func _init(mat: ShaderMaterial, copy: Sprite2D, colour: Color, bounds := Rect2()) -> void:
	material = mat
	replica = copy
	item = bounds.has_area()
	opaque_in_frame = bounds
	var size := Vector2i(bounds.size if item else copy.get_rect().size)
	mask = Image.create(maxi(1, size.x), maxi(1, size.y), false, Image.FORMAT_R8)
	mask.fill(Color.BLACK)
	COVERAGE.set_parameter(material, &"stain_pigment", colour)

func _ink(p: Vector2i) -> void:
	var size := mask.get_size()
	if p.x < 0 or p.y < 0 or p.x >= size.x or p.y >= size.y: return
	if not item:
		var uv := (Vector2(p) + Vector2.ONE * 0.5) / Vector2(size)
		# Keep the eyes readable even after many overlapping sprays.
		if absf(uv.x - 0.5) < 0.19 and uv.y > 0.39 and uv.y < 0.62: return
		if cells >= 104: return
	if mask.get_pixelv(p).r > 0.5: return
	mask.set_pixelv(p, Color.WHITE)
	cells += 1
	dirty = true

func spatter(point: Vector2, random: RandomNumberGenerator) -> void:
	var size := Vector2(mask.get_size())
	var centre := Vector2i((point * (size - Vector2.ONE)).round())
	if item:
		# A broken lengthwise smear with a few isolated beads at the edge.
		var run := random.randi_range(3, 7)
		for x in range(-run, run + 1):
			var half_width := roundi(clampf(size.y * 0.19, 1.0, 1.9) * (1.0 - absf(x) / (run + 1)))
			var shift := random.randi_range(-1, 1)
			for y in range(-half_width, half_width + 1):
				if random.randf() > 0.27: _ink(centre + Vector2i(x, y + shift))
		for i in 7:
			_ink(centre + Vector2i(random.randi_range(-12, 12), random.randi_range(-3, 3)))
	else:
		# One broad fleck, then sparse diagonal satellite drops and a short run.
		var drift := -1 if point.x < 0.5 else 1
		for i in 12:
			var offset := Vector2i(random.randi_range(-2, 2), random.randi_range(-1, 1))
			_ink(centre + offset)
		for i in random.randi_range(2, 5): _ink(centre + Vector2i(0, i))
		for i in 11:
			var p := centre + Vector2i(random.randi_range(-4, 5), random.randi_range(-6, 6))
			_ink(p)
			if i % 3 == 0: _ink(p + Vector2i(drift, -1))
		# Catch a few beads on the narrow jacket below the combined head frame.
		var lapel := Vector2i((size * Vector2(0.5 + drift * 0.06, 0.77)).round())
		for i in 7: _ink(lapel + Vector2i(random.randi_range(-2, 2), random.randi_range(-2, 2)))

func lift_outer_third() -> void:
	# Remove the distal wet pixels first, even on short or partly marked art.
	var remaining := ceili(float(cells) / 3.0)
	for x in range(mask.get_width() - 1, -1, -1):
		for y in mask.get_height():
			if mask.get_pixel(x, y).r < 0.5: continue
			mask.set_pixel(x, y, Color.BLACK)
			cells -= 1
			dirty = true
			remaining -= 1
			if remaining <= 0: return

func sync() -> void:
	var show := cells > 0 and is_instance_valid(replica) and replica.is_visible_in_tree() and replica.texture != null
	if show:
		if dirty:
			if texture == null:
				texture = ImageTexture.create_from_image(mask)
				COVERAGE.set_parameter(material, &"stain_mask", texture)
			else:
				texture.update(mask)
			dirty = false
		var rect := replica.get_rect()
		if item:
			if replica.flip_v: rect.position.y += rect.size.y - opaque_in_frame.end.y
			else: rect.position.y += opaque_in_frame.position.y
			rect.position.x += rect.size.x - opaque_in_frame.end.x if replica.flip_h else opaque_in_frame.position.x
			rect.size = opaque_in_frame.size
		var axes := Transform2D(Vector2(rect.size.x, 0), Vector2(0, rect.size.y), rect.position)
		if replica.flip_v: axes.origin += axes.y; axes.y = -axes.y
		if replica.flip_h: axes.origin += axes.x; axes.x = -axes.x
		var pose := replica.global_transform * axes
		if not pose.is_equal_approx(_mapping) and absf(pose.determinant()) > 0.00001:
			_mapping = pose
			var inv := pose.affine_inverse()
			COVERAGE.set_parameter(material, &"stain_axes", Vector4(inv.x.x, inv.x.y, inv.y.x, inv.y.y))
			COVERAGE.set_parameter(material, &"stain_offset", inv.origin)
	if show != _visible:
		_visible = show
		COVERAGE.set_parameter(material, &"stain_active", show)

func clear() -> void:
	COVERAGE.set_parameter(material, &"stain_active", false)
	COVERAGE.set_parameter(material, &"stain_mask", null)
	_visible = false
	cells = 0
