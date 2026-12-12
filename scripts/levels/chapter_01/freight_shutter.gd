extends Node3D
## Prebuilt bent sections of the freight shutter. The intact leaf and its collision are owned by the room.
const SPATIAL := preload("res://scripts/audio/mechanical_audio.gd")
const SLIDE := preload("res://sfx/contacts/shutter_slide.res")
const WAREHOUSE := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const COLUMNS := 4
const TIERS := 3
const INCOMING_SECTIONS := [COLUMNS+2, COLUMNS*2+2]
const SLATS := 26
const FOLD_POINTS := [-.5,-.39,-.28,-.20,-.135,-.065,0.,.065,.135,.20,.28,.39,.5]
const FLOOR_CLEARANCE := .025
const PANEL_GRAVITY := 21.0
const SKID_DECELERATION := 26.0

class ShutterPanel:
	var mesh: MeshInstance3D
	var velocity := Vector3.ZERO
	var spin := Vector3.ZERO
	var settled := false
	var skidding := false
	var rest_pitch := PI*.5
	var airborne_hazard := false
	var previous_position := Vector3.ZERO

var leaf: MeshInstance3D
var panels: Array[ShutterPanel] = []
var torn_edges: Array[MeshInstance3D] = []
var broken := false
var buckle_depth := 0.0
var _leaf_material: ShaderMaterial
var _debris_floor: Rect2
var _rammed := false
var _slide: AudioStreamPlayer3D
var _slide_panel: ShutterPanel

func configure(intact_leaf: MeshInstance3D, gate: Rect2, height: float, steel: Material, backing: Material, debris_floor: Rect2) -> void:
	leaf = intact_leaf
	name = "FreightShutterFragments"
	var center := gate.get_center()
	position = Vector3(center.x,0.,center.y)
	_debris_floor = Rect2(debris_floor.position-center,debris_floor.size).grow(-.34)
	var mesh := _build_panel_mesh(steel,backing)
	var panel_size := Vector2(gate.size.x/COLUMNS,height/TIERS)
	for row in TIERS:
		for col in COLUMNS:
			var panel := ShutterPanel.new()
			var at := Vector3(-gate.size.x*.5+(col+.5)*panel_size.x,(row+.5)*panel_size.y,0.)
			panel.mesh = _panel(mesh,at,Vector3(panel_size.x,panel_size.y,1.))
			panels.append(panel)
	for side: float in [-1.,1.]:
		var edge := _panel(mesh,Vector3(side*(gate.size.x*.5-.15),height-.64,.19),Vector3(.48,1.18,.90))
		edge.rotation = Vector3(-.27,side*.47,side*.12)
		torn_edges.append(edge)
	set_physics_process(false)

func enable_buckling() -> void:
	var size := (leaf.mesh as BoxMesh).size
	_leaf_material = leaf.material_override.duplicate() as ShaderMaterial
	_leaf_material.set_shader_parameter("blade_half_extents",Vector2(size.x,size.y)*.5)
	_leaf_material.set_shader_parameter("slat_count",float(SLATS))
	leaf.mesh = _build_intact_slats(size)
	leaf.material_override = _leaf_material
	leaf.extra_cull_margin = 1.7

func _build_intact_slats(size: Vector3) -> ArrayMesh:
	var builder := WAREHOUSE.MeshBuilder.new()
	var pitch := size.y/SLATS
	var depth := size.z*.46
	for row in SLATS:
		var low := -size.y*.5+pitch*row+.006
		var high := low+pitch-.012
		var v0 := (row+.12)/SLATS
		var v1 := (row+.88)/SLATS
		for index in FOLD_POINTS.size()-1:
			var x0: float = FOLD_POINTS[index]*size.x
			var x1: float = FOLD_POINTS[index+1]*size.x
			var uv0 := Vector2(x0/size.x+.5,v0)
			var uv1 := Vector2(x1/size.x+.5,v0)
			var uv2 := Vector2(uv1.x,v1)
			var uv3 := Vector2(uv0.x,v1)
			for sign_z: float in [-1.,1.]:
				var z := sign_z*depth
				builder.quad(_leaf_material,Vector3(x0,low,z),Vector3(x1,low,z),Vector3(x1,high,z),Vector3(x0,high,z),
					Vector3(0.,0.,sign_z),uv0,uv1,uv2,uv3)
			for sign_y: float in [-1.,1.]:
				var y := high if sign_y>0. else low
				builder.quad(_leaf_material,Vector3(x0,y,-depth),Vector3(x1,y,-depth),Vector3(x1,y,depth),Vector3(x0,y,depth),
					Vector3(0.,sign_y,0.),uv0,uv1,uv2,uv3)
	return builder.bake()

func locate_crease(hit_x: float) -> void:
	if _leaf_material==null: return
	var half_width := leaf.get_aabb().size.x*.5
	_leaf_material.set_shader_parameter("crease_x",clampf((hit_x-position.x)/half_width,-.26,.26))

func buckle(depth: float) -> void:
	buckle_depth = depth
	if _leaf_material!=null: _leaf_material.set_shader_parameter("buckle",depth)

func _panel(mesh: Mesh, at: Vector3, size: Vector3) -> MeshInstance3D:
	var section := MeshInstance3D.new()
	section.mesh = mesh
	section.position = at
	section.scale = size
	section.hide()
	add_child(section)
	return section

func _build_panel_mesh(steel: Material, backing: Material) -> ArrayMesh:
	var builder := WAREHOUSE.MeshBuilder.new()
	var folds := [Vector2(-.49,.06),Vector2(-.19,-.10),Vector2(.16,.11),Vector2(.49,-.035)]
	for slat in 8:
		var y := -.5+float(slat)/8.
		for i in folds.size()-1:
			var first: Vector2 = folds[i]
			var second: Vector2 = folds[i+1]
			var a := Vector3(first.x,y,first.y)
			var b := Vector3(second.x,y,second.y)
			# Uneven torn ends and raised ribs keep their shape as the sheet rolls over.
			if i==0: a.x += .038*sin(float(slat)*2.4)
			if i==folds.size()-2: b.x += .044*cos(float(slat)*2.0)
			var rib := Vector3(0.,.022,.045)
			var rise := Vector3(0.,.119,0.)
			_quad_two_faces(builder,backing,a,b,b+rib,a+rib)
			_quad_two_faces(builder,steel,a+rib,b+rib,b+rise,a+rise)
	return builder.bake()

func _quad_two_faces(builder: WAREHOUSE.MeshBuilder, material: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (b-a).cross(c-a).normalized()
	builder.quad(material,a,b,c,d,normal)
	builder.quad(material,a,b,c,d,-normal)

func set_loading_preview(enabled: bool) -> void:
	if broken: return
	for panel in panels: panel.mesh.visible = enabled
	for edge in torn_edges: edge.visible = enabled

func break_open(contact: Vector2 = Vector2.INF, toward: Vector2 = Vector2.INF, contact_speed := 0.) -> void:
	if broken: return
	broken = true
	leaf.hide()
	for edge in torn_edges: edge.show()
	var animate := contact.is_finite()
	_rammed = animate and toward.is_finite()
	if _rammed:
		_slide = SPATIAL.voice(self, &"ShutterSlide", SLIDE, Vector3.ZERO, -18.0, 25.0, &"Environment")
	var hit_x := contact.x-position.x if animate else 0.
	var impulse := clampf(contact_speed/6.,.72,1.4)
	var strip_speed := clampf(contact_speed*3.,16.,23.)
	var random := RandomNumberGenerator.new()
	random.seed = 603
	for index in panels.size():
		var panel := panels[index]
		var part := panel.mesh
		var side := 1. if part.position.x>=hit_x else -1.
		var lift := random.randf_range(.9,2.4)
		part.show()
		if animate:
			var coupling := 1.-smoothstep(.4,4.8,absf(part.position.x-hit_x))
			part.position.z += buckle_depth*.46*coupling
			panel.previous_position = part.position
			panel.velocity = Vector3(side*random.randf_range(.8,2.4),lift,.9+coupling*6.6)
			panel.spin = Vector3(1.2+coupling*4.6,side*random.randf_range(.7,2.3),side*random.randf_range(.4,1.6))
			part.rotation.x = .11+lift*.065
			if _rammed:
				# Heavy slats peel forward from the impact and start falling.
				panel.velocity = Vector3(panel.velocity.x*(.8+.95*coupling),-.44*lift,lerpf(3.1,10.2,coupling)*impulse)
				panel.spin.x = lerpf(3.2,9.2,coupling)
				panel.spin.y *= 1.45
				if index in INCOMING_SECTIONS:
					_launch_toward_runner(panel,toward,index,random,strip_speed)
		else:
			part.position.x += side*random.randf_range(.6,2.4)
			part.position.z = random.randf_range(1.2,5.4)
			part.rotation.y = side*random.randf_range(.18,.86)
			_settle(panel)
	set_physics_process(animate)

func _launch_toward_runner(panel: ShutterPanel, target: Vector2, index: int, random: RandomNumberGenerator, speed: float) -> void:
	var at := panel.mesh.position
	var destination := target-Vector2(position.x,position.z)
	# Two lighter strips shear free and reach the marked area on a low trajectory.
	panel.airborne_hazard = true
	panel.mesh.scale *= Vector3(.67,.58,1.)
	var scatter := 0. if index==INCOMING_SECTIONS[0] else random.randf_range(-.62,.62)
	var offset := destination-Vector2(at.x,at.z)
	offset += offset.normalized().orthogonal()*scatter
	var travel := clampf(offset.length()/speed,.16,.48)
	var horizontal := offset/travel
	panel.velocity = Vector3(horizontal.x,(1.02-at.y)/travel+PANEL_GRAVITY*travel*.5,horizontal.y)
	panel.spin *= 1.35

func airborne_debris_hits(feet: Vector2, body_height: float) -> bool:
	var local_feet := feet-Vector2(position.x,position.z)
	for panel in panels:
		if not panel.airborne_hazard: continue
		var from := panel.previous_position
		var to := panel.mesh.position
		var a := Vector2(from.x,from.z)
		var b := Vector2(to.x,to.z)
		var nearest := Geometry2D.get_closest_point_to_segment(local_feet,a,b)
		if nearest.distance_squared_to(local_feet)>.88*.88: continue
		var t := clampf((nearest-a).length()/maxf(a.distance_to(b),.001),0.,1.)
		if absf(lerpf(from.y,to.y,t)-body_height-.72)<.96: return true
	return false

func has_incoming_debris() -> bool:
	return panels.any(func(panel: ShutterPanel): return panel.airborne_hazard)

func _settle(panel: ShutterPanel) -> void:
	if panel == _slide_panel:
		_slide.stop()
	var part := panel.mesh
	var floor := Vector2(part.position.x,part.position.z).clamp(_debris_floor.position,_debris_floor.end)
	part.position = Vector3(floor.x,0.,floor.y)
	part.rotation = Vector3(panel.rest_pitch,part.rotation.y,.014)
	part.position.y += FLOOR_CLEARANCE-(part.transform*part.get_aabb()).position.y
	panel.settled = true
	panel.airborne_hazard = false

func _skid(panel: ShutterPanel, delta: float) -> void:
	var incoming := panel.airborne_hazard
	panel.airborne_hazard = false
	var part := panel.mesh
	var before := part.position
	part.position += panel.velocity*delta
	var floor := Vector2(part.position.x,part.position.z).clamp(_debris_floor.position,_debris_floor.end)
	part.position.x = floor.x
	part.position.z = floor.y
	# The two incoming strips land by the runner. Follow just one until it stops.
	if incoming or panel == _slide_panel:
		var travel := Vector2(part.position.x - before.x, part.position.z - before.z)
		var speed := minf(panel.velocity.length(), travel.length() / maxf(delta, .0001))
		if incoming and _slide_panel == null and speed >= 1.2:
			_slide_panel = panel
			_slide.pitch_scale = clampf(SLIDE.get_length() * SKID_DECELERATION / speed, .85, 1.28)
			_slide.position = Vector3(part.position.x, FLOOR_CLEARANCE, part.position.z)
			_slide.play()
		if panel == _slide_panel:
			_slide.position = Vector3(part.position.x, FLOOR_CLEARANCE, part.position.z)
			_slide.volume_db = -18.0 + linear_to_db(clampf(speed / 4.0, .001, 1.0))
	var flatten := minf(1.,delta*26.)
	part.rotation.x = lerp_angle(part.rotation.x,panel.rest_pitch,flatten)
	part.rotation.y += panel.spin.y*delta
	part.rotation.z = lerp_angle(part.rotation.z,0.,flatten)
	part.position.y += FLOOR_CLEARANCE-(part.transform*part.get_aabb()).position.y
	panel.velocity = panel.velocity.move_toward(Vector3.ZERO,SKID_DECELERATION*delta)
	panel.spin.y = move_toward(panel.spin.y,0.,delta*22.)
	if panel.velocity.is_zero_approx() and absf(angle_difference(part.rotation.x,panel.rest_pitch))<.07:
		_settle(panel)

func _physics_process(delta: float) -> void:
	var moving := false
	for panel in panels:
		if panel.settled: continue
		if panel.skidding:
			_skid(panel,delta)
			moving = moving or not panel.settled
			continue
		var part := panel.mesh
		panel.previous_position = part.position
		part.position += panel.velocity*delta-Vector3.UP*(.5*PANEL_GRAVITY*delta*delta)
		panel.velocity.y -= PANEL_GRAVITY*delta
		part.rotation += panel.spin*delta
		var floor := Vector2(part.position.x,part.position.z).clamp(_debris_floor.position,_debris_floor.end)
		part.position.x = floor.x
		var bottom := (part.transform*part.get_aabb()).position.y
		if bottom<FLOOR_CLEARANCE and panel.velocity.y<0.:
			part.position.y += FLOOR_CLEARANCE-bottom
			if _rammed:
				# Keep the final airborne sweep available to the hit test for this tick.
				panel.skidding = true
				panel.rest_pitch = PI*.5 if sin(part.rotation.x)>=0. else -PI*.5
				panel.velocity *= Vector3(.35,0.,.35)
				panel.spin *= .25
			else:
				panel.airborne_hazard = false
				panel.velocity *= Vector3(.44,-.22,.44)
				panel.spin *= .48
				if panel.velocity.y<.72: _settle(panel)
		moving = moving or not panel.settled
	if not moving: set_physics_process(false)

func retire_panels(area: Rect2, pivot: Node3D) -> void:
	if not broken: return
	for panel in panels:
		if not is_instance_valid(panel.mesh) or panel.mesh.get_parent()!=self: continue
		var at := position+panel.mesh.position
		if area.has_point(Vector2(at.x,at.z)):
			_settle(panel)
			panel.mesh.reparent(pivot,true)
