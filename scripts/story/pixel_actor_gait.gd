extends RefCounted
## The atlas player and combat rigs share the same gait phase and lean.
const FOLLOW_RATE := 26.0
const STRIDES := preload("res://scripts/story/worker_contours.gd")

# Reference travel for the original walk cadence and the transition to running.
# Both clips share a support centre at 1/4 cycle after retiming.
const WALK_DISTANCE := 60.0
const RUN_DISTANCE := 104.0
# Keep the mid-stance lock local to the hip on the nine-pixel walk legs.
const WALK_PLANT_PIXELS := 3.25
const WALK_REACH := 3.8
# Each support lasts half a cycle and carries the hip from heel to toe.
const PLANTED_WALK_DISTANCE := 4.0 * WALK_REACH
const RUN_LIFT_PIXELS := 1.25
const LEG_ABSORPTION := .82
const HAND_SWAY := .48
const WALK_SPEED_RATIO := .5
const WALK_TRAVEL_SCALE := PLANTED_WALK_DISTANCE / WALK_DISTANCE
const PLANTED_WALK_SPEED := DemoConfig.DEFAULT_PLAYER_MOVE_SPEED * WALK_SPEED_RATIO * WALK_TRAVEL_SCALE
const WORLD_WALK_SPEED := PLANTED_WALK_SPEED / DemoConfig.GAMEPLAY_PIXELS_PER_WORLD_UNIT
const WALK_RAMP := .08

# Short acceleration and braking sections keep the middle of a directed
# walk steady. A full smoothstep would rush through it at 1.5x speed.
static func walk_progress(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	var edge := minf(u, 1.0 - u)
	var travel := edge * edge / (2.0 * WALK_RAMP) if edge < WALK_RAMP else edge - WALK_RAMP * .5
	travel /= 1.0 - WALK_RAMP
	return travel if u <= .5 else 1.0 - travel

static func walk_duration(metres: float) -> float:
	return metres / (WORLD_WALK_SPEED * (1.0 - WALK_RAMP))

static func route_distance(running: bool, planted_walk := true) -> float:
	if running:
		return RUN_DISTANCE
	return PLANTED_WALK_DISTANCE if planted_walk else WALK_DISTANCE

static func stride_distance(speed_ratio: float, planted_walk := false) -> float:
	if planted_walk and speed_ratio < WALK_SPEED_RATIO:
		# Keep the usual walking cadence while braking out of a sprint.
		return maxf(PLANTED_WALK_DISTANCE, WALK_DISTANCE * speed_ratio / WALK_SPEED_RATIO)
	var mix := clampf(inverse_lerp(WALK_SPEED_RATIO, 1.0, speed_ratio), 0.0, 1.0)
	return lerpf(WALK_DISTANCE, RUN_DISTANCE, mix)

static func stride_lift(cycle: float, running: bool) -> float:
	# A low arc between supports, easing to rest before either shoe is planted.
	if not running:
		return 0.0
	return RUN_LIFT_PIXELS * (1.0 - smoothstep(0.0, .15, absf(wrapf(cycle, -.25, .25))))

static func stride_phase(cycle: float, running: bool) -> float:
	return fposmod(cycle + (-.10 if running else .044), 1.0)

static func stride_reach(cycle: float, distance: float, run_weight: float) -> Vector2:
	return Vector2(_sole_reach(cycle, distance, run_weight), _sole_reach(cycle + .5, distance, run_weight))

static func _sole_reach(cycle: float, distance: float, run_weight: float) -> float:
	var offset := wrapf(cycle - .25, -.5, .5)
	var phase := absf(offset)
	var travelled := phase * distance
	# Both feet share the step. The free shoe swings past the supporting
	# one rather than waiting under the torso until the end of the step.
	var walk := 0.0
	if run_weight < 1.0:
		if phase <= .25:
			# For a fully planted step, subtract the actual travel all the
			# way to handoff. Only excess travel needs a toe roll.
			var roll := clampf(distance * .25 - WALK_REACH, 0.0, WALK_REACH - WALK_PLANT_PIXELS)
			walk = _plant_and_roll(travelled, WALK_REACH - roll, 2.0 * roll)
		else:
			walk = WALK_REACH * sin(phase * TAU)
		if run_weight <= 0.0:
			return -signf(offset) * walk
	var plant := minf(distance * .14, 9.0)
	var sweep := _plant_and_roll(travelled, plant, 1.4)
	var swing := maxf(0.0, (travelled - plant - 1.4) / (distance * .5 - plant - 1.4))
	var run := sweep * (1.0 - smoothstep(0.0, 1.0, swing * .5) * 2.0)
	return -signf(offset) * (run if run_weight >= 1.0 else lerpf(walk, run, run_weight))

static func _plant_and_roll(travelled: float, plant: float, roll_distance: float) -> float:
	if travelled <= plant:
		return travelled
	var roll := minf((travelled - plant) / roll_distance, 1.0)
	return plant + roll_distance * roll * (1.0 - .5 * roll)

static func walking_axes(axes: Vector4, cycle: float) -> Vector4:
	# The supporting foot stays flat. Only the passing shoe clears the floor.
	var lift := maxf(0.0, -sin(cycle * TAU))
	return Vector4(1.0, axes.y * .22 * lift, axes.z * .22 * lift, 1.0 - lift * .12)

# In profile the shoes overlap as they pass. Tuck only the airborne
# ankle an extra fraction of a pixel under its knee at that instant.
static func passing_lift(cycle: float, lateral: float) -> Vector2:
	var swing := sin(cycle * TAU)
	var passing := swing * swing * lateral
	var lift := .85 * passing * passing
	return Vector2(lift, 0.0) if swing < 0.0 else Vector2(0.0, lift)

static func stride_hands(cycle: float, running: bool, hands: Vector4, lateral := -1.0) -> Vector4:
	var sway := hands * HAND_SWAY
	if not running:
		# Left foot reaches forward at cycle zero. Counter it with the right
		# arm, retaining the individual hand heights from the character clip.
		var counter := cos(cycle * TAU) * .88 * lateral
		sway.x = -counter
		sway.z = counter
	return sway

# World-space actors (passengers and pedestrians) draw through a native
# skeleton or individual Sprite3Ds. Both need the same contact as the cards.
static func route_soles(cycle: float, running: bool, lateral: float, mirror := 1.0, planted_walk := true) -> Vector4:
	sample_stride(stride_phase(cycle, running), running)
	var distance := route_distance(running, planted_walk)
	var la := RIG.foot_axes(&"foot_l")
	var ra := RIG.foot_axes(&"foot_r")
	if not running:
		la = walking_axes(la, cycle)
		ra = walking_axes(ra, cycle + .5)
	var left := (la.w - 1.0) * 9.0
	var right := (ra.w - 1.0) * 9.0
	var settle := maxf(left, right) * LEG_ABSORPTION
	var reach := stride_reach(cycle, distance, float(running)) * lateral
	if not running:
		var tuck := passing_lift(cycle, lateral)
		left -= tuck.x
		right -= tuck.y
		# The thighs on the common skeleton are at -3 and +2 source pixels.
		var inset := 2.5 * lateral * lateral * mirror
		reach += Vector2(inset, -inset)
	return Vector4(reach.x, left - settle, reach.y, right - settle)

static func horizontal_travel(actor: Node3D, movement: Vector3) -> float:
	var camera := actor.get_viewport().get_camera_3d()
	return movement.normalized().dot(camera.global_basis.x if camera else Vector3.RIGHT)

static func frame(phase: float, running: bool, count: int) -> int:
	return posmod(roundi(phase * count), count) + (count if running else 0)

const RIG := preload("res://scripts/story/humanoid_spine.gd")
static func sample_stride(phase: float, running: bool) -> void:
	var clip: StringName = &"run" if running else &"walk"
	RIG.sample(clip, fposmod(phase, 1.0) * RIG.duration(clip))

static func knee_bend(thigh: StringName, shin: StringName, foot: StringName) -> Vector2:
	var hip := RIG.socket(thigh).origin
	var ankle := RIG.socket(foot).origin
	return RIG.socket(shin).origin - hip.lerp(ankle, .5)

static func project_knee(offset: Vector2, direction: Vector2, mirror: float) -> Vector2:
	return Vector2(-direction.x * mirror * offset.x, offset.y - .4 * direction.y * offset.x)

static func lean(phase: float, running: bool) -> float:
	sample_stride(phase, running)
	return RIG.joint(&"root").z

static func flight(phase: float) -> float:
	sample_stride(phase, true)
	return -RIG.joint(&"root").y

static func step_axes(phase: float, running: bool) -> Vector4:
	sample_stride(phase, running)
	return RIG.foot_axes(&"foot_l")

static func screen_axes(axes: Vector4, travel: Vector2) -> Vector4:
	# Side views keep the baked swing. A step into depth foreshortens the boot.
	var swing := -travel.x * axes.z
	return Vector4(sqrt(maxf(0.0, 1.0 - swing * swing)), -travel.x * axes.y, swing,
		clampf(axes.w - 0.46 * travel.y * axes.z, 0.34, 1.0))

static func foot_transform(rect: Rect2, hip: Vector2, axes: Vector4, mirror := 1.0) -> Transform2D:
	var across := Vector2(axes.x, axes.y * mirror)
	var down := Vector2(axes.z * mirror, axes.w)
	# Rotating around the top centre keeps the trouser strip under the coat.
	return Transform2D(across, down, hip + (Vector2.RIGHT - across) * rect.get_center().x)
