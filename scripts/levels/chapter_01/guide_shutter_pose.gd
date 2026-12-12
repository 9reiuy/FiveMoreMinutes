extends RefCounted
## Two planted feet and two grips on the moving bottom rail. The torso can
## give under an impact without pulling the palms off the shutter.
var applied := false

func release(actor) -> void:
	if not applied: return
	applied = false
	actor.body_pivot.position = actor.body_pivot_base_position
	actor.body_pivot.rotation = 0.
	actor.left_leg.transform = Transform2D(0.,actor.left_leg_base_position)
	actor.right_leg.transform = Transform2D(0.,actor.right_leg_base_position)
	for hand in [actor.left_hand,actor.right_hand]:
		hand.rotation = 0.
		hand.z_index = 0

# Each trouser strip starts under the coat. Only the soles spread apart.
func _plant(leg: Sprite2D,rest: Vector2,upper: Transform2D,spread: float) -> void:
	var rect := leg.get_rect()
	var center := Vector2(rect.get_center().x,0.)
	var hip := upper * (rest+center)
	var sole := rest+center+Vector2(spread,rect.size.y)
	leg.transform = Transform2D(Vector2.RIGHT,(sole-hip)/rect.size.y,hip-center)

func sample(actor,bridge,cam: Camera3D,bay,weight: float,grips: Array[MeshInstance3D]) -> void:
	applied = true
	var give := float(bay.strain)
	var push := (1.0-give)*weight
	# Head and jacket share one atlas cell. Lean the whole cell about the waist.
	var waist: Vector2 = (actor.left_leg_base_position+actor.right_leg_base_position)*.5
	waist.x += actor.left_leg.get_rect().get_center().x
	var lean := (-.22+.16*give)*weight
	var dip: float = (.45+.55*bay.door+1.1*give)*weight
	var upper := Transform2D(lean,waist+Vector2(-1.25*push,dip)-waist.rotated(lean))
	actor.body_pivot.transform = upper.translated_local(actor.body_pivot_base_position)
	_plant(actor.left_leg,actor.left_leg_base_position,upper,-3.*weight)
	_plant(actor.right_leg,actor.right_leg_base_position,upper,3.*weight)
	pin_hand(actor,bridge,cam,actor.left_hand,grips[0],weight)
	pin_hand(actor,bridge,cam,actor.right_hand,grips[1],weight)

func pin_hand(actor,bridge,cam: Camera3D,palm: Sprite2D,grip: Node3D,weight: float) -> void:
	# Match the moving hardware on the actor's camera-facing card.
	var origin: Vector3 = bridge.get_attached_part_world_position(actor)
	var target := cam.project_position(cam.unproject_position(grip.global_position),-cam.to_local(origin).z)-origin
	var pixel: Vector2 = Vector2(target.dot(cam.global_basis.x),-target.dot(cam.global_basis.y))*bridge.PIXELS_PER_WORLD_CELL
	var end: Vector2 = actor.body_pivot.to_local(actor.to_global(pixel))
	palm.rotation = -.24*weight
	palm.position = palm.position.lerp(end-Vector2(2.5,2.).rotated(palm.rotation),weight)
	palm.z_index = 2
