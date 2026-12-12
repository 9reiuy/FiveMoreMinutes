extends RefCounted
## Damped, fixed-root ribbon used by the gameplay sprites and the Spine meshes.
## Inputs are game pixels per second and radians; the mesh is in source pixels.
const MAX_ANGLE := PI * .375
const ROLL_SETTLE_SECONDS := .13
const SECTION_LENGTHS := Vector3(3, 4, 4)
const SECTION_STIFFNESS := Vector3(140.0, 105.0, 75.0)
const SECTION_DAMPING := Vector3(19.0, 15.0, 12.0)
const REST_LENGTH := 11.0
const RENDER_STEPS := 22

var bend := 0.0
var bend_velocity := 0.0
var segment_angles := Vector3.ZERO
var segment_velocities := Vector3.ZERO
var previous_velocity := Vector2.ZERO
var previous_aim := 0.0
var initialized := false
var roll_follow_through := 0.0
var centerline := PackedVector2Array()
var render_centerline := PackedVector2Array()

func advance(delta: float, motion: Vector2, aim: float, spring_side: float,
		neutral: bool, segmented: bool, settle_exactly: bool) -> void:
	if not initialized:
		previous_velocity = motion
		previous_aim = aim
		initialized = true
	var dt := clampf(delta,0.0,0.05)
	if dt <= 0.0: return
	var turn := wrapf(aim-previous_aim,-PI,PI)
	var velocity_change := motion-previous_velocity
	# The strand points down (+Y): positive rotation moves its tip left.
	var target := spring_side*(motion.x*0.0025+motion.y*0.0015)
	var impulse := 0.0
	if neutral:
		target = 0.0
	else:
		# Velocity changes give an impulse, not a one-frame spring target.
		# This makes stopping/turning readable without depending on frame duration.
		impulse = spring_side*(velocity_change.x*0.009+velocity_change.y*0.005+turn*2.0)
	if roll_follow_through != 0.0:
		roll_follow_through *= exp(-dt / ROLL_SETTLE_SECONDS)
		if absf(roll_follow_through) < 0.0001:
			roll_follow_through = 0.0
		target += roll_follow_through
	integrate(dt, clampf(target, -MAX_ANGLE, MAX_ANGLE), impulse, segmented, settle_exactly)
	previous_velocity = motion
	previous_aim = aim

func integrate(dt: float, target: float, impulse: float, segmented: bool, settle: bool) -> void:
	if dt <= 0.0:
		return
	bend_velocity += impulse
	# Small substeps keep the damped spring stable at low frame rates.
	var count := maxi(1,int(ceilf(dt/(1.0/120.0))))
	var subdt := dt/float(count)
	for i in count:
		bend_velocity += ((target-bend)*90.0-bend_velocity*10.0)*subdt
		bend = clampf(bend+bend_velocity*subdt,-MAX_ANGLE,MAX_ANGLE)
		if absf(bend) >= MAX_ANGLE and bend*bend_velocity > 0.0:
			bend_velocity = 0.0 # Do not accumulate outward momentum at the limit.
		if segmented: _advance_sections(subdt)
	if settle and target == 0.0 and absf(bend) < 0.0001 and absf(bend_velocity) < 0.001 \
			and segment_angles.length_squared() < 0.00000001 and segment_velocities.length_squared() < 0.000001:
		bend = 0.0
		bend_velocity = 0.0
		segment_angles = Vector3.ZERO
		segment_velocities = Vector3.ZERO

func _advance_sections(dt: float) -> void:
	# Absolute section angles share the old bounded drive, but follow it with
	# different response times. The tip lags rather than rotating a rigid card.
	var targets := Vector3(bend*0.24,bend*0.65,bend)
	for i in 3:
		var acceleration := (targets[i] - segment_angles[i]) * SECTION_STIFFNESS[i] - segment_velocities[i] * SECTION_DAMPING[i]
		segment_velocities[i] += acceleration * dt
		segment_angles[i] = clampf(segment_angles[i]+segment_velocities[i]*dt,-MAX_ANGLE,MAX_ANGLE)
		if i > 0:
			segment_angles[i] = clampf(segment_angles[i],segment_angles[i-1]-0.7,segment_angles[i-1]+0.7)
		if absf(segment_angles[i]) >= MAX_ANGLE and segment_angles[i] * segment_velocities[i] > 0.0:
			segment_velocities[i] = 0.0

func ribbon(angles: Vector3, size: Vector2, root_point := Vector2.ZERO) -> PackedVector2Array:
	centerline = PackedVector2Array([root_point])
	var sections := SECTION_LENGTHS * (size.y / REST_LENGTH)
	var raw_tip := Vector2.ZERO
	for i in 3:
		raw_tip += Vector2.DOWN.rotated(angles[i]) * sections[i]
	# Keep the overall tip swing while introducing curvature. Without this
	# correction, root stiffness would quietly reduce the visible swing range.
	var correction := angles.z-Vector2.DOWN.angle_to(raw_tip)
	for i in 3:
		var direction := Vector2.DOWN.rotated(angles[i]+correction)
		centerline.append(centerline[i]+direction*sections[i])
	_smooth_centerline(size.y)
	var vertices := PackedVector2Array()
	for i in render_centerline.size():
		var normal := Vector2.RIGHT
		if i > 0:
			var next := mini(i + 1, RENDER_STEPS)
			var tangent := (render_centerline[next] - render_centerline[i-1]).normalized()
			normal = Vector2(tangent.y, -tangent.x)
		vertices.append(render_centerline[i]-normal*(size.x*0.5))
		vertices.append(render_centerline[i]+normal*(size.x*0.5))
	return vertices

func _smooth_centerline(height: float) -> void:
	# A single cubic has no internal section seams at all. All three springs
	# feed its controls, with a downward root tangent and the driven tip tangent.
	var p0 := centerline[0]
	var p1 := p0 + Vector2.DOWN * (4.0 * height / REST_LENGTH)
	var p2 := centerline[2]
	var p3 := centerline[3]
	var dense := PackedVector2Array([centerline[0]])
	var distances := PackedFloat32Array([0.0])
	for sample in range(1,49):
		var t := float(sample)/48.0
		var u := 1.0-t
		var point := p0*u*u*u+p1*3*u*u*t+p2*3*u*t*t+p3*t*t*t
		distances.append(distances[-1]+dense[-1].distance_to(point))
		dense.append(point)
	# Even arc-length sampling prevents UV compression from clustering at the
	# section boundaries. Keep the rendered arc as long as its source strip.
	render_centerline = PackedVector2Array()
	var cursor := 0
	for row in RENDER_STEPS+1:
		var wanted := distances[-1]*float(row)/RENDER_STEPS
		while cursor+1 < distances.size()-1 and distances[cursor+1] < wanted:
			cursor += 1
		var weight := (wanted-distances[cursor])/maxf(distances[cursor+1]-distances[cursor],0.000001)
		render_centerline.append(dense[cursor].lerp(dense[cursor+1],weight))
	var length := 0.0
	for i in RENDER_STEPS:
		length += render_centerline[i].distance_to(render_centerline[i+1])
	for i in range(1,render_centerline.size()):
		render_centerline[i] = centerline[0]+(render_centerline[i]-centerline[0])*(height/maxf(length,0.000001))
