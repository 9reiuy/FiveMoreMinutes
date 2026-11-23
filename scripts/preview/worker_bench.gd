extends Node3D
## The depth of the seat and the feet are visible in the normal three-quarter game camera.
const HEIGHT := .148
const PERFORMER:=preload("res://scripts/story/pixel_actor_performance.gd")
const SEAT_CONTACT := Vector3(0.0,HEIGHT,0.076)
const SOLE_LINE := 45.0
var width := 1.42
var seat_shadow := MeshInstance3D.new()

func _material(hex: String) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color=Color(hex)
	result.metallic_specular=0.0
	result.roughness=1.0
	return result

func _piece(pos: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size=size
	var item:=MeshInstance3D.new()
	item.mesh=mesh
	item.material_override=material
	add_child(item)
	item.position=pos

func _ready() -> void:
	var board:=_material("7b8780")
	var edge:=_material("65716d")
	var steel:=_material("475355")
	var rail:=_material("37464a")
	_piece(Vector3(0,HEIGHT-.025,-.026),Vector3(width,.05,.264),board)
	_piece(Vector3(0,HEIGHT-.033,.108),Vector3(width,.034,.014),edge)
	_piece(Vector3(0,.424,-.155),Vector3(width,.168,.045),edge)
	for side in [-1.,1.]:
		var x:float=side*(width*.5-.115)
		var leg_height:=HEIGHT-.043
		_piece(Vector3(x,leg_height*.5,-.026),Vector3(.065,leg_height,.202),steel)
		_piece(Vector3(x,.267,-.16),Vector3(.050,.35,.044),rail)
	var patch:=CylinderMesh.new()
	patch.radial_segments=14
	patch.rings=0
	patch.height=.001
	patch.top_radius=1.0
	patch.bottom_radius=1.0
	seat_shadow.mesh=patch
	seat_shadow.material_override=_material("505d58")
	seat_shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seat_shadow)
	seat_shadow.position=Vector3(0,HEIGHT+.001,.047)
	set_pressure(0.0)

func set_pressure(weight:float)->void:
	var seated:=smoothstep(.46,.90,weight)
	seat_shadow.visible=seated>0.01
	seat_shadow.scale=Vector3(lerpf(.13,.28,seated),1,lerpf(.018,.050,seated))

func fit(feet: Vector3, pixels: float, mirror: bool, away: bool, camera: Camera3D) -> void:
	var sign_x:float=-1.0 if mirror else 1.0
	rotation.y=deg_to_rad(29.0 if mirror else -29.0)
	if away: rotation.y=PI-deg_to_rad(14.0 if mirror else -14.0)
	var axes:=camera.global_basis.orthonormalized()
	var contact:Vector2=PERFORMER.SEATING.CONTACT
	var point:=feet+Vector3.UP*PERFORMER.FLOOR_CLEARANCE+axes.x*((contact.x-PERFORMER.CELL_CENTRE.x)*pixels*sign_x)
	point+=axes.y*((SOLE_LINE-contact.y)*pixels)
	var screen:=camera.unproject_position(point)
	var hit=Plane(Vector3.UP,HEIGHT).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))
	if hit is Vector3:
		var offset:=global_basis * SEAT_CONTACT
		global_position=Vector3(hit.x-offset.x,0,hit.z-offset.z)

func support_point() -> Vector3:
	return to_global(SEAT_CONTACT)
