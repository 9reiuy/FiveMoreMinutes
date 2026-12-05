extends RefCounted

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")
const LINKS := preload("res://scripts/levels/chapter_01/air_chase/chase_backstreet_links.gd")

# Deck elevation, west and east addresses, and the faces of their structural walls.
const SITES := {
	0: [LINKS.WALK,42.7,Vector2(12.8,15.6),Vector2(-17.552,41.030)],
	2: [LINKS.CONCOURSE,52.7,Vector2(15.0,17.2),Vector2(7.135,55.419)],
	4: [LINKS.PLANT,49.1,Vector2(17.3,20.2),Vector2(-8.467,44.961)],
	8: [LINKS.WALK,42.3,Vector2(55.6,57.7),Vector2(-19.381,35.737)],
	9: [LINKS.CONCOURSE,48.2,Vector2(12.3,14.6),Vector2(-11.942,31.781)],
	10: [LINKS.PLANT,56.4,Vector2(53.8,56.0),Vector2(-17.175,36.622)],
	11: [LINKS.WALK,48.3,Vector2(55.9,57.6),Vector2(-44.849,13.224)],
	13: [LINKS.PLANT,44.4,Vector2(61.8,62.6),Vector2(-28.740,27.287)],
}

static func build(g: SET, sector: int) -> void:
	if not SITES.has(sector):
		return
	var plan: Array = SITES[sector]
	var use: int = plan[0]
	var elevation: float = plan[1]
	var address: Vector2 = plan[2] + Vector2.ONE*float(sector)*ROUTE.SECTOR_LENGTH
	var walls: Vector2 = plan[3]
	var west := Vector3(walls.x-.18,elevation,-address.x)
	var east := Vector3(walls.y+.18,elevation,-address.y)
	LINKS.build(g,west,east,use,sector,true)
	var basis := Basis.looking_at((east-west).normalized(),Vector3.UP,true)
	var width: float = LINKS.WIDTHS[use]
	_bearing(g,Transform3D(basis,west),width,-1.0)
	_bearing(g,Transform3D(basis,east),width,1.0)

static func _bearing(g: SET, frame: Transform3D, width: float, end: float) -> void:
	# The wall shoe carries the deck and the pair of brace feet below it.
	g.piece(g.box_mesh,"signal_steel",frame*Vector3(0,-.56,-end*.26),
		Vector3(width+.38,.73,2.38),frame.basis)
	for side: float in [-1.0,1.0]:
		var x := side*(width*.50-.14)
		var lower := Vector3(x,-2.67,-end*.11)
		g.piece(g.box_mesh,"tower_bronze",frame*lower,Vector3(.57,1.19,1.48),frame.basis)
		g.rod("chase_steel",frame*lower,frame*Vector3(x,-.84,-end*2.04),.39)
	var strip := frame*Vector3(0,-.947,-end*1.12)
	g.piece(g.box_mesh,"service_lens",strip,Vector3(width*.58,.08,.12),frame.basis)
