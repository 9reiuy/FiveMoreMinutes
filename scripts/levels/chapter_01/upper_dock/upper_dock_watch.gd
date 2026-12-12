extends "res://scripts/levels/chapter_01/upper_dock/upper_dock_crowd.gd"
# Guard index: staging depth, position along the opening, arrival at the lip,
# time to come through the last stretch after the reverse cut.
const WINDOW = {
	11:[21.04,-10.57,27.25,0.], 10:[20.74,-9.23,31.20,.94],
	9:[21.12,-7.54,31.53,1.27], 18:[20.88,-5.72,31.25,1.02],
	17:[21.01,-4.34,31.52,1.19], 16:[20.64,-2.82,31.89,1.27],
	8:[19.46,-10.22,31.04,1.21], 7:[19.13,-8.46,31.32,1.23],
	6:[19.53,-6.81,32.39,1.2], 15:[19.24,-5.14,32.48,1.2],
	14:[19.57,-3.53,32.80,1.2], 13:[16.81,-2.85,32.64,.83],
	26:[16.59,-10.12,32.16,.78], 25:[16.68,-8.32,32.58,.83],
	24:[16.61,-6.44,32.97,1.2], 12:[16.96,-4.36,32.77,1.6]
}
var start_marks = []

func build() -> void:
	for lane in [
		[[-8.4,-2.0],[-6.6,-4.5],[-6.0,-7.2],[-5.7,-10.15],[-4.6,-12.62],[-2.9,-14.8],[.25,-15.7],[3.35,-16.6],[6.35,-15.9],[9.1,-15.4],[11.6,-14.2],[13.6,-12.85]],
		[[-3.7,-1.22],[-1.58,-1.47],[1.45,-1.41],[4.18,-1.76],[7.09,-1.77],[10.11,-2.24],[12.95,-3.27]],
		[[-10.45,-8.55],[-9.66,-12.7],[-8.18,-15.74],[-5.1,-17.9],[-1.56,-18.93],[4.96,-19.27],[9.72,-18.66],[14.43,-16.7]],
	]:
		for v in lane:
			_add_person(Vector3(v[0],.024,v[1]))
	for x in [-12.,-7.,-2.,3.1,8.7,13.75]:_add_person(Vector3(x,5.02,-21.93))
	for z in [-15.75,-9.3,-5.02]:_add_person(Vector3(-14.21,5.02,z))
	for member in people:
		member.spine_skin=&"employee"
	_build_targeting_lasers()
	_laser_indices.assign([1,3,5,7,9,11,15,17,28,31])
	_laser_mat.albedo_color=Color(1,.055,.017,.47)
	_laser_mat.emission_energy_multiplier=1.97
	_laser_beams[0].mesh.size=Vector3(.029,.029,1.)
	for p in formation:start_marks.append(p)
	reset()

func reset() -> void:
	if not start_marks.is_empty():formation=PackedVector3Array(start_marks)
	super.reset()

func hold(delta:float,camera:Camera3D,t:float,mark:Vector3,cab:Vector3):
	# The floor squads close in, then stop at the guard rail. No opening for a car.
	for i in people.size():
		var p:Vector3=start_marks[i]
		var approach = smoothstep(12.3+i%4*.19,15.45,t)
		var turn = smoothstep(20.9+.13*(i%5),23.78+.1*(i%3),t)
		var walk = 0.
		if i>=12 and i<=18:
			p.z+=minf(1.,-.88-p.z)*(1.-approach)
			walk=turn*(1.16 if i<=15 else 1.77)
		elif i<12:
			var delta_xz = (Vector3(3,0,-8.25)-p).normalized()
			p-=delta_xz*1.34*(1.-approach)
			walk=turn*(2.37 if i<8 else 1.84)
		if i<19:
			p+=Vector3(walk,0,(-.62 if i>=12 else .54)*walk)
		formation[i]=p
	if t>=24.38:
		_window(delta,camera,t,cab)
		return
	var tracking = mark.lerp(Vector3(21.55,.14,-8.25),smoothstep(23.32,24.55,t))
	present(delta,camera,tracking,t-14.58,-5.,tracking)
	_present_lasers(t-14.58,t-21.00,tracking)
	for i in 19:
		var a = people[i]
		var u = clampf((t-20.9-.13*(i%5))/2.7,0.,1.)
		if a.spine_view and u>0. and u<1.:
			a.spine_view.rig.side_step=_sidestep(fposmod(3.*u,1.),13.,(-1. if a.face_right else 1.))

func _window(delta:float,camera:Camera3D,t:float,cab:Vector3):
	# Both flanks move inside the stops before stepping out to the sill.
	for i in people.size():
		var member = people[i]
		var p = formation[i]
		var moving = false
		var running = false
		if WINDOW.has(i):
			var slot = WINDOW[i]
			var target = Vector3(slot[0],p.y,slot[1])
			var mark = target
			if slot[3]>0.:
				mark.x=minf(mark.x-1.,17.32)
			if i==10:mark.x=19.28
			var start = 24.52+(i*7%9)*.086
			var arrive = slot[2]
			var last = arrive-slot[3]
			var through = p.lerp(mark,.72)
			through.z=mark.z
			through.x=minf(16.32,through.x)
			var u = smoothstep(start,last,t)
			p=p.bezier_interpolate(p.lerp(through,.47),through,mark,u)
			moving=t>start and t<last
			running=moving and start_marks[i].distance_to(mark)/(last-start)>2.05 and u>.036 and u<.88
			if slot[3]>0.:
				p=p.lerp(target,smoothstep(last,arrive,t))
				moving=moving or (t>=last and t<arrive)
		member.position=p
		var focus = Vector3(23.45,.0,-8.25)
		focus=focus.lerp(cab,smoothstep(27.93,28.38,t))
		var across = (focus-p).dot(camera.global_basis.x)
		if absf(across)>.12:member.face_right=across>0.
		if member.spine_view:member.spine_view.rig.side_step=Vector4.ZERO
		member.play(&"run" if running else (&"walk" if moving else &"idle"))
		member.advance(delta)
		member.align_to_camera(camera)
