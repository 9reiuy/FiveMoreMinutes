extends Node3D
## Shallow, short-lived dust skims the deck outwards from its metal contact points.
var emitters: Array[CPUParticles3D] = []

func prepare() -> void:
	var density := Gradient.new()
	density.offsets = PackedFloat32Array([0.0,.40,.74,1.0])
	density.colors = PackedColorArray([Color(1,1,1,.86),Color(1,1,1,.60),Color(1,1,1,.18),Color(1,1,1,0)])
	var falloff := GradientTexture2D.new()
	falloff.width = 24
	falloff.height = 24
	falloff.fill = GradientTexture2D.FILL_RADIAL
	falloff.fill_from = Vector2(.5,.5)
	falloff.fill_to = Vector2(1.,.5)
	falloff.gradient = density
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = falloff
	var plume := QuadMesh.new()
	plume.size = Vector2(.86,.37)
	plume.material = mat
	var tint := Gradient.new()
	tint.offsets = PackedFloat32Array([0.,.15,.54,1.])
	tint.colors = PackedColorArray([Color(.56,.56,.52,.20),Color(.62,.62,.58,.45),Color(.51,.52,.51,.23),Color(.41,.44,.43,0.)])
	for i in 6:
		var dust := CPUParticles3D.new()
		dust.emitting = false
		dust.amount = 5
		dust.lifetime = .46
		dust.one_shot = true
		dust.explosiveness = .96
		dust.mesh = plume
		dust.color_ramp = tint
		dust.spread = 22.
		dust.initial_velocity_min = .36
		dust.initial_velocity_max = 1.65
		dust.gravity = Vector3(0,-.22,0)
		dust.scale_amount_min = .54
		dust.scale_amount_max = 1.27
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dust)
		emitters.append(dust)

func emit_at(feet: Array, centre: Vector3) -> void:
	for i in mini(feet.size(),emitters.size()):
		var dust := emitters[i]
		var ankle: Vector3 = feet[i].ankle.global_position
		dust.direction = (ankle-centre).slide(Vector3.UP).normalized() + Vector3.UP*.13
		dust.global_position = Vector3(ankle.x,centre.y+.10,ankle.z)
		dust.emitting = true

