extends Node3D
## Progress is measured at the truck, so the pedestrian trip through the canteen
## cannot spend a warning early. The projection and the blocker share the same bounds.
const WH := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
# The first pair forms a left/right slalom. The staggered racks on the
# cross-aisle overlap the centre line, including on the reversed retry.
const GARAGE := Rect2(19.58,34.15,5.04,2.48)
const TIP := Rect2(16.6,51.7,7.16,2.78)
const STAND := Rect2(15.12,51.7,1.48,2.78)
const INSIDE := Rect2(30.25,55.02,2.72,7.26)
const OUTSIDE := Rect2(30.25,60.38,2.72,7.27)
const RETURN_X := 41.52
const SLING := Rect2(43.18,51.84,8.33,1.87)
const APPROACH := Rect2(45.88,46.,5.61,2.73)

class Drop:
	var name: String
	var box: Rect2
	var body: Node3D
	var warning: Node3D
	var lamp: OmniLight3D
	var elapsed := -1.
	var duration := 1.4
	var landed := false
	var tip := false

var yard
var loads: Array[Drop] = []
var outer := false
var crushed := false
var cleared := 0
var hoist: Drop
var chains: Array[MeshInstance3D] = []
var chain_lights: Array[MeshInstance3D] = []
var overhead: Array[MeshInstance3D] = []
var rig_fade := 0.
var lifted := false
var passed := false
var lifts := 0
var sling_age := -1.
var garage: Drop
var topple: Drop
var channel: Array[Drop] = []
var stagger: Array[Drop] = []
var final_drop: Drop

func build(owner_yard) -> void:
	yard = owner_yard
	yard.obstacle("StandingRack",STAND)
	garage = _add("BayLoad",GARAGE,1.31)
	topple = _add("Toppled",TIP,1.32,true)
	channel = [_add("Inside",INSIDE,1.36),_add("Outside",OUTSIDE,1.36)]
	stagger = [_add("SecondOutside",Rect2(Vector2(RETURN_X,OUTSIDE.position.y),OUTSIDE.size),1.29),
		_add("SecondInside",Rect2(Vector2(RETURN_X,INSIDE.position.y),INSIDE.size),1.29)]
	hoist = _add("LooseLift",SLING,1.26)
	overhead.append(hoist.body as MeshInstance3D)
	for fixture in hoist.body.get_children():
		if fixture is MeshInstance3D: overhead.append(fixture)
	final_drop = _add("Crossbeam",APPROACH,1.24)
	var m := WH.materials()
	# The transfer rack closes the old straight shortcut behind the lanes.
	yard.crate(Rect2(35.19,50.24,7.98,4.74),1.83)
	for x in [31.61,RETURN_X+1.36]:
		for z in [55.34,67.32]:
			M.box(self,"CarrierRail",Vector3(3.51,.22,.31),Vector3(x,3.84,z),m.steel_dark)
			M.box(self,"WarningBand",Vector3(3.26,.09,.35),Vector3(x,3.75,z),m.hazard)
	for z in [34.34,36.39]:
		M.box(self,"GarageRail",Vector3(5.21,.21,.24),Vector3(22.1,3.46,z),m.steel_dark)
		M.box(self,"Bracket",Vector3(.3,.44,.27),Vector3(24.43,3.34,z),m.rack_orange)
	# A damaged pair of chain falls still takes the load back up between shocks.
	for z in [52.04,53.51]:
		overhead.append(M.box(self,"LiftBeam",Vector3(8.49,.24,.26),Vector3(47.33,4.36,z),m.steel_mid))
		overhead.append(M.box(self,"Flange",Vector3(8.5,.08,.35),Vector3(47.33,4.22,z),m.rack_orange))
		for x in [43.95,50.71]:
			M.box(self,"Sheave",Vector3(.39,.3,.41),Vector3(x,4.05,z),m.safety_yellow)
			chains.append(M.box(self,"Chain",Vector3(.085,1.,.088),Vector3(x,2.,z),m.steel_bright))
			chain_lights.append(WH.indicator(self,"LiftSignal",Vector3(.52,.14,.30),Vector3(x,4.54,z),m.beacon_green))
	for x in [43.45,51.12]:
		for i in 6:
			M.box(self,"StopBar",Vector3(.14,.019,.35),Vector3(x,.032,51.7+i*.48),m.safety_yellow)
	for i in 11:
		M.box(self,"HoldLine",Vector3(.44,.026,.17),Vector3(43.69+.73*i,.041,56.01),m.safety_yellow)

func _add(id: String,r: Rect2,seconds: float,tip := false) -> Drop:
	var d := Drop.new()
	d.name = id
	d.box = r
	d.duration = seconds
	d.tip = tip
	yard.obstacle(id,r)
	if tip:
		d.body = Node3D.new()
		add_child(d.body)
		d.body.position = Vector3(r.position.x,0.,r.get_center().y)
		WH.build_giant_rack(d.body,Rect2(-STAND.size.x,-r.size.y*.5,STAND.size.x,r.size.y),0.,r.size.x,974,yard.area.cutout)
	else:
		var height := .94 if id=="LooseLift" else 1.64
		d.body = WH.build_cargo_stack(self,r,0.,height,803+loads.size(),yard.area.cutout)
		M.box(d.body,"Strap",Vector3(maxf(r.size.x,r.size.y)+.03,.19,minf(r.size.x,r.size.y)+.04),Vector3(0,.26,0),WH.materials().hazard)
		if id=="LooseLift":
			var steel := WH.materials()
			for x in [-3.38,3.38]:
				M.box(d.body,"Sling",Vector3(.14,.96,1.94),Vector3(x,.5,0.),steel.rack_orange)
				M.box(d.body,"Tie",Vector3(.23,.1,1.97),Vector3(x,.96,0.),steel.steel_mid)
		d.body.hide()
	d.warning = FREIGHT.build_holographic_warning_zone(self,r,true)
	d.warning.position.y = .082
	d.lamp = WH.SIGNAL.local_spill(yard.light(Vector3(r.get_center().x,2.54,r.get_center().y),WH.SIGNAL.STOP,0.,4.12))
	d.lamp.shadow_enabled = false
	loads.append(d)
	return d

func reset(retries: int) -> void:
	outer = retries%2==1
	lifted = false
	passed = false
	lifts = 0
	sling_age = -1.
	crushed = false
	cleared = 0
	yard.block("StandingRack",true)
	for d in loads:
		yard.block(d.name,false)
		d.landed = false
		d.elapsed = -1.
		d.warning.hide()
		d.lamp.light_energy = 0.
		d.body.visible = d.tip
		d.body.rotation.z = 0.
		if not d.tip: d.body.position.y = 4.52
	_lift_rig(3.,false)
	_fade_overhead(0.)

# The raised load projects across the driver's cab as it turns left. Keep
# the side chains and signals readable, and the *closed* load fully opaque.
func _fade_overhead(amount: float) -> void:
	if is_equal_approx(rig_fade,amount): return
	rig_fade = amount
	for part in overhead: part.transparency = amount

func _warn(d: Drop) -> void:
	if d.elapsed>=0. or d.landed: return
	d.elapsed = 0.
	d.warning.show()
	var at := d.box.get_center()
	yard.area.aftershock.dust_at(Vector3(at.x,3.16,at.y),true)
	yard.area.world.SFX.play_world_sfx_3d(&"h06_gate_buckle",to_global(Vector3(at.x,2.6,at.y)),-6.,30.)

func focus_offset(p: Vector2,normal: Vector2) -> Vector2:
	for d in loads:
		if d.elapsed<0. or d.elapsed>d.duration+.4: continue
		var t := d.elapsed/d.duration
		var weight := smoothstep(0.,.24,t)*(1.-smoothstep(.88,1.35,t))
		var cue := (d.box.get_center()-p).limit_length(4.78)
		return normal.lerp(cue,weight*.88)
	return normal

func _lift_rig(height: float,danger: bool) -> void:
	hoist.body.visible = true
	hoist.body.position.y = height
	var length := maxf(.06,3.98-height-.98)
	for line in chains:
		line.scale.y = length
		line.position.y = 3.98-length*.5
	var m := WH.materials()
	for lamp in chain_lights:
		lamp.material_override = m.beacon_red if danger else m.beacon_green

func _call_hazards(p: Vector2) -> void:
	if p.y>=25.18: _warn(garage)
	if p.y>=40.15: _warn(topple)
	if p.y>=53.:
		_warn(channel[int(outer)])
	if p.x>=30.35 and p.y>54.:
		_warn(stagger[int(outer)])
	if p.x>=43.25 and p.y>53. and p.y<60.9 and not passed and sling_age<0.:
		_warn(hoist)
	if lifted and p.y<55.62 and p.x>42.8:
		_warn(final_drop)

func _recover_sling(delta: float,p: Vector2) -> void:
	if sling_age<0. or passed: return
	sling_age += delta
	if lifted:
		if p.y<SLING.position.y-1.28:
			passed = true
			return
		# The fault repeats if the driver misses the clear window.
		if sling_age>5.15:
			hoist.landed = false
			hoist.elapsed = -1.
			sling_age = -1.
			lifted = false
			_warn(hoist)
		return
	var progress := smoothstep(.88,1.97,sling_age)
	_lift_rig(3.*progress,true)
	if progress>=.94:
		lifted = true
		yard.block(hoist.name,false)
		_lift_rig(3.,false)

func advance(delta: float,feet: Vector2) -> void:
	if crushed: return
	var truck = yard.truck
	var p: Vector2 = truck.global_position/truck.PIXELS_PER_METRE
	if is_instance_valid(truck.driver): _call_hazards(p)
	_recover_sling(delta,p)
	var under := smoothstep(47.6,50.1,p.y)*(1.-smoothstep(53.9,55.73,p.y))
	_fade_overhead(.91*under if lifted and p.x>42. else 0.)
	for d in loads:
		if d.elapsed<0.: continue
		d.elapsed += delta
		if d.landed: continue
		var t := minf(d.elapsed/d.duration,1.)
		var fall := clampf((t-.51)/.49,0.,1.)
		var f := fall*fall
		d.lamp.light_energy = .62+1.04*smoothstep(.0,.51,t)
		var shadow := d.warning.get_node("DropShadow") as Node3D
		shadow.scale = Vector3(.43+.57*f,1.,.43+.57*f)
		if d.tip:
			d.body.rotation.z = -(.08*t+.029*sin(29.*t)*(1.-f)+(PI*.5-.08)*f)
		elif d==hoist:
			_lift_rig(3.*(1.-f),true)
		else:
			d.body.visible = fall>0.
			d.body.position.y = 4.52*(1.-f)
			d.body.rotation.z = .115*(1.-f)
		if t<1.: continue
		d.landed = true
		d.lamp.light_energy = 0.
		d.warning.hide()
		yard._strike(d.box.get_center(),feet)
		if d.tip: yard.block("StandingRack",false)
		# Never materialize a solid volume around a passenger or a dismounted player.
		if truck.get_obstacle_rect().intersects(d.box) or d.box.grow(.29).has_point(feet):
			crushed = true
			truck.pinned = true
			truck.reset_motion()
			yard.get_parent().rewind = .86
			yard.update_hint(0.,"被坠物砸中",true)
			return
		yard.block(d.name,true)
		if d==hoist:
			sling_age = 0.
			lifts += 1
			if lifts>1: continue
		cleared += 1