extends RefCounted
## Analog input only. Steer around the garage, alternate lanes and brake
## outside the drop zone until the damaged hoist takes up its load.
static func advance(truck) -> void:
	var p: Vector2 = truck.global_position/truck.PIXELS_PER_METRE
	var road = truck.world.blockout.transfer.yard.road
	var first := 57.94 if road.outer else 64.43
	var second := 64.43 if road.outer else 57.94
	var path := [Vector2(17.92,31.65),Vector2(17.72,36.83),Vector2(20.96,42.48),
		Vector2(22.1,45.2),Vector2(25.49,50.85),Vector2(25.73,54.57),
		Vector2(26.55,first-1.62),Vector2(29.18,first),Vector2(33.0,first),
		Vector2(37.27,61.18),Vector2(41.59,second),Vector2(45.1,second),
		Vector2(47.27,second-1.43),Vector2(47.57,55.41),
		Vector2(46.95,52.88),Vector2(44.33,49.61),Vector2(41.37,46.63),
		Vector2(40.42,43.72),Vector2(40.48,38.5)]
	var i := int(truck.get_meta(&"test_mark",0))
	while i<path.size()-1 and p.distance_to(path[i])<1.84: i += 1
	truck.set_meta(&"test_mark",i)
	var err := angle_difference(truck.global_rotation,p.direction_to(path[i]).angle())
	var turn := clampf(err*2.8,-1.,1.)
	var braking: bool = p.x>43.4 and p.y<=57.35 and p.y>53. and not road.lifted
	Input.action_release("move_up")
	Input.action_release("move_down")
	if braking:
		if truck.speed>.35: Input.action_press("move_down")
		truck.set_meta(&"braked",true)
	else:
		Input.action_press("move_up",.85 if i>=path.size()-1 else (.52 if i in [0,1,4,7,8] else .39))
	Input.action_release("move_right")
	Input.action_release("move_left")
	if absf(turn)>.008:
		Input.action_press("move_left" if turn<0. else "move_right",absf(turn))