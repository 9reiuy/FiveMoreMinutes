extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LETTERING := preload("res://scripts/levels/chapter_01/air_chase/chase_trade_lettering.gdshader")
const ATLAS := preload("res://art/chapter18_air_chase/trade_signs.png")

enum { COOKSHOP, REPAIR, PROVISIONS, TEAHOUSE, DISPATCH, CLOSED, MARKET, PRODUCE, FISH }

const CELL := Vector2(320,112)
const FACE := Vector2(296,88)
const ATLAS_SIZE := Vector2(2048,1024)
const LETTERING_BATCH := &"trade_lettering_batch"

static var _paint: ShaderMaterial


static func place(g: SET, frame: Transform3D, at: Vector3, size: Vector2, trade: int, seed: int) -> void:
	if _paint==null:
		_paint = ShaderMaterial.new()
		_paint.shader = LETTERING
		_paint.set_shader_parameter(&"trade_signs",ATLAS)
	if not g.root.has_meta(LETTERING_BATCH):
		g.root.set_meta(LETTERING_BATCH,SET.BUILDER.MeshBuilder.new())
	var faces := g.root.get_meta(LETTERING_BATCH) as SET.BUILDER.MeshBuilder
	var variant := posmod(seed,5)
	var top_left := (CELL*Vector2(variant,trade)+Vector2(12.5,12.5))/ATLAS_SIZE
	var bottom_right := top_left+(FACE-Vector2.ONE)/ATLAS_SIZE
	var center := frame*at
	var dx := frame.basis.x*minf(size.x,size.y*5.2)*.50
	var dy := frame.basis.y*size.y*.50
	faces.quad(_paint,center-dx+dy,center+dx+dy,center+dx-dy,center-dx-dy,frame.basis.z,
		top_left,Vector2(bottom_right.x,top_left.y),bottom_right,Vector2(top_left.x,bottom_right.y))


static func flush(g: SET) -> void:
	if not g.root.has_meta(LETTERING_BATCH):
		return
	var faces := g.root.get_meta(LETTERING_BATCH) as SET.BUILDER.MeshBuilder
	var face_mesh := MeshInstance3D.new()
	face_mesh.name = "TradeLettering"
	face_mesh.mesh = faces.bake()
	face_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.root.add_child(face_mesh)
	g.root.remove_meta(LETTERING_BATCH)
