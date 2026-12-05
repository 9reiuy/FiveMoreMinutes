extends RefCounted
## The exchange and harbour control use the inclined lift district's swept floor
## plates. Each step joins the outer wall to the actual soffit or terrace behind it.
const DISTRICT := preload("res://scripts/levels/chapter_01/lift_landmark_district.gd")
const ART := preload("res://scripts/levels/chapter_01/warehouse_art.gd")
const FINISHES := preload("res://scripts/story/red_sea_building_facades.gd")
const PORT_GLASS := preload("res://shaders/preview/red_sea_port_glass.gdshader")
const EXCHANGE_VIEW := preload("res://art/story/chapter1/red_sea/exchange_reflection.res")
const DISPATCH_VIEW := preload("res://art/story/chapter1/red_sea/dispatch_reflection.res")

static func _offices(label: String, address: float, occupancy: float, power: float, pitch: float, kind: int, surroundings: Texture2D) -> ShaderMaterial:
	var finish := ShaderMaterial.new()
	finish.resource_name = label
	finish.shader = PORT_GLASS
	finish.set_shader_parameter(&"cladding",DISTRICT.SCANS)
	finish.set_shader_parameter(&"occupancy",occupancy)
	finish.set_shader_parameter(&"address",address)
	finish.set_shader_parameter(&"window_type",kind)
	finish.set_shader_parameter(&"window_power",power)
	finish.set_shader_parameter(&"floor_pitch",pitch)
	finish.set_shader_parameter(&"harbor_reflection",surroundings)
	finish.set_shader_parameter(&"reflection_strength",3.2)
	return finish

static func _sweep(frame: ART.MeshBuilder) -> DISTRICT.Tower:
	var shell := DISTRICT.Tower.new()
	shell.frame = frame
	return shell

static func _install(parent: Node3D, label: String, site: Vector3, frame: ART.MeshBuilder) -> void:
	var built := MeshInstance3D.new()
	built.name = label
	built.mesh = frame.bake()
	built.position = site
	parent.add_child(built)

static func exchange(parent: Node3D, site: Vector3, h: float) -> void:
	var frame := ART.MeshBuilder.new()
	var steel := FINISHES.coated_sheet("Weathered exchange steel and roof felt", Color("#596971"))
	var desk := _offices("Port authority offices",29.,.39,2.0,3.2,2,EXCHANGE_VIEW)
	var archive := _offices("Records wing punched bays",13.,.49,1.65,3.2,1,EXCHANGE_VIEW)
	var loggia := _offices("Sheltered exchange galleries",7.,.32,2.55,3.2,2,EXCHANGE_VIEW)
	var podium := _sweep(frame)
	var base := Vector2(4.,-2.)
	var lot := Vector2(61.,43.)
	podium.section(base,lot,6.,-2.,steel)
	podium.section(base,lot,6.,h*.16,archive)
	podium.section(base,lot-Vector2(4.1,5.3),5.,h*.17,steel)
	podium.section(base,lot-Vector2(4.1,5.3),5.,h*.251,desk)
	podium.section(base,lot-Vector2(3.1,4.7),5.,h*.254,steel)
	podium.close(base,steel)

	# A narrow service spine meets both wings at the back. From the quay the
	# slot between them is six metres deep even at the narrowest transfer floor.
	var core := _sweep(frame)
	var back := Vector2(-9.,-8.0)
	core.section(back,Vector2(11.6,15.),2.2,h*.25,steel)
	core.section(back,Vector2(11.6,15.),2.2,h*.864,steel)
	core.close(back,steel)
	var shaft := _sweep(frame)
	var centre := Vector2(5.4,-1.15)
	var floorplate := Vector2(27.7,38.)
	shaft.section(centre,floorplate,6.1,h*.251,steel)
	shaft.section(centre,floorplate,6.1,h*.491,desk)
	for band: Vector2 in [Vector2(.491,.532),Vector2(.822,.853)]:
		var pocket := Vector2(2.3,4.8)
		shaft.section(centre-Vector2(.4,1.5),floorplate-pocket*2.,3.9,h*band.x+.37,steel)
		shaft.section(centre-Vector2(.4,1.5),floorplate-pocket*2.,3.9,h*band.y-.64,loggia)
		shaft.section(centre,floorplate,6.1,h*band.y,steel)
		shaft.section(centre,floorplate,6.1,h*(.822 if band.x<.6 else .955),desk)
		for x: float in [-4.2,6.8,15.6]:
			var low := h*band.x
			var high := h*band.y
			frame.box(steel,Vector3(x,(low+high)*.5,14.9),Vector3(.69,high-low+1.,.83))
	var crown := centre+Vector2(-.8,-2.1)
	shaft.section(crown,Vector2(25.8,33.6),5.5,h*.96,steel)
	shaft.section(crown,Vector2(25.8,33.6),5.5,h+.41,steel)
	shaft.close(crown,steel)
	# Flush lift plant, with a short pitched weather hood at the back of the roof.
	var plant := _sweep(frame)
	var roof := crown+Vector2(1.2,-4.)
	plant.section(roof,Vector2(11.8,18.4),2.3,h+.20,steel)
	plant.section(roof,Vector2(11.8,18.4),2.3,h+5.3,steel)
	plant.section(roof,Vector2(10.1,16.1),1.9,h+6.45,steel)
	plant.close(roof,steel)
	var west := _sweep(frame)
	var wing := Vector2(-18.7,-3.9)
	west.section(wing,Vector2(14.8,33.),4.1,h*.251,steel)
	west.section(wing,Vector2(14.8,33.),4.1,h*.625,archive)
	var head := wing+Vector2(1.1,-3.1)
	west.section(head,Vector2(12.2,24.6),3.5,h*.629,steel)
	west.section(head,Vector2(12.2,24.6),3.5,h*.863,desk)
	west.section(head,Vector2(12.4,24.9),3.6,h*.867,steel)
	west.section(head,Vector2(12.4,24.9),3.6,h*.886,steel)
	west.close(head,steel)
	# The back-office wing steps down toward the cranes.
	var annex := _sweep(frame)
	var east := Vector2(24.8,-10.9)
	annex.section(east,Vector2(18.2,20.1),2.7,h*.25,steel)
	annex.section(east,Vector2(18.2,20.1),2.7,h*.506,archive)
	var lean := east+Vector2(-1.6,-1.7)
	annex.section(lean,Vector2(14.4,16.2),2.4,h*.51,steel)
	annex.section(lean,Vector2(14.4,16.2),2.4,h*.674,desk)
	annex.section(lean,Vector2(14.6,16.5),2.5,h*.68,steel)
	annex.close(lean,steel)
	# The beacon has a service balcony with a slab extending back into the core.
	frame.box(steel,Vector3(-5.9,h-1.48,13.65),Vector3(5.2,.62,5.8))
	_install(parent,"PortExchangeWings",site,frame)

static func dispatch(parent: Node3D, site: Vector3, h: float) -> void:
	var frame := ART.MeshBuilder.new()
	var casing := FINISHES.coated_sheet("Harbour control steel", Color("#485c68"))
	var watch := _offices("Harbour controllers' watch floor",46.,.31,2.6,2.85,2,DISPATCH_VIEW)
	var ops := _offices("Port traffic signal room",11.,.43,2.0,3.05,2,DISPATCH_VIEW)
	ops.set_shader_parameter("night_watch", true)
	var shell := _sweep(frame)
	var root := Vector2(3.3,0.)
	var head := Vector2(-1.3,.8)
	var wing := Vector2(34.5,25.8)
	shell.section(root,Vector2(18.6,19.6),3.2,h*.694,casing)
	shell.section(root,Vector2(18.6,19.6),3.2,h*.751,casing)
	shell.section(head,wing,5.1,h*.795,casing)
	shell.section(head,wing,5.1,h*.811,casing)
	# Wrap-around public watch balcony. The glass returns into the structure;
	# the projecting deck, corner posts and side beams remain outside it.
	var inset := head+Vector2(1.8,-1.1)
	var inside := wing-Vector2(7.9,7.2)
	shell.section(inset,inside,3.6,h*.816,casing)
	shell.section(inset,inside,3.6,h*.876,watch)
	shell.section(head,wing+Vector2(.24,.60),5.35,h*.885,casing)
	shell.section(head,wing+Vector2(.24,.60),5.35,h*.893,casing)
	var cab := head+Vector2(1.9,-1.6)
	shell.section(cab,Vector2(26.2,20.4),3.6,h*.899,casing)
	shell.section(cab,Vector2(26.2,20.4),3.6,h*.96,ops)
	shell.section(cab,Vector2(27.1,21.4),3.75,h*.969,casing)
	shell.section(cab,Vector2(27.1,21.4),3.75,h*.983,casing)
	shell.close(cab,casing)
	var box := _sweep(frame)
	var service := cab+Vector2(-1.1,-2.8)
	box.section(service,Vector2(17.5,11.2),1.2,h*.982,casing)
	box.section(service,Vector2(17.5,11.2),1.2,h+1.8,casing)
	box.close(service,casing)
	for x:float in [-14.4,-7.0,5.8,11.4]:
		frame.box(casing,Vector3(x,h*.85,12.2),Vector3(.62,h*.083,.83))
	for z:float in [-7.1,1.75,8.9]:
		frame.box(casing,Vector3(-17.1,h*.85,z),Vector3(.75,h*.079,.62))
	for x:float in [-11.6,5.4]:
		frame.bar(casing,Vector3(x*.55+2.,h*.73,5.2),Vector3(x,h*.797,11.8),1.15)
	_install(parent,"HarbourControlGalleries",site,frame)
