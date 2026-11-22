extends "res://tools/build_screen_wall_avatar.gd"
## Bake the bedroom poses from the editable menu rig. All pieces share its existing atlases.
const OUTPUT := "res://art/preview/portrait_bedroom/"
var rig_to_room: Transform3D
var model: Node3D
var failed := false


func run() -> void:
	model = load(DEST+"ung35_editable_pose.scn").instantiate()
	root.add_child(model)
	rig = model.find_children("*","Skeleton3D",true, false)[0]
	for item: MeshInstance3D in model.find_children("*","MeshInstance3D",true, false):
		for i in item.mesh.get_surface_count():
			var material := item.get_active_material(i) as StandardMaterial3D
			if not converted_materials.has(material):
				var copy := material.duplicate() as StandardMaterial3D
				var path := DEST+"ung35_folded_pose_"+material.resource_name.replace(".","_")+"_albedo.png"
				assert(ResourceLoader.exists(path), path)
				copy.albedo_texture = load(path)
				copy.vertex_color_use_as_albedo = false
				converted_materials[material] = copy
			item.set_surface_override_material(i, converted_materials[material])
	rig.reset_bone_poses()
	pose_on_bed()
	var bedroom := Node3D.new()
	bedroom.name = "BedroomLyingPose"
	var geometry := Node3D.new()
	geometry.name = "Geometry"
	geometry.transform = rig_to_room
	bedroom.add_child(geometry)
	for item: MeshInstance3D in model.find_children("*","MeshInstance3D",true, false):
		if item.name == &"Shose_Def":
			continue # The portrait shows stockinged feet on the bed. The underlying feet are complete.
		var part := MeshInstance3D.new()
		part.name = item.name
		part.mesh = cpu_bake(item)
		geometry.add_child(part)
	for joint in ["Head","Left wrist","Right wrist","Left elbow","Right elbow","Hips","Left ankle","Right ankle","Left knee","Right knee"]:
		var marker := Marker3D.new()
		marker.name = joint.replace(" ","")
		marker.position = rig_to_room * bone_point(joint)
		bedroom.add_child(marker)
	save_model(bedroom,"reclining_avatar")
	for pose in ["right_open","right_grip","left_palm"]:
		build_hand(pose)
	model.free()
	quit(1 if failed else 0)


func pose_on_bed() -> void:
	var up := Vector3(-.065, .21, -.976).normalized()
	var forward := Vector3(-.96, .24, .17).slide(up).normalized()
	var orientation := Basis(forward.cross(up), up, -forward).scaled(Vector3.ONE*1.18)
	rig_to_room = Transform3D(orientation, Vector3(-1.36, .763, 1.79)-orientation*bone_point("Hips"))
	rotate_bone("Spine",Vector3.RIGHT, -8)
	rotate_bone("Chest",Vector3.RIGHT, -6)
	rotate_bone("Head",Vector3.RIGHT, -16)
	# Lower shoulder rests on the bed, upper forearm comes forward to cradle the phone.
	reach("Right","arm","elbow","wrist",Vector3(-1.719, .718, 1.465), Vector3(-1.53, .62, 1.70))
	reach("Left","arm","elbow","wrist",Vector3(-1.68, .735, 1.55), Vector3(-1.45, .68, 1.83))
	reach("Left","leg","knee","ankle",Vector3(-1.49, .723, 2.61), Vector3(-1.71, .76, 2.20))
	reach("Right","leg","knee","ankle",Vector3(-1.40, .675, 2.72), Vector3(-1.49, .65, 2.33))
	for side: String in ["Left","Right"]:
		var index := rig.find_bone(side+" ankle")
		var ankle := rig.get_bone_global_pose(index)
		var foot := Basis.looking_at(Vector3(-.04, -.06, 1), Vector3(.78, .62, 0))
		ankle.basis = rig_to_room.basis.orthonormalized().inverse()*foot*rig.get_bone_global_rest(index).basis
		rig.set_bone_global_pose(index, ankle)
		var wrist := bone_point(side+" wrist")
		var finger_dir := Vector3(-.044, .015, -.064) if side == "Left" else Vector3(-.066, .042, .013)
		aim_bone(side+" wrist","MiddleFinger1_"+side.left(1), wrist+rig_to_room.basis.inverse()*finger_dir)


func reach(side: String, upper: String, middle: String, end: String, target: Vector3, pole: Vector3) -> void:
	var inv := rig_to_room.affine_inverse()
	two_bone(side+" "+upper, side+" "+middle, side+" "+end, inv*target, inv*pole, upper == "leg")


func build_hand(pose: String) -> void:
	rig.reset_bone_poses()
	var right := pose != "left_palm"
	var side := "Right" if right else "Left"
	var axis_sign := 1.0 if right else -1.0
	var hand_to_rig := Transform3D(Basis.looking_at(Vector3.RIGHT*axis_sign, Vector3.UP), bone_point(side+" wrist"))
	if pose == "right_grip":
		for finger in ["IndexFinger","MiddleFinger","RingFinger","LittleFinger"]:
			for segment in 3:
				rotate_bone(finger+str(segment+1)+"_R",Vector3.BACK, -[45., 53., 28.][segment])
		rotate_bone("Thumb1_R",Vector3.UP, -27)
		rotate_bone("Thumb2_R",Vector3.BACK, -24)
	var hand := Node3D.new()
	hand.name = pose.to_pascal_case()
	for item: MeshInstance3D in model.find_children("*","MeshInstance3D",true, false):
		var sleeve := item.name == &"パーカー"
		if item.name != &"SS_A01_Body" and not sleeve: continue
		var baked := cpu_bake(item)
		var section := ArrayMesh.new()
		for i in baked.get_surface_count():
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var arr := baked.surface_get_arrays(i)
			var rest: PackedVector3Array = item.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var max_reach := .51
			if sleeve:
				for vertex in rest:
					max_reach = maxf(max_reach, vertex.x*axis_sign)
			var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var count := 0
			for t in range(0, indices.size(), 3):
				var ids := [indices[t], indices[t+1], indices[t+2]]
				if minf(rest[ids[0]].x*axis_sign, minf(rest[ids[1]].x*axis_sign, rest[ids[2]].x*axis_sign)) < .255: continue
				for j in ids:
					st.set_normal(hand_to_rig.basis.inverse()*arr[Mesh.ARRAY_NORMAL][j])
					st.set_uv(arr[Mesh.ARRAY_TEX_UV][j])
					var point: Vector3 = hand_to_rig.affine_inverse()*arr[Mesh.ARRAY_VERTEX][j]
					if sleeve:
						# Pull back the original oversized cuff to expose the thumb and palm in first person.
						var progress := clampf((rest[j].x*axis_sign-.255)/(max_reach-.255), 0, 1)
						point.z = lerpf(.253, .049, progress)
						point.x *= lerpf(.97, .64, progress)
						point.y *= lerpf(.97, .64, progress)
					st.add_vertex(point)
				count += 3
			if count>0:
				st.set_material(baked.surface_get_material(i))
				st.index()
				st.commit(section)
		if section.get_surface_count()>0:
			var part := MeshInstance3D.new()
			part.name = item.name
			part.mesh = section
			hand.add_child(part)
	assert(hand.get_child_count()>0)
	save_model(hand, pose)


func save_model(node: Node3D, filename: String) -> void:
	own_tree(node, node)
	var packed := PackedScene.new()
	var err := packed.pack(node)
	if err == OK:
		err = ResourceSaver.save(packed, OUTPUT+filename+".scn",ResourceSaver.FLAG_COMPRESS)
	failed = failed or err != OK
	print(filename," ",err)
	node.free()
