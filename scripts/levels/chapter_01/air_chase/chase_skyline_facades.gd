extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const WINDOWS := preload("res://scripts/levels/chapter_01/air_chase/chase_skyline_glazing.gdshader")
const DISTRICT_LIGHTING := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")

enum { FINNED, RIBBON, MECHANICAL, APARTMENTS }

const GLAZING := ["skyline_fins", "skyline_ribbons", "skyline_plant", "skyline_apartments"]
const PROFILES := [
	["27323b", "d1dddc", Vector4(5.30,.17,.83,.35), 1.63, .52],
	["30383e", "d2e0e2", Vector4(4.66,.48,.82,.465), 2.30, .58],
	["272c30", "b4cfcd", Vector4(6.47,.56,.78,.423), 2.54, .46],
	["372f2b", "fad7ab", Vector4(3.96,.24,.80,.322), 2.08, .46],
]

static func add_finishes(g: SET, circuit_length: float) -> void:
	for kind in PROFILES.size():
		var profile: Array = PROFILES[kind]
		var glass := ShaderMaterial.new()
		glass.shader = WINDOWS
		glass.set_shader_parameter(&"night_glass", Color(profile[0]))
		glass.set_shader_parameter(&"interior_light", Color(profile[1]))
		glass.set_shader_parameter(&"floor_layout", profile[2])
		glass.set_shader_parameter(&"bay_width", profile[3])
		glass.set_shader_parameter(&"occupancy", profile[4])
		glass.set_shader_parameter(&"mechanical", kind==MECHANICAL)
		glass.set_shader_parameter(&"circuit_length", circuit_length)
		glass.set_shader_parameter(&"district_light", DISTRICT_LIGHTING.profile())
		g.surfaces[GLAZING[kind]] = glass

static func build(g: SET, frame: Transform3D, extent: float, height: Vector2,
		kind: int, seed: int) -> void:
	var span := height.y-height.x
	if span<3.2 or extent<4.05:
		return
	var mirror := -1.0 if posmod(seed, 2)==0 else 1.0
	var band := lerpf(height.x,height.y,.37+float(posmod(seed,5))*.074)
	match kind:
		FINNED:
			for bay: Vector2 in [Vector2(-.31,.155), Vector2(-.067,.184), Vector2(.278,.214)]:
				var x := bay.x*extent*mirror
				var sill := height.x+span*(.08 if bay.x>0.0 else .0)
				_window(g,frame,Vector2(x,bay.y*extent),Vector2(sill,height.y),kind)
				for edge in [-1.0,1.0]:
					_part(g,frame,"tower_bronze",Vector3(x+edge*(bay.y*extent*.50+.048),(sill+height.y)*.50,.20),Vector3(.16,height.y-sill,.40))
			_part(g,frame,"tower_slate",Vector3(.092*extent*mirror,(height.x+height.y)*.50,.21),Vector3(extent*.091,span,.42))
		RIBBON:
			var primary := Vector2(-.110*extent*mirror,.573*extent)
			var secondary := Vector2(.316*extent*mirror,.167*extent)
			if span>16.0:
				_window(g,frame,primary,Vector2(height.x,band-1.12),kind)
				_window(g,frame,primary,Vector2(band+1.29,height.y),kind)
				_part(g,frame,"tower_bronze",Vector3(primary.x,band,.225),Vector3(primary.y+.33,2.39,.415))
			else:
				_window(g,frame,primary,height,kind)
			_window(g,frame,secondary,Vector2(height.x+span*.137,height.y),FINNED)
			_part(g,frame,"tower_bronze",Vector3(.223*extent*mirror,(height.x+height.y)*.50,.20),Vector3(.068*extent,span,.40))
		APARTMENTS:
			for column: Vector2 in [Vector2(-.308,.177),Vector2(-.074,.157),Vector2(.216,.258)]:
				_window(g,frame,Vector2(column.x*extent*mirror,column.y*extent),height,kind)
			if span>12.0:
				var sill := (floorf(band/3.96)+.14)*3.96
				if sill>height.x and sill<height.y:
					_part(g,frame,"tower_limestone",Vector3(.052*extent*mirror,sill,.252),Vector3(extent*.726,.46,.50))
		MECHANICAL:
			_window(g,frame,Vector2(-.239*extent*mirror,.264*extent),height,kind)
			_window(g,frame,Vector2(.159*extent*mirror,.384*extent),Vector2(height.x+span*.09,height.y),kind)
			if span>12.0:
				_plant_deck(g,frame,.078*extent*mirror,band,.62*extent,minf(5.3,span*.23))

static func _plant_deck(g: SET, frame: Transform3D, x: float, y: float, width: float, rise: float) -> void:
	_part(g,frame,"black",Vector3(x,y,.159),Vector3(width,rise,.312))
	for side in [-1.0,1.0]:
		_part(g,frame,"tower_bronze",Vector3(x,y+side*rise*.48,.274),Vector3(width+.32,.29,.48))
	for i in 3:
		var duct := x+(float(i)-1.0)*width*.30
		_part(g,frame,"signal_steel",Vector3(duct,y,.28),Vector3(width*.071,rise-.34,.33))
	_part(g,frame,"waymark",Vector3(x-width*.29,y-rise*.35,.357),Vector3(.76,.083,.12))

static func plant_gallery(g: SET, frame: Transform3D, bay: Vector3, seed: int) -> void:
	var plant_front := -bay.z*.66
	var beam := bay.y*.15
	_part(g,frame,"tower_bronze",Vector3(0,bay.y-beam*.5,.15),Vector3(bay.x+.78,beam,.70))
	_part(g,frame,"chase_steel",Vector3(0,-.11,-bay.z*.47),Vector3(bay.x+.64,.25,bay.z+.43))
	_part(g,frame,"black",Vector3(0,bay.y*.41,-bay.z+.14),Vector3(bay.x-.36,bay.y*.77,.29))
	_part(g,frame,"chase_steel",Vector3(0,bay.y*.49,-bay.z*.53),Vector3(bay.x-.22,.32,bay.z*.41))
	var kit_count := 2+posmod(seed,2)
	for i in kit_count:
		var pitch := bay.x/float(kit_count)
		var x := (float(i)+.50-float(kit_count)*.50)*pitch
		var rise := bay.y*(.50+.11*float(posmod(seed+i,3)))
		_part(g,frame,"signal_steel",Vector3(x,rise*.5,plant_front-.25),Vector3(pitch*.76,rise,1.03))
		for vane in range(1,5):
			_part(g,frame,"tower_bronze",Vector3(x,rise*(.30+vane*.13),plant_front+.31),Vector3(pitch*.68,.21,.26))
		_part(g,frame,"service_lens",Vector3(x,rise*.16,plant_front+.34),Vector3(pitch*.41,.095,.12))
	var rail_end := bay.x*.47
	g.rail(frame*Vector3(-rail_end,.02,-.93),frame*Vector3(rail_end,.02,-.93),4)
	_part(g,frame,"waymark",Vector3(0,bay.y-beam-.18,-bay.z*.39),Vector3(bay.x*.55,.11,.27))

static func _window(g: SET, frame: Transform3D, panel: Vector2, height: Vector2, kind: int) -> void:
	var rise := height.y-height.x
	if rise<1.45:
		return
	var center := Vector3(panel.x,(height.x+height.y)*.50,.154)
	_part(g,frame,"black",center-Vector3.BACK*.083,Vector3(panel.y+.12,rise+.09,.137))
	g.piece(g.pane_mesh,GLAZING[kind],frame*center,Vector3(panel.y,rise,1.0),frame.basis)

static func _part(g: SET, frame: Transform3D, finish: String, at: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*at,size,frame.basis)
