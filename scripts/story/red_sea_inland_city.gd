extends RefCounted
## The inhabited wards climb inland of the old pump works. Survey positions refer
## to the roof, so all floors, landings and lift overruns can be sized in metres.
const FINISHES := preload("res://scripts/story/red_sea_building_facades.gd")
const APARTMENT := preload("res://shaders/preview/red_sea_apartment.gdshader")
const STOREY := 3.48
const LIFT_FINISH := preload("res://art/h06_lift_exterior/lift_city_surface.tres")
const PAIRED := preload("res://art/h06_lift_exterior/meshes/paired_offices.res")
const SLAB := preload("res://art/h06_lift_exterior/meshes/slab_offices.res")
const RIDGE_MODELS := {0: SLAB, 3: PAIRED, 6: SLAB, 8: PAIRED}
# The order follows the waterfront survey and sets the finish of each building.
const RIDGE_WALLS := [
	"jade", "milk_glass", "jade", "teal", "milk_glass", "teal", "milk_glass", "jade",
	"marine", "milk_glass", "oxide", "garnet", "oxide", "amber", "garnet"]
const QUAY_WALLS := [
	"ink", "marine", "teal", "ink", "marine", "jade", "ink",
	"garnet", "amber", "ink", "oxide", "garnet", "ink"]

var harbor
var footing := Vector3.ZERO
var axis := Basis.IDENTITY

func _init(builder) -> void:
	harbor = builder

func build() -> void:
	# Walls take the existing cloud and local light. The independently metered
	# fittings use the colour of the room behind the glass.
	_finish("milk_glass", "Pale jade nurses' quarters", "#bac8af", "#daead4", 2.10, .55, 2.73, 1.6, 0)
	_finish("jade", "Verdigris apartment galleries", "#568a79", "#b8dfce", 1.90, .48, 2.55, 12.4, 1)
	_finish("teal", "Petrol-glazed housing", "#2d5665", "#acd6dc", 1.45, .44, 2.68, 8.9, 2)
	_finish("marine", "Blue enamel tenements", "#425b72", "#b5c8d9", 1.30, .38, 2.60, 18.2, 1)
	_finish("ink", "Unlit quay flats", "#25353f", "#eec288", 1.15, .20, 3.48, 4.3, 0)
	_finish("oxide", "Furnace ward red oxide", "#a06a5a", "#e5aa90", 1.85, .50, 2.61, 24.8, 2)
	_finish("garnet", "Aubergine glazed tile", "#594452", "#ddb0b0", 1.48, .40, 2.70, 15.7, 1)
	_finish("amber", "Ochre gallery towers", "#b69b76", "#ead0a7", 1.95, .55, 2.59, 6.9, 0)
	_finish("stair_mint", "Milk glass stair lanterns", "#31554d", "#c2d9c8", .90, 1., 1., 1., 3)
	var survey_concrete := harbor.MATERIALS.get_mat("concrete").duplicate() as ShaderMaterial
	survey_concrete.resource_name = "West quay board-cast concrete"
	survey_concrete.set_shader_parameter("tint", Color("#758387"))
	survey_concrete.set_shader_parameter("meters_per_tile", 9.5)
	harbor.finishes["quay_concrete"] = survey_concrete
	harbor.finishes["weather_sheets"] = FINISHES.coated_sheet(
		"Weathered steel and grey-green primer", Color("#758b8d"), 2)
	var inspection_pane := StandardMaterial3D.new()
	inspection_pane.resource_name = "Screened cold inspection panes"
	inspection_pane.albedo_color = Color("#557582")
	inspection_pane.albedo_texture = FINISHES.PLASTER
	inspection_pane.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	inspection_pane.normal_enabled = true
	inspection_pane.normal_texture = FINISHES.GLASS_NORMAL
	inspection_pane.normal_scale = .19
	inspection_pane.roughness = .54
	inspection_pane.metallic_specular = .14
	inspection_pane.emission_enabled = true
	inspection_pane.emission = Color("#91c8dd")
	inspection_pane.emission_energy_multiplier = .54
	harbor.finishes["inspection_pane"] = inspection_pane
	harbor._begin_group("InlandHousing")
	# Rows on separate streets. The tall landward blocks can still be seen
	# between their neighbours from the outfall landing.
	var ridge := [
		Vector4(409,249,1280,33),Vector4(440,198,1110,33),Vector4(488,153,1045,31),
		Vector4(535,198,1115,29),Vector4(568,155,975,45),Vector4(602,111,917,32),
		Vector4(653,93,900,36),Vector4(686,66,824,45),Vector4(719,105,790,51),
		Vector4(774,42,695,37),Vector4(816,58,655,54),Vector4(875,23,590,39),
		Vector4(922,31,565,63),Vector4(974,8,526,48),Vector4(1020,54,498,55)]
	for i in ridge.size():
		_residence(ridge[i],i,true)
	var waterfront := [
		Vector4(461,260,865,24),Vector4(514,229,812,45),Vector4(548,208,680,34),
		Vector4(592,164,628,39),Vector4(633,174,456,50),Vector4(665,126,426,41),
		Vector4(706,145,354,46),Vector4(754,108,325,40),Vector4(807,85,302,43),
		Vector4(859,97,254,58),Vector4(912,43,238,51),Vector4(968,75,215,44),
		Vector4(1030,59,206,64)]
	for i in waterfront.size():
		_residence(waterfront[i],i+ridge.size(),false)
	harbor._finish_group()
	harbor._begin_group("TerracedTransitWorks")
	_west_concourse(ridge[1],ridge[2])
	_transfer_station(Vector3(952,31,362),82.)
	_transfer_station(Vector3(730,98,681),112.)
	harbor._finish_group()

func _finish(role: String, label: String, tint: String, light: String, energy: float, occupancy: float, width: float, seed_offset: float, frontage: int) -> void:
	var mat := ShaderMaterial.new()
	mat.resource_name = label
	mat.shader = APARTMENT
	mat.set_shader_parameter("plaster", FINISHES.PLASTER)
	mat.set_shader_parameter("plaster_normal", FINISHES.PLASTER_NORMAL)
	mat.set_shader_parameter("render_colour",Color(tint))
	mat.set_shader_parameter("room_light",Color(light))
	mat.set_shader_parameter("lamp_energy",energy)
	mat.set_shader_parameter("occupancy",occupancy)
	mat.set_shader_parameter("bay_width",width)
	mat.set_shader_parameter("room_seed",seed_offset)
	mat.set_shader_parameter("frontage",frontage)
	harbor.finishes[role]=mat

func _site(roof: Vector3, yaw: float) -> void:
	footing = Vector3(roof.x,0.,roof.z)
	axis = Basis(Vector3.UP,yaw)

func _put(role: String, local: Vector3, size: Vector3) -> void:
	harbor._box(role,footing+axis*local,size,axis)

func _residence(survey: Vector4, index: int, far_row: bool) -> void:
	var crown: Vector3 = harbor.point(Vector2(survey.x,survey.y),survey.z)
	var yaw: Array[float] = [-.31,.22,-.14,.36,.08]
	_site(crown,yaw[index%yaw.size()])
	var w: float = survey.w*survey.z/harbor.FOCAL
	var depth := clampf(w*(.40+.06*(index%4)),10.5,26.8)
	var height := maxf(5.,floorf(crown.y/STOREY))*STOREY
	var wall: String = RIDGE_WALLS[index] if far_row else QUAY_WALLS[index-RIDGE_WALLS.size()]
	match index:
		1:
			_west_archive(w, height, depth)
			return
		2:
			_twin_water_exchange(w, height, depth)
			return
		18:
			_filter_works(w, height, depth)
			return
		20:
			_switch_house(w, height, depth)
			return
	if RIDGE_MODELS.has(index):
		_ridge_offices(index, w, height, depth)
		return
	if index in [2, 4, 5, 7, 10, 13, 14, 18, 21, 24, 25]:
		_terrace_block(index, wall, w, height, depth)
		return
	if index not in [1, 15, 16, 20, 23, 27]:
		_court_block(index, wall, w, height, depth)
		return
	var side := -1. if index%3==1 else 1.
	var upper_floors := 2+index%4
	var ledge := height-upper_floors*STOREY
	var center := w*.115*side
	# The lower maisonettes share a wider street plinth. Upper floors set
	# back from the sea side create a terrace and an offset roof line.
	_put(wall,Vector3(0,ledge*.5-.15,0),Vector3(w,ledge+.3,depth))
	_put("facade_roof",Vector3(0,ledge+.16,0),Vector3(w+.55,.46,depth+.56))
	var upper_depth := depth*.77
	var upper_z := -depth*.095
	_put(wall,Vector3(center,(ledge+height)*.5,upper_z),Vector3(w*.71,height-ledge,upper_depth))
	_put("facade_roof",Vector3(center,height+.19,upper_z),Vector3(w*.71+.62,.48,upper_depth+.64))
	var core_x := center-side*w*.225
	var core_d := clampf(depth*.34,4.0,7.4)
	_put("facade_enamel",Vector3(core_x,height*.50+1.25,-depth*.45),
		Vector3(maxf(3.8,w*.15),height+2.5,core_d))
	_put("facade_roof",Vector3(core_x,height+2.66,-depth*.45),Vector3(maxf(3.8,w*.15)+.55,.47,core_d+.54))
	# A longitudinal annex turns the slab block into an L. Its seaward
	# face overlaps the main volume while its short side is exposed.
	var annex_height := floorf(ledge*(.50+.08*(index%3))/STOREY)*STOREY
	var annex_x := -side*w*.34
	_put(wall,Vector3(annex_x,annex_height*.5,depth*.47),Vector3(w*.29,annex_height,depth*.64))
	_put("facade_roof",Vector3(annex_x,annex_height+.20,depth*.47),Vector3(w*.29+.8,.54,depth*.64+.8))
	if not far_row and survey.x<525.:
		# Warehouses and covered loading docks occupy the first floors of
		# the two west pier blocks; living-room windows start above the apron.
		var dock_height := STOREY*(3. if survey.x<490. else 5.)
		_put("facade_brick",Vector3(0.,dock_height*.5-.1,depth*.15),
			Vector3(w+1.2,dock_height+.2,depth*1.43))
		_put("facade_roof",Vector3(0.,dock_height+.4,depth*.20),
			Vector3(w+2.8,.95,depth*1.59))
		for post in 4:
			_put("facade_cladding",Vector3(w*(float(post)/3.-.5),dock_height*.5,depth*.95),
				Vector3(.89,dock_height,.97))
	var parapet_width := w*(.39 if index%4==2 else .25)
	var front_z := depth*.5
	# The enclosed escape stairs borrow light through long, ribbed milk-glass
	# landings. Mount them against selected brick returns, clear of balconies.
	if index == 20:
		var pane_width := clampf(w*.15,2.4,6.3)
		var length := STOREY*(5+index%4)
		var x := -side*w*.345
		var y := ledge-length*.55
		_put("facade_cladding",Vector3(x,y,front_z+.16),Vector3(pane_width+.78,length+.78,.43))
		_put("stair_mint",Vector3(x,y,front_z+.42),Vector3(pane_width,length,.28))
	var loggia_x := side*w*.22
	var step_floors := 3 if far_row else 2
	var low_floor := maxi(3,ceili(ledge*.32/STOREY))
	for floor_number in range(low_floor,floori(ledge/STOREY),step_floors):
		var level := STOREY*floor_number
		var reach := 1.45 if far_row else 1.82
		# Paired end returns and an opaque waist rail leave a recessed
		# dark opening above each rail. Slabs project beyond the face.
		_put("facade_enamel",Vector3(loggia_x,level,front_z+reach*.5-.13),
			Vector3(parapet_width+.5,.32,reach+.30))
		_put("facade_enamel",Vector3(loggia_x,level+.56,front_z+reach-.21),
			Vector3(parapet_width+.50,.88,.23))
		if not far_row:
			for end:float in [-1.,1.]:
				_put("facade_enamel",Vector3(loggia_x+end*parapet_width*.5,level+1.10,front_z+.54),
					Vector3(.29,2.22,1.23))
	if index%3==0:
		var tank_terrace := Vector3(center+side*w*.16,height+.4,upper_z)
		if index%4 in [0,3]:
			tank_terrace = Vector3(-side*w*.375,ledge+.39,-depth*.09)
		var foot := footing+axis*tank_terrace
		var tank_r := clampf(w*.054,1.5,3.)
		harbor._loft(foot,[Vector4(0.,tank_r*.72,tank_r*.72,0.),Vector4(1.5,tank_r*.72,tank_r*.72,0.),
			Vector4(1.68,tank_r,tank_r,0.),Vector4(4.35,tank_r,tank_r,0.),
			Vector4(5.15,tank_r*.44,tank_r*.44,0.)],
			["facade_enamel","facade_cladding","facade_cladding","facade_roof"],10)
	if index%4 in [0,3]:
		_gabled_roof(center,height+.42,upper_z,w*.71+1.1,upper_depth+1.1)
	elif index%4==2:
		# A tall end wall shields the top-floor drying yard. Its stepped
		# profile stands above the flat roof of the adjoining apartments.
		_put("facade_cladding",Vector3(core_x,height+3.1,-depth*.38),
			Vector3(w*.18,5.85,depth*.40))
		_put("facade_roof",Vector3(core_x,height+6.19,-depth*.38),
			Vector3(w*.18+.45,.47,depth*.40+.6))
	if not far_row:
		if index%3==0:
			_stair_tower(w,depth,ledge,side)
		elif index%3==1:
			_corner_loggias(w,depth,ledge,height,center,upper_z,upper_depth,side)
		else:
			# The lift lobby is blind at the party wall. A narrow, recessed
			# stair window marks each half-floor on its side facing the quay.
			_put("facade_enamel",Vector3(-side*w*.45,ledge*.58,depth*.465),
				Vector3(w*.15,ledge*.86,depth*.21))
			for level in range(ceili(ledge*.23/STOREY),floori(ledge/STOREY)-1):
				_put("facade_glazing",Vector3(-side*w*.45,(level+.5)*STOREY,depth*.576),
					Vector3(w*.073,.96,.38))

func _west_archive(w: float, h: float, d: float) -> void:
	# The topography and the west footbridge share this archive's lower wing.
	# Its tall stack ends in a pitched monitor roof rather than a flat crown.
	var ledge := h - STOREY * 6.4
	var eaves := h - STOREY * 2.1
	_wing("quay_concrete", Vector3(0.,-.4,0.), w,d,ledge+.4,1,false)
	_wing("milk_glass", Vector3(-w*.13,ledge-.10,-d*.06), w*.69,d*.80,eaves-ledge+.10,1,true)
	_wing("charcoal_wall", Vector3(-w*.12,eaves-.11,-d*.11), w*.57,d*.58,h-eaves+.11,1,false)
	_gabled_roof(-w*.12,h-.03,-d*.11,w*.63,d*.64)
	_wing("weather_sheets", Vector3(w*.33,ledge-.09,d*.11), w*.23,d*.61,STOREY*2.8,2,false)
	_put("facade_enamel", Vector3(w*.39,ledge+STOREY*2.85,-d*.02),Vector3(w*.17,.78,d*.45))

func _twin_water_exchange(w: float, h: float, d: float) -> void:
	# Separate concrete shafts stand behind a recessed street court. Their
	# open plant deck reads as a cut in the silhouette from the distant quay.
	var deck := h - STOREY * 6.6
	var plant := h - STOREY * 2.55
	_wing("quay_concrete", Vector3(0.,-.42,0.), w,d,deck+.42,2,false)
	_wing("weather_sheets", Vector3(-w*.245,deck-.08,-d*.05), w*.44,d*.76,h-deck+.08,2,false)
	_wing("jade", Vector3(w*.246,deck-.12,-d*.21), w*.34,d*.56,plant-deck+.12,1,true)
	_put("facade_enamel", Vector3(w*.327,(plant+h)*.5,-d*.13), Vector3(w*.045,h-plant+.19,d*.055))
	_put("facade_enamel", Vector3(w*.145,(plant+h)*.5,d*.03), Vector3(w*.048,h-plant+.19,d*.052))
	_put("facade_roof", Vector3(w*.16,h+.69,-d*.12), Vector3(w*.46,1.54,d*.63))
	_put("weather_sheets", Vector3(-w*.29,h+1.53,-d*.14), Vector3(w*.25,3.20,d*.38))
	_put("inspection_pane", Vector3(-w*.28,h-STOREY*1.45,d*.34), Vector3(2.50,1.55,.36))

func _filter_works(w: float, h: float, d: float) -> void:
	# A broad filtration hall supports a lighter ribbed upper wing and
	# a deeper service head. The bands are solid ledges with shaded soffits.
	var service := h - STOREY * 10.0
	var shoulder := h - STOREY * 4.0
	_wing("quay_concrete", Vector3(0.,-.38,0.), w,d,service+.38,3,false)
	_wing("teal", Vector3(w*.065,service-.10,d*.015), w*.86,d*.89,shoulder-service+.10,0,true)
	_put("facade_enamel", Vector3(w*.04,shoulder-.12,d*.055), Vector3(w*.90,1.48,d*.95))
	_wing("weather_sheets", Vector3(-w*.08,shoulder-.19,-d*.16), w*.62,d*.65,h-shoulder+.19,1,false)
	_put("charcoal_wall", Vector3(w*.27,shoulder+STOREY*.74,-d*.13), Vector3(w*.23,STOREY*1.62,d*.58))
	_put("inspection_pane", Vector3(-w*.19,h-STOREY*1.33,d*.168), Vector3(2.65,1.48,.37))
	_put("inspection_pane", Vector3(-w*.065,h-STOREY*1.33,d*.168), Vector3(2.1,1.48,.37))

func _switch_house(w: float, h: float, d: float) -> void:
	# The narrow stair cheek and overhanging control room expose two planes.
	# Upper casings form a continuous roof over the recess.
	var deck := h - STOREY * 4.6
	var gallery := h - STOREY * 3.02
	_wing("marine", Vector3(0.,-.38,-d*.04), w*.92,d*.9,deck+.38,2,true)
	_wing("weather_sheets", Vector3(w*.06,deck-.14,-d*.07), w*.74,d*.55,gallery-deck+.14,0,false)
	for x: float in [-.285,.295]:
		_put("facade_enamel", Vector3(w*x,(deck+gallery)*.5,d*.36), Vector3(w*.047,gallery-deck+.31,d*.052))
	_put("facade_enamel", Vector3(0.,gallery-.19,d*.031), Vector3(w*1.065,1.30,d*.99))
	_wing("jade", Vector3(w*.025,gallery-.12,-d*.055), w*.86,d*.74,h-gallery+.12,1,true)
	_wing("weather_sheets", Vector3(-w*.18,h-.04,-d*.13), w*.36,d*.37,STOREY*1.17,2,false)
	_put("facade_roof", Vector3(-w*.18,h+STOREY*1.18,-d*.13), Vector3(w*.405,.68,d*.44))


func _ridge_offices(index: int, w: float, height: float, depth: float) -> void:
	# The inclined lift's models carry their authored building atlas, UV2 layer
	# selection and roof plant. Scale the body and retain metres per storey.
	var office := MeshInstance3D.new()
	office.name = "RidgeOffice%02d" % index
	office.mesh = RIDGE_MODELS[index]
	office.transform = Transform3D(axis.scaled_local(Vector3(w, height, depth)), footing)
	office.material_override = LIFT_FINISH
	office.set_instance_shader_parameter("variation", 13.4 + index * 5.17)
	office.set_instance_shader_parameter("office", .81)
	office.set_instance_shader_parameter("skyline_glazing", .85)
	# This row is closed on the harbor night shift. The occupied rooms are
	# on the neighbouring apartment and port-control facades.
	office.set_instance_shader_parameter("window_brightness", 0.0)
	office.set_instance_shader_parameter("floor_height", STOREY)
	office.set_instance_shader_parameter("roof_service_height", .8053)
	office.set_instance_shader_parameter("roof_service_rise", minf(12.0, height * .15))
	harbor.structures.add_child(office)

func _terrace_block(index: int, wall: String, w: float, h: float, depth: float) -> void:
	# A broad street slab gives way to a roof garden and a smaller tower.
	# The tower sits on a recessed services floor and two outer columns. The
	# open corner of that floor continues round the side rather than ending
	# in a dark stripe painted on the front.
	var hand := -1.0 if index % 2 == 0 else 1.0
	var garden := maxf(STOREY*2.,floorf(h*(.41+.045*(index%4))/STOREY)*STOREY)
	var deck := garden + STOREY*(1.45 if h<STOREY*18. else 2.2)
	var upper_h := floorf(h*.82/STOREY)*STOREY
	var upper_w := w*(.89 if index%3==0 else .81)
	var shift := hand*(w-upper_w)*.42
	_wing(wall,Vector3(0.,-.32,0.),w,depth,garden+.32,index,true)
	_wing("charcoal_wall",Vector3(shift,garden-.08,-depth*.15),upper_w*.83,depth*.55,deck-garden+.16,index,false)
	for end: float in [-1.,1.]:
		_put("facade_enamel",Vector3(shift+end*upper_w*.34,(garden+deck)*.5,depth*.24),
			Vector3(w*.044,deck-garden+.27,depth*.093))
	_wing(wall,Vector3(shift,deck-.11,-depth*.035),upper_w,depth*.85,upper_h-deck+.11,index+1,true)
	var head_w := upper_w * (.77 if index%4 in [0,1] else .91)
	var head_x := shift-hand*(upper_w-head_w)*.36
	var plant := minf(11.0,maxf(3.,h*.072))
	_wing(wall,Vector3(head_x,upper_h-.10,-depth*.087),head_w,depth*.69,
		h-plant-upper_h+.10,index,true)
	_wing("charcoal_wall",Vector3(head_x+hand*head_w*.035,h-plant-.09,-depth*.10),
		head_w*.88,depth*.59,plant+.09,index,false)

func _court_block(index: int, wall: String, w: float, h: float, depth: float) -> void:
	# Two independent cores rise from a common podium. The cleft opens all the
	# way through above the bridges and the lower wing ends in a usable terrace.
	var hand := -1.0 if index % 3 == 1 else 1.0
	var podium_h := floorf(h * (.14 + .06 * (index % 3)) / STOREY) * STOREY
	var tall_w := w * (.49 if index % 4 == 0 else .44)
	var low_w := w * .31
	var tall_x := -hand * (w - tall_w) * .5
	var low_x := hand * (w - low_w) * .5
	var low_top := floorf(h * (.53 + .095 * (index % 4)) / STOREY) * STOREY
	var shoulder := minf(h - 2.0 * STOREY, maxf(podium_h + STOREY, floorf(h * .78 / STOREY) * STOREY))
	var tall_z := -depth * .085
	var low_z := depth * (.14 if index % 2 == 0 else -.19)
	_wing(wall, Vector3(0, -.35, 0), w, depth, podium_h + .35, index, false)
	_wing(wall, Vector3(tall_x, podium_h-.09, tall_z), tall_w, depth*.81, shoulder-podium_h+.09, index, true)
	var crown_w := tall_w * (.75 if index % 3 == 0 else .88)
	var crown_x := tall_x - hand * (tall_w - crown_w) * .32
	_wing(wall, Vector3(crown_x, shoulder-.11, tall_z-depth*.047), crown_w, depth*.63, h-shoulder+.11, index+1, true)
	_wing(wall, Vector3(low_x, podium_h-.13, low_z), low_w, depth*.79, low_top-podium_h+.13, index+2, true)
	# A short enclosed link joins the two lobbies. Most of the notch remains
	# open to the sky so the two masses separate in the actual shore view.
	var gap := w-tall_w-low_w
	var bridge_x := (tall_x+hand*tall_w*.50 + low_x-hand*low_w*.50)*.5
	var bridge_y := floorf((podium_h+low_top)*.57/STOREY)*STOREY
	_put(wall, Vector3(bridge_x,bridge_y,-depth*.22), Vector3(gap+.90,STOREY,depth*.33))
	_put("facade_roof",Vector3(bridge_x,bridge_y+STOREY*.53,-depth*.22),Vector3(gap+.69,.43,depth*.37))
	var plant_y := minf(STOREY*2.15, maxf(STOREY*.85, h*.055))
	_wing("charcoal_wall", Vector3(crown_x-hand*crown_w*.12,h-.17,tall_z-depth*.11),
		crown_w*.59, depth*.36, plant_y, index, false)
	if index % 3 == 1:
		var foot := footing + axis * Vector3(crown_x-hand*crown_w*.19, h+plant_y-.19,tall_z-depth*.11)
		harbor._beam("facade_enamel",foot,foot+Vector3.UP*minf(8.,h*.065),.48)

func _wing(wall: String, base: Vector3, w: float, d: float, h: float, index: int, inset: bool) -> void:
	var x := w*.5
	var z := d*.5
	var chamfer := minf(x,z) * (.43 if index % 3 == 0 else .25)
	var plan := PackedVector3Array([
		Vector3(-x+chamfer,0,z), Vector3(x-chamfer,0,z), Vector3(x,0,z-chamfer),
		Vector3(x,0,-z+chamfer), Vector3(x-chamfer,0,-z), Vector3(-x+chamfer,0,-z),
		Vector3(-x,0,-z+chamfer), Vector3(-x,0,z-chamfer)])
	var rise := Vector3.UP * h
	var top := footing+axis*(base+rise)
	var bottom := footing+axis*base
	for i in plan.size():
		var a := plan[i]+base
		var b := plan[(i+1)%plan.size()]+base
		var n := (b-a).normalized().cross(Vector3.UP)
		if inset and i in [0,2,6] and a.distance_to(b)>4.2 and h>STOREY:
			_window_court(wall,a,b,h,n,index, minf(3.6,minf(w,d)*.13))
		else:
			_panel(wall,a,b,b+rise,a+rise,n)
		harbor._tri("facade_roof",top,footing+axis*(a+rise),footing+axis*(b+rise),Vector3.UP)
		harbor._tri("facade_roof",bottom,footing+axis*a,footing+axis*b,Vector3.DOWN)

func _panel(role: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3) -> void:
	harbor._quad(role,footing+axis*a,footing+axis*b,footing+axis*c,footing+axis*d,axis*facing)

func _window_court(wall: String, a: Vector3, b: Vector3, h: float, n: Vector3, index: int, recess: float) -> void:
	# Continuous jambs frame real multi-storey window wells. Each well has a
	# back wall, two deep returns, a soffit and a sill, with a concrete belt
	# between storey groups. Individual panes only describe the inset surface.
	var left := a.lerp(b,.10)
	var right := a.lerp(b,.90)
	var up := Vector3.UP*h
	var crosswall := (b-a).normalized()
	_panel("facade_enamel",a,left,left+up,a+up,n)
	_panel("facade_enamel",right,b,b+up,right+up,n)
	var floors_per_well := 2 if index%3 == 2 else 3
	var courses := maxi(1,roundi(h/(STOREY*floors_per_well)))
	var spacing := h/courses
	var back := -n*recess
	for floor_group in courses:
		var level := floor_group*spacing*Vector3.UP
		var lip := minf(1.39,spacing*.17)*Vector3.UP
		var sill_a := left+level+lip
		var sill_b := right+level+lip
		var next_course := Vector3.UP*spacing
		var lintel := minf(.52,spacing*.065)*Vector3.UP
		var head_a := left+level+next_course-lintel
		var head_b := right+level+next_course-lintel
		_panel("facade_enamel",left+level,right+level,sill_b,sill_a,n)
		_panel("facade_enamel",head_a,head_b,head_b+lintel,head_a+lintel,n)
		_panel("facade_roof",sill_a,sill_b,sill_b+back,sill_a+back,Vector3.UP)
		_panel("facade_enamel",head_a,head_b,head_b+back,head_a+back,Vector3.DOWN)
		_panel("facade_enamel",sill_a,sill_a+back,head_a+back,head_a,crosswall)
		_panel("facade_enamel",sill_b,sill_b+back,head_b+back,head_b,-crosswall)
		_panel(wall,sill_a+back,sill_b+back,head_b+back,head_a+back,n)

func _gabled_roof(x: float, y: float, z: float, width: float, depth: float) -> void:
	var rise := clampf(depth*.33,2.15,5.5)
	var a := footing+axis*Vector3(x-width*.5,y,z-depth*.5)
	var b := footing+axis*Vector3(x+width*.5,y,z-depth*.5)
	var c := footing+axis*Vector3(x-width*.5,y,z+depth*.5)
	var d := footing+axis*Vector3(x+width*.5,y,z+depth*.5)
	var e := footing+axis*Vector3(x-width*.5,y+rise,z-depth*.09)
	var f := footing+axis*Vector3(x+width*.5,y+rise,z-depth*.09)
	harbor._quad("facade_roof",a,b,f,e,Vector3.UP-axis.z)
	harbor._quad("facade_cladding",c,d,f,e,Vector3.UP+axis.z)
	harbor._tri("facade_enamel",a,e,c,-axis.x)
	harbor._tri("facade_enamel",b,f,d,axis.x)
	harbor._quad("facade_roof",a,b,d,c,Vector3.DOWN)
	_put("facade_enamel",Vector3(x,y+.05,z+depth*.5),Vector3(width,.37,.24))

func _stair_tower(width: float, depth: float, height: float, side: float) -> void:
	# An external escape stair is open between a pair of real columns. Each
	# flight reverses onto a landing at the other end of the porch.
	var along_side := side*width*.365
	var z := depth*.5+1.92
	var first := maxi(2,ceili(height*.40/STOREY))
	var last := floori(height/STOREY)
	var base_height := first*STOREY
	_put("facade_cladding",Vector3(along_side,base_height*.5,z),Vector3(5.7,base_height,3.75))
	for end:float in [-1.,1.]:
		_put("facade_enamel",Vector3(along_side+end*2.55,(height+base_height)*.5,z+1.43),
			Vector3(.39,height-base_height+1.0,.42))
	for storey in range(first,last):
		var h := storey*STOREY
		var direction := -1. if storey%2==0 else 1.
		var lower := Vector3(along_side-1.91*direction,h,z)
		var upper := Vector3(along_side+1.91*direction,h+STOREY,z)
		_put("facade_enamel",upper,Vector3(1.55,.38,3.05))
		var run := upper-lower
		var stairs := Basis(Vector3.UP.cross(run).normalized(),run.normalized(),
			Vector3.UP.cross(run).normalized().cross(run.normalized()))
		harbor._box("facade_cladding",footing+axis*((lower+upper)*.5),
			Vector3(2.15,run.length(),.34),axis*stairs)
		harbor._beam("facade_enamel",footing+axis*(lower+Vector3(0,1.05,1.02)),
			footing+axis*(upper+Vector3(0,1.05,1.02)),.14)
	_put("facade_roof",Vector3(along_side,height+.62,z),Vector3(6.1,.47,3.91))

func _corner_loggias(width: float, depth: float, ledge: float, height: float, center: float, upper_z: float, upper_depth: float, side: float) -> void:
	# A stack of corner balconies wraps the projecting side of the smaller
	# top wing. Open ends and the balcony uprights are visible in silhouette.
	var edge := center+side*width*.355
	var z := upper_z+upper_depth*.36
	var d := depth*.43
	for storey in range(ceili(ledge/STOREY),floori(height/STOREY)):
		var y := storey*STOREY+.12
		_put("facade_enamel",Vector3(edge+side*.90,y,z),Vector3(2.15,.32,d))
		_put("facade_enamel",Vector3(edge+side*1.94,y+.59,z),Vector3(.19,.89,d))
		_put("facade_enamel",Vector3(edge+side*.98,y+.58,z+d*.49),Vector3(2.06,.90,.21))

func _west_concourse(left_plot: Vector4, right_plot: Vector4) -> void:
	# A covered double-deck footbridge spanning the west quay cutting. The
	# steel seats and knee braces sit in the sides of the connecting blocks.
	var a: Vector3 = harbor.point(Vector2(left_plot.x,left_plot.y),left_plot.z)
	var b: Vector3 = harbor.point(Vector2(right_plot.x,right_plot.y),right_plot.z)
	var height := floorf(a.y*.80/STOREY)*STOREY
	a = Vector3(a.x+12.5,height,a.z+2.0)
	b = Vector3(b.x-11.0,height,b.z+3.5)
	var along := a.direction_to(b)
	var crosswise := along.cross(Vector3.UP)
	var frame := Basis(along,Vector3.UP,crosswise)
	var mid := (a+b)*.5
	var length := a.distance_to(b)
	harbor._box("facade_glazing",mid+Vector3.UP*2.65,Vector3(length,5.30,7.),frame)
	harbor._box("facade_roof",mid+Vector3.UP*5.60,Vector3(length,.75,8.2),frame)
	harbor._box("facade_enamel",mid-Vector3.UP*.75,Vector3(length,1.56,8.2),frame)
	harbor.CIVIC.concourse_lights(harbor,mid,frame,length)
	for side:float in [-1.,1.]:
		var face := crosswise*side*3.72
		for support in 5:
			var foot := a.lerp(b,float(support)/5.)+face
			var top := a.lerp(b,float(support+1)/5.)+face+Vector3.UP*5.12
			harbor._beam("facade_cladding",foot,top,.90)
			harbor._beam("facade_cladding",foot,foot+Vector3.UP*5.12,.72)
		harbor._beam("facade_enamel",a+face-Vector3.UP*11.,a+face+along*15.-Vector3.UP,.99)
		harbor._beam("facade_enamel",b+face-Vector3.UP*11.,b+face-along*15.-Vector3.UP,.99)

func _transfer_station(survey: Vector3, span: float) -> void:
	var top: Vector3 = harbor.point(Vector2(survey.x,survey.y),survey.z)
	_site(top,-.20)
	var h := floorf(top.y/STOREY)*STOREY
	var tower_width := span*.23
	var clearance := span-tower_width
	for end:float in [-1.,1.]:
		var x := end*span*.50
		var y := h+end*STOREY*1.5
		_put("garnet" if survey.x>900. else "teal",Vector3(x,y*.5,0.),Vector3(tower_width,y,21.0))
		_put("facade_roof",Vector3(x,y+.30,0.),Vector3(tower_width+1.1,.72,22.0))
		_put("facade_enamel",Vector3(x+end*tower_width*.41,y*.5+1.65,-3.),
			Vector3(5.,y+3.3,14.5))
		_put("facade_roof",Vector3(x+end*tower_width*.41,y+3.52,-3.),
			Vector3(5.54,.51,15.1))
	# Crossing over the void between two vertical circulation cores. The
	# concourse rests on the towers, with a second, narrower service route below.
	var deck_y := h-STOREY*6.
	_put("facade_glazing",Vector3(0.,deck_y+.80,0.),Vector3(clearance+.28,STOREY*2.2,9.2))
	_put("facade_roof",Vector3(0.,deck_y+4.88,0.),Vector3(clearance+.33,.65,10.1))
	_put("facade_enamel",Vector3(0.,deck_y-3.25,0.),Vector3(clearance+.35,1.01,10.2))
	_put("facade_enamel",Vector3(0.,deck_y-STOREY*4.,-3.),Vector3(clearance+.27,2.4,4.2))
	for n in 8:
		var x := clearance*(-.5+(n+.5)/8.)
		_put("facade_cladding",Vector3(x,deck_y+.73,4.69),Vector3(.44,STOREY*2.1,.45))
