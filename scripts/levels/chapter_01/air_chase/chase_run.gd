extends RefCounted

enum Outcome { RUNNING, CAUGHT, ESCAPED }

const SECTOR_LENGTH := 72.0
const SECTOR_COUNT := 14
const LOOP_LENGTH := SECTOR_LENGTH*SECTOR_COUNT
const PRESSURE_DISTANCE := 594.0
const LANE_EDGE := 7.45
const CRUISE := 17.0
const TOP_SPEED := 25.0
const BOOST_SPEED := 33.5
const PATROL_FORMATION := [0.0,3.8,-3.6]
const TRAFFIC := [
	# Distance, lateral lane, speed, model. A lane keeps its spacing over repeated circuits.
	Vector4(29,0,10,0), Vector4(46,-4.1,9.7,2), Vector4(90,7.4,-10,1),
	Vector4(91,4.05,10.5,3), Vector4(122,-.4,10,4), Vector4(168,-7.45,-10,4),
	Vector4(160,-4.0,9.7,2), Vector4(184,4.0,10.5,5), Vector4(224,.5,10,1),
	Vector4(246,-7.5,-10,0), Vector4(263,4.05,10.5,3), Vector4(295,-.3,10,6),
	Vector4(331,-3.95,9.7,4), Vector4(372,7.4,-10,1), Vector4(377,3.95,10.5,0),
	Vector4(406,-4.1,9.7,6), Vector4(448,0,10,5), Vector4(469,-7.45,-10,4),
	Vector4(484,4.1,10.5,3), Vector4(519,-3.95,9.7,2), Vector4(558,.1,10,0),
	Vector4(580,7.4,-10,5), Vector4(631,-7.45,-10,2), Vector4(686,7.45,-10,3),
	Vector4(719,-4.0,9.7,2), Vector4(766,3.9,10.5,4),
	Vector4(801,-.4,10,6), Vector4(827,-7.4,-10,1),
	Vector4(862,-4.1,9.7,5), Vector4(906,4.0,10.5,3),
	Vector4(942,7.45,-10,4), Vector4(963,.7,10,2),
]

var elapsed := 0.0
var distance := 0.0
var lane := 0.0
var side_speed := 0.0
var speed := CRUISE
var charge := 1.0
var boosting := false
var boost_depleted := false
var impact_time := 0.0
var impacts := 0
var intercept := 0.0
var outcome := Outcome.RUNNING
var pursuit_distance := PackedFloat64Array()
var pursuit_lane := PackedFloat32Array()
var previous_elapsed := 0.0
var previous_distance := 0.0
var previous_lane := 0.0
var previous_side_speed := 0.0
var previous_pursuit_distance := PackedFloat64Array()
var previous_pursuit_lane := PackedFloat32Array()

func _init() -> void:
	reset()

func reset() -> void:
	elapsed = 0.0
	distance = 0.0
	lane = 0.0
	side_speed = 0.0
	speed = CRUISE
	charge = 1.0
	boosting = false
	boost_depleted = false
	impact_time = 0.0
	impacts = 0
	intercept = 0.0
	outcome = Outcome.RUNNING
	pursuit_distance = PackedFloat64Array([-11.7,-18.8,-24.6])
	pursuit_lane = PackedFloat32Array([-3.9,4.4,.75])
	previous_pursuit_distance.resize(pursuit_distance.size())
	previous_pursuit_lane.resize(pursuit_lane.size())
	_remember_positions()

func _remember_positions() -> void:
	previous_elapsed = elapsed
	previous_distance = distance
	previous_lane = lane
	previous_side_speed = side_speed
	for i in pursuit_distance.size():
		previous_pursuit_distance[i] = pursuit_distance[i]
		previous_pursuit_lane[i] = pursuit_lane[i]

func nearest_pursuer() -> float:
	return distance-pursuit_distance[0]

func escape() -> void:
	if outcome == Outcome.RUNNING:
		outcome = Outcome.ESCAPED
		boosting = false

func advance(delta: float, throttle: float, brake: float, steer: float, wants_boost: bool) -> void:
	_remember_positions()
	elapsed += delta
	if outcome == Outcome.ESCAPED:
		distance += speed * delta
		side_speed = move_toward(side_speed, 0.0, 34.0 * delta)
		return
	if outcome != Outcome.RUNNING:
		return
	var wanted_side := steer*lerpf(7.8,13.6,inverse_lerp(7.0,BOOST_SPEED,speed))
	side_speed = move_toward(side_speed,wanted_side,34.0*delta)
	lane = clampf(lane+side_speed*delta,-LANE_EDGE,LANE_EDGE)
	if absf(lane)>=LANE_EDGE and side_speed*lane>0.0:
		side_speed = 0.0
	if not wants_boost:
		boost_depleted = false
	boosting = wants_boost and not boost_depleted and brake<.1 and charge>.0
	charge = clampf(charge + (-.60 if boosting else .23)*delta,0.0,1.0)
	if boosting and is_zero_approx(charge):
		boost_depleted = true
	var target_speed := BOOST_SPEED if boosting else lerpf(CRUISE,TOP_SPEED,throttle)
	target_speed = lerpf(target_speed,7.0,brake)
	var acceleration := 22.0 if brake>.0 else (18.0 if boosting else 9.4)
	impact_time = maxf(impact_time-delta,0.0)
	speed = move_toward(speed,target_speed,acceleration*delta*(.52 if impact_time>.45 else 1.0))
	distance += speed*delta
	if is_zero_approx(impact_time):
		_check_traffic(previous_lane,previous_distance,previous_elapsed)
	_update_pursuit(delta)

func _check_traffic(old_lane: float, old_distance: float, old_time: float) -> void:
	for car: Vector4 in TRAFFIC:
		var along := traffic_distance(car,elapsed,distance)
		if absf(distance-along)>8.2:
			continue
		var reach := Vector2(2.23,5.35 if int(car.w)==6 else 3.86)
		var previous_gap := old_distance-along+car.z*(elapsed-old_time)
		var before := Vector2(old_lane-traffic_lane(car,old_time),previous_gap)/reach
		var after := Vector2(lane-traffic_lane(car,elapsed),distance-along)/reach
		var step := after-before
		var nearest := clampf(-before.dot(step)/maxf(step.length_squared(),.000001),0.0,1.0)
		if (before+step*nearest).length_squared()<1.0:
			impacts += 1
			speed = maxf(7.0,speed*.49)
			impact_time = .94
			side_speed = clampf((lane-traffic_lane(car,elapsed))*5.0,-7.0,7.0)
			return

func _update_pursuit(delta: float) -> void:
	for i in pursuit_distance.size():
		var gap := distance-pursuit_distance[i]
		var catchup := (maxf(0.0,gap-21.0)*.22)
		var closing := minf(31.0,21.3+minf(distance,PRESSURE_DISTANCE)*.0047+catchup-float(i)*.6)
		pursuit_distance[i] = minf(distance-3.4-float(i)*4.9,pursuit_distance[i]+closing*delta)
		var wanted := clampf(lane+float(PATROL_FORMATION[i]),-LANE_EDGE,LANE_EDGE)
		pursuit_lane[i] = move_toward(pursuit_lane[i],wanted,(7.9 if i==0 else 5.8)*delta)
	if nearest_pursuer()<6.0 and absf(lane-pursuit_lane[0])<2.5:
		intercept += delta
		if intercept>=.80:
			boosting = false
			outcome = Outcome.CAUGHT
	else:
		intercept = maxf(0.0,intercept-delta*2.3)

static func nearest_copy(at: float, around: float) -> float:
	return around+wrapf(at-around,-LOOP_LENGTH*.5,LOOP_LENGTH*.5)

static func traffic_distance(car: Vector4, time: float, around: float) -> float:
	return nearest_copy(car.x+car.z*time,around)

static func traffic_lane(car: Vector4, time: float) -> float:
	var weave := .47 if car.z>0.0 else .22
	return car.y+weave*sin(time*.65+car.x*.34)

static func axis(distance_m: float) -> float:
	var phase := fposmod(distance_m,LOOP_LENGTH)*TAU/LOOP_LENGTH
	# Long bends leave room to see several districts down the canyon.
	return 19.4*(sin(phase*2.0-.61)-sin(-.61))+11.2*(sin(phase+.53)-sin(.53)) \
		+2.1*(sin(phase*4.0+.24)-sin(.24))

static func market_axis(distance_m: float) -> float:
	var phase := fposmod(distance_m,LOOP_LENGTH)*TAU/LOOP_LENGTH
	return axis(distance_m)+1.42*sin(phase*5.0)+.74*sin(phase*13.0)

static func altitude(distance_m: float) -> float:
	var phase := fposmod(distance_m,LOOP_LENGTH)*TAU/LOOP_LENGTH
	return 1.45*sin(phase*3.0)-1.24*sin(phase*2.0)

static func point(distance_m: float, offset := 0.0, height := 0.0, origin_at := 0.0) -> Vector3:
	return Vector3(axis(distance_m)+offset,altitude(distance_m)+height,origin_at-distance_m)

static func heading(distance_m: float) -> Vector3:
	return (point(distance_m+.65,0.0,0.0,distance_m) \
		-point(distance_m-.65,0.0,0.0,distance_m)).normalized()
