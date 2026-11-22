extends Node3D
## A square work lamp with a short, two-value pool on the same surface as its owner.
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const ROLL_TIME := 1.52
var beam := SpotLight3D.new()
var pool := MeshInstance3D.new()
var drop_start := Vector3.ZERO
var rest_at := Vector3.ZERO
var release_yaw := 0.0
var floor_y := 0.0

func matte(colour: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(colour)
	material.roughness = 1.0
	material.metallic_specular = 0.0
	return material

func _ready() -> void:
	name = "EvacuationFlashlight"
	var grip := matte("39464a")
	var rim := matte("a47f43")
	var bulb := matte("eed6a2")
	bulb.emission_enabled = true
	bulb.emission = Color("e6c798")
	bulb.emission_energy_multiplier = .38
	M.box(self,"Grip",Vector3(.11,.095,.22),Vector3(0,0,.025),grip)
	M.box(self,"Switch",Vector3(.052,.025,.052),Vector3(0,.054,.010),rim)
	M.box(self,"Bezel",Vector3(.161,.142,.068),Vector3(0,0,-.105),rim)
	M.box(self,"Lens",Vector3(.099,.080,.010),Vector3(0,0,-.144),bulb)
	add_child(beam)
	beam.position.z = -.156
	beam.light_color = Color("ead4a3")
	beam.light_energy = .76
	beam.light_specular = 0.0
	beam.light_volumetric_fog_energy = 0.0
	beam.light_indirect_energy = 0.0
	beam.spot_range = 2.7
	beam.spot_angle = 22.0
	beam.shadow_enabled = false
	var mask := Image.create(24,40,false,Image.FORMAT_RGBA8)
	for y in 40:
		for x in 24:
			var u := absf((x+.5-12.0)/11.0)
			var along := 1.0-(y+.5)/40.0
			var width := .10+.84*along-maxf(0.0,along-.86)*3.7
			if u < width and along>.04 and along<.98:
				var core := u<width*.64 and along>.18 and along<.87
				mask.set_pixel(x,y,Color(.75,.71,.56,.17 if core else .070))
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	paint.albedo_texture = ImageTexture.create_from_image(mask)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	pool.mesh = plane
	pool.material_override = paint
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.name = "PaintedFootprint"
	add_child(pool)
	pool.top_level = true

func carry(hand: Vector3, towards: Vector2, ground_height: float) -> void:
	floor_y = ground_height
	global_position = hand
	var flat := towards.normalized()
	global_basis = Basis.looking_at(Vector3(flat.x,-.42,flat.y).normalized())
	place_pool()

func release(end: Vector3) -> void:
	drop_start = position
	rest_at = end
	release_yaw = rotation.y
	create_tween().tween_method(roll,0.,ROLL_TIME,ROLL_TIME)

func roll(age: float) -> void:
	var t := clampf(age/ROLL_TIME,0.,1.)
	var travel := 1.-pow(1.-t,2.25)
	position = drop_start.lerp(rest_at,travel)
	var fall := maxf(1.-age/.34,0.)
	position.y = rest_at.y+(drop_start.y-rest_at.y)*fall+.18*absf(sin(t*PI*2.6))*(1.-t)*(1.-t)
	rotation = Vector3(lerpf(-.40,-.18,travel),lerp_angle(release_yaw,1.08,travel),-travel*PI*1.5)
	place_pool()

func place_pool() -> void:
	var aim := -global_basis.z
	var flat := Vector3(aim.x,0,aim.z).normalized()
	var range_m := clampf((global_position.y-floor_y)/maxf(-aim.y,.17)+.48,1.30,3.00)
	var centre := global_position+flat*(.19+range_m*.53)
	pool.global_position = Vector3(centre.x,floor_y+.024,centre.z)
	pool.global_basis = Basis.looking_at(flat)*Basis.from_scale(Vector3(.28+range_m*.28,1,range_m))
