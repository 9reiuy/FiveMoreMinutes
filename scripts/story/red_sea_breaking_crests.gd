extends RefCounted
## Wind spills a small part of each crest; its unbroken flanks remain open water.
## Length, fetch and group travel are in metres, in the same space as the tide.
static func build() -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var foam := ShaderMaterial.new()
	foam.resource_local_to_scene = true
	foam.shader = preload("res://shaders/preview/red_sea_wind_break.gdshader")
	surface.set_material(foam)
	var rng := RandomNumberGenerator.new()
	rng.seed = 240408
	for k in 74:
		var depth := rng.randf_range(14,106)
		var x := rng.randf_range(-0.80 * depth, minf(13.2, 0.72 * depth))
		var start := Vector2(x, -depth)
		var wind := Vector2.from_angle(rng.randf_range(-0.22,0.74))
		var crosswind := wind.orthogonal()
		var half_span := rng.randf_range(1.6,5.8)
		var seed_phase := rng.randf()
		var bend := rng.randf_range(-0.62,0.8)
		var width := rng.randf_range(0.62,1.32)
		var angle := wind.angle()
		var slide := rng.randf_range(-0.48,0.48)
		for segment in 16:
			for strip in 4:
				for index: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
					var along := float(segment + index.x) / 16.0
					var across := float(strip + index.y) / 4.0
					var arc := 1.0 - pow(2.0*along-1.0,2)
					var shoe := start + crosswind * ((along*2.0-1.0)*half_span)
					shoe += wind*(arc*bend + sin(along*TAU + angle)*0.17 + slide*along + (across-0.5)*width)
					surface.set_uv(Vector2(along,across))
					surface.set_uv2(Vector2(seed_phase,angle))
					surface.set_normal(Vector3.UP)
					surface.add_vertex(Vector3(shoe.x,0,shoe.y))
	surface.index()
	var instance := MeshInstance3D.new()
	instance.name = "WindBreakingCrests"
	instance.mesh = surface.commit()
	instance.material_override = foam
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = 1 << 4
	instance.extra_cull_margin = 8.0
	instance.set_meta("tide_decoration",true)
	return instance
