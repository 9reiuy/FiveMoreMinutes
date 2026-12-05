extends RefCounted

## Original Procedural Signs 3D + Nivalis-style Neon Signs (14),
## Stylized/Cutout/Curved Billboards & LED Tickers (12),
## and Volumetric Holograms / 3D Extruded Channel Brands (10) for Chapter 1-8 (36 total).

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const HIGHRISES := preload("res://scripts/levels/chapter_01/air_chase/chase_highrises.gd")
const DISTRICT_LIGHTING := preload("res://scripts/levels/chapter_01/air_chase/chase_district_lighting.gd")
const ROUTE := preload("res://scripts/levels/chapter_01/air_chase/chase_run.gd")

const NEON_SHADER := preload("res://scripts/levels/chapter_01/air_chase/chase_neon_sign.gdshader")
const BILLBOARD_SHADER := preload("res://scripts/levels/chapter_01/air_chase/chase_nivalis_billboard.gdshader")
const HOLO_SHADER := preload("res://scripts/levels/chapter_01/air_chase/chase_hologram.gdshader")

const NEON_ATLAS := preload("res://art/chapter18_air_chase/nivalis_neon_atlas.png")
const BILLBOARD_ATLAS := preload("res://art/chapter18_air_chase/nivalis_billboards_atlas.png")
const HOLO_ATLAS := preload("res://art/chapter18_air_chase/nivalis_holo_brands_atlas.png")

const ATLAS_SIZE_BB := 4096.0
const ATLAS_SIZE_HOLO := 2048.0
const MODEL_DIR := "res://art/chapter18_air_chase/models/"

# 14 Video-Authentic Procedural Signs 3D Multilingual Neon Signs (N01 - N14):
# [id, glb, title, norm_size_m, anim_speed, trim_finish, spill_hex]
const NEON_ITEMS := [
	["N01", "n01", "CYBERPORT Nightpulse · ROOFTOP WIRE-GRID", Vector2(6.15, 2.39), 2.6, "ad_aqua", "6befff"],
	["N02", "n02", "RAMEN ラーメン屋本舗 · RUSTY STEEL PAN", Vector2(4.77, 1.90), 2.2, "ad_coral", "ff5844"],
	["N03", "n03", "寿司 SUSHI · METAL PAN", Vector2(3.09, 1.60), 2.4, "ad_honey", "ffa638"],
	["N04", "n04", "最高のカラオケ · DOUBLE-FRAME NEON", Vector2(4.22, 1.40), 2.5, "ad_orchid", "ff42b8"],
	["N05", "n05", "네온포차 · KOREAN WIRE-GRID NEON", Vector2(4.30, 1.59), 2.6, "ad_orchid", "e838ff"],
	["N06", "n06", "九龍冰室 · ZH BULB MARQUEE", Vector2(3.72, 1.52), 2.8, "neon_jade", "28ff96"],
	["N07", "n07", "КИБЕР-БАР · CYRILLIC WIRE-GRID", Vector2(5.00, 1.64), 2.7, "ad_aqua", "52e4ff"],
	["N08", "n08", "SODA BAR ไซเบอร์ · ACID-LIME NEON", Vector2(3.90, 1.42), 3.0, "neon_jade", "a8ff28"],
	["N09", "n09", "映画館 CINEMA · POPCORN METAL PAN", Vector2(3.97, 1.77), 2.5, "ad_honey", "ffd23e"],
	["N10", "n10", "空室あり MOTEL · VERTICAL ARROW", Vector2(1.59, 4.03), 3.2, "ad_coral", "ff3450"],
	["N11", "n11", "深夜酒場 · BRUSH CANTILEVER", Vector2(1.59, 3.95), 2.2, "ad_honey", "ffae36"],
	["N12", "n12", "CYBER REPAIR 義体整備 · RIBBED PAN", Vector2(4.02, 1.77), 2.4, "ad_aqua", "42ecff"],
	["N13", "n13", "CLUB PULSE Live 24H · ROOFTOP GRID", Vector2(5.30, 2.29), 3.1, "ad_orchid", "d846ff"],
	["N14", "n14", "24H 営業中 · OVAL DOT-GOTHIC", Vector2(4.12, 1.74), 2.3, "ad_coral", "ff6c48"],
]

# 12 Video-Authentic CC0 Photo Skyscraper Screens (with PPT Entrance/Exit Alt Slides) & Weathered Lightboxes (B01 - B12):
# [id, key, title, rect_px, aspect_size_m, alt_rect_px, ppt_style, cycle_dur, trim_finish, spill_hex, rig_kind, scroll_speed]
# rig_kind: "curved", "corner", "gantry", "lightbox_wide", "lightbox_sleeve", "ticker"
const BILLBOARD_ITEMS := [
	["B01", "quasar_vr", "QUASAR VR // SONIC CORE [CURVED]", Rect2(32, 32, 1024, 512), Vector2(8.0, 4.0), Rect2(32, 2400, 1024, 512), 0, 6.8, "ad_orchid", "82c8ff", "curved", 0.0],
	["B02", "seekfree", "SEEKFREE 零界装甲 // APEX STORM [CORNER]", Rect2(32, 1088, 576, 1024), Vector2(4.5, 8.0), Rect2(32, 2960, 576, 1024), 1, 7.4, "ad_aqua", "48e4ff", "corner", 0.0],
	["B03", "sonora_southpaw", "SONORA SOUTH PAW // NEON HEART [CURVED]", Rect2(640, 1088, 512, 1024), Vector2(4.0, 8.0), Rect2(640, 2960, 512, 1024), 2, 7.0, "neon_jade", "84ffbe", "curved", 0.0],
	["B04", "pulse_audio", "PULSE AUDIO // AMBER LOUNGE [CORNER]", Rect2(1184, 1088, 768, 768), Vector2(6.0, 6.0), Rect2(1184, 2960, 768, 768), 3, 7.6, "ad_aqua", "56d8ff", "corner", 0.0],
	["B05", "gourmet_ramen", "極上豚骨 RAMEN // WAGYU BURGER [GANTRY]", Rect2(1088, 32, 1024, 512), Vector2(8.0, 4.0), Rect2(1088, 2400, 1024, 512), 4, 6.6, "ad_honey", "ffb454", "gantry", 0.0],
	["B06", "shioya_izakaya", "元祖 汐屋 · ACRYLIC LIGHTBOX", Rect2(32, 576, 1024, 480), Vector2(7.8, 3.65), Rect2(), -1, 0.0, "ad_honey", "e8dec4", "lightbox_wide", 0.0],
	["B07", "cleaning_shop", "クリーニング · PINK LIGHTBOX", Rect2(2144, 32, 1024, 384), Vector2(7.8, 2.92), Rect2(), -1, 0.0, "ad_coral", "f2c4d4", "lightbox_wide", 0.0],
	["B08", "toritengu", "鳥天狗 TORITENGU · YELLOW BOX", Rect2(1088, 576, 1024, 440), Vector2(7.6, 3.26), Rect2(), -1, 0.0, "ad_honey", "f2cb4e", "lightbox_wide", 0.0],
	["B09", "kaiou_suisan", "海王水産 市場 · VERMILION BOX", Rect2(2144, 576, 1024, 420), Vector2(7.8, 3.20), Rect2(), -1, 0.0, "ad_coral", "ef4a28", "lightbox_wide", 0.0],
	["B10", "karaoke_castle", "カラオケ城 · VERTICAL SLEEVE", Rect2(1984, 1088, 320, 1024), Vector2(2.1, 6.7), Rect2(), -1, 0.0, "ad_aqua", "42c4ff", "lightbox_sleeve", 0.0],
	["B11", "shiomaru_sleeve", "潮丸水産 24時間 · SLEEVE BOX", Rect2(2336, 1088, 320, 1024), Vector2(2.1, 6.7), Rect2(), -1, 0.0, "ad_honey", "f2e8d4", "lightbox_sleeve", 0.0],
	["B12", "overpass_ticker", "アクアを発表する · OVERPASS TICKER", Rect2(32, 2144, 1024, 192), Vector2(11.5, 2.15), Rect2(), -1, 0.0, "ad_aqua", "4ef0d4", "ticker", 0.20],
]

# 4 Monumental CC0 High-Detail 3D Volumetric Holograms (H01 - H04):
# [id, glb, title, ring_rect_px, world_size_m, tint_hex, tint2_hex, yaw_range_radians, wave_amp, bob_amp, beam_finish, swim_mode, body_length]
const HOLOGRAM_ITEMS := [
	["H01", "holo_01", "龍門巨鯉 · GIANT CYBER KOI", Rect2(32, 64, 1024, 160), Vector2(5.2, 3.6), "ff9632", "ff2e88", 0.24, 0.30, 0.16, "nivalis_holo_beam_amber", 1, 4.6],
	["H02", "holo_02", "浮港天鯨 · GIANT SKY WHALE", Rect2(32, 288, 1024, 160), Vector2(5.6, 3.2), "38ecff", "b848ff", 0.22, 0.22, 0.18, "nivalis_holo_beam_cyan", 2, 5.2],
	["H03", "holo_03", "圣殿神像 · GIANT CYBER ORACLE", Rect2(32, 512, 1024, 160), Vector2(4.2, 5.2), "ffc238", "ff3478", 0.18, 0.0, 0.14, "nivalis_holo_beam_amber", 0, 4.8],
	["H04", "holo_04", "霓虹神像 · GIANT CYBER VENUS", Rect2(32, 736, 1024, 160), Vector2(4.0, 4.8), "44ecff", "ff32a8", 0.20, 0.0, 0.14, "nivalis_holo_beam_magenta", 0, 4.4],
]

# 6 3D Extruded Corporate / Shop Channel Brand Signs (H05 - H10):
# [id, glb, title, size_m, trim_finish, spill_hex]
const BRAND_ITEMS := [
	["H05", "h05", "ライブ音楽 · SPANDREL MINT 3D", Vector2(4.81, 1.23), "neon_jade", "6effd0"],
	["H06", "h06", "寿司バー · TRANSOM CYAN 3D", Vector2(4.51, 1.23), "ad_aqua", "72eaff"],
	["H07", "h07", "北汐整骨院 · GREEN BOARD 3D", Vector2(5.51, 2.13), "ad_honey", "e8f2dc"],
	["H08", "h08", "DIFFUSE · ROOFTOP TRUSS 3D", Vector2(4.62, 2.18), "ad_honey", "fff2d8"],
	["H09", "h09", "심야식당 · KR GOLD CHANNEL 3D", Vector2(5.64, 1.23), "ad_honey", "ffc852"],
	["H10", "h10", "КИБЕРТЕХ · RU MAGENTA 3D", Vector2(6.20, 1.23), "ad_orchid", "ff66c8"],
]

# Upper west/east and lower west/east catalog numbers, paired with each screen's scale.
# Each district has one main display. Its lighting falls on the walls at its own elevation.
const DISTRICT_BILLBOARDS := [
	[Vector4i(1,6,9,12),Vector4i(2,1,1,0)],
	[Vector4i(7,11,5,8),Vector4i(0,0,2,1)],
	[Vector4i(12,7,2,10),Vector4i(2,0,1,1)],
	[Vector4i(5,10,8,1),Vector4i(1,0,1,2)],
	[Vector4i(11,7,9,12),Vector4i(0,0,2,1)],
	[Vector4i(6,12,9,7),Vector4i(2,0,1,0)],
	[Vector4i(2,6,10,8),Vector4i(2,0,0,1)],
	[Vector4i(7,1,11,5),Vector4i(0,2,1,1)],
	[Vector4i(10,9,12,6),Vector4i(0,1,1,2)],
	[Vector4i(12,7,8,2),Vector4i(1,0,0,2)],
	[Vector4i(3,6,4,11),Vector4i(1,0,2,0)],
	[Vector4i(9,5,6,7),Vector4i(0,1,2,1)],
	[Vector4i(8,11,5,10),Vector4i(1,0,2,0)],
	[Vector4i(6,12,8,2),Vector4i(0,1,2,0)],
]
const BILLBOARD_SCALE := [Vector3(.72,.74,.57), Vector3(.88,.89,.85), Vector3(1.0,1.0,1.10)]
const BELOW_WALK_FEATURES := [3,11]

enum Mount { PEDESTAL, WALL }

# Campaign, bank, parcel index, position along the facade, mounting height and scale.
const WALL_PROJECTORS := {
	2:[1,1.0,0,.52,-14.5,1.13],
	4:[3,1.0,0,.40,-18.2,1.05],
	7:[2,1.0,0,.72,8.4,1.07],
	11:[3,-1.0,0,.56,-18.8,1.04],
	13:[0,-1.0,0,.48,-14.5,1.19],
}
# Start and end addresses within the district, elevation, and scale in model axes.
const KOI_COURSES := {
	1:[Vector2(12.0,64.0),-12.1,Vector3(4.12,3.40,3.48)],
	5:[Vector2(29.0,74.0),-12.1,Vector3(4.35,3.55,3.65)],
}
const KOI_SPEED := 4.8
const KOI_APPROACH := 32.0
const KOI_FADE_LENGTH := 6.5
const DISPLAY_TURN_RATE := TAU / 14.0

class HologramDisplay extends Node3D:
	var forward_yaw := 0.0
	var yaw_range := 0.0
	var phase := 0.0

	func _process(delta: float) -> void:
		phase = fposmod(phase + delta * DISPLAY_TURN_RATE,TAU)
		rotation.y = forward_yaw + sin(phase) * yaw_range

class SwimmingKoi extends Node3D:
	var course := Vector2.ZERO
	var elevation := 0.0
	var figure: MeshInstance3D
	var spill: OmniLight3D
	var _last_lap := -1
	var _start_time := 0.0
	var _last_time := 0.0

	func present(player_address: float, elapsed: float) -> void:
		var lap := floori((player_address-course.x+KOI_APPROACH)/ROUTE.LOOP_LENGTH)
		if lap!=_last_lap or elapsed<_last_time:
			_last_lap = lap
			_start_time = elapsed
		_last_time = elapsed
		var address := course.x + (elapsed-_start_time)*KOI_SPEED
		# Complete the fade at either end before the next pass starts.
		visible = lap>=0 and address>course.x and address<course.y
		if not visible:
			return
		transform = pose_at(address)
		var coverage := smoothstep(0.0,KOI_FADE_LENGTH,minf(address-course.x,course.y-address))
		figure.set_instance_shader_parameter(&"projection_coverage",coverage)
		spill.light_energy = 2.35*coverage

	func pose_at(address: float) -> Transform3D:
		var ahead := _point_at(address+.40)-_point_at(address-.40)
		# The model's local +X axis is its head.
		return Transform3D(Basis(Vector3.UP,atan2(-ahead.z,ahead.x)),_point_at(address))

	func _point_at(address: float) -> Vector3:
		var reach := address-course.x
		var side := .83*sin(reach*.11)
		var lift := .51*sin(reach*.139)
		return Vector3(ROUTE.axis(address,true)+side,elevation+lift,-address)


static func catalog_count() -> Dictionary:
	return {
		"total": NEON_ITEMS.size() + BILLBOARD_ITEMS.size() + HOLOGRAM_ITEMS.size() + BRAND_ITEMS.size(),
		"neon": NEON_ITEMS.size(),
		"billboards": BILLBOARD_ITEMS.size(),
		"holo_brand": HOLOGRAM_ITEMS.size() + BRAND_ITEMS.size(),
		"holograms": HOLOGRAM_ITEMS.size(),
		"brands": BRAND_ITEMS.size(),
	}


static func all_catalog_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in NEON_ITEMS.size():
		var item: Array = NEON_ITEMS[i]
		out.append({"id": item[0], "category": "霓虹招牌", "kind": "neon", "index": i, "title": item[2], "size": item[3]})
	for i in BILLBOARD_ITEMS.size():
		var item: Array = BILLBOARD_ITEMS[i]
		out.append({"id": item[0], "category": "广告海报", "kind": "billboard", "index": i, "title": item[2], "size": item[4]})
	for i in HOLOGRAM_ITEMS.size():
		var item: Array = HOLOGRAM_ITEMS[i]
		out.append({"id": item[0], "category": "品牌 / 全息", "kind": "hologram", "index": i, "title": item[2], "size": item[4]})
	for i in BRAND_ITEMS.size():
		var item: Array = BRAND_ITEMS[i]
		out.append({"id": item[0], "category": "品牌 / 全息", "kind": "brand", "index": i, "title": item[2], "size": item[3]})
	return out


static func add_finishes(g: SET) -> void:
	if g.surfaces.has("nivalis_bb_0"):
		return

	# Shared dark gunmetal & rubber wire materials for 3D Procedural Signs trusses
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(1.0, 1.0, 1.0)
	metal_mat.vertex_color_use_as_albedo = true
	metal_mat.metallic = 0.78
	metal_mat.roughness = 0.38
	metal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	g.surfaces["ps_frame_metal"] = metal_mat

	var wire_mat := StandardMaterial3D.new()
	wire_mat.albedo_color = Color(0.035, 0.04, 0.05)
	wire_mat.metallic = 0.15
	wire_mat.roughness = 0.75
	g.surfaces["ps_wire_dark"] = wire_mat

	# Cache dictionary on g.root for Procedural Signs ArrayMeshes and curved primitives
	var cache := {
		"neon_meshes": {},
		"holo_meshes": {},
		"brand_meshes": {},
		"rig_meshes": {},
		"batches": {},
		"holo_ring_mesh": _make_holo_ring_mesh(),
		"holo_cone_mesh": _make_holo_cone_mesh(),
		"ticker_mesh": _make_curved_strip_mesh(14, 0.44),
	}
	g.root.set_meta(&"_ps_cache", cache)

	# 1. Load 14 Procedural Neon 3D meshes with Vertex-Color Neon Shader
	for i in NEON_ITEMS.size():
		var item: Array = NEON_ITEMS[i]
		var neon_mat := ShaderMaterial.new()
		neon_mat.shader = NEON_SHADER
		neon_mat.set_shader_parameter(&"glow_power", 1.65)
		neon_mat.set_shader_parameter(&"anim_speed", float(item[4]))
		neon_mat.set_shader_parameter(&"phase_offset", float(i) * 0.73)
		neon_mat.set_shader_parameter(&"is_channel_front", false)
		g.surfaces["nivalis_neon_%d" % i] = neon_mat

		var bulb_mat := ShaderMaterial.new()
		bulb_mat.shader = NEON_SHADER
		bulb_mat.set_shader_parameter(&"glow_power", 2.45)
		bulb_mat.set_shader_parameter(&"anim_speed", 3.4)
		bulb_mat.set_shader_parameter(&"phase_offset", -5.0 - float(i) * 0.41)
		bulb_mat.set_shader_parameter(&"is_channel_front", false)

		var raw := _extract_glb_mesh(MODEL_DIR + String(item[1]) + ".glb")
		if raw != null:
			cache["neon_meshes"][i] = _apply_surface_materials(raw, {
				"neon_tube": neon_mat,
				"bulb_emissive": bulb_mat,
				"frame_metal": metal_mat,
				"wire_dark": wire_mat,
			}, neon_mat)

	# 2. Load 5 Procedural Signs V3 3D Housing Rigs + Billboard/Lightbox Shader Materials
	var raw_rigs := {
		"curved": _extract_glb_mesh(MODEL_DIR + "rig_bigscreen_curved.glb"),
		"corner": _extract_glb_mesh(MODEL_DIR + "rig_bigscreen_corner.glb"),
		"gantry": _extract_glb_mesh(MODEL_DIR + "rig_billboard_gantry.glb"),
		"lightbox_wide": _extract_glb_mesh(MODEL_DIR + "rig_lightsign_wide.glb"),
		"lightbox_sleeve": _extract_glb_mesh(MODEL_DIR + "rig_lightsign_sleeve.glb"),
	}
	var shared_bulb := ShaderMaterial.new()
	shared_bulb.shader = NEON_SHADER
	shared_bulb.set_shader_parameter(&"glow_power", 2.45)
	shared_bulb.set_shader_parameter(&"anim_speed", 3.0)
	shared_bulb.set_shader_parameter(&"phase_offset", -5.0)
	shared_bulb.set_shader_parameter(&"is_channel_front", false)

	for i in BILLBOARD_ITEMS.size():
		var item: Array = BILLBOARD_ITEMS[i]
		var rect: Rect2 = item[3]
		var alt_rect: Rect2 = item[5]
		var ppt_style: int = int(item[6])
		var cycle_dur: float = float(item[7])
		var rig_kind: String = item[10]
		var scroll_spd: float = float(item[11])
		var is_lb := rig_kind in ["lightbox_wide", "lightbox_sleeve"]
		var has_ppt := (ppt_style >= 0 and alt_rect.size.x > 1.0 and not is_lb)
		var mat := ShaderMaterial.new()
		mat.shader = BILLBOARD_SHADER
		mat.set_shader_parameter(&"billboard_atlas", BILLBOARD_ATLAS)
		mat.set_shader_parameter(&"base_rect", _norm_rect(rect, ATLAS_SIZE_BB))
		mat.set_shader_parameter(&"alternate_rect", _norm_rect(alt_rect if has_ppt else rect, ATLAS_SIZE_BB))
		mat.set_shader_parameter(&"frame_count", 1)
		mat.set_shader_parameter(&"frame_step", Vector2.ZERO)
		mat.set_shader_parameter(&"fps", 1.0)
		mat.set_shader_parameter(&"backlight", 1.15 if is_lb else (1.78 if rig_kind == "ticker" else 1.50))
		mat.set_shader_parameter(&"led_grid", (rect.size * 0.28).round())
		mat.set_shader_parameter(&"phase_offset", float(i) * 0.43)
		mat.set_shader_parameter(&"cutout_alpha", 0.35)
		mat.set_shader_parameter(&"scroll_speed", scroll_spd)
		mat.set_shader_parameter(&"is_led_matrix", rig_kind in ["ticker", "curved", "corner"])
		mat.set_shader_parameter(&"is_lightbox", is_lb)
		mat.set_shader_parameter(&"has_ppt_transition", has_ppt)
		mat.set_shader_parameter(&"ppt_style", maxi(0, ppt_style))
		mat.set_shader_parameter(&"cycle_duration", maxf(1.0, cycle_dur))
		mat.set_shader_parameter(&"uv_flip_y", 0.0)
		g.surfaces["nivalis_bb_%d" % i] = mat

		if raw_rigs.has(rig_kind) and raw_rigs[rig_kind] != null:
			cache["rig_meshes"][i] = _apply_surface_materials(raw_rigs[rig_kind], {
				"screen_surface": wire_mat,
				"lightbox_acrylic": wire_mat,
				"frame_metal": metal_mat,
				"bulb_emissive": shared_bulb,
			}, metal_mat)

	# 3. High-Detail CC0 Giant Holograms (H01..H04) + 4 Bespoke Orbital HUD Ring Shaders
	for i in HOLOGRAM_ITEMS.size():
		var item: Array = HOLOGRAM_ITEMS[i]
		var ring_rect: Rect2 = item[3]
		var mat := ShaderMaterial.new()
		mat.shader = HOLO_SHADER
		mat.set_shader_parameter(&"holo_atlas", HOLO_ATLAS)
		mat.set_shader_parameter(&"atlas_rect", _norm_rect(ring_rect, ATLAS_SIZE_HOLO))
		var tint := Color(item[5])
		tint.a = 0.88
		mat.set_shader_parameter(&"tint_primary", tint)
		mat.set_shader_parameter(&"tint_secondary", Color(item[6]))
		mat.set_shader_parameter(&"emission_gain", 1.28)
		mat.set_shader_parameter(&"scanline_density", 46.0)
		mat.set_shader_parameter(&"wave_amp", float(item[8]))
		mat.set_shader_parameter(&"bob_amp", float(item[9]))
		mat.set_shader_parameter(&"phase_offset", float(i) * 1.15 - 0.85)
		mat.set_shader_parameter(&"is_beam", false)
		mat.set_shader_parameter(&"is_3d_mesh", true)
		mat.set_shader_parameter(&"swim_mode", int(item[11]))
		mat.set_shader_parameter(&"body_length", float(item[12]))
		g.surfaces["nivalis_holo_%d" % i] = mat

		var raw_h := _extract_glb_mesh(MODEL_DIR + String(item[1]) + ".glb")
		if raw_h != null:
			cache["holo_meshes"][i] = _apply_surface_materials(raw_h, {"holo_mesh": mat}, mat)

		var ring_mat := ShaderMaterial.new()
		ring_mat.shader = HOLO_SHADER
		ring_mat.set_shader_parameter(&"holo_atlas", HOLO_ATLAS)
		ring_mat.set_shader_parameter(&"atlas_rect", _norm_rect(ring_rect, ATLAS_SIZE_HOLO))
		ring_mat.set_shader_parameter(&"tint_primary", tint)
		ring_mat.set_shader_parameter(&"emission_gain", 1.65)
		ring_mat.set_shader_parameter(&"scroll_speed", 0.14)
		ring_mat.set_shader_parameter(&"phase_offset", float(i) * 1.15)
		ring_mat.set_shader_parameter(&"is_beam", false)
		ring_mat.set_shader_parameter(&"is_3d_mesh", false)
		g.surfaces["nivalis_holo_ring_%d" % i] = ring_mat

	# 4. 3D Extruded Corporate / Shop Channel Signs (H05..H10)
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.08, 0.20, 0.14)
	board_mat.roughness = 0.55
	board_mat.metallic = 0.15
	board_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for i in BRAND_ITEMS.size():
		var item: Array = BRAND_ITEMS[i]
		var ch_mat := ShaderMaterial.new()
		ch_mat.shader = NEON_SHADER
		ch_mat.set_shader_parameter(&"glow_power", 1.35)
		ch_mat.set_shader_parameter(&"anim_speed", 2.0)
		ch_mat.set_shader_parameter(&"phase_offset", 100.0 + float(i) * 0.91)
		ch_mat.set_shader_parameter(&"is_channel_front", true)
		g.surfaces["nivalis_brand_%d" % i] = ch_mat

		var raw_b := _extract_glb_mesh(MODEL_DIR + String(item[1]) + ".glb")
		if raw_b != null:
			cache["brand_meshes"][i] = _apply_surface_materials(raw_b, {
				"channel_front": ch_mat,
				"board_green": board_mat,
				"frame_metal": metal_mat,
				"wire_dark": wire_mat,
			}, ch_mat)

	var beams := {
		"nivalis_holo_beam_cyan": Color("46e8ff"),
		"nivalis_holo_beam_magenta": Color("ff76c8"),
		"nivalis_holo_beam_amber": Color("ffc45c"),
		"nivalis_holo_beam_mint": Color("58ffb8"),
	}
	for beam_key: String in beams:
		var beam_mat := ShaderMaterial.new()
		beam_mat.shader = HOLO_SHADER
		var col: Color = beams[beam_key]
		col.a = 0.34
		beam_mat.set_shader_parameter(&"tint_primary", col)
		beam_mat.set_shader_parameter(&"emission_gain", 1.38)
		beam_mat.set_shader_parameter(&"is_beam", true)
		g.surfaces[beam_key] = beam_mat


static func _norm_rect(rect: Rect2, atlas_size: float = ATLAS_SIZE_BB) -> Vector4:
	return Vector4(rect.position.x / atlas_size, rect.position.y / atlas_size,
		rect.size.x / atlas_size, rect.size.y / atlas_size)


static func _extract_glb_mesh(glb_path: String) -> Mesh:
	if not ResourceLoader.exists(glb_path):
		push_warning("Missing Procedural Signs GLB: " + glb_path)
		return null
	var ps := load(glb_path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var found := _find_mesh_recursive(inst)
	inst.free()
	return found


static func _find_mesh_recursive(n: Node) -> Mesh:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return (n as MeshInstance3D).mesh
	for ch in n.get_children():
		var m := _find_mesh_recursive(ch)
		if m != null:
			return m
	return null


static func _apply_surface_materials(src_mesh: Mesh, mapping: Dictionary, fallback: Material) -> ArrayMesh:
	var am := src_mesh.duplicate(false) as ArrayMesh
	if am == null:
		return null
	for s in am.get_surface_count():
		var orig := src_mesh.surface_get_material(s)
		var mname := orig.resource_name.to_lower() if orig != null else ""
		var assigned := fallback
		for key: String in mapping:
			if mname.contains(key):
				assigned = mapping[key]
				break
		am.surface_set_material(s, assigned)
	return am


static func _batch_glb(g: SET, batch_key: String, mesh: Mesh, xform: Transform3D) -> void:
	if mesh == null or not g.root.has_meta(&"_ps_cache"):
		return
	var cache: Dictionary = g.root.get_meta(&"_ps_cache")
	var batches: Dictionary = cache["batches"]
	var entry: Dictionary
	if batches.has(batch_key):
		entry = batches[batch_key]
	else:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "PS_" + batch_key
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mmi.multimesh = mm
		g.root.add_child(mmi)
		entry = {"mmi": mmi, "mm": mm, "xforms": []}
		batches[batch_key] = entry
	var xforms: Array = entry["xforms"]
	xforms.append(xform)
	var mm: MultiMesh = entry["mm"]
	mm.instance_count = xforms.size()
	for idx in xforms.size():
		mm.set_instance_transform(idx, xforms[idx])


static func _make_holo_ring_mesh() -> CylinderMesh:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.24
	cyl.radial_segments = 24
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	return cyl


static func _make_holo_cone_mesh() -> CylinderMesh:
	var cone := CylinderMesh.new()
	cone.top_radius = 1.0
	cone.bottom_radius = 0.24
	cone.height = 1.0
	cone.radial_segments = 28
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	return cone


static func _make_curved_strip_mesh(segments: int, arc_rad: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := 1.0 / maxf(arc_rad, 0.1)
	for i in segments:
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var a0 := (t0 - 0.5) * arc_rad
		var a1 := (t1 - 0.5) * arc_rad
		var p0 := Vector3(sin(a0) * radius, 0.5, (cos(a0) - 1.0) * radius)
		var p1 := Vector3(sin(a1) * radius, 0.5, (cos(a1) - 1.0) * radius)
		var p2 := Vector3(sin(a1) * radius, -0.5, (cos(a1) - 1.0) * radius)
		var p3 := Vector3(sin(a0) * radius, -0.5, (cos(a0) - 1.0) * radius)
		var n0 := Vector3(sin(a0), 0.0, cos(a0))
		var n1 := Vector3(sin(a1), 0.0, cos(a1))
		st.set_normal(n0); st.set_uv(Vector2(t0, 0.0)); st.add_vertex(p0)
		st.set_normal(n1); st.set_uv(Vector2(t1, 0.0)); st.add_vertex(p1)
		st.set_normal(n1); st.set_uv(Vector2(t1, 1.0)); st.add_vertex(p2)
		st.set_normal(n0); st.set_uv(Vector2(t0, 0.0)); st.add_vertex(p0)
		st.set_normal(n1); st.set_uv(Vector2(t1, 1.0)); st.add_vertex(p2)
		st.set_normal(n0); st.set_uv(Vector2(t0, 1.0)); st.add_vertex(p3)
	return st.commit()


# ---------------------------------------------------------------------------
# 3D Hardware Mount Builders (Procedural Signs Open-Frame + Cutout + 3D Channel)
# ---------------------------------------------------------------------------

static func place_neon_sign(g: SET, wall_frame: Transform3D, idx: int, scale := 1.0,
		projecting := false, clearance := 0.42, add_light := false) -> void:
	var n_idx := posmod(idx, NEON_ITEMS.size())
	var item: Array = NEON_ITEMS[n_idx]
	var size: Vector2 = item[3] * scale
	var cache: Dictionary = g.root.get_meta(&"_ps_cache", {})
	var neon_meshes: Dictionary = cache.get("neon_meshes", {})
	var mesh: Mesh = neon_meshes.get(n_idx)

	var mount_z := clearance + (0.28 if projecting else 0.16)
	var frame := wall_frame.translated_local(Vector3(0.0, 0.0, mount_z))
	if mesh != null:
		var scaled_basis := frame.basis.scaled(Vector3(scale, scale, scale))
		_batch_glb(g, "neon_%d" % n_idx, mesh, Transform3D(scaled_basis, frame.origin))
	else:
		g.piece(g.pane_mesh, "nivalis_neon_%d" % n_idx, frame.origin, Vector3(size.x, size.y, 1.0), frame.basis)

	if add_light:
		# Localized colored neon wash lighting facade & blinds behind the open-ladder sign
		var lamp := g.lamp(frame * Vector3(0.0, -size.y * 0.15, 0.55), Color(item[6]), 5.4, 9.2)
		lamp.light_volumetric_fog_energy = 0.72
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 82.0
		lamp.distance_fade_length = 30.0

static func _neon_height(g: SET, index: int) -> Vector2:
	var cache: Dictionary = g.root.get_meta(&"_ps_cache",{})
	var mesh: Mesh = cache.get("neon_meshes",{}).get(index)
	if mesh!=null:
		var bounds := mesh.get_aabb()
		return Vector2(bounds.position.y,bounds.end.y)
	var height := float(NEON_ITEMS[index][3].y)*.50
	return Vector2(-height,height)


static func place_billboard(g: SET, wall_frame: Transform3D, idx: int, max_size: Vector2,
		clearance := 0.58, tilt := 0.0, add_light := false, brightness := 1.0) -> void:
	var b_idx := posmod(idx, BILLBOARD_ITEMS.size())
	var item: Array = BILLBOARD_ITEMS[b_idx]
	var nat: Vector2 = item[4]
	var aspect := nat.x / nat.y
	var w := minf(max_size.x, max_size.y * aspect)
	var size := Vector2(w, w / aspect)
	var trim: String = item[8]
	var rig_kind: String = item[10]
	var frame := wall_frame.translated_local(Vector3(0.0, 0.0, clearance + sin(absf(tilt)) * size.x * 0.46))
	frame.basis = frame.basis.rotated(Vector3.UP, tilt)
	var finish := "nivalis_bb_%d" % b_idx
	if not is_equal_approx(brightness,1.0):
		var tone := "%s_exposure_%d" % [finish,roundi(brightness*100.0)]
		if not g.surfaces.has(tone):
			var screen := (g.surfaces[finish] as ShaderMaterial).duplicate() as ShaderMaterial
			screen.set_shader_parameter(&"backlight",float(screen.get_shader_parameter(&"backlight"))*brightness)
			g.surfaces[tone] = screen
		finish = tone

	var cache: Dictionary = g.root.get_meta(&"_ps_cache", {})
	var rig_meshes: Dictionary = cache.get("rig_meshes", {})

	if rig_kind == "ticker":
		# Seamless horizontally-scrolling curved LED ribbon + structural back spine
		var ticker_mesh: Mesh = cache.get("ticker_mesh", g.pane_mesh)
		_box(g, frame, "signal_steel", Vector3(0.0, 0.0, -0.30), Vector3(size.x * 0.88, size.y * 0.86, 0.24))
		_box(g, frame, "roof_flashing", Vector3(0.0, size.y * 0.48, -0.18), Vector3(size.x * 0.94, 0.10, 0.44))
		_box(g, frame, "zinc", Vector3(0.0, -size.y * 0.48, -0.18), Vector3(size.x * 0.94, 0.10, 0.44))
		g.piece(ticker_mesh, finish, frame * Vector3(0.0, 0.0, 0.05), Vector3(size.x, size.y, 1.8), frame.basis)
	elif rig_kind == "gantry":
		# Procedural Signs open steel truss gantry behind non-rectangular photo billboard
		var gantry: Mesh = rig_meshes.get(b_idx)
		if gantry != null:
			var s_x := size.x / 5.49
			var s_y := (size.y * 0.92) / 2.45
			var g_basis := frame.basis.scaled(Vector3(s_x, s_y, minf(s_x, s_y)))
			_batch_glb(g, "bb_rig_%d" % b_idx, gantry, Transform3D(g_basis, frame * Vector3(0.0, -size.y * 0.04, -0.45)))
		else:
			_box(g, frame, "signal_steel", Vector3(0.0, 0.0, 0.02), Vector3(size.x * 0.88, size.y * 0.88, 0.28))
		g.piece(g.pane_mesh, finish, frame * Vector3(0.0, 0.0, 0.28), Vector3(size.x, size.y, 1.0), frame.basis)
	elif rig_kind == "lightbox_wide" and rig_meshes.has(b_idx):
		# Procedural Signs Kabukicho wide fluorescent acrylic box + gooseneck spotlights
		var lsw: Mesh = rig_meshes[b_idx]
		var s_x := size.x / 3.268
		var s_y := size.y / 1.293
		var lw_basis := frame.basis.scaled(Vector3(s_x, s_y, maxf(0.85, minf(s_x, s_y))))
		_batch_glb(g, "bb_rig_%d" % b_idx, lsw, Transform3D(lw_basis, frame * Vector3(0.0, 0.0, 0.04)))
		g.piece(g.pane_mesh, finish, frame * Vector3(0.0, 0.0, 0.19), Vector3(size.x * 0.96, size.y * 0.94, 1.0), frame.basis)
		# Overhead gooseneck lamp arms on top frame edge
		for lx_off: float in [-size.x * 0.26, size.x * 0.26]:
			g.rod("signal_steel", frame * Vector3(lx_off, size.y * 0.52, 0.0), frame * Vector3(lx_off, size.y * 0.62, 0.65), 0.07)
			g.piece(g.drum_mesh, "ad_honey", frame * Vector3(lx_off, size.y * 0.56, 0.65), Vector3(0.22, 0.12, 0.22), frame.basis)
	elif rig_kind == "lightbox_sleeve" and rig_meshes.has(b_idx):
		# Procedural Signs vertical projecting Kabukicho cantilever sleeve with double-sided graphic
		var lss: Mesh = rig_meshes[b_idx]
		var s_x := size.x / 1.199
		var s_y := size.y / 3.890
		var ls_basis := frame.basis.scaled(Vector3(s_x, s_y, maxf(0.85, s_x)))
		_batch_glb(g, "bb_rig_%d" % b_idx, lss, Transform3D(ls_basis, frame * Vector3(0.0, 0.0, 0.04)))
		g.piece(g.pane_mesh, finish, frame * Vector3(0.0, 0.0, 0.19), Vector3(size.x * 0.93, size.y * 0.95, 1.0), frame.basis)
		var back_basis := frame.basis.rotated(Vector3.UP, PI)
		g.piece(g.pane_mesh, finish, frame * Vector3(0.0, 0.0, -0.11), Vector3(size.x * 0.93, size.y * 0.95, 1.0), back_basis)
	elif rig_kind in ["curved", "corner"] and rig_meshes.has(b_idx):
		# Procedural Signs Big Screen upright curved/corner frame + flush [0..1] UV front panel
		var bs_mesh: Mesh = rig_meshes[b_idx]
		var nat_w := 5.408 if rig_kind == "curved" else 10.551
		var s_x := size.x / nat_w
		var s_y := size.y / 2.108
		var bs_basis := frame.basis.scaled(Vector3(s_x, s_y, maxf(0.55, s_x)))
		_batch_glb(g, "bb_rig_%d" % b_idx, bs_mesh, Transform3D(bs_basis, frame.origin))
		if rig_kind == "curved":
			var c_mesh: Mesh = cache.get("ticker_mesh", g.pane_mesh)
			g.piece(c_mesh, finish, frame * Vector3(0.0, 0.0, 0.42), Vector3(size.x * 0.96, size.y * 0.94, 1.15), frame.basis)
		else:
			g.piece(g.pane_mesh, finish, frame * Vector3(0.0, 0.0, 0.36), Vector3(size.x * 0.96, size.y * 0.94, 1.0), frame.basis)
	else:
		_box(g, frame, "signal_steel", Vector3(0.0, 0.0, 0.16), Vector3(size.x + 0.34, size.y + 0.32, 0.44))
		g.piece(g.pane_mesh, finish, frame * Vector3(0.0, 0.0, 0.405), Vector3(size.x, size.y, 1.0), frame.basis)

	if add_light and not is_equal_approx(brightness,1.0):
		for side: float in [-1.0,1.0]:
			var rear := Vector3(side*size.x*.32,-size.y*.31,-.08)
			var front := frame*Vector3(rear.x,rear.y+.36,.02)
			_box(g,wall_frame,"plant_sill",rear,Vector3(.31,.62,.31))
			g.rod("chase_steel",wall_frame*(rear-Vector3.UP*.12),front,.17)
	if add_light:
		var spill := LIGHTING._wash(g.root, "NivalisBillboardSpill", frame * Vector3(0.0, -size.y * 0.45, 1.35),
			wall_frame * Vector3(0.0, -size.y * 0.5 - 4.2, 0.20), Color(item[9]),
			11.5*brightness, 16.5, 56.0, 1.05*brightness)
		spill.shadow_enabled = false
		spill.distance_fade_enabled = true
		spill.distance_fade_begin = 94.0
		spill.distance_fade_length = 34.0


static func place_hologram(g: SET, anchor_frame: Transform3D, idx: int, scale := 1.0,
		mount_mode := Mount.PEDESTAL, add_light := false) -> void:
	var h_idx := posmod(idx, HOLOGRAM_ITEMS.size())
	var item: Array = HOLOGRAM_ITEMS[h_idx]
	var size: Vector2 = item[4] * scale
	var tint := Color(item[5])
	var cache: Dictionary = g.root.get_meta(&"_ps_cache", {})
	var holo_meshes: Dictionary = cache.get("holo_meshes", {})
	var model: Mesh = holo_meshes.get(h_idx,g.pane_mesh)
	var model_scale := Vector3.ONE * (scale * 1.35) if model != g.pane_mesh else Vector3(size.x,size.y,1)
	var bounds := model.get_aabb()
	var half := bounds.size * model_scale * .5
	var wave: float = item[8]
	var bob: float = item[9]
	var sway := Vector3(.026 + wave,bob + wave,wave) * model_scale
	# Reserve the full circle around the mesh, including its fin and glitch animation.
	var radius := Vector2(half.x + sway.x, half.z + sway.z).length()
	var vertical := half.y + sway.y
	var pod := anchor_frame
	var housing := clampf(size.x*.34,1.25,1.88)
	if mount_mode == Mount.WALL:
		var reach := radius + 2.65
		pod = anchor_frame.translated_local(Vector3(0,0,reach))
		_box(g,anchor_frame,"plant_oxide",Vector3(0,-.68,-.045),Vector3(1.19,1.76,.43))
		for side: float in [-.39,.39]:
			g.rod("signal_steel",anchor_frame*Vector3(side,.02,-.12),pod*Vector3(side,.02,.25),.18)
			g.rod("chase_steel",anchor_frame*Vector3(side,-1.34,-.09),pod*Vector3(side,-.055,-.64),.146)
	var throw := 1.60 + vertical
	var holo_center := pod.origin + Vector3.UP * throw
	_build_emitter_pod(g,pod,housing,tint)
	var cone_mesh: Mesh = cache.get("holo_cone_mesh")
	if cone_mesh != null:
		var cone_h := throw - .59
		var cone_r := minf(radius*.64,2.43)
		g.piece(cone_mesh,item[10],pod.origin+Vector3.UP*(.59+cone_h*.5),
			Vector3(cone_r,cone_h,cone_r),pod.basis)

	var display := HologramDisplay.new()
	display.name = "BankHologram"
	display.position = holo_center
	var bank_yaw := anchor_frame.basis.get_euler().y
	display.forward_yaw = bank_yaw*.22+float(h_idx)*.16 if h_idx<2 else bank_yaw+float(h_idx)*.61
	display.rotation.y = display.forward_yaw
	display.yaw_range = float(item[7])
	display.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.root.add_child(display,true)
	var figure := _projection(model,model_scale,sway.length())
	if model == g.pane_mesh:
		figure.material_override = g.surfaces["nivalis_holo_ring_%d" % h_idx]
	display.add_child(figure)

	var ring_mesh: Mesh = cache.get("holo_ring_mesh")
	if ring_mesh != null:
		var ring_radius := clampf(radius*.62,1.40,2.65)
		g.piece(ring_mesh,"nivalis_holo_ring_%d" % h_idx,pod.origin+Vector3.UP*1.06,
			Vector3(ring_radius,2.35,ring_radius),Basis.IDENTITY)

	if add_light:
		var glow := g.lamp(holo_center,tint,5.2,13.5*maxf(1.0,scale))
		glow.light_volumetric_fog_energy = .95
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 98.0
		glow.distance_fade_length = 34.0


static func _place_swimming_koi(g: SET, sector: int, plan: Array) -> SwimmingKoi:
	var cache: Dictionary = g.root.get_meta(&"_ps_cache")
	var model: Mesh = cache["holo_meshes"].get(0)
	if model == null:
		return null
	var koi := SwimmingKoi.new()
	koi.name = "SwimmingKoi"
	koi.course = plan[0]+Vector2.ONE*sector*ROUTE.SECTOR_LENGTH
	koi.elevation = plan[1]
	koi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var model_scale: Vector3 = plan[2]
	koi.figure = _projection(model,model_scale,1.60)
	if not g.surfaces.has("swimming_koi"):
		var ink := (g.surfaces.nivalis_holo_0 as ShaderMaterial).duplicate() as ShaderMaterial
		ink.set_shader_parameter(&"emission_gain",1.48)
		ink.set_shader_parameter(&"body_fill",.12)
		ink.set_shader_parameter(&"tint_secondary",Color("ffd08b"))
		g.surfaces.swimming_koi = ink
	koi.figure.material_override = g.surfaces.swimming_koi
	koi.figure.set_instance_shader_parameter(&"projection_coverage",0.0)
	koi.add_child(koi.figure)
	koi.transform = koi.pose_at(koi.course.x)
	koi.hide()
	g.root.add_child(koi)
	koi.spill = g.lamp(Vector3.ZERO,Color("e6a65a"),0.0,16.4)
	koi.spill.reparent(koi,false)
	koi.spill.light_volumetric_fog_energy = .26
	koi.spill.distance_fade_enabled = true
	koi.spill.distance_fade_begin = 92.0
	koi.spill.distance_fade_length = 30.0
	return koi


static func _projection(model: Mesh, model_scale: Vector3, cull_margin: float) -> MeshInstance3D:
	var figure := MeshInstance3D.new()
	figure.name = "Projection"
	figure.mesh = model
	figure.scale = model_scale
	figure.position = -model.get_aabb().get_center() * model_scale
	figure.extra_cull_margin = cull_margin
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return figure


static func _build_emitter_pod(g: SET, frame: Transform3D, diameter: float, tint: Color) -> void:
	var r := clampf(diameter, 1.1, 2.6)
	g.piece(g.drum_mesh,"signal_steel",frame*(Vector3.UP*.16),Vector3(r*1.32,.32,r*1.32),frame.basis)
	g.piece(g.drum_mesh,"chase_steel",frame*(Vector3.UP*.38),Vector3(r*1.06,.18,r*1.06),frame.basis)
	g.piece(g.drum_mesh,"plant_sill",frame*(Vector3.UP*.50),Vector3(r*.88,.10,r*.88),frame.basis)
	g.piece(g.drum_mesh,"waymark" if tint.b>.7 else "ad_honey",frame*(Vector3.UP*.56),
		Vector3(r*.68,.05,r*.68),frame.basis)
	for si in 4:
		var a := float(si) * PI * 0.5 + PI * 0.25
		var p_in := frame * Vector3(cos(a) * r * 0.42, 0.52, sin(a) * r * 0.42)
		var p_out := frame * Vector3(cos(a) * r * 0.64, 0.18, sin(a) * r * 0.64)
		g.rod("signal_steel", p_in, p_out, 0.085)


static func place_brand_emblem(g: SET, wall_frame: Transform3D, idx: int, target_width := 5.6,
		clearance := 0.48, add_light := false) -> void:
	var b_idx := posmod(idx, BRAND_ITEMS.size())
	var item: Array = BRAND_ITEMS[b_idx]
	var nat: Vector2 = item[3]
	var s := target_width / nat.x
	var frame := wall_frame.translated_local(Vector3(0.0, 0.0, clearance + 0.35))

	var cache: Dictionary = g.root.get_meta(&"_ps_cache", {})
	var brand_meshes: Dictionary = cache.get("brand_meshes", {})
	var mesh: Mesh = brand_meshes.get(b_idx)
	if mesh != null:
		var b_basis := frame.basis.scaled(Vector3(s, s, maxf(0.85, s)))
		_batch_glb(g, "brand_%d" % b_idx, mesh, Transform3D(b_basis, frame.origin))
	else:
		g.piece(g.pane_mesh, "nivalis_brand_%d" % b_idx, frame.origin, Vector3(target_width, target_width * (nat.y / nat.x), 1.0), frame.basis)

	if add_light:
		var lamp := LIGHTING._wash(g.root, "NivalisBrandWash", frame * Vector3(0.0, -0.35, 0.85),
			wall_frame * Vector3(0.0, -2.6, 0.05), Color(item[5]), 4.2, 15.0, 52.0, 0.95)
		lamp.shadow_enabled = false
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 98.0
		lamp.distance_fade_length = 34.0


# ---------------------------------------------------------------------------
# Sector Integrations for Level 1-8 (Both District Study & Air Chase Loop)
# ---------------------------------------------------------------------------

static func build_district_study_sector(g: SET, sector: int, west: Array[HIGHRISES.Parcel],
		east: Array[HIGHRISES.Parcel]) -> SwimmingKoi:
	var n_offset := sector * 3
	var billboards: Vector4i = DISTRICT_BILLBOARDS[sector][0]
	var sizes: Vector4i = DISTRICT_BILLBOARDS[sector][1]

	for side_idx in 2:
		var bank := west if side_idx == 0 else east
		var lot := bank[0]
		var lot2 := bank[1]
		var s := lot.bank

		var bb_idx: int = billboards[side_idx]-1
		var upper_scale: Vector3 = BILLBOARD_SCALE[sizes[side_idx]]
		var bb_y := 15.4 if lot.type != HIGHRISES.ROTUNDA else 12.6
		var bb_along := lot.along() + lot.frontage() * (-0.22 if side_idx == 0 else 0.18)
		var bb_size := Vector2(9.2,7.8)*Vector2(upper_scale.x,upper_scale.y)
		if _over_commercial_room(lot,bb_y,bb_along,bb_size):
			var pier := _commercial_pier(lot,true)
			bb_along = lot.along()-s*(pier.x+pier.y)*.5
			bb_size.x = minf(bb_size.x,pier.y-pier.x-.21)
		var bb_frame := lot.frontage_frame(bb_y, bb_along)
		place_billboard(g, bb_frame, bb_idx, bb_size,
			0.72, s*deg_to_rad(6.0), sizes[side_idx]==2, upper_scale.z*DISTRICT_LIGHTING.display_power(bb_y))

		var bb2_idx: int = billboards[side_idx+2]-1
		var lower_scale: Vector3 = BILLBOARD_SCALE[sizes[side_idx+2]]
		var bb2_along := lot2.along() + lot2.frontage() * (0.20 if side_idx == 0 else -0.22)
		var below_walk := sector%2==0 or (sector in BELOW_WALK_FEATURES and sizes[side_idx+2]==2)
		var bb2_y := -12.6 if below_walk else 8.2
		var bb2_frame := lot2.frontage_frame(bb2_y, bb2_along)
		if lot2.has_screen_gallery and bb2_y < 0.0:
			bb2_frame = _gallery_end_wall(lot2, bb2_y)
		place_billboard(g, bb2_frame, bb2_idx, Vector2(7.8,6.8)*Vector2(lower_scale.x,lower_scale.y),
			0.74, 0.0, sizes[side_idx+2]==2, lower_scale.z*DISTRICT_LIGHTING.display_power(bb2_y))

		var neon_idx := posmod(n_offset + side_idx * 2, NEON_ITEMS.size())
		var neon_along := lot.start + lot.frontage() * 0.34
		var neon_y := 5.9 + float((sector + side_idx) % 3) * 1.45
		var blade_size: Vector2 = NEON_ITEMS[neon_idx][3]
		if _over_commercial_room(lot,neon_y,neon_along,Vector2(1.14,maxf(1.54,blade_size.y*1.02))):
			var pier := _commercial_pier(lot,false)
			neon_along = lot.along()-s*(pier.x+pier.y)*.5
		var blade_wall := Vector3(lot.edge - s * 2.15, neon_y, -neon_along)
		var blade_frame := Transform3D(Basis.IDENTITY, blade_wall)
		place_neon_sign(g, blade_frame, neon_idx, 1.02, true, 0.15,
			side_idx==0 and neon_idx not in [5,7])
		g.rod("chase_steel", Vector3(lot.edge, neon_y + 0.6, -neon_along), blade_wall + Vector3(s * 1.4, 0.6, 0.0), 0.12)
		g.rod("chase_steel", Vector3(lot.edge, neon_y - 0.6, -neon_along), blade_wall + Vector3(s * 1.4, -0.6, 0.0), 0.12)

		var neon2_idx := posmod(n_offset + 7 + side_idx, NEON_ITEMS.size())
		var n2_y := -3.2 + float((sector + side_idx) % 2) * 2.2
		var n2_scale := .92
		if lot2.late_gallery:
			# Fit the actual sign between the old lintel and the new balcony soffit.
			var sill := HIGHRISES.STREET_CEILING+.11
			var soffit := HIGHRISES.UPPER_ARCADE.x-.81
			var height := _neon_height(g,neon2_idx)
			n2_scale = minf(n2_scale,(soffit-sill)/maxf(.15,height.y-height.x))
			n2_y = clampf(n2_y,sill-height.x*n2_scale,soffit-height.y*n2_scale)
		place_neon_sign(g, lot2.frontage_frame(n2_y, lot2.along() - lot2.frontage() * 0.14), neon2_idx, n2_scale, false, 0.45, false)

		var neon3_idx := posmod(n_offset + 4 + side_idx * 3, NEON_ITEMS.size())
		var n3_frame := lot2.frontage_frame(9.8, lot2.start + 3.8)
		place_neon_sign(g, n3_frame, neon3_idx, 0.96, false, 0.48, false)

		if side_idx == sector % 2 or sector < 4:
			var brand_idx := posmod(sector * 2 + side_idx, BRAND_ITEMS.size())
			var b_frame := lot2.frontage_frame(20.6, lot2.along() + lot2.frontage() * 0.15)
			place_brand_emblem(g, b_frame, brand_idx, 6.2, 0.55, side_idx == sector % 2)

	if WALL_PROJECTORS.has(sector):
		var site: Array = WALL_PROJECTORS[sector]
		var bank := west if site[1]<0.0 else east
		var lot := bank[int(site[2])]
		var frame := lot.frontage_frame(site[4],lerpf(lot.start,lot.end,site[3]))
		place_hologram(g,frame,site[0],site[5],Mount.WALL,true)
	if KOI_COURSES.has(sector):
		return _place_swimming_koi(g,sector,KOI_COURSES[sector])
	return null

static func _over_commercial_room(lot: HIGHRISES.Parcel, height: float, along: float, size: Vector2) -> bool:
	var story := lot.commercial_band
	var span := lot.commercial_span
	var x := -lot.bank*(along-lot.along())
	return story!=Vector2.ZERO and height+size.y*.5>story.x and height-size.y*.5<story.y \
		and x+size.x*.5>span.x and x-size.x*.5<span.y

static func _commercial_pier(lot: HIGHRISES.Parcel, widest: bool) -> Vector2:
	var whole := lot.frontage()*.436-.28
	var left := Vector2(-whole,lot.commercial_span.x-.34)
	var right := Vector2(lot.commercial_span.y+.34,whole)
	var left_wider := left.y-left.x>right.y-right.x
	return left if left_wider==widest else right

static func _gallery_end_wall(lot: HIGHRISES.Parcel, height: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY,Vector3(lot.edge+lot.bank*lot.depth*.61,height,-lot.start))


static func build_air_chase_sector(g: SET, sector: int, anchors: Array[Dictionary], _plots_unused := []) -> void:
	var n_offset := sector * 3
	var b_offset := sector * 3

	for i in anchors.size():
		var p: Dictionary = anchors[i]
		var along: float = p.along
		var inner: float = p.inner_x
		var ptop: float = p.podium_top
		var side: float = p.side
		var width: float = p.width
		var frontage: float = p.frontage
		var yaw := -side * PI * 0.5

		if i % 2 == 0:
			var bb_idx := posmod(b_offset + i, BILLBOARD_ITEMS.size())
			var end_at := Vector3(inner + side * maxf(5.2, width * 0.34), ptop - 6.8, -along + frontage * 0.5 + 0.12)
			place_billboard(g, Transform3D(Basis.IDENTITY, end_at), bb_idx, Vector2(6.6, 5.8), 0.44, 0.0, i == 0)

		if i % 2 == (sector % 2):
			var n_idx := posmod(n_offset + i, NEON_ITEMS.size())
			var sign_pos := Vector3(inner, minf(ptop - 1.6, 1.4), -along + frontage * 0.18)
			place_neon_sign(g, Transform3D(Basis(Vector3.UP, yaw), sign_pos), n_idx, 1.02, false, 0.36, i < 2)

		if i == 1 or i == 4:
			var n2_idx := posmod(n_offset + i + 5, NEON_ITEMS.size())
			var bx := inner - side * 1.85
			var blade_pos := Vector3(bx, ptop + 2.4, -along - 2.0)
			place_neon_sign(g, Transform3D(Basis.IDENTITY, blade_pos), n2_idx, 1.0, true, 0.18, false)
			g.rod("chase_steel", Vector3(inner + side * 0.4, ptop + 0.2, -along - 2.0), blade_pos - Vector3(0.0, 1.2, 0.0), 0.14)

		if i == 0:
			var h_idx := posmod(sector * 2, HOLOGRAM_ITEMS.size())
			var ped := Vector3(inner + side * 4.4, ptop + 0.26, -along - 1.5)
			place_hologram(g, Transform3D(Basis(Vector3.UP, yaw * 0.4), ped), h_idx, 2.25, Mount.PEDESTAL, true)
		elif i == 1 or i == 4:
			var b_idx := posmod(sector * 2 + (0 if i == 1 else 1), BRAND_ITEMS.size())
			var mount := Vector3(inner + side * 4.2, ptop + 3.1, -along + frontage * 0.44)
			place_brand_emblem(g, Transform3D(Basis.IDENTITY, mount), b_idx, 5.6, 0.42, i == 1)
			g.rod("signal_steel", Vector3(mount.x, ptop, mount.z), mount - Vector3(0.0, 2.2, 0.0), 0.24)
		elif i == 3:
			var h2_idx := posmod(sector * 2 + 3, HOLOGRAM_ITEMS.size())
			var ped2 := Vector3(inner + side * 4.2, ptop + 0.26, -along + 1.2)
			place_hologram(g, Transform3D(Basis(Vector3.UP, yaw * 0.4), ped2), h2_idx, 2.05, Mount.PEDESTAL, true)

		if i % 2 == 1:
			var n_extra := posmod(n_offset + i + 6, NEON_ITEMS.size())
			var pos_extra := Vector3(inner, minf(ptop - 1.8, 0.6), -along - frontage * 0.16)
			place_neon_sign(g, Transform3D(Basis(Vector3.UP, yaw), pos_extra), n_extra, 0.95, false, 0.36, false)
		else:
			var bb_extra := posmod(b_offset + i + 6, BILLBOARD_ITEMS.size())
			var pos_bb := Vector3(inner, ptop - 5.2, -along - frontage * 0.10)
			place_billboard(g, Transform3D(Basis(Vector3.UP, yaw), pos_bb), bb_extra, Vector2(7.0, 5.6), 0.48, 0.0, false)


static func _box(g: SET, frame: Transform3D, finish: String, local_pos: Vector3, extent: Vector3) -> void:
	g.piece(g.box_mesh, finish, frame * local_pos, extent, frame.basis)
