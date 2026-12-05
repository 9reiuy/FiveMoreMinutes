extends RefCounted
## Lighting details fixed to the occupied parts of the harbor's public buildings.

const FACADE := preload("res://scripts/story/red_sea_building_facades.gd")
const GLAZING := preload("res://shaders/preview/red_sea_civic_glass.gdshader")
const LETTERING := preload("res://art/story/chapter1/red_sea/quay_exchange_lettering.res")
const PORT_WINGS := preload("res://art/story/chapter1/red_sea/port_direction_04.res")
const LIGHTBOX := preload("res://shaders/preview/red_sea_quay_lightbox.gdshader")

static func glass(label:String, site:Vector3, height:float, kind:int) -> ShaderMaterial:
	var material:=ShaderMaterial.new()
	material.resource_name=label
	material.shader=GLAZING
	material.set_shader_parameter("glass_normal",FACADE.GLASS_NORMAL)
	material.set_shader_parameter("casting",FACADE.PLASTER)
	material.set_shader_parameter("station",site)
	material.set_shader_parameter("deck_height",height)
	material.set_shader_parameter("use_case",kind)
	return material

static func exchange_sign(harbor, site:Vector3, height:float) -> void:
	# The sign is bolted to the seaward edge of the taller exchange wing.
	var normal:=Vector3.BACK
	var frame:=Basis.IDENTITY
	var origin:=site+Vector3(12.1,height*.692,19.42)
	var size:=Vector2(6.7,26.8)
	for y in [-9.9,10.4]:
		harbor._box("facade_enamel",origin-normal*1.25+Vector3.UP*y,Vector3(4.2,.62,2.65),frame)
	harbor._box("facade_enamel",origin,Vector3(size.x+.62,size.y+.74,.74),frame)
	_lit_surface(harbor,"QuayExchangeLightbox",origin+normal*.39,frame,size,0)

static func _lit_surface(harbor, label:String, face_center:Vector3, frame:Basis, size:Vector2, fitting:int) -> void:
	var material:=ShaderMaterial.new()
	material.resource_name=["Quay exchange backlit enamel","Dock 04 painted direction sign","Concourse opal lamps"][fitting]
	material.shader=LIGHTBOX
	material.set_shader_parameter("fitting",fitting)
	material.set_shader_parameter("divisions",maxf(12.,roundf(size.x/3.6)))
	material.set_shader_parameter("letters",PORT_WINGS if fitting==1 else LETTERING)
	material.set_shader_parameter("brushed",FACADE.GLASS_NORMAL)
	var sheet:=QuadMesh.new()
	sheet.size=size
	sheet.material=material
	var face:=MeshInstance3D.new()
	face.name=label
	face.mesh=sheet
	face.transform=Transform3D(frame,face_center)
	harbor.structures.add_child(face,true)

static func dock_direction(harbor, eave:Vector3, width:float, depth:float) -> void:
	var span:=width*.95
	var size:=Vector2(span,span*.50)
	var center:=Vector3(eave.x,eave.y-size.y*.62,eave.z+depth*.5+1.14)
	# Eave-mounted backlit wayfinding box. Its feet pass behind the uprights
	# to the roof beam. The front stands clear of the steel door mullions.
	for end:float in [-.37,.37]:
		harbor._box("facade_enamel",center+Vector3(span*end,0.,-.70),Vector3(.59,size.y+.92,1.65))
	harbor._box("facade_enamel",center,Vector3(span+.44,size.y+.54,.66))
	_lit_surface(harbor,"Dock04Wayfinding",center+Vector3.BACK*.35,Basis.IDENTITY,size,1)

static func concourse_lights(harbor, mid:Vector3, axis:Basis, length:float) -> void:
	var normal:=axis.z if axis.z.z>0. else -axis.z
	var basis:=Basis(Vector3.UP.cross(normal),Vector3.UP,normal)
	var center:=mid+normal*3.90+Vector3.UP*2.75
	harbor._box("facade_enamel",center,Vector3(length*.97,3.21,.39),basis)
	_lit_surface(harbor,"WestConcourseOpalGlass",center+normal*.22,basis,Vector2(length*.963,2.94),2)

static func access_lighting(harbor, a:Vector3, b:Vector3) -> void:
	# The replacement service walkway follows the inclined conveyor, including
	# its slope. The shoreward face is in front of the conveyor's steel braces.
	var along:=a.direction_to(b)
	var normal:=along.cross(Vector3.UP).normalized()
	if normal.z<0.: normal=-normal
	var right:=along if along.cross(Vector3.UP).dot(normal)>0. else -along
	var up:=normal.cross(right)
	var basis:=Basis(right,up,normal)
	var span:=a.distance_to(b)
	var center:=(a+b)*.5+normal*1.07+up*.76
	harbor._box("facade_cladding",center,Vector3(span-.23,3.27,1.87),basis)
	_lit_surface(harbor,"PortServiceWalkLamps",center+normal*.97,basis,Vector2(span-.63,2.72),2)

static func high_gallery(harbor, a:Vector3, b:Vector3) -> void:
	# Enclosed shift-change gallery rising from one works roof to the next.
	# Both landings penetrate the ridge and have an extended street frontage.
	var along:=a.direction_to(b)
	var normal:=along.cross(Vector3.UP).normalized()
	if normal.z<0.: normal=-normal
	var right:=along if along.cross(Vector3.UP).dot(normal)>0. else -along
	var up:=normal.cross(right)
	var basis:=Basis(right,up,normal)
	var walk:=(a+b)*.5+up*3.
	var span:=a.distance_to(b)
	harbor._box("facade_cladding",walk,Vector3(span,7.0,8.1),basis)
	harbor._box("facade_roof",walk+up*3.79,Vector3(span+.50,.64,9.1),basis)
	_lit_surface(harbor,"ShipyardGallery",walk+normal*4.08,basis,Vector2(span-.36,6.1),2)
	for i:int in 2:
		var landing:Vector3=a if i==0 else b
		var width:=21. if i==0 else 14.
		harbor._box("facade_cladding",landing+Vector3.UP*3.,Vector3(width,7.1,9.5))
		harbor._box("facade_roof",landing+Vector3.UP*6.79,Vector3(width+1.2,.62,10.5))
		_lit_surface(harbor,"GalleryLanding",landing+Vector3(0.,3.,4.79),Basis.IDENTITY,Vector2(width-.62,5.31),2)

static func furnace_windows(harbor, eave:Vector3, width:float, depth:float, index:int) -> void:
	# High level clerestories illuminate the gantry floor. Doors and the
	# back of each hall stay dark. Bays on the corner share an end column.
	var h:=eave.y
	var lane:=eave+Vector3(-width*.03,-h*(.28 if index%2==0 else .37),depth*.5+.18)
	var length:=width*(.76 if index==7 else .67)
	var opening:=clampf(h*.21,2.1,4.4)
	harbor._box("facade_enamel",lane,Vector3(length+.4,opening+.49,.78))
	harbor._box("rolling_mill_glass",lane+Vector3.BACK*.49,Vector3(length,opening,.32))
	harbor._box("facade_roof",lane+Vector3(0,opening*.5+.41,.75),Vector3(length+.91,.38,1.75))
	if index in [3,7,9]:
		var side:=eave+Vector3(-width*.5-.13,lane.y-h,depth*.20)
		harbor._box("facade_enamel",side,Vector3(.72,opening+.40,depth*.44+.4))
		harbor._box("rolling_mill_glass",side+Vector3.LEFT*.44,Vector3(.25,opening,depth*.44))

