extends RefCounted
## One renderer for player interjections and enemy combat text; native bitmap strokes.
const FONT=preload("res://scripts/ui/crisp_interaction_font.gd")
const INK:=Color("edf2ff")
const DARK:=Color("121525")
const HALFTONE=preload("res://shaders/player_hurt_word_halftone.gdshader")
const FONT_SIZE := 12
static var _question_texture: Texture2D
static var _question_offset: Vector2

static func glyph_pose(t: float,index: int,lifetime: float=.85) -> Dictionary:
	var local:=t-index*.028
	if local<0: return {"visible":false}
	var size:=1.0
	if local<.075: size=lerpf(.45,1.35,local/.075)
	elif local<.16: size=lerpf(1.35,.92,(local-.075)/.085)
	elif local<.25: size=lerpf(.92,1.0,(local-.16)/.09)
	var bounce:=sin(clampf(local/.25,0,1)*TAU)*4.0*maxf(0,1-local/.3)
	var tilt:=(-1.0 if index%2==0 else 1.0)*(.10+maxf(0,1-local/.3)*.22)
	return {"visible":true,"scale":Vector2(roundf(1.65*size*8)/8,roundf(1.65*size*(1.0+.12*sin(local*25)*maxf(0,1-local/.3))*8)/8),"rotation":tilt,"offset":Vector2(0,roundf(-bounce)),"alpha":clampf((lifetime-t)/.22,0,1)}

static func draw(target: Control,text: String,origin: Vector2,t: float,shadow: bool,size: float=1.0,ink: Color=INK,lifetime: float=.85,question_fill: float=0.0) -> void:
	var font: Font=FONT.get_font()
	var widths: Array[float]=[]
	var width:=0.0
	# Caller scale is capped: even the pop peak never exceeds player-hurt lettering.
	var multiplier:=clampf(size,.1,1.0)
	for glyph in text:
		var advance:=font.get_string_size(glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x+2
		widths.append(advance); width+=advance*1.65*multiplier
	var cursor: float=-width*.5
	for i in text.length():
		var pose:=glyph_pose(t,i,lifetime)
		var advance:=widths[i]*1.65*multiplier
		if pose.visible:
			var center: Vector2=(origin+Vector2(cursor+advance*.5,-8*multiplier)+pose.offset*multiplier).round()
			if shadow: center+=Vector2(5,5)*multiplier
			target.draw_set_transform(center,pose.rotation,pose.scale*multiplier)
			var baseline:=Vector2(-widths[i]*.5,5)
			var glyph:=text.substr(i,1)
			var alpha: float=pose.alpha
			if shadow:
				for offset in [Vector2.ZERO,Vector2.RIGHT]:
					target.draw_string(font,baseline+offset,glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,Color("aaa1c2",alpha))
			else:
				# FontFile outlines break this bitmap face under transforms; dilate glyphs.
				for y in range(-1,2):
					for x in range(-1,3):
						target.draw_string(font,baseline+Vector2(x,y),glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,Color(DARK,alpha))
				for offset in [Vector2.ZERO,Vector2.RIGHT]:
					target.draw_string(font,baseline+offset,glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,Color(ink,alpha))
				if glyph == "？" and question_fill > 0.0:
					_draw_question_fill(target, font, baseline, question_fill, alpha)
		cursor+=advance
	target.draw_set_transform(Vector2.ZERO)


static func _draw_question_fill(target: Control, font: Font, baseline: Vector2, progress: float, alpha: float) -> void:
	if _question_texture == null:
		# Use the original bitmap font's mask and baseline, including its bearings.
		var server := TextServerManager.get_primary_interface()
		var font_rid := font.get_rids()[0]
		var slot := Vector2i(FONT_SIZE, 0)
		var glyph := server.font_get_glyph_index(font_rid, FONT_SIZE, "？".unicode_at(0), 0)
		server.font_render_glyph(font_rid, slot, glyph)
		var atlas_index := server.font_get_glyph_texture_idx(font_rid, slot, glyph)
		var ink_rect := Rect2i(server.font_get_glyph_uv_rect(font_rid, slot, glyph))
		var atlas := server.font_get_texture_image(font_rid, slot, atlas_index)
		if atlas == null or not ink_rect.has_area():
			return
		_question_texture = ImageTexture.create_from_image(atlas.get_region(ink_rect))
		_question_offset = server.font_get_glyph_offset(font_rid, slot, glyph)

	var glyph_size := _question_texture.get_size()
	var rows := roundf(glyph_size.y * clampf(progress, 0.0, 1.0))
	if rows <= 0.0:
		return
	var cropped := Rect2(0, glyph_size.y - rows, glyph_size.x, rows)
	var at := baseline + _question_offset + cropped.position
	for offset in [Vector2.ZERO, Vector2.RIGHT]:
		target.draw_texture_rect_region(_question_texture, Rect2(at + offset, cropped.size), cropped, Color(Color.WHITE, alpha))
