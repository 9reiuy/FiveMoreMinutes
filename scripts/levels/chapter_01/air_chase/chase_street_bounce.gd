extends RefCounted

const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const MASONRY := preload("res://scripts/levels/chapter_01/air_chase/chase_tower_masonry.gdshader")
const METAL := preload("res://scripts/levels/chapter_01/air_chase/chase_metal.gdshader")
const PAVING := preload("res://scripts/levels/chapter_01/air_chase/chase_market_paving.gdshader")
const CANVAS := preload("res://scripts/levels/chapter_01/air_chase/chase_canvas.gdshader")
const PATRON := preload("res://scripts/levels/chapter_01/air_chase/chase_street_patrons.gdshader")
const RECEIVERS := {MASONRY: 1.18, METAL: .88, PAVING: .76, CANVAS: .92, PATRON: .57}
const SAMPLE := &"street_bounce_surface"
const SPREAD := &"street_bounce_spread"
const CELL_LENGTH := 2.0
const BOTTOM := -70.0
const BAND_PIXELS := 102
const LUMINANCE := Vector3(.2126,.7152,.0722)

# The receiver is the surface the fixture is aimed at, in the light parent's coordinates.
static func mark(light: SpotLight3D, receiver: Vector3, span: Vector2, strength: float) -> void:
	light.set_meta(SAMPLE,receiver)
	light.set_meta(SPREAD,Vector3(span.x,span.y,strength))

static func bake(host: Node3D, palette: Dictionary) -> void:
	var columns := roundi(ROUTE.LOOP_LENGTH/CELL_LENGTH)
	var cells := PackedVector4Array()
	cells.resize(columns*BAND_PIXELS*2)
	for light: SpotLight3D in host.find_children("*","SpotLight3D",true,false):
		if not light.has_meta(SAMPLE):
			continue
		var parent := light.get_parent() as Node3D
		var center := host.to_local(parent.to_global(light.get_meta(SAMPLE)))
		_add_pool(cells,columns,center,light.get_meta(SPREAD),light.light_color)
	var image := Image.create_empty(columns,BAND_PIXELS*2,false,Image.FORMAT_RGBAH)
	for row in BAND_PIXELS*2:
		for column in columns:
			var sample := cells[row*columns+column]
			image.set_pixel(column,row,Color(sample.x,sample.y,sample.z,sample.w))
	var field := ImageTexture.create_from_image(image)
	for material: Material in palette.values():
		if material is ShaderMaterial and RECEIVERS.has(material.shader):
			material.set_shader_parameter(&"street_bounce_field",field)
			material.set_shader_parameter(&"street_bounce_grid",
				Vector4(ROUTE.LOOP_LENGTH,BOTTOM,float(BAND_PIXELS),RECEIVERS[material.shader]))

static func _add_pool(cells: PackedVector4Array, columns: int, hit: Vector3, spread: Vector3, color: Color) -> void:
	var address := fposmod(-hit.z,ROUTE.LOOP_LENGTH)
	var bank_row := BAND_PIXELS if hit.x>ROUTE.axis(address,true) else 0
	# Keep the fixture hue but include light reflected by pale concrete and dust.
	var linear := color.srgb_to_linear()
	var tint := Vector3(.73,.74,.76).lerp(Vector3(linear.r,linear.g,linear.b),.69)
	tint /= tint.dot(LUMINANCE)
	var contribution := Vector4(tint.x,tint.y,tint.z,hit.x)*spread.z
	var first := floori((address-spread.x)/CELL_LENGTH)
	var last := ceili((address+spread.x)/CELL_LENGTH)
	var bottom := maxi(0,floori(hit.y-BOTTOM-spread.y))
	var top := mini(BAND_PIXELS-1,ceili(hit.y-BOTTOM+spread.y))
	for row in range(bottom,top+1):
		var rise := (BOTTOM+float(row)+.5-hit.y)/spread.y
		var base := (bank_row+row)*columns
		for column in range(first,last+1):
			var along := ((float(column)+.5)*CELL_LENGTH-address)/spread.x
			var weight := maxf(0.0,1.0-rise*rise-along*along)
			cells[base+posmod(column,columns)] += contribution*(weight*weight)
