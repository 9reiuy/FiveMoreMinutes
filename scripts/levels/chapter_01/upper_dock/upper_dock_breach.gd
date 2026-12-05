extends Node3D

const ART := preload("res://scripts/levels/chapter_01/upper_dock/upper_dock_art.gd")
const BURST := preload("res://scripts/dream/explosion_stylized_burst_3d.gd")
const GRAVITY := 18.0
const SEED := 4092

class DoorFragment:
	var mesh: MeshInstance3D
	var start: Vector3
	var velocity: Vector3
	var spin: Vector3
	var landing: float

var _closed_door: MeshInstance3D
var _burst: BURST
var _dust: FogVolume
var _flash: OmniLight3D
var _fragments: Array[DoorFragment] = []

func build(hall: ART) -> void:
	_closed_door = hall.transfer_door
	_burst = BURST.new()
	add_child(_burst)
	_burst.set_surface_context(0.0,false)
	_burst.activate(Vector3(0,2.08,ART.DOOR_PLANE+.25),1.55,SEED)
	_dust = ART._fog(self,"BreachDust",Vector3(0,1.82,ART.DOOR_PLANE),Vector3(9.8,4.1,6),0.0,1.12,Color("92908a"))
	_flash = ART._omni(self,"BreachFlash",Vector3(0,2.25,ART.DOOR_PLANE+.65),Color("ffd7a9"),0.0,17.0)
	_flash.light_volumetric_fog_energy = .84
	_build_fragments(hall.steel,hall.frame,hall.edge)
	present(-1.0)

func present(age: float) -> void:
	var broken := age >= 0.0
	_closed_door.visible = not broken
	visible = broken
	if not broken:
		return
	_burst.visible = age < 2.65
	if _burst.visible:
		_burst.set_age(age)
	_flash.light_energy = 62.0 * (1.0-smoothstep(.035,.24,age))
	_dust.visible = age < 5.5
	if _dust.visible:
		var bloom := smoothstep(0.0,1.3,age)
		var spread := smoothstep(0.0,4.6,age)
		_dust.position.z = ART.DOOR_PLANE+1.95*bloom+3.15*spread
		_dust.size = Vector3(9.8+3.6*spread,4.1+1.2*bloom,6.0+4.8*bloom+10.0*spread)
		var density := .47*smoothstep(0.0,.19,age)*(1.0-smoothstep(.88,5.5,age))
		(_dust.material as ShaderMaterial).set_shader_parameter(&"concentration",density)
	for piece in _fragments:
		var flight := minf(age,piece.landing)
		var slide := smoothstep(0.0,.46,age-piece.landing)
		var bounce := sin(PI*slide)*.27
		var drift := piece.velocity*(flight + .16*slide)
		var height := piece.start.y+piece.velocity.y*flight-.5*GRAVITY*flight*flight
		piece.mesh.position = Vector3(piece.start.x+drift.x,height+bounce,piece.start.z+drift.z)
		var spin := piece.spin*flight
		var flat := Vector3(-PI*.5,spin.y,0)
		piece.mesh.rotation = spin.lerp(flat,smoothstep(piece.landing-.10,piece.landing+.36,age))

func _build_fragments(face: Material, backing: Material, torn_edge: Material) -> void:
	const COLUMNS := 6
	const ROWS := 4
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var grid: Array[PackedVector2Array] = []
	for row in ROWS+1:
		var points := PackedVector2Array()
		for column in COLUMNS+1:
			var x := (float(column)/COLUMNS-.5)*ART.DOOR_WIDTH
			var y := float(row)/ROWS*ART.DOOR_HEIGHT
			if column>0 and column<COLUMNS:
				x += random.randf_range(-.42,.42)
			if row>0 and row<ROWS:
				y += random.randf_range(-.26,.26)
			points.append(Vector2(x,y))
		grid.append(points)
	for row in ROWS:
		for column in COLUMNS:
			var a := grid[row][column]
			var b := grid[row][column+1]
			var c := grid[row+1][column+1]
			var d := grid[row+1][column]
			if (row+column)%3 == 1:
				_add_fragment(PackedVector2Array([a,b,d]),face,backing,torn_edge,random)
				_add_fragment(PackedVector2Array([b,c,d]),face,backing,torn_edge,random)
			else:
				_add_fragment(PackedVector2Array([a,b,c,d]),face,backing,torn_edge,random)

func _add_fragment(outline: PackedVector2Array, face: Material,
		backing: Material, torn_edge: Material, random: RandomNumberGenerator) -> void:
	var middle := Vector2.ZERO
	for point in outline:
		middle += point
	middle /= outline.size()
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for point in outline:
		var flat := (point-middle)*.993
		var bend := random.randf_range(-.085,.085)
		front.append(Vector3(flat.x,flat.y,.11+bend))
		back.append(Vector3(flat.x,flat.y,-.10+bend))
	var builder := ART.W.MeshBuilder.new()
	for i in range(1,outline.size()-1):
		builder._tri(face,front[0],front[i],front[i+1],Vector3.BACK,Vector2.INF,Vector2.INF,Vector2.INF)
		builder._tri(backing,back[0],back[i],back[i+1],Vector3.FORWARD,Vector2.INF,Vector2.INF,Vector2.INF)
	for edge in outline.size():
		var next := (edge+1)%outline.size()
		var along := outline[next]-outline[edge]
		builder.quad(torn_edge,front[edge],front[next],back[next],back[edge],Vector3(along.y,-along.x,0))
	_add_ribs(builder,outline,middle,backing)
	var piece := DoorFragment.new()
	piece.mesh = ART._mesh(self,"TornDoorPanel",builder)
	piece.start = Vector3(middle.x,middle.y,ART.DOOR_PLANE)
	var away := signf(middle.x)
	piece.velocity = Vector3(away*random.randf_range(2.3,5.9),random.randf_range(1.55,4.7),random.randf_range(5.2,12.7))
	piece.spin = Vector3(random.randf_range(4.3,10.0),away*random.randf_range(2.0,5.2),random.randf_range(-3.8,3.8))
	var speed_y := piece.velocity.y
	piece.landing = (speed_y+sqrt(speed_y*speed_y+2.0*GRAVITY*(middle.y-.15)))/GRAVITY
	_fragments.append(piece)

func _add_ribs(builder: ART.W.MeshBuilder, outline: PackedVector2Array, center: Vector2, material: Material) -> void:
	for row in 8:
		var y := .38+float(row)*.641
		var low := INF
		var high := -INF
		for edge in outline.size():
			var a := outline[edge]
			var b := outline[(edge+1)%outline.size()]
			if (a.y>y) == (b.y>y):
				continue
			var x := lerpf(a.x,b.x,(y-a.y)/(b.y-a.y))
			low = minf(low,x)
			high = maxf(high,x)
		if high-low>.1:
			builder.box(material,Vector3((low+high)*.5-center.x,y-center.y,.178),Vector3(high-low-.07,.048,.11))
