extends RefCounted
const BLOCK = preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const CIVIL = preload("res://scripts/levels/chapter_01/lift_city_district.gd")
const M = preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const CITY = preload("res://art/h06_lift_exterior/skyline.tscn")
const AIR = preload("res://scripts/levels/chapter_01/exterior_air_traffic.gd")
const ART = preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_art.gd")
var liner = AIR.new()
var glass = []
var steel = BLOCK._solid(72.,BLOCK.Finish.STEEL)
var concrete = BLOCK._solid(17.,BLOCK.Finish.CONCRETE)
var silver = BLOCK._solid(24.,BLOCK.Finish.ZINC)
var lit = BLOCK._lamp(Color("9de3de"),2.1)
var sodium = BLOCK._lamp(Color("ffc479"),2.35)
var red = BLOCK._lamp(Color("ff3226"),4.)
var city
var rays = []
var random = RandomNumberGenerator.new()
# World-space clearances for the lower roofs. Keep their original window
# seed, material and height even when a plot has to slide past a support.
var plots:Array[Rect2]=[]
const CROSSING_X = 80.5
const UPPER_A = Vector3(30,-51,-118)
const UPPER_B = Vector3(224,-51,112)
# Span bearings straddle the lower right-of-way, including the third pier.
const PIERS = [-.333333,-.25,-.166667,-.083333,0.,.083333,.166667,.221,.333333,.416667,.5,.583333,.666667,.75,.833333,.916667]
const TRAFFIC_OFFSETS = {6:-23.,8:11.,9:-9.,10:17.,11:-26.,12:12.,13:-3.,15:-20.}
const TRAFFIC_LIFTS = {8:6.,11:12.,14:41.,16:7.}

func install(parent:Node3D):
	random.seed=1707
	city=CITY.instantiate()
	city.name=&"LowerHarbour"
	city.position=Vector3(14.,-92.,-30.)
	city.rotation.y=-.67
	parent.add_child(city)
	city.get_node("AirTraffic").hide()
	for step in CIVIL.preparation(city):step.call()
	# The harbour is well below the near shadow volume. Keep its authored
	# lighting, without drawing the whole district in every dock shadow pass.
	for part in city.find_children("*","GeometryInstance3D",true,false):
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON and (part.global_transform*part.get_aabb()).end.y < -40.:
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 8:
		var g = BLOCK._finish(true,3.+i*18.2,random.randf_range(.30,.64),i%3)
		g.set_shader_parameter(&"window_power",.94)
		glass.append(g)
	var m = M.MeshBuilder.new()
	for pair in [[43.,-66.,-48.,15.,2.8],[97.,-94.,34.,18.],[102.,-124.,67.,23.],[135.,-23.,-22.,23.],[98.,36.,11.,24.],[64.,67.,-28.,24.],[39.,-147.,71.,24.],[155.,-165.,-17.,30.],[173.,-83.,92.,29.],[136.,101.,62.,26.],[172.,82.,-20.,25.],[216.,5.,94.,31.],[191.,-36.,123.,20.]]:
		_tower(m,pair[0],pair[1],pair[2],pair[3],false,pair[4] if pair.size()>4 else 0.)
	for k in 5:
		for i in 14:
			var rad = 260.+116.*k+random.randf_range(-22.,42.)
			var a = -1.82+.245*i+random.randf_range(-.06,.06)
			_tower(m,rad*cos(a),rad*sin(a),random.randf_range(-37.,180.),random.randf_range(17.,37.))
	# Put the second deck in the alley between the 71 and 90 metre rows.
	plots.append(Rect2(CROSSING_X-2.32,-370.,4.64,478.))
	for u in PIERS:
		var pier = UPPER_A.lerp(UPPER_B,u)
		plots.append(Rect2(pier.x-1.44,pier.z-1.39,2.88,2.78))
	# Leave gaps for the lit sign and the lower deck in the original view.
	var setbacks = {
		Vector2i(3,1):Vector2(124,-134),
		Vector2i(3,2):Vector2(95,-75),
		Vector2i(5,3):Vector2(128,-60),
		Vector2i(5,4):Vector2(132,-42),
	}
	for ix in 9:
		for iz in 11:
			var site = setbacks.get(Vector2i(ix,iz),Vector2(33.+ix*19.,-115.+iz*19.))
			_tower(m,site.x,site.y,random.randf_range(-134.,-65.),random.randf_range(8.,15.),true)
	# Continue the original spans beyond the frame. Preserve the centre
	# section and its UVs so that the grazing reflections stay in place.
	_span(m,UPPER_A,UPPER_B,84)
	_span(m,UPPER_A.lerp(UPPER_B,-.36),UPPER_A,30)
	for u in PIERS:
		m.box(concrete,UPPER_A.lerp(UPPER_B,u)-Vector3.UP*60.,Vector3(2.88,120.,2.77))
	var lower_a = Vector3(CROSSING_X,-74,108)
	var lower_b = Vector3(CROSSING_X,-74,-370)
	_span(m,lower_a,lower_b,126)
	for i in 18:
		m.box(concrete,lower_a.lerp(lower_b,i/18.)-Vector3.UP*60.,Vector3(2.88,120.,2.77))
	BLOCK._mesh(parent,"Basin",m)
	# No yellow craft on the visible shipping lanes.
	var ships = []
	for i in 17:
		var x = 43.+i*7.2+TRAFFIC_OFFSETS.get(i,0.)
		var y = -19.-(i%4)*12.1 if i%3 else 2.4+i*.77
		y+=TRAFFIC_LIFTS.get(i,0.)
		var dir = 1. if i%2 else -1.
		ships.append([AIR.PANEL_VAN if i%3 else AIR.CITY_BUS,Vector3(x,y,-173.*dir),Vector3(x+31,y+2.,-47.*dir),Vector3(x+27,y+9.,51.*dir),Vector3(x-3.,y+8.,193.*dir),16.+.5*i, -i*1.48,.75])
	liner.routes=ships
	parent.add_child(liner)
	for v in [Vector3(56,-32.,-51.),Vector3(127,-23.,51.),Vector3(89.,-45.,24.)]:
		var lamp = ART._spot(parent,"CloudCutter",v,v+Vector3(30,-48,22),Color("9ac7cd"),8.,100.)
		lamp.light_energy=47.
		lamp.light_volumetric_fog_energy=3.
		rays.append(lamp)
	for v in [Vector3(59,-20.,-51.),Vector3(122,-53.,25.),Vector3(79.,-79.,11.)]:
		ART._fog(parent,"CloudFloor",v,Vector3(108.,24.,105.),.024,2.05,Color("639b9c"))
		ART._omni(parent,"VapourGlow",v+Vector3(0,1,0),Color("9bd3de") if v.y>-60 else Color("edb389"),53.,60.)

func _span(m,a:Vector3,b:Vector3,count:int):
	var sep:Vector3=(b-a).normalized().cross(Vector3.UP)*2.16
	m.bar(steel,a,b,4.31)
	for side in [-1,1]:
		var p = a+sep*side+Vector3.UP*1.52
		m.bar(silver,p,p+b-a,.28)
		for i in count:
			var c = p+(b-a)*(float(i)/count)
			m.bar(lit if side>0 else sodium,c,c+(b-a)*(.42/count),.126)

func _clear(plot:Rect2) -> bool:
	for occupied in plots:
		if plot.intersects(occupied):return false
	return true

func _fit(plot:Rect2) -> Rect2:
	# Keep the parapets and rooftop trim clear as well as the glass walls.
	var test = plot.grow(1.65)
	if _clear(test):return plot
	for metres in range(1,80):
		for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN,Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
			var slide = dir*metres
			if _clear(Rect2(test.position+slide,test.size)):
				return Rect2(plot.position+slide,plot.size)
	push_error("No free roof plot in the harbour")
	return plot

func _tower(m,x:float,z:float,top:float,w:float,infill=false,antenna=0.):
	var d = w*random.randf_range(.71,1.19)
	var lot = Rect2(x-w*.5,z-d*.5,w,d)
	if infill:
		lot=_fit(lot)
		x=lot.get_center().x
		z=lot.get_center().y
	plots.append(lot)
	var y = (top-194.)*.5
	var h = top+194.
	var i = random.randi()%8
	var p = Vector3(x,y,z)
	m.box(glass[i],p,Vector3(w,h,d))
	var f = Vector3(x,top,z)
	for side in [-1.,1.]:
		var r = p+Vector3(w*.49*side,0,0)
		m.box(steel,r,Vector3(.76,h+1.,d+1.0))
		m.box(silver,r+Vector3(0,0,d*.5),Vector3(.19,h+1.1,1.5))
		if i%3==1:m.box(steel,p+Vector3(w*.23*side,0,d*.5),Vector3(.84,h,1.35))
	for j in 3:
		var yy = top-1.1-j*w*.84
		m.box(steel,Vector3(x,yy,z),Vector3(w+1.1,1.33,d+1.4))
		if (j+i)%3==1:
			m.box(sodium if i%2 else lit,Vector3(x,yy+.73,z),Vector3(w+1.18,.109,d+1.48))
	m.box(concrete,f+Vector3(0,.6,0),Vector3(w*.73,2.4,d*.55))
	m.box(steel,f+Vector3(.12*w,2.51,0),Vector3(w*.34,2.17,d*.4))
	for j in 4:
		var q = f+Vector3(-.22*w,(2.4+j)*.66,d*(.12-j*.093))
		m.cylinder(steel,q,.29,2.7)
		m.cylinder(silver,q+Vector3.UP*2.5,.41,.19)
	var beacon = f+Vector3(.18*w,2.5,0)
	var height = antenna if antenna>0. else w*.51
	m.cylinder(silver,beacon,.105,height)
	m.box(red,beacon+Vector3.UP*height,Vector3(.25,.39,.25))

func tick(t):
	liner.set_time(t)
	for i in rays.size():
		var r = rays[i]
		r.look_at(r.position+Vector3(27.*cos(t*.41+i*2),36,26*sin(t*.41+i*2)))
