extends RefCounted

const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const WAREHOUSE := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const WALKABLE_BAYS := 5
const REAR_EXTENSION_BAYS := 3

static func build_bridge(art, parent: Node3D, marker: Material) -> void:
	var span := PLAN.ARENA_BRIDGE
	# Continue the trusses and grating behind the staff threshold, beyond the gameplay camera.
	var bay_length := span.size.y/WALKABLE_BAYS
	var bay_count := WALKABLE_BAYS+REAR_EXTENSION_BAYS
	span.size.y = bay_length*bay_count
	var center := span.get_center()
	var steel := WAREHOUSE.materials()
	var grating := FREIGHT.make_grate_material(true,Vector2(2.6,bay_length))
	grating.set_shader_parameter("steel_base",Color("52585b"))
	grating.set_shader_parameter("frame_base",Color("424645"))
	var grate_area := Rect2(span.position+Vector2(0,.23),span.size-Vector2(0,.23))
	FREIGHT.build_grate_deck_mesh(parent,"BoardingGrating",grate_area,grating)
	M.box(parent,"BridgeThresholdAtDeck",Vector3(span.size.x,.18,.23),
		Vector3(center.x,-.09,span.position.y+.115),steel.steel_mid)

	var truss := WAREHOUSE.MeshBuilder.new()
	var post_spacing := (span.size.y-.18)/bay_count
	for side: float in [-1.,1.]:
		var x := center.x+side*(span.size.x*.5-.07)
		truss.box(steel.safety_yellow,Vector3(x,1.18,center.y),Vector3(.21,.17,span.size.y))
		truss.box(steel.safety_yellow,Vector3(x,-.26,center.y),Vector3(.27,.31,span.size.y))
		truss.box(steel.steel_dark,Vector3(x,.10,center.y),Vector3(.18,.20,span.size.y))
		truss.bar(steel.steel_mid,Vector3(x,.47,span.position.y),Vector3(x,.47,span.end.y),.052)
		for index in bay_count+1:
			var z := span.position.y+.09+index*post_spacing
			truss.box(steel.safety_yellow,Vector3(x,.53,z),Vector3(.15,1.26,.15))
			truss.box(steel.steel_dark,Vector3(x,.087,z),Vector3(.37,.16,.38))
			if index==bay_count: continue
			var start_y := .14 if index%2==0 else 1.11
			truss.bar(steel.safety_yellow,Vector3(x,start_y,z),Vector3(x,1.25-start_y,z+post_spacing),.135)
			if index%2==0:
				truss.box(marker,Vector3(x-side*.125,.10,z+.17),Vector3(.10,.037,.32))
		art.fittings.fit(parent,"BottomSimple_Straight",Vector3(x,-.42,center.y),Vector3(.23,.14,span.size.y))
	for index in range(1,bay_count):
		var z := span.position.y+index*bay_length
		truss.box(steel.steel_mid,Vector3(center.x,-.43,z),Vector3(span.size.x+.72,.29,.34))
		if index%2==0:
			for side: float in [-1.,1.]:
				var outside := center.x+side*(span.size.x*.5+.24)
				var inside := center.x+side*1.15
				truss.bar(steel.steel_dark,Vector3(outside,-.49,z),Vector3(inside,-2.29,z),.24)
				truss.box(steel.safety_yellow,Vector3(outside,-.66,z),Vector3(.38,.52,.53))
	var braces := MeshInstance3D.new()
	braces.name = "BoardingTrusses"
	braces.mesh = truss.bake()
	parent.add_child(braces)
