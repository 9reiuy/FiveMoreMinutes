extends SceneTree
## Exercise the native foot sockets and the displayed hair mesh, including
## pose capture at the same instant and settling after the clip stops.
const DISPLAY := preload("res://scripts/story/humanoid_spine_display.gd")
const FACING := preload("res://scripts/story/humanoid_spine_facing.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const HERO := preload("res://scenes/entities/dream_player.tscn")
const TWIN_ART := preload("res://art/Dream/dream_chr2_32x32.png")
const DT := 1.0 / 60.0
var failures := 0
var gait_count := 0
var checks := 0

func _initialize() -> void:
	verify.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12: push_error(label)

func gait(rig: HumanoidSpineDisplay, skin: StringName) -> void:
	var spans := {}
	for action: StringName in [&"walk",&"run"]:
		var reach := PackedFloat32Array()
		for facing in 8:
			var trace := PackedVector2Array()
			var other := PackedVector2Array()
			for step in 32:
				rig.pose(skin, action, RIG.duration(action)*step/32.0, FACING.VIEWS[facing])
				var hips := rig.socket(&"hips").origin
				trace.append(rig.socket(&"foot_l").origin - hips)
				other.append(rig.socket(&"foot_r").origin - hips)
			var x_min := trace[0].x
			var x_max := trace[0].x
			var left_distance := 0.0
			var right_distance := 0.0
			var stagger := 0.0
			for i in trace.size():
				var j := (i + 1) % trace.size()
				x_min = minf(x_min,trace[i].x)
				x_max = maxf(x_max,trace[i].x)
				left_distance += trace[j].distance_to(trace[i])
				right_distance += other[j].distance_to(other[i])
				stagger = maxf(stagger, ((trace[i]-trace[0])-(other[i]-other[0])).length())
			reach.append(x_max-x_min)
			check(left_distance > 1.0 and right_distance > 1.0 and stagger > .25,
					"No alternating feet: %s %s %s" % [skin,action,facing])
			gait_count += 1
		spans[action] = reach
		check(reach[0] > reach[1] and reach[4] > reach[3], "%s horizontal and diagonal %s have identical reach" % [skin,action])
	for facing in 8:
		check(not is_equal_approx(spans[&"walk"][facing],spans[&"run"][facing]), "%s walk/run identical at %s" % [skin,facing])

func tick(rig: HumanoidSpineDisplay, skin: StringName, view: int, velocity: Vector2, frames: int) -> void:
	for i in frames:
		rig.pose(skin,&"stand",0.0,FACING.VIEWS[view],&"front",false,Vector4.INF,Vector3.ZERO,DT,velocity)

func mesh_for(rig: HumanoidSpineDisplay, side: String) -> SpineSlot:
	var skel := rig._sprite.get_skeleton()
	var slot := skel.find_slot("hair_"+side)
	return slot if slot.get_attachment() != null else skel.find_slot("hair_"+side+"_fore")

func tip_x(slot: SpineSlot) -> float:
	var points := slot.get_deform()
	if points.is_empty(): return 0.0
	return .5*(points[44]+points[46])

func hair(rig: HumanoidSpineDisplay, copy: HumanoidSpineDisplay, skin: StringName) -> void:
	var twins := skin == &"player2"
	var sides := ["l","r"] if twins else ["l"]
	for view in 8:
		tick(rig,skin,view,Vector2.ZERO,1)
		tick(rig,skin,view,Vector2(224,0),55)
		for side in sides:
			var slot := mesh_for(rig,side)
			var vertices := slot.get_deform()
			check(vertices.size() == 92 and tip_x(slot) < -1.0,"%s %s/%s did not trail real motion" % [skin,view,side])
			if vertices.size()==92:
				check(absf(vertices[0]+vertices[90]) < .001 and absf(vertices[1])+absf(vertices[91]) < .001,"Hair root left its anchor")
		var before := tip_x(mesh_for(rig,"l"))
		var snapshot := rig.hair_snapshot(skin).duplicate()
		rig.copy_depth_visual_state_to(copy)
		check(snapshot == rig.hair_snapshot(skin) and mesh_for(rig,"l").get_deform()==mesh_for(copy,"l").get_deform(),"Passive camera copy stepped or lost the hair")
		tick(rig,skin,view,Vector2.ZERO,1)
		var first := tip_x(mesh_for(rig,"l"))
		tick(rig,skin,view,Vector2.ZERO,14)
		var later := tip_x(mesh_for(rig,"l"))
		check(absf(first)>.5 and absf(later-first) > .05 and absf(before-later) > .05,"Hair froze or snapped to rest on stop")
		tick(rig,skin,view,Vector2(-224,0),56)
		for side in sides:
			check(tip_x(mesh_for(rig,side))>1.0,"Hair failed to reverse: %s, %s, %s" % [skin,side,view])
		tick(rig,skin,view,Vector2.ZERO,240)
		check(not rig.hair_moving() and mesh_for(rig,"l").get_deform().is_empty(),"Idle hair failed to settle")
	tick(rig,skin,2,Vector2.ZERO,1)
	tick(rig,skin,4,Vector2.ZERO,9)
	check(absf(tip_x(mesh_for(rig,"l"))) > .02, "Turning with zero velocity did not move the tip")

func playable_twins() -> void:
	var actor := HERO.instantiate()
	actor.twintail_atlas = TWIN_ART
	root.add_child(actor)
	actor.set_physics_process(false)
	check(actor._twintail_springs.size()==2,"Playable second protagonist missing a tail")
	for p in actor._twintail_springs:
		p.set_physics_process(false)
		for i in 80: p.step(DT,Vector2(224,0),0,false,false,false,false,2)
		var drive: float = p.segment_angles.z
		for i in 12: p.step(DT,Vector2.ZERO,0,false,false,false,false,2)
		check(drive>.25 and absf(drive-p.segment_angles.z)>.01,"Playable pigtail stuck after stop")
		for i in 250: p.step(DT,Vector2.ZERO,0,false,false,false,false,2)
		check(p.segment_angles==Vector3.ZERO,"Playable pigtail never settled")
	actor.free()

func seated_twins() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0,0,4)
	var driver := preload("res://scripts/preview/prologue_08_taxi/taxi_driver.gd").new()
	stage.add_child(driver)
	driver.reset_pose(camera)
	driver.constrain_to_cabin(Transform3D.IDENTITY)
	var root_positions := [driver.twintails[0].position,driver.twintails[1].position]
	for i in 80: driver.present(camera,DT,0.65,Vector2.RIGHT,Vector2.ZERO)
	for i in 2:
		var strand := driver._strands[i]
		var curve := strand._spring.render_centerline
		check(curve.size()==23 and curve[0].is_zero_approx() and curve[-1].x < -.8,"Taxi hair must bend along its length around the original root")
		check(strand.mesh.get_surface_count()==1 and strand.material_override == driver.torso.material_override,"Taxi hair lost its lit cabin-clipped surface")
		check(root_positions[i]==driver.twintails[i].position,"Taxi hair pulled off its anchor")
	var last_tip := driver._strands[0]._spring.render_centerline[-1]
	for i in 12: driver.present(camera,DT,0.0,Vector2.ZERO,Vector2.ZERO)
	var new_tip := driver._strands[0]._spring.render_centerline[-1]
	check(absf(last_tip.x-new_tip.x)>.05 and absf(new_tip.x)>.05,"Taxi stop lost its follow-through")
	for i in 240: driver.present(camera,DT,0.0,Vector2.ZERO,Vector2.ZERO)
	check(driver._strands[0]._spring.segment_angles.length()<.001 and driver._strands[1]._spring.segment_angles.length()<.001,"Parked driver tails never settled")
	stage.free()

func verify() -> void:
	var rig := DISPLAY.new()
	var copy := DISPLAY.new()
	root.add_child(rig)
	root.add_child(copy)
	for skin: StringName in [&"player",&"player2"]:
		gait(rig,skin)
		hair(rig,copy,skin)
	playable_twins()
	seated_twins()
	copy.free()
	rig.free()
	print("GAIT/HAIR: ",gait_count," directional walk/run cycles, ",checks," checks, failures=",failures)
	quit(0 if failures==0 else 1)
