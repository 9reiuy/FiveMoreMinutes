extends Node3D
## Local overhead storage, shaken by actual contacts. Loose props never add
## blockers to escape lanes. Fallen props belong to the room, not the camera.
const PLAN := preload("res://scripts/levels/chapter_01/chapter_layout.gd")
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const WH := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const LANDMARKS := preload("res://scripts/levels/chapter_01/freight_landmarks.gd")
const SOUND := preload("res://scripts/audio/mechanical_audio.gd")
const RATTLE := preload("res://sfx/h06/quick_step_2.res")
const FREIGHT_SHELVES := [
	Vector3(5.4,14.62,0),Vector3(-1.35,25.5,90),Vector3(-8.55,35.2,90),
	Vector3(-8.65,46.,90),Vector3(-8.2,57.,90),Vector3(7.55,65.6,90),
	Vector3(7.63,77.3,90),Vector3(18.2,86.6,0),Vector3(28.3,101.35,180),
	Vector3(41.,86.65,0),Vector3(47.5,101.3,180),Vector3(61.2,101.35,180),
	Vector3(71.,86.7,0),Vector3(79.35,78.,-90),Vector3(69.2,69.,-90),
	Vector3(68.4,52.,-90),Vector3(68.4,41.,-90),Vector3(54.5,27.18,0)]
var room
var rng := RandomNumberGenerator.new()
var shelves: Array[Dictionary] = []
var flying: Array[Dictionary] = []
var resting: Array[Node3D] = []
var clouds: Array[CPUParticles3D] = []
var signal_dust: StandardMaterial3D
var gate_lights: Rect2
var crane_lights: Rect2
var pulse := 0.
var axis := Vector2.ZERO
var elapsed := 10.
var offset := Vector3.ZERO
var last_step := 0
var next_dust := 0.
var next_sound := 0.
var plume := 0
var spilled := 0
var hits := 0

func build(host) -> void:
	room = host
	rng.seed = 4879+host.visit
	_prepare_dust()
	if room.visit==PLAN.Visit.FREIGHT:
		LANDMARKS.build(room,self)
		for point: Vector3 in FREIGHT_SHELVES:
			shelf(point.x,point.y,point.z)
	elif room.visit==PLAN.Visit.STAFF:
		for point: Vector3 in [Vector3(45.8,36.98,180),Vector3(33.8,38.3,180),Vector3(28.6,43.,90),Vector3(42.38,46.,-90),Vector3(36.,53.35,180)]:
			shelf(point.x,point.y,point.z)
	else:
		shelf(1.18,10.12,0)
		shelf(-15.5,11.64,0)
		shelf(-23.02,25.5,-90)
		shelf(-39.7,17.61,0)
		shelf(-31.52,17.62,0)
		shelf(-40.5,31.29,180)
		shelf(15.8,10.12,0)

func shelf(x: float,z: float,yaw: float) -> void:
	var mat := WH.materials()
	var bracket := Node3D.new()
	bracket.name = "SuspendedCargo"
	add_child(bracket)
	bracket.position = Vector3(x,2.12,z)
	bracket.rotation.y = deg_to_rad(yaw)
	for side: float in [-1.36,1.36]:
		M.box(bracket,"Rod",Vector3(.067,1.42,.068),Vector3(side,.72,-.16),mat.steel_mid)
		M.box(bracket,"Suspension",Vector3(.15,.27,.16),Vector3(side,.2,-.16),mat.safety_yellow)
	M.box(bracket,"Shelf",Vector3(2.86,.12,.79),Vector3.ZERO,mat.steel_dark)
	M.box(bracket,"Edge",Vector3(2.86,.12,.05),Vector3(0.,0.,.4),mat.rack_orange)
	var lamp := Node3D.new()
	bracket.add_child(lamp)
	var cord: MeshInstance3D
	for side: float in [-.72,.72]:
		cord = M.box(lamp,"Cord",Vector3(.028,.58,.028),Vector3(side,-.32,.14),mat.steel_bright)
	M.box(lamp,"Hood",Vector3(1.85,.15,.24),Vector3(0.,-.65,.14),mat.steel_mid)
	var tube := M.box(lamp,"Tube",Vector3(1.72,.082,.13),Vector3(0.,-.69,.257),room.fittings.lamp)
	var baggage: Array[MeshInstance3D] = []
	for i in 4:
		var side := rng.randf_range(.4,.59)
		var box := M.box(bracket,"Parcel",Vector3.ONE*side,Vector3((i-1.5)*.64,.06+side*.5,rng.randf_range(.01,.1)),[mat.tan_carton,mat.olive_crate,mat.tan_carton,mat.dark_crate][i])
		box.rotation.y = rng.randf_range(-.17,.17)
		box.set_meta(&"radius",side*.5)
		baggage.append(box)
	shelves.append({"p":Vector2(x,z),"rack":bracket,"lamp":lamp,"load":baggage,"age":10.,"strength":0.,"lost":false,
		"cord":cord,"tube":tube,"arc":null,"broken_age":-1.,"weak":room.visit==PLAN.Visit.FREIGHT and shelves.size() in [2,6,9,13,15,17]})

# A few old fixtures lose the right suspension on the first strong jolt.
# Keep the left joint pinned as the free end falls and oscillates.
func _trip_light(bin: Dictionary) -> void:
	var lamp: Node3D = bin.lamp
	bin.cord.hide()
	var bulb := OmniLight3D.new()
	bulb.omni_range = 3.7
	bulb.light_specular = .17
	bulb.light_color = Color("ff8b3d")
	lamp.add_child(bulb)
	bulb.position = Vector3(.65,-.65,.48)
	bin.arc = bulb
	bin.broken_age = 0.
	bin.tube.material_override = LANDMARKS.HUB.materials().amber_led
	var sparks := CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = .86
	sparks.lifetime = .52
	sparks.amount = 26
	sparks.spread = 64.
	sparks.direction = Vector3.DOWN
	sparks.gravity = Vector3(0,-11,0)
	sparks.initial_velocity_min = 1.64
	sparks.initial_velocity_max = 5.3
	sparks.scale_amount_min = .49
	sparks.scale_amount_max = 1.32
	var streak := BoxMesh.new()
	streak.size = Vector3(.027,.113,.028)
	streak.material = LANDMARKS.HUB.materials().amber_led
	sparks.mesh = streak
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sparks)
	sparks.position = bin.rack.position+bin.rack.basis*Vector3(.72,-.08,.31)
	sparks.finished.connect(sparks.queue_free)
	sparks.emitting = true

func _swing(bin: Dictionary,delta: float) -> void:
	if bin.broken_age<0. or bin.broken_age>=1.8: return
	bin.broken_age += delta
	var t: float = bin.broken_age
	var angle := -.48*(1.-cos(13.*t)*exp(-t*3.))
	var pivot := Vector3(-.72,0.,.14)
	bin.lamp.rotation.z = angle
	bin.lamp.position = pivot-pivot.rotated(Vector3.BACK,angle)
	bin.arc.light_energy = .44+6.*exp(-t*8.)+2.9*exp(-absf(t-.224)*35.)
	if t>=.38 and bin.tube.material_override!=WH.materials().steel_dark:
		bin.tube.material_override = WH.materials().steel_dark
		bin.arc.hide()

func _prepare_dust() -> void:
	var shape := GradientTexture2D.new()
	shape.width = 48
	shape.height = 48
	shape.fill = GradientTexture2D.FILL_RADIAL
	shape.fill_from = Vector2(.5,.5)
	shape.fill_to = Vector2(.99,.5)
	shape.gradient = Gradient.new()
	shape.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = shape
	mat.roughness = 1.
	mat.metallic_specular = 0.
	# Include shelf debris in the same pool of light as the gate or hoist.
	if room.visit==PLAN.Visit.STAFF:
		signal_dust = mat.duplicate() as StandardMaterial3D
		signal_dust.albedo_color = Color(.52,.52,.52,.24)
		gate_lights = room.transfer.JAM.grow(2.5)
		var rail: float = room.transfer.YARD.PARK
		crane_lights = room.transfer.YARD.CARGO.grow_individual(rail,2.,rail,3.)
	var puff := QuadMesh.new()
	puff.material = mat
	puff.size = Vector2(1.35,1.6)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.,.16,.46,.76,1.])
	fade.colors = PackedColorArray([Color(.85,.78,.69,0.),Color(.91,.83,.71,.44),Color(.76,.71,.66,.35),Color(.54,.51,.46,.19),Color(.44,.43,.42,0.)])
	for i in 10:
		var dust := CPUParticles3D.new()
		dust.emitting = false
		dust.one_shot = true
		dust.mesh = puff
		dust.amount = 22
		dust.color_ramp = fade
		dust.lifetime = 1.46
		dust.explosiveness = .68
		dust.scale_amount_min = .5
		dust.scale_amount_max = 1.65
		dust.spread = 44.
		dust.initial_velocity_min = .46
		dust.initial_velocity_max = 1.85
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dust)
		clouds.append(dust)

func dust_at(p: Vector3,falling: bool) -> void:
	var dust := clouds[plume%clouds.size()]
	if signal_dust:
		var at := Vector2(p.x,p.z)
		dust.material_override = signal_dust if gate_lights.has_point(at) or crane_lights.has_point(at) else null
	plume += 1
	dust.position = p
	dust.direction = Vector3.DOWN if falling else Vector3.UP
	dust.gravity = Vector3(0.,-2.1 if falling else -.9,0.)
	dust.spread = 43. if falling else 86.
	dust.restart()
	dust.emitting = true

func _toss(n: MeshInstance3D, vel: Vector3, radius: float, lag: float, paper := false) -> void:
	flying.append({"n":n,"v":vel,"w":Vector3(rng.randf_range(-6.,6.),rng.randf_range(-4.,4.),rng.randf_range(-6.,6.)),
		"r":radius,"t":-lag,"paper":paper,"bounces":0})

func _shower(center: Vector2,dir: Vector2,count: int) -> void:
	var mat := WH.materials()
	var at := Vector3(center.x,3.3,center.y)
	dust_at(at,true)
	if room.visit!=PLAN.Visit.FREIGHT:
		var stain: MeshInstance3D = room.m.quad(self,"ImpactMark",Vector2(2.6,1.55),Vector3(center.x,.015,center.y),room.m.decal_crack,Vector3(-90.,rng.randf_range(-80.,80.),0.))
		stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		resting.append(stain)
	for i in count:
		var paper := i%4==0
		var width := rng.randf_range(.05,.16)
		var size := Vector3(.23,.009,.31) if paper else Vector3(width,.45*width,width*rng.randf_range(1.,2.6))
		var piece := M.box(self,"ShakeLoose",size,at+Vector3(rng.randf_range(-1.1,1.1),rng.randf_range(-.4,.5),rng.randf_range(-.84,.84)),mat.stripe_white if paper else [mat.steel_bright,mat.safety_yellow,mat.steel_mid][i%3])
		piece.hide()
		var d := dir.rotated(rng.randf_range(-1.5,1.5))*rng.randf_range(.7,3.1)
		_toss(piece,Vector3(d.x,-.55,d.y),size.y*.5,i*.019,paper)

func hit(source: Vector2,feet: Vector2,power := 1.) -> void:
	var dir := source.direction_to(feet)
	if dir.is_zero_approx(): dir = Vector2.DOWN
	if elapsed<.12 and power<pulse: return
	hits += 1
	axis = dir
	pulse = power
	elapsed = 0.
	var shed := false
	for bin in shelves:
		var point: Vector2 = bin.p
		if point.distance_squared_to(feet)>90.: continue
		bin.strength = power
		bin.age = 0.
		if bin.lost or power<.28 or point.distance_squared_to(feet)>55.: continue
		bin.lost = true
		if bin.weak: _trip_light(bin)
		spilled += 1
		var forward: Vector3 = bin.rack.basis.z
		for i in 3:
			var box: MeshInstance3D = bin.load[i]
			box.reparent(self,true)
			var impulse: Vector3 = forward*rng.randf_range(2.05,3.85)+Vector3.UP*.85+bin.rack.basis.x*(i-1.)*.65
			_toss(box,impulse,float(box.get_meta(&"radius")),i*.084)
		_shower(point,Vector2(forward.x,forward.z),15)
		shed = true
	if not shed and power>=.65 and next_dust<=0.:
		_shower(feet-dir*1.85+dir.orthogonal()*rng.randf_range(-2.8,2.8),dir,12)
	if power>=.65 or shed: next_dust = .72

func footfall(steps: int,source: Vector2,feet: Vector2) -> void:
	if steps<=last_step: return
	last_step = steps
	if elapsed<.48 or steps%2==1: return
	var weight := 1.-smoothstep(5.,36.,source.distance_to(feet))
	if weight>.05: hit(source,feet,.24+.43*weight)

func _supported(p: Vector2) -> bool:
	if not PLAN.visit_contains(room.visit,p,true): return false
	if room.visit!=PLAN.Visit.FREIGHT: return true
	for row: Dictionary in room.freight_collapse_bays:
		if row.state in ["falling","collapsed"] and (row.rect as Rect2).has_point(p): return false
	for fracture: Dictionary in room.freight_fractures:
		if fracture.state in ["shattering","broken"] and (fracture.cutout_rect as Rect2).has_point(p): return false
	for plate: Dictionary in room.unstable_plates:
		if plate.state in ["falling","collapsed"] and (plate.rect as Rect2).has_point(p): return false
	return not PLAN.LOWER.pit.has_point(p)

func retire(r: Rect2) -> void:
	for i in range(resting.size()-1,-1,-1):
		var n := resting[i]
		if r.has_point(Vector2(n.position.x,n.position.z)):
			resting.remove_at(i)
			_toss(n,Vector3.DOWN,0.,0.)

func advance(delta: float) -> void:
	elapsed += delta
	next_dust -= delta
	next_sound -= delta
	var swing := pulse*exp(-elapsed*8.)*sin(elapsed*49.)
	offset = Vector3(.12*axis.x,.155,.12*axis.y)*swing
	for bin in shelves:
		if bin.weak: _swing(bin,delta)
		if bin.age>=2.6: continue
		bin.age += delta
		var t: float = bin.age
		bin.lamp.rotation.x = sin(t*9.)*exp(-t*1.6)*(.5+bin.strength*.69)
		bin.rack.rotation.x = sin(t*32.)*exp(-t*5.)*bin.strength*.23+(.13 if bin.lost else 0.)
	for i in range(flying.size()-1,-1,-1):
		var part := flying[i]
		part.t += delta
		if part.t<0.: continue
		var n: MeshInstance3D = part.n
		n.visible = true
		part.v.y -= delta*(3.25 if part.paper else 10.5)
		n.position += part.v*delta
		n.rotation += part.w*delta
		if n.position.y>part.r: continue
		if n.position.y< -4.:
			n.queue_free()
			flying.remove_at(i)
			continue
		if n.position.y<-.5 or not _supported(Vector2(n.position.x,n.position.z)): continue
		n.position.y = part.r+.025
		if part.r>.18 and part.bounces==0:
			dust_at(n.position,false)
			if next_sound<=0.:
				SOUND.cue(self,&"ParcelClatter",RATTLE,n.position,-14.,16.,.73)
				next_sound = .13
		if part.bounces<2 and not part.paper:
			part.bounces += 1
			part.v *= .49
			part.v.y *= -.72
			part.w *= .62
			continue
		n.rotation.x = 0.
		n.rotation.z = 0.
		resting.append(n)
		flying.remove_at(i)
		if resting.size()>280: resting.pop_front().queue_free()

func _exit_tree() -> void:
	room = null
