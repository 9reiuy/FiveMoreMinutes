extends RefCounted

const Set := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const Pipes := preload("res://scripts/levels/chapter_01/air_chase/chase_pipe_network.gd")
const DISPLAY := preload("res://scripts/levels/chapter_01/air_chase/chase_display.gdshader")
const ARCHIVE := preload("res://art/chapter18_air_chase/media_district_campaigns.png")
const MARKET := preload("res://art/chapter18_air_chase/market_campaigns.png")
enum Campaign { OCTANT, NIGHT_PRESS, BAMBOO, HORIZON, TONEJET, NORTH_WAVE }
const POSTERS := [
	[ARCHIVE, Rect2(32,24,864,486), Color("86c8f4"), 1.60],
	[ARCHIVE, Rect2(952,24,864,486), Color("da91bd"), 1.36],
	[ARCHIVE, Rect2(232,566,528,900), Color("f2ab62"), 1.83],
	[ARCHIVE, Rect2(1088,566,528,900), Color("90a7f4"), 1.58],
	[MARKET, Rect2(768,168,768,432), Color("eab478"), 1.68],
	[MARKET, Rect2(0,1720,896,504), Color("79cbbd"), 1.51],
]

static func picture_size(campaign: int, width: float) -> Vector2:
	var crop: Rect2 = POSTERS[campaign][1]
	return Vector2(width,width*crop.size.y/crop.size.x)

static func picture_screen(g: Set, wall: Transform3D, campaign: int, width: float, tilt: float) -> void:
	var poster: Array = POSTERS[campaign]
	var crop: Rect2 = poster[1]
	var height := picture_size(campaign,width).y
	var finish := "StreetPicture%d" % campaign
	if not g.surfaces.has(finish):
		var atlas: Texture2D = poster[0]
		var origin := crop.position/atlas.get_size()
		var size := crop.size/atlas.get_size()
		var surface := ShaderMaterial.new()
		surface.shader = DISPLAY
		surface.set_shader_parameter(&"poster_atlas",atlas)
		surface.set_shader_parameter(&"poster_region",Vector4(origin.x,origin.y,size.x,size.y))
		surface.set_shader_parameter(&"phosphor_grid",(crop.size*.102).round())
		surface.set_shader_parameter(&"backlight",poster[3])
		g.surfaces[finish] = surface

	var stand_off := .36+sin(tilt)*height*.5
	var frame := wall*Transform3D(Basis(Vector3.RIGHT,-tilt),Vector3.BACK*stand_off)
	g.piece(g.box_mesh,"iron",frame.origin,Vector3(width+.22,height+.19,.19),frame.basis)
	g.piece(g.box_mesh,"tar",frame*Vector3(0,0,.108),Vector3(width+.035,height+.035,.045),frame.basis)
	g.piece(g.pane_mesh,finish,frame*Vector3(0,0,.135),Vector3(width,height,1.0),frame.basis)
	for side: float in [-1.0,1.0]:
		var x := side*width*.38
		var plate := wall*Vector3(x,0,.025)
		g.piece(g.box_mesh,"painted_rail",plate,Vector3(.16,height*.86,.112),wall.basis)
		for level: float in [-.33,.33]:
			var y := height*level
			g.rod("iron",wall*Vector3(x,y-.13,.04),frame*Vector3(x,y,-.04),.092)
	for slot in 4:
		var grille := frame*Vector3((float(slot)-1.5)*width*.16,height*.5+.012,.110)
		g.piece(g.box_mesh,"black",grille,Vector3(width*.093,.038,.027),frame.basis)
	var spill := g.lamp(frame*Vector3(0,-height*.23,.72),poster[2],minf(3.0,width*.68),width+3.7)
	spill.light_volumetric_fog_energy = .73

static func utility_span(g: Set, a: Vector3, b: Vector3, diameter: float, drop: float) -> void:
	var forward := (b-a).normalized()
	var throat := minf(1.08,a.distance_to(b)*.24)
	var elbow_a := a+forward*throat
	var elbow_b := b-forward*throat
	var low_a := elbow_a-Vector3.UP*drop
	var low_b := elbow_b-Vector3.UP*drop
	var pipe := Pipes.new()
	pipe.name = "UtilityPipeCrossing"
	pipe.add_pipe(PackedVector3Array([a,elbow_a,low_a,low_b,elbow_b,b]),
		Transform3D.IDENTITY,g.surfaces.iron,diameter)
	pipe.bake()
	g.root.add_child(pipe,true)
	for wall: Vector3 in [a,b]:
		var inward := forward if wall==a else -forward
		g.rod("painted_rail",wall-inward*.12,wall+inward*.25,diameter*1.52)
		g.rod("slate",wall+inward*.10,wall+inward*.30,diameter*1.27)
		var brace := wall-Vector3.UP*(drop+.57)
		g.rod("iron",brace,wall+inward*(throat+.43)-Vector3.UP*drop,diameter*.19)
	for t: float in [.25,.52,.79]:
		var joint := low_a.lerp(low_b,t)
		g.rod("painted_rail",joint-forward*.082,joint+forward*.082,diameter*1.22)

static func cable_bundle(g: Set, a: Vector3, b: Vector3, sag: float) -> void:
	var side := Vector3.UP.cross(a.direction_to(b))
	for wire in 3:
		var offset := side*(float(wire)-1.0)*.11+Vector3.DOWN*float(wire)*.085
		var previous := a+offset
		for segment in range(1,9):
			var p := float(segment)/8.0
			var at := a.lerp(b,p)+offset-Vector3.UP*(4.0*p*(1.0-p))*sag*(1.0+.19*wire)
			g.rod("tar",previous,at,.041 if wire==0 else .031)
			previous = at
	for wall: Vector3 in [a,b]:
		g.box("iron",wall,Vector3(.29,.48,.27))
