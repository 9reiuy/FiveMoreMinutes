extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const SCATTER := preload("res://scripts/levels/chapter_01/air_chase/chase_light_scatter.gd")
const DISTRICT_LIGHTING := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const FRONTAGES := preload("res://scripts/levels/chapter_01/air_chase/chase_frontages.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const FOUNDATION := preload("res://scripts/levels/chapter_01/air_chase/chase_market_foundation.gd")
const UTILITY_CROSSINGS := preload("res://scripts/levels/chapter_01/air_chase/chase_utility_crossings.gd")
const DISPLAY := preload("res://scripts/levels/chapter_01/air_chase/chase_display.gdshader")
const STREET_SIGNS := preload("res://scripts/levels/chapter_01/air_chase/chase_street_signs.gd")
const POSTERS := preload("res://art/chapter18_air_chase/commercial_adverts.png")
const MARKET_POSTERS := preload("res://art/chapter18_air_chase/market_campaigns.png")
const ARCHIVE_POSTERS := preload("res://art/chapter18_air_chase/media_district_campaigns.png")
const MARKET_REGIONS := [Rect2(0,168,768,432),Rect2(768,168,768,432),
	Rect2(160,768,448,768),Rect2(928,768,448,768),
	Rect2(0,1720,896,504),Rect2(958,1536,548,960)]
const ARCHIVE_REGIONS := [Rect2(32,24,864,486),Rect2(952,24,864,486),
	Rect2(232,566,528,900),Rect2(1088,566,528,900)]
const MARKET_FIRST := 4
const ARCHIVE_FIRST := 10

enum Cabinet { CLASSIC, WIDE, PORTRAIT, NARROW, POSTER }
const CABINET_ASPECT := [3.0/2.0,16.0/9.0,448.0/768.0,548.0/960.0,528.0/900.0]

const AMBER := Color("ffc285")
const ICE := Color("9fe1de")
# Backlight, spill color and frame finish follow the printed campaign colors.
const BILLBOARDS := [
	[1.40,"ff4c44","ad_coral"],
	[1.42,"f8d838","neon_amber"],
	[1.76,"38d8ff","waymark"],
	[1.82,"38e8ff","waymark"],
	[1.42,"ff9ec8","neon_rose"],
	[1.86,"ff44b8","neon_rose"],
	[1.42,"ff8832","neon_amber"],
	[1.66,"c82848","neon_rose"],
	[1.40,"2ceeff","ad_aqua"],
	[1.84,"9bbfc6","waymark"],
	[1.72,"6ad8ff","ad_aqua"],
	[1.86,"ff38a8","neon_rose"],
	[1.68,"ff8c38","neon_amber"],
	[1.74,"b87aff","neon_rose"],
]

class BillboardProgram:
	var surface: ShaderMaterial
	var lamps: Array[SpotLight3D] = []
	var start_color: Color
	var next_color: Color
	var power: Vector2
	var seconds: float
	var phase: float
	var blend := -1.0

	func present(elapsed: float) -> void:
		var time := fposmod(elapsed+phase,seconds*2.0)
		var fade := 1.25
		var mix_value := smoothstep(seconds-fade,seconds,time)*(1.0-smoothstep(seconds*2.0-fade,seconds*2.0,time))
		if absf(blend-mix_value)<.0008:
			return
		blend = mix_value
		surface.set_shader_parameter(&"broadcast_mix",blend)
		surface.set_shader_parameter(&"backlight",lerpf(power.x,power.y,blend))
		var tint := start_color.lerp(next_color,blend)
		for lamp in lamps:
			lamp.light_color = tint

static func add_finishes(g: SET) -> void:
	var market := g.surfaces.market_paving as ShaderMaterial
	market.set_shader_parameter(&"wet_sheen",.37)
	var paving := market.duplicate() as ShaderMaterial
	paving.set_shader_parameter(&"wet_sheen",.92)
	paving.set_shader_parameter(&"project_world",true)
	paving.set_shader_parameter(&"circuit_length",ROUTE.LOOP_LENGTH)
	paving.set_shader_parameter(&"paving_tint",Color("92959b"))
	g.surfaces.arcade_paving = paving
	market.set_shader_parameter(&"service_wear",.83)
	var apron := market.duplicate() as ShaderMaterial
	apron.set_shader_parameter(&"paving_tint",Color("c5c4bf"))
	apron.set_shader_parameter(&"wet_sheen",.49)
	apron.set_shader_parameter(&"service_wear",.98)
	g.surfaces.market_apron = apron
	var dampness := {"chase_steel":.53,"signal_steel":.37,"plant_sill":.48,"roof_flashing":.63,"roof_zinc":.56}
	for name: String in dampness:
		(g.surfaces[name] as ShaderMaterial).set_shader_parameter(&"dampness",dampness[name])
	var closed := (g.surfaces.plant_glass as ShaderMaterial).duplicate() as ShaderMaterial
	closed.set_shader_parameter(&"interior_gain",.34)
	closed.set_shader_parameter(&"after_hours",true)
	g.surfaces.closed_upper_glass = closed
	for side: String in ["amber","ice"]:
		var window := (g.surfaces.plant_glass as ShaderMaterial).duplicate() as ShaderMaterial
		window.set_shader_parameter(&"shop_lighting",true)
		window.set_shader_parameter(&"shop_tint",AMBER if side=="amber" else ICE)
		g.surfaces["arcade_glass_"+side] = window
		var upper := window.duplicate() as ShaderMaterial
		upper.set_shader_parameter(&"interior_gain",.32 if side=="amber" else .25)
		upper.set_shader_parameter(&"shop_occupancy",.53)
		g.surfaces["upper_glass_"+side] = upper
		var passage := window.duplicate() as ShaderMaterial
		passage.set_shader_parameter(&"interior_gain",.62 if side=="amber" else .48)
		passage.set_shader_parameter(&"shop_occupancy",.81)
		g.surfaces["passage_glass_"+side] = passage
	for id in BILLBOARDS.size():
		var display := ShaderMaterial.new()
		display.shader = DISPLAY
		var atlas := _poster_atlas(id)
		var area := _poster_region(id)
		display.set_shader_parameter(&"poster_atlas",atlas)
		display.set_shader_parameter(&"poster_region",_atlas_region(area,atlas))
		display.set_shader_parameter(&"phosphor_grid",(area.size*.102).round())
		display.set_shader_parameter(&"backlight",BILLBOARDS[id][0])
		g.surfaces["arcade_display_%d" % id] = display

static func display_size(campaign: int, width_limit: float, height_limit: float) -> Vector2:
	var pixels := _poster_region(campaign).size
	return _size_for_aspect(pixels.x/pixels.y,width_limit,height_limit)

static func cabinet_size(cabinet: int, width_limit: float, height_limit: float) -> Vector2:
	return _size_for_aspect(CABINET_ASPECT[cabinet],width_limit,height_limit)

static func _size_for_aspect(aspect: float, width_limit: float, height_limit: float) -> Vector2:
	var width := minf(width_limit,height_limit*aspect)
	return Vector2(width,width/aspect)

static func _poster_region(campaign: int) -> Rect2:
	if campaign>=ARCHIVE_FIRST:
		return ARCHIVE_REGIONS[campaign-ARCHIVE_FIRST]
	if campaign>=MARKET_FIRST:
		return MARKET_REGIONS[campaign-MARKET_FIRST]
	var cell := POSTERS.get_size()*.50
	return Rect2(Vector2(campaign%2,floorf(float(campaign)*.5))*cell,cell)

static func _poster_atlas(campaign: int) -> Texture2D:
	if campaign>=ARCHIVE_FIRST:
		return ARCHIVE_POSTERS
	return MARKET_POSTERS if campaign>=MARKET_FIRST else POSTERS

static func _atlas_region(area: Rect2, atlas: Texture2D) -> Vector4:
	var origin := area.position/atlas.get_size()
	var extent := area.size/atlas.get_size()
	return Vector4(origin.x,origin.y,extent.x,extent.y)

static func _poster_fit(campaign: int, size: Vector2) -> Vector2:
	var art := _poster_region(campaign).size
	var ratio := (size.x*art.y)/(size.y*art.x)
	return Vector2(maxf(1.0,ratio),maxf(1.0,1.0/ratio))

static func display_finish(g: SET, campaign: int, size: Vector2, elevation := 0.0) -> String:
	var base := "arcade_display_%d" % campaign
	var fit := _poster_fit(campaign,size)
	var power := DISTRICT_LIGHTING.display_power(elevation)
	if fit.is_equal_approx(Vector2.ONE) and is_equal_approx(power,1.0):
		return base
	var finish := "%s_%d" % [base,roundi(size.x/size.y*10000.0)]
	if not is_equal_approx(power,1.0):
		finish += "_power_%d" % roundi(power*100.0)
	if not g.surfaces.has(finish):
		var screen := (g.surfaces[base] as ShaderMaterial).duplicate() as ShaderMaterial
		screen.set_shader_parameter(&"poster_fit",fit)
		screen.set_shader_parameter(&"backlight",float(BILLBOARDS[campaign][0])*power)
		g.surfaces[finish] = screen
	return finish

static func illuminated_display(g: SET, wall: Transform3D, size: Vector2, campaign: int,
		clearance := .76, tilt := 0.0, alternate := -1, spill_scale := 1.0) -> BillboardProgram:
	var power := DISTRICT_LIGHTING.display_power(wall.origin.y)
	spill_scale *= power
	var frame := wall.translated_local(Vector3(0,0,clearance+sin(absf(tilt))*size.x*.50))
	frame.basis = frame.basis.rotated(Vector3.UP,tilt)
	_part(g,frame,"signal_steel",Vector3(0,0,.21),Vector3(size.x+.40,size.y+.39,.58))
	_part(g,frame,"plant_sill",Vector3(0,0,.49),Vector3(size.x+.17,size.y+.12,.10))
	var program: BillboardProgram
	var finish := display_finish(g,campaign,size,wall.origin.y)
	var face := frame*Vector3(0,0,.551)
	var dimensions := Vector3(size.x,size.y,1.0)
	if alternate<0:
		g.piece(g.pane_mesh,finish,face,dimensions,frame.basis)
	else:
		var screen := g.fixture_lens(g.pane_mesh,finish,face,dimensions,frame.basis)
		screen.name = "BroadcastScreen"
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surface := screen.material_override.duplicate() as ShaderMaterial
		screen.material_override = surface
		var atlas := _poster_atlas(alternate)
		surface.set_shader_parameter(&"alternate_atlas",atlas)
		surface.set_shader_parameter(&"alternate_region",_atlas_region(_poster_region(alternate),atlas))
		surface.set_shader_parameter(&"alternate_fit",_poster_fit(alternate,size))
		program = BillboardProgram.new()
		program.surface = surface
		program.start_color = Color(BILLBOARDS[campaign][1])
		program.next_color = Color(BILLBOARDS[alternate][1])
		program.power = Vector2(float(BILLBOARDS[campaign][0]),float(BILLBOARDS[alternate][0]))*power
		var address := fposmod(-wall.origin.z,ROUTE.LOOP_LENGTH)
		program.seconds = 9.0+fposmod(address*.082,6.0)
		program.phase = fposmod(address*.291,program.seconds*2.0)
		_display_light(g,frame,size,program,spill_scale)
	var trim: String = BILLBOARDS[campaign][2]
	for offset: float in [-.5,.5]:
		var edge := Vector3(size.x*offset,0,.563)
		_part(g,frame,trim,edge,Vector3(.088,size.y+.025,.073))
		var mount := Vector3(size.x*offset*.81,-size.y*.5-.15,0)
		var anchor := Vector3(mount.x*cos(tilt),mount.y-.76,-.11)
		g.rod("chase_steel",frame*(mount+Vector3.BACK*.25),wall*anchor,.18)
		if not is_zero_approx(tilt):
			var tie := Vector3(mount.x,size.y*.22,.13)
			var attachment := Vector3(tie.x*cos(tilt),tie.y+.28,-.09)
			_part(g,wall,"plant_sill",attachment+Vector3.BACK*.17,Vector3(.39,.67,.34))
			g.rod("signal_steel",frame*tie,wall*attachment,.24)
	if size.y>size.x:
		var feed := Vector3(size.x*.48,size.y*.22,.018)
		_part(g,frame,"plant_sill",feed+Vector3.BACK*.033,Vector3(.43,1.22,.27))
		g.rod("signal_steel",frame*feed,wall*(feed+Vector3.UP*.62),.137)
		_part(g,frame,"signal_steel",feed-Vector3.UP*.97,Vector3(.22,.52,.14))
	g.fixture_lens(g.box_mesh,trim,frame*Vector3(0,-size.y*.5-.066,.562),
		Vector3(size.x*.65,.069,.085),frame.basis)
	# Two area-light samples for the wide face and the reflected spill down the facade.
	var color := Color(BILLBOARDS[campaign][1])
	var lumens := maxf(14.6,sqrt(size.x*size.y)*2.02)
	for side: float in [-.25,.25]:
		var at := frame*Vector3(size.x*side,-size.y*.50-.12,1.58)
		var target := wall*Vector3(size.x*side*2.2,-size.y*.50-(4.74 if side<0.0 else 2.52),.18)
		var out_into_air := side>0.0 and size.x>=7.0 and program==null
		if out_into_air:
			target = frame*Vector3(size.x*.57,-size.y*.50-7.37,14.6)
		var spill := LIGHTING._wash(g.root,"PanelSpill",at,target,color,
			lumens*(1.28 if out_into_air else 1.0)*spill_scale,26.0 if out_into_air else 17.8,
			52.0 if out_into_air else 60.0,(1.61 if out_into_air else 1.04)*spill_scale)
		spill.spot_attenuation = 1.32
		spill.distance_fade_enabled = true
		spill.distance_fade_begin = 104.0
		spill.distance_fade_length = 40.0
		if program!=null:
			program.lamps.append(spill)
	return program

static func _display_light(g: SET, frame: Transform3D, size: Vector2, program: BillboardProgram, spill_scale: float) -> void:
	# The screen's spill crosses the open air and catches the exposed steel ahead of its face.
	var area := sqrt(size.x*size.y)
	var at := Vector3(0,-size.y*.12,1.04)
	var ahead := Vector3.BACK*minf(18.3,10.5+area*.61)
	var target := ahead+Vector3(size.x*.21,-size.y*.48,0)
	var cast_shadow := size.x>=9.8
	var lamp := LIGHTING._wash(g.root,"BroadcastReflectedLight",frame*at,frame*target,
		program.start_color,(13.8+area*3.06)*spill_scale,minf(37.0,18.9+area*1.16),54.0,2.20*spill_scale,cast_shadow)
	lamp.spot_attenuation = 1.38
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 114.0
	lamp.distance_fade_shadow = 52.0
	lamp.distance_fade_length = 31.0
	program.lamps.append(lamp)
	SCATTER.add(lamp,"BroadcastScatteredLight",frame*target,Vector2(size.x+4.6,size.y*.68+5.2),
		.038*spill_scale,Color("c3d0da"),Vector2(.25,.15))

static func pipe_crossing(g: SET, left: Vector3, right: Vector3, rose: bool) -> void:
	var span := right-left
	var frame := Transform3D(Basis.looking_at(span.normalized(),Vector3.UP,true),(left+right)*.5)
	var length := span.length()
	for side: float in [-1.0,1.0]:
		var x := side*1.28
		_part(g,frame,"signal_steel",Vector3(x,-.81,0),Vector3(.21,.29,length))
		_part(g,frame,"signal_steel",Vector3(x,.69,0),Vector3(.22,.31,length))
		for bay in 8:
			var z := (float(bay)/8.0-.5)*length
			var step := length/8.0
			var s := frame*Vector3(x,-.82,z)
			g.rod("chase_steel",s,frame*Vector3(x,.70,z+step),.17)
			g.rod("chase_steel",s,frame*Vector3(x,.70,z),.15)
	for height: float in [-.28,.24]:
		g.rod("plant_oxide",frame*Vector3(-.19,height,-length*.5),frame*Vector3(-.19,height,length*.5),.56)
		g.rod("plant_sill",frame*Vector3(.71,height,-length*.5),frame*Vector3(.71,height,length*.5),.21)
	for at: Vector3 in [left,right]:
		g.box("plant_oxide",at-Vector3.UP*.43,Vector3(1.51,1.81,2.98))
	for end: float in [-1.0,1.0]:
		var at := frame*Vector3(.16,-.80,end*length*.328)
		_part(g,frame,"neon_rose" if rose else "waymark",Vector3(.16,-.82,end*length*.328),Vector3(.56,.10,.93))
		LIGHTING._wash(g.root,"TrussPractical",at-Vector3.UP*.10,at+Vector3(0,-9.3,-4.2),
			Color("de8ca3") if rose else Color("9ec6ef"),6.6,16.0,40.0,.51)


static func service_span(g: SET, left: Vector3, right: Vector3, warm: bool) -> void:
	var span := right-left
	var frame := Transform3D(Basis.looking_at(span.normalized(),Vector3.UP,true),(left+right)*.5)
	var length := span.length()
	var bays := maxi(4,roundi(length/4.2))
	var pitch := length/float(bays)
	for side: float in [-1.0,1.0]:
		var x := side*1.83
		_part(g,frame,"signal_steel",Vector3(x,-.29,0),Vector3(.26,.43,length+.40))
		_part(g,frame,"tower_bronze",Vector3(x,1.41,0),Vector3(.26,.22,length+.40))
		for bay in bays:
			var z := float(bay)*pitch-length*.50
			var lower := frame*Vector3(x,-.18,z)
			var top := frame*Vector3(x,1.43,z)
			g.rod("chase_steel",lower,top,.132)
			g.rod("chase_steel",lower,frame*Vector3(x,1.42,z+pitch),.12)
			g.rod("tower_bronze",top,frame*Vector3(x,-.15,z+pitch),.079)
			if (bay+int(warm))%3==0:
				_part(g,frame,"plant_sill",Vector3(x-side*.28,.68,z+pitch*.47),Vector3(.53,1.37,pitch*.88))
	for band in 2:
		var x := -.53+float(band)*.78
		g.rod("tower_bronze",frame*Vector3(x,.49,-length*.50),frame*Vector3(x,.49,length*.50),.59+.19*float(band))
	for axis: float in [-.39,-.18,.06,.32]:
		var z := axis*length
		_part(g,frame,"signal_steel",Vector3(0,-.33,z),Vector3(3.82,.41,.52))
		_part(g,frame,"roof_flashing",Vector3(0,.90,z),Vector3(2.29,1.32,1.28))
		_part(g,frame,"neon_amber" if warm else "waymark",Vector3(-.92,-.59,z),Vector3(.22,.108,.75))
	for end: float in [-1.0,1.0]:
		var bearing := Vector3(0,.15,end*(length*.50-.22))
		_part(g,frame,"signal_steel",bearing,Vector3(4.18,2.19,.79))
		g.rod("chase_steel",frame*bearing,frame*(bearing+Vector3(0,-2.93,end*.53)),.57)
	var lens := Vector3(-.8,-.56,-length*.18)
	LIGHTING._wash(g.root,"OverheadServiceLight",frame*lens,frame*(lens+Vector3(-4.7,-19.5,3.2)),
		Color("f0ad72") if warm else Color("a0c8ee"),20.0,42.0,36.0,2.20)

static func exchange(g: SET, left: Vector3, right: Vector3) -> void:
	var span := right-left
	var across := span.normalized()
	var frame := Transform3D(Basis(across,Vector3.UP,across.cross(Vector3.UP)),(left+right)*.50)
	var width := span.length()
	_part(g,frame,"signal_steel",Vector3(0,.21,0),Vector3(width+.22,.68,6.6))
	for side: float in [-1.0,1.0]:
		var pier := side*(width*.50-.32)
		_part(g,frame,"plant_oxide",Vector3(pier,2.02,-.02),Vector3(2.68,4.41,6.12))
		_part(g,frame,"waymark",Vector3(pier,1.76,3.10),Vector3(.23,1.38,.11))
		for z: float in [-2.05,2.18]:
			g.rod("tower_bronze",frame*Vector3(side*(width*.50+.21),-2.37,z),
				frame*Vector3(side*(width*.50-2.29),-.108,z),.34)
	_open_terminal(g,frame,width,6.6,false)
	for side: float in [-1.0,1.0]:
		var lamp := Vector3(side*width*.26,-.12,2.34)
		_part(g,frame,"neon_blue",lamp,Vector3(1.51,.10,.27))
		LIGHTING._wash(g.root,"ExchangeDownlight",frame*(lamp-Vector3.UP*.133),
			frame*Vector3(side*6.5,-17.8,9.2),Color("b6c8df"),13.8,29.4,34.0,.67)
	var air := frame*Vector3(0,-13.7,5.43)
	LIGHTING._fog(g.root,"ExchangeAir",air,Vector3(width*.67,32.0,31.0),.023,
		Color("adb8c7"),Color("20232a"),Vector3(.49,.42,.45),.14)

static func transfer_station(g: SET, left: Vector3, right: Vector3, passenger: bool) -> void:
	var span := right-left
	var across := span.normalized()
	var frame := Transform3D(Basis(across,Vector3.UP,across.cross(Vector3.UP)),(left+right)*.5)
	var length := span.length()
	var stage_depth := 7.33 if passenger else 5.14
	_part(g,frame,"chase_steel",Vector3(0,.23,0),Vector3(length+.35,.96,stage_depth))
	for bank: float in [-1.0,1.0]:
		var x := bank*(length*.50-1.21)
		_part(g,frame,"signal_steel",Vector3(x,2.88,0),Vector3(3.67,6.62,stage_depth+.29))
		for z: float in [-.37,.40]:
			g.rod("tower_bronze",frame*Vector3(bank*(length*.50+.61),-2.73,stage_depth*z),
				frame*Vector3(x-bank*1.98,-.37,stage_depth*z),.50)
	if passenger:
		_open_terminal(g,frame,length,stage_depth,true)
	else:
		for level: float in [1.91,7.4]:
			var z := 1.23 if level<3.0 else -1.15
			var pipe := 1.61 if level<3.0 else 2.32
			g.rod("tower_bronze",frame*Vector3(-length*.503,level,z),frame*Vector3(length*.503,level,z),pipe)
			for clamp_at: float in [-.41,-.22,.0,.18,.38]:
				var x := clamp_at*length
				g.rod("plant_sill",frame*Vector3(x-.24,level,z),frame*Vector3(x+.24,level,z),pipe+.30)
				g.rod("signal_steel",frame*Vector3(x,level-pipe*.48,z),frame*Vector3(x,.51,z),.37)
		for side: float in [-1.0,1.0]:
			var z := side*(stage_depth*.50-.12)
			_part(g,frame,"chase_steel",Vector3(0,5.69,z),Vector3(length+.45,.63,.43))
			var bay := length/8.0
			for i in 8:
				var bearing := Vector3((float(i)-4.0)*bay,.43,z)
				g.rod("chase_steel",frame*bearing,frame*(bearing+Vector3(0,5.23,0)),.28)
				g.rod("plant_oxide",frame*bearing,frame*(bearing+Vector3(bay,5.23,0)),.25)
				if (i+int(side>0.0))%3==0:
					_part(g,frame,"tin_gray",bearing+Vector3(bay*.46,2.3,side*.22),Vector3(bay*.58,2.61,.16))
		for end: float in [-.47,.47]:
			_part(g,frame,"signal_steel",Vector3(end*length,5.035,-1.15),Vector3(2.65,6.43,3.74))
	for offset: float in [-.39,-.18,.11,.32]:
		var x := length*offset
		var lamp := Vector3(x,-.244,stage_depth*.40)
		_part(g,frame,"chase_steel",lamp,Vector3(1.72,.33,.72))
		_part(g,frame,"waymark" if passenger else "service_lens",lamp-Vector3.UP*.217,Vector3(1.24,.081,.40))
		var tint := Color("8bc5ed") if passenger else Color("eab789")
		var spill := LIGHTING._wash(g.root,"TransferStationUnderside",frame*(lamp-Vector3.UP*.31),
			frame*Vector3(x*.92,-23.51,9.6),tint,16.6,43.7,46.0 if passenger else 31.0,1.44 if passenger else .48)
		spill.distance_fade_enabled = true
		spill.distance_fade_begin = 102.0
		spill.distance_fade_length = 47.0
	# Keep the warm exhaust haze below the service span, outside the upper flight lane.
	var mist_center := Vector3(0,-7.66,4.2) if passenger else Vector3(0,-29.4,7.8)
	var mist_size := Vector3(length*.82,31.4,39.7) if passenger else Vector3(length*.78,22.0,32.0)
	var mist := LIGHTING._fog(g.root,"TransferStationAir",frame*mist_center,mist_size,
		.020,Color("b7c0ce"),Color.BLACK,Vector3(.46,.45,.46),.106)
	mist.basis = frame.basis

static func _open_terminal(g: SET, frame: Transform3D, width: float, depth: float, north: bool) -> void:
	var opening := width*.134
	for side: float in [-1.0,1.0]:
		var edge := width*.50-1.53
		var span := edge-opening
		var hall := frame.translated_local(Vector3(side*(opening+edge)*.50,0,-.12 if side<0.0 else .42))
		var height := (5.62 if north else 5.04) if side<0.0 else (4.84 if north else 4.55)
		var front := depth*(.348 if side<0.0 else .308)
		_part(g,hall,"old_sootwall",Vector3(0,height*.50+.38,-.19),Vector3(span,height,front*2.0-.11))
		_part(g,hall,"signal_steel",Vector3(0,height+.47,-.16),Vector3(span+.39,.41,front*2.0+.48))
		_part(g,hall,"roof_roll",Vector3(0,height+.705,-.08),Vector3(span+.27,.15,front*2.0+.31))
		var equipment := Vector3(side*span*.247,height+.925,-front*.36)
		_part(g,hall,"chase_steel",equipment,Vector3(span*.29,.54,front*.76))
		for slot in 4:
			_part(g,hall,"plant_sill",equipment+Vector3((float(slot)-1.5)*span*.056,.30,0),Vector3(.125,.069,front*.68))
		var pitch := span/4.0
		for bay in 4:
			var x := (float(bay)-1.5)*pitch
			var panel := Vector3(x,height*.54,front-.16)
			_part(g,hall,"tower_bronze",panel,Vector3(pitch-.053,height*.57,.38))
			var glass := "passage_glass_amber" if side<0.0 and bay%3!=2 else "passage_glass_ice"
			g.piece(g.pane_mesh,glass,hall*(panel+Vector3.BACK*.207),Vector3(pitch-.34,height*.45,1),hall.basis)
			_part(g,hall,"plant_sill",panel+Vector3(0,-height*.104,.258),Vector3(pitch-.23,.093,.088))
			_part(g,hall,"plant_sill",panel+Vector3(pitch*.185,0,.245),Vector3(.113,height*.47,.075))
			if bay!=2:
				_part(g,hall,"service_lens" if side<0.0 else "waymark",panel+Vector3(0,height*.365,.297),
					Vector3(pitch*.47,.081,.059))
		var door := Vector3(-side*(span*.50+.058),1.918,.18)
		_part(g,hall,"chase_steel",door,Vector3(.275,2.85,1.72))
		_part(g,hall,"plant_enamel",door-Vector3.RIGHT*side*.16,Vector3(.081,2.49,1.41))
		_part(g,hall,"waymark",door+Vector3(-side*.214,1.13,0),Vector3(.047,.074,.64))
		var banner := Vector3(0,.995,front+.042)
		_part(g,hall,"signal_steel",banner,Vector3(minf(span*.83,6.7),.78,.35))
		STREET_SIGNS.place_face(g,hall,banner+Vector3.BACK*.185,Vector2(minf(span*.80,6.4),.68),"h",(1 if north else 0)+(0 if side<0.0 else 3))
	var deck_height := .71 if north else .55
	var tread := Vector3(0,deck_height+.060,0)
	_part(g,frame,"gallery_tread",tread,Vector3(opening*2.0+.421,.12,2.38))
	for side: float in [-1.0,1.0]:
		var rail := Vector3(0,deck_height+.075,side*(depth*.43))
		g.rail(frame*(rail-Vector3.RIGHT*(opening+.28)),frame*(rail+Vector3.RIGHT*(opening+.28)),3)
		for mark in 4:
			var lens := rail+Vector3((float(mark)-1.5)*opening*.423,-.211,side*(depth*.07+.07))
			_part(g,frame,"waymark",lens,Vector3(1.08,.069,.15))

static func bridge_harness(g: SET, a: Vector3, b: Vector3) -> void:
	var inset := (b-a).normalized()*.32
	var span := b-a
	for pair in 2:
		var offset := Vector3(0,-.88-float(pair)*.64,-.96)
		var diameter := .43 if pair==0 else .63
		g.rod("chase_steel" if pair==0 else "tower_bronze",a+offset,b+offset,diameter)
		for collar: float in [.11,.31,.52,.71,.91]:
			var clamp_at := a+span*collar+offset
			g.rod("plant_oxide",clamp_at-span.normalized()*.14,clamp_at+span.normalized()*.14,diameter+.115)
			g.rod("chase_steel",clamp_at,clamp_at+Vector3.UP*(-offset.y-.30),.14)
	for offset: Vector3 in [Vector3(0,-.42,1.24),Vector3(0,-.48,1.43)]:
		var last := a+inset+offset
		for bend in range(1,9):
			var blend := float(bend)/8.0
			var node := (a+inset).lerp(b-inset,blend)+offset-Vector3.UP*sin(blend*PI)*1.38
			g.rod("black",last,node,.071)
			last = node
	for i in range(1,8):
		var at := a.lerp(b,float(i)/8.0)+Vector3(0,-.14,1.28)
		g.box("waymark",at,Vector3(.92,.085,.105))

static func suspended_main(g: SET, lot: HIGHRISES.Parcel, sector: int) -> void:
	var double_main := sector%3==0
	var elevation := -17.8-float(sector%3)*.46
	var frame := lot.frontage_frame(elevation,lot.along())
	var extent := lot.frontage()*.37
	var outward := 4.12 if double_main else 4.55
	var diameter := 2.84 if double_main else 3.67
	var return_lift := .96 if sector%2==0 else -1.05
	FRONTAGES._bent_pipe(g,frame,PackedVector3Array([
		Vector3(-extent,return_lift,-.38),Vector3(-extent,0,outward),
		Vector3(extent,0,outward),Vector3(extent,-return_lift,-.38),
	]),"signal_steel",diameter)
	if double_main:
		FRONTAGES._bent_pipe(g,frame,PackedVector3Array([
			Vector3(-extent+2.40,-2.86,-.29),Vector3(-extent+2.40,-2.86,3.67),
			Vector3(extent-1.10,-2.41,3.67),Vector3(extent-1.10,-2.41,-.29),
		]),"tower_bronze",1.27)
	for distance: float in [-.74,-.31,.22,.67]:
		var x := extent*distance
		var pipe_bottom := -diameter*.50
		g.rod("plant_sill",frame*Vector3(x-.19,0,outward),frame*Vector3(x+.19,0,outward),diameter+.36)
		_part(g,frame,"plant_oxide",Vector3(x,pipe_bottom-.26,outward-.91),Vector3(.55,.39,2.82))
		_part(g,frame,"signal_steel",Vector3(x,pipe_bottom-1.53,.14),Vector3(.69,2.63,.78))
		g.rod("chase_steel",frame*Vector3(x,pipe_bottom-2.40,.20),frame*Vector3(x,pipe_bottom-.26,outward),.47)
		g.rod("chase_steel",frame*Vector3(x,pipe_bottom-.26,.18),frame*Vector3(x,pipe_bottom-.26,outward),.36)
	var filter := Vector3(extent*.22,.12,outward+diameter*.46)
	_part(g,frame,"plant_oxide",filter,Vector3(1.48,.96,.50))
	_part(g,frame,"plant_sill",filter+Vector3(.42,0,.271),Vector3(.32,.45,.10))
	_part(g,frame,"warm_window",filter+Vector3(.43,-.03,.326),Vector3(.15,.11,.044))
	for side: float in [-1.0,1.0]:
		var fixture := Vector3(extent*side*.75,diameter*.36,outward+diameter*.47)
		_part(g,frame,"chase_steel",fixture,Vector3(.58,.34,.52))
		_part(g,frame,"service_lens",fixture+Vector3(0,-.16,.113),Vector3(.47,.070,.29))
		LIGHTING._wash(g.root,"MainInspectionLamp",frame*(fixture+Vector3(0,-.20,.155)),
			frame*Vector3(extent*side*.44,-diameter*.41,outward+diameter*.4),Color("e9a475"),
			12.3,12.8,53.0,.56)

enum PipeCarrier { CRADLE, TRUSS, VALVES }

const PIPE_CARRIERS := {
	0:PipeCarrier.CRADLE, 2:PipeCarrier.TRUSS, 4:PipeCarrier.VALVES, 6:PipeCarrier.CRADLE,
	7:PipeCarrier.TRUSS, 10:PipeCarrier.VALVES, 12:PipeCarrier.TRUSS,
}

static func deep_utilities(g: SET, west: Array[HIGHRISES.Parcel], east: Array[HIGHRISES.Parcel], sector: int) -> void:
	for bank: Array[HIGHRISES.Parcel] in [west,east]:
		for lot: HIGHRISES.Parcel in bank:
			_wall_risers(g,lot,sector)
	var crossing: Array = UTILITY_CROSSINGS.SITES.get(sector,[])
	if not crossing.is_empty():
		UTILITY_CROSSINGS.build(g,west,east,sector)
	if crossing.is_empty() or crossing[0]==1:
		var light_address := west[0].along()-west[0].frontage()*.13
		var service_y := -18.7+float(sector%3)*.41
		var low_west := west[0].bridge_end(light_address,service_y,1.85,.41)
		var low_east := east[0].bridge_end(east[0].along()+east[0].frontage()*.16,service_y,1.85,.41)
		var descent := service_y+22.58
		_shaft_pipe(g,low_west,low_east,1.24,Vector2(descent,descent*.63),"tower_bronze")
	var deep_y := -33.5-float(sector%4)*1.37
	var west_at := west[1].along()+west[1].frontage()*.11
	var east_at := east[1].along()-east[1].frontage()*.21
	_foundation_main(g,west_at,east_at,deep_y,1.88,"signal_steel")
	if sector%3!=1:
		_foundation_main(g,west_at-2.7,east_at-2.7,deep_y-7.05,1.36,"tower_bronze")
	if sector in [2,5,8,11]:
		_pump_station(g,west[0],east[0],sector)
	else:
		_lower_pipe_returns(g,west[0],east[0],sector)
	var deck_y := minf(deep_y+2.86,FOUNDATION.RETAINING_LIP-3.15)
	var from := FOUNDATION.service_door(g,west_at,deck_y,-1.0)
	var to := FOUNDATION.service_door(g,east_at,deck_y,1.0)
	var span := to-from
	var deck := Transform3D(Basis.looking_at(span.normalized(),Vector3.UP,true),(from+to)*.50)
	var length := span.length()
	_part(g,deck,"gallery_tread",Vector3(0,-.11,0),Vector3(1.38,.32,length+.26))
	for side: float in [-1.0,1.0]:
		g.rod("chase_steel",deck*Vector3(side*.64,-.31,-length*.50),deck*Vector3(side*.64,-.31,length*.50),.22)
		g.rail(deck*Vector3(side*.61,.055,-length*.50),deck*Vector3(side*.61,.055,length*.50),ceili(length/4.0))
	if PIPE_CARRIERS.has(sector):
		var left_main := FOUNDATION.wall_frame(west_at,deep_y,-1.0).origin
		var right_main := FOUNDATION.wall_frame(east_at,deep_y,1.0).origin
		_pipe_carrier(g,deck,length,left_main,right_main,PIPE_CARRIERS[sector])
	var lens := deck*Vector3(.06,.11,length*.20)
	_part(g,deck,"waymark",Vector3(.06,.13,length*.20),Vector3(.31,.10,1.44))
	LIGHTING._wash(g.root,"DeepServiceLantern",lens+Vector3.DOWN*.18,lens+Vector3(-4.1,-13.5,-8.3),
		Color("8caecb"),14.1,23.7,53.0,1.04)
	var bank := -1.0 if sector%2==0 else 1.0
	var bracket := Vector3(.53,-.34,bank*length*.38)
	_part(g,deck,"chase_steel",bracket,Vector3(.35,.30,.58))
	_part(g,deck,"neon_blue",bracket+Vector3(0,-.16,.02),Vector3(.27,.08,.42))
	LIGHTING._wash(g.root,"ShaftPipeWash",deck*(bracket+Vector3(0,-.23,0)),
		deck*Vector3(-1.68,-8.8,bank*length*.02),Color("8bb4db"),22.4,28.6,45.0,1.63)

static func _pipe_carrier(g: SET, deck: Transform3D, length: float, left: Vector3, right: Vector3, use: int) -> void:
	var across := left.direction_to(right)
	var cross := deck.basis.x
	var brace_count := clampi(ceili(length/3.68),4,8)
	var cross_strut := 1.13 if use==PipeCarrier.VALVES else 1.31
	var depth: float = [1.12,2.24,.86][use]
	# Take each bearing from the wall at the chord's own height and address.
	for side: float in [-1.0,1.0]:
		var offset := cross*(side*cross_strut)
		var start := left+offset-Vector3.UP*depth
		var stop := right+offset-Vector3.UP*depth
		var west_seat := FOUNDATION.wall_frame(-start.z,start.y,-1.0)*Vector3(0,0,-.43)
		var east_seat := FOUNDATION.wall_frame(-stop.z,stop.y,1.0)*Vector3(0,0,-.43)
		g.rod("tower_bronze",start,stop,.47)
		g.rod("signal_steel",west_seat,start.lerp(stop,.085),.55)
		g.rod("signal_steel",stop.lerp(start,.085),east_seat,.55)
		for bay in brace_count:
			var a := float(bay)/brace_count
			var b := float(bay+1)/brace_count
			var post := deck*Vector3(side*.92,-.245,length*(a-.50))
			var next_post := deck*Vector3(side*.92,-.245,length*(b-.50))
			var heel := start.lerp(stop,a)
			var toe := start.lerp(stop,b)
			if use==PipeCarrier.TRUSS:
				g.rod("signal_steel",post if bay%2==0 else next_post,toe if bay%2==0 else heel,.42)
				g.rod("chase_steel",post,heel,.31)
			elif use==PipeCarrier.CRADLE:
				var center := heel.lerp(toe,.50)
				g.rod("chase_steel",post,center,.34)
				g.rod("chase_steel",next_post,center,.34)
			elif bay in [0,brace_count-1]:
				g.rod("signal_steel",post,toe,.47)
			var flange := deck*Vector3(side*.86,-.24,length*(a-.50))
			g.piece(g.box_mesh,"plant_sill",flange,Vector3(.54,.44,.29),deck.basis)
	for t: float in [.17,.43,.79]:
		var socket := left.lerp(right,t)
		g.rod("plant_sill",socket-across*.19,socket+across*.19,2.22)
		var crossbeam := socket-Vector3.UP*depth
		g.rod("chase_steel",crossbeam+cross*cross_strut,crossbeam-cross*cross_strut,.42)
		g.rod("signal_steel",socket-Vector3.UP*.90,crossbeam,.52)
		var cap := deck*Vector3(0,-.21,length*(t-.50))
		g.piece(g.box_mesh,"signal_steel",cap,Vector3(2.91,.36,.69),deck.basis)
	for t: float in [.25,.63]:
		var frame := deck.translated_local(Vector3(-.82,-.46,length*(t-.50)))
		var lens := "service_lens" if use==PipeCarrier.VALVES else "waymark"
		_part(g,frame,"signal_steel",Vector3(.099,.197,0),Vector3(.46,.32,.78))
		_part(g,frame,"chase_steel",Vector3.ZERO,Vector3(.47,.31,1.06))
		_part(g,frame,lens,Vector3(-.091,-.163,0),Vector3(.27,.084,.76))
		if t==.63:
			var source := frame*Vector3(-.091,-.221,0)
			var aim := -source.z+(13.8 if use==PipeCarrier.TRUSS else 9.5)
			var target := Vector3(ROUTE.market_axis(aim,true),source.y-15.1,-aim)
			var warm := use==PipeCarrier.VALVES
			var light := LIGHTING._wash(g.root,"PipeChamberBacklight",source,target,
				Color("d1ae92") if warm else Color("9bc6ec"),34.0,33.4,33.0,1.87)
			light.distance_fade_enabled = true
			light.distance_fade_begin = 138.0
			light.distance_fade_length = 54.0
	if use==PipeCarrier.VALVES:
		var center := left.lerp(right,.52)
		var body := Transform3D(deck.basis,center)
		_part(g,body,"plant_oxide",Vector3(0,.11,-.14),Vector3(2.78,2.26,1.72))
		_part(g,body,"tower_bronze",Vector3(1.29,.10,-.14),Vector3(.33,2.48,1.98))
		var stem := center+Vector3.UP*.59+cross*1.27
		g.rod("plant_sill",stem,stem+cross*.61,.72)
		g.rod("signal_steel",stem+cross*.52,stem+cross*.80,1.27)
		_part(g,body,"service_lens",Vector3(1.55,-.41,-.27),Vector3(.091,.21,.55))

static func _foundation_main(g: SET, west_at: float, east_at: float, height: float,
		diameter: float, finish: String) -> void:
	var from := FOUNDATION.wall_frame(west_at,height,-1.0).origin
	var to := FOUNDATION.wall_frame(east_at,height,1.0).origin
	var direction := (to-from).normalized()
	g.rod(finish,from-direction*.79,to+direction*.79,diameter)
	for end: Vector3 in [from,to]:
		g.rod("plant_sill",end-direction*.57,end+direction*.57,diameter+.44)
	for t: float in [.28,.66]:
		var coupling := from.lerp(to,t)
		g.rod("chase_steel",coupling-direction*.16,coupling+direction*.16,diameter+.27)

static func _pump_station(g: SET, west: HIGHRISES.Parcel, east: HIGHRISES.Parcel, sector: int) -> void:
	var address := sector*ROUTE.SECTOR_LENGTH+26.5+float(sector%4)*1.17
	var bank := -1.0 if sector%2==0 else 1.0
	var cap_y := -39.9+float(sector%3)*.74
	var crown := Vector3(ROUTE.market_axis(address,true)+bank*1.66,cap_y,-address)
	var height := crown.y-HIGHRISES.DEEP_FOUNDATION
	g.box("tower_slate",crown-Vector3.UP*height*.50,Vector3(4.33,height,6.54))
	g.box("plant_oxide",crown-Vector3.UP*2.86,Vector3(4.91,5.68,5.30))
	g.box("chase_steel",crown-Vector3.UP*.32,Vector3(5.70,.64,7.28))
	var footing_y := -89.0-float(sector%3)*5.4
	var footing := crown+Vector3.UP*(footing_y-crown.y)
	for lot: HIGHRISES.Parcel in [west,east]:
		g.rod("tower_slate",lot.bridge_end(address,footing_y,1.3,2.15),footing,3.82)
	for flank: float in [-1.0,1.0]:
		var stack := crown+Vector3(flank*1.48,0,-.99)
		g.rod("signal_steel",stack,stack+Vector3.UP*(2.40+flank*.38),1.54)
		g.rod("plant_sill",stack+Vector3.UP*(2.28+flank*.38),stack+Vector3.UP*(2.54+flank*.38),1.84)
		var x := crown.x+flank*2.16
		g.box("chase_steel",Vector3(x,crown.y-height*.50,crown.z),Vector3(.44,height-.65,7.04))
		var lot := west if flank<0.0 else east
		var breach := lot.bridge_end(address-2.70,cap_y-7.2,1.8,.43)
		var return_end := lot.bridge_end(address+3.20,cap_y-14.7+flank*1.4,1.8,.52)
		var tap := crown+Vector3(flank*2.06,-2.74,1.74)
		var elbow := Vector3(lerpf(tap.x,breach.x,.41),tap.y,tap.z)
		FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,PackedVector3Array([
			tap,elbow,Vector3(elbow.x,breach.y,breach.z),breach,
		]),"signal_steel" if flank<0.0 else "tower_bronze",1.89)
		g.rod("tower_bronze",return_end,Vector3(crown.x+flank*2.02,return_end.y,crown.z-2.3),1.47)
		var lamp := crown+Vector3(flank*1.91,-1.51,3.32)
		g.box("plant_sill",lamp,Vector3(.62,.49,.35))
		g.box("waymark",lamp+Vector3(.04,-.163,.11),Vector3(.38,.08,.25))
		LIGHTING._wash(g.root,"PumpServiceLight",lamp+Vector3(0,-.24,.12),
			lamp+Vector3(flank*1.97,-6.76,2.60),Color("9cbedb"),11.2,17.3,45.0,.87)

static func _lower_pipe_returns(g: SET, west: HIGHRISES.Parcel, east: HIGHRISES.Parcel, sector: int) -> void:
	# The deep mains emerge under the market decks and descend into the open shaft.
	var address := sector*ROUTE.SECTOR_LENGTH+22.0+float(sector%4)*1.4
	var drop_level := -53.5-float(sector%3)*4.1
	var header := PackedVector3Array()
	for side: float in [-1.0,1.0]:
		var lot := west if side<0.0 else east
		var approach := address+side*3.5
		var outlet := approach + (4.8 if sector%2==0 else 7.1)
		var inlet := lot.bridge_end(approach,-32.2+side*1.3,2.6,.56)
		var return_port := lot.bridge_end(outlet,drop_level-side*1.6,2.6,.56)
		var stand_x := ROUTE.market_axis(-inlet.z,true)+side*3.16
		var top := Vector3(stand_x,inlet.y,inlet.z)
		var bottom := Vector3(stand_x,return_port.y,return_port.z)
		var lower_bend := Vector3(stand_x,bottom.y,top.z)
		var diameter := 1.98 if side<0.0 else 1.58
		FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,
			PackedVector3Array([inlet,top,lower_bend,bottom,return_port]),"signal_steel",diameter)
		var junction := Vector3(stand_x,-44.55-float(sector%3)*.72+side*.37,top.z)
		header.append(junction)
		g.rod("plant_sill",junction-Vector3.UP*.22,junction+Vector3.UP*.22,diameter+.36)
		for y: float in [top.y-4.0,top.y-11.3,lower_bend.y+2.45]:
			var center := Vector3(stand_x,y,top.z)
			var brace := lot.bridge_end(-top.z,y,2.6,.56)
			g.rod("plant_sill",center-Vector3.UP*.17,center+Vector3.UP*.17,diameter+.26)
			g.rod("chase_steel",brace,center+Vector3.RIGHT*side*.42,.29)
		var frame := FOUNDATION.wall_frame(-top.z-3.18,FOUNDATION.RETAINING_LIP-.47,side)
		var at := frame*Vector3(0,-.14,.52)
		g.rod("chase_steel",frame*Vector3(0,.17,-.19),at+Vector3.UP*.19,.17)
		_part(g,frame,"chase_steel",Vector3(0,0,.46),Vector3(.63,.33,.50))
		g.box("waymark",at,Vector3(.49,.08,.39))
		LIGHTING._wash(g.root,"DeepReturnPractical",at-Vector3.UP*.09,
			top+Vector3.DOWN*8.9,Color("8eaecd"),13.4,23.2,32.0,.63)
	var direction := (header[1]-header[0]).normalized()
	g.rod("tower_bronze",header[0],header[1],1.28)
	for t: float in [.24,.68]:
		var coupling := header[0].lerp(header[1],t)
		g.rod("signal_steel",coupling-direction*.16,coupling+direction*.16,1.54)

static func _wall_risers(g: SET, lot: HIGHRISES.Parcel, sector: int) -> void:
	var frame := lot.frontage_frame(0.0,lot.along())
	var flank := lot.bank*.438
	var address := lot.frontage()*flank
	if lot.lower_court!=Vector4.ZERO:
		# Beside the two raised food halls the pipes use the far pier.
		if sector in [1,8]:
			address = -lot.bank*lot.frontage()*.422
		else:
			address -= lot.bank*(lot.lower_court.y+1.42)
	var body_top := -12.43-float((sector+lot.type)%3)*2.46
	for i in 3:
		var x := address+(float(i)-1.0)*.77
		var projection := 2.36+float(i)*1.0
		var top := body_top-float(i)*3.35
		var bottom := -49.1-float(i)*4.57
		var diameter := 1.12 if i==0 else (.79 if i==1 else 1.36)
		var pipe := PackedVector3Array([Vector3(x,top,-.42),Vector3(x,top,projection),
			Vector3(x,bottom,projection),Vector3(x,bottom,-.36)])
		FRONTAGES._bent_pipe(g,frame,pipe,"tower_bronze" if i%2==0 else "plant_sill",diameter)
		for level: float in [top-3.18,top-12.0,bottom+2.55]:
			_part(g,frame,"signal_steel",Vector3(x,level,.39),Vector3(diameter+.54,.50,.78))
			g.rod("chase_steel",frame*Vector3(x,level,.14),frame*Vector3(x,level,projection),.32)
			g.rod("plant_sill",frame*Vector3(x,level-.20,projection),frame*Vector3(x,level+.20,projection),diameter+.26)
		if i==0:
			_part(g,frame,"chase_steel",Vector3(x,top-12.65,projection+.47),Vector3(.51,.95,.48))
			_part(g,frame,"warm_window",Vector3(x,top-12.37,projection+.714),Vector3(.25,.095,.034))

static func _shaft_pipe(g: SET, left: Vector3, right: Vector3, diameter: float,
		drops: Vector2, finish: String) -> void:
	var direction := (right-left).normalized()
	var left_bend := left+direction*4.38
	var right_bend := right-direction*3.21
	var route := PackedVector3Array([left-Vector3.UP*drops.x,left_bend-Vector3.UP*drops.x,
		left_bend,right_bend,right_bend-Vector3.UP*drops.y,right-Vector3.UP*drops.y])
	FRONTAGES._bent_pipe(g,Transform3D.IDENTITY,route,finish,diameter)
	for station: float in [.10,.24,.49,.70,.91]:
		var band := left_bend.lerp(right_bend,station)
		g.rod("plant_sill",band-direction*.15,band+direction*.15,diameter+.25)

static func _part(g: SET, frame: Transform3D, finish: String, local: Vector3, size: Vector3) -> void:
	g.piece(g.box_mesh,finish,frame*local,size,frame.basis)
