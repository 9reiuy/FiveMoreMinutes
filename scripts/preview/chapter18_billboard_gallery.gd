extends Node3D

const SET := preload("res://scripts/preview/rooftop_diner/set_dressing.gd")
const FINISH := preload("res://scripts/levels/chapter_01/air_chase/chase_finishes.gd")
const LIGHTING := preload("res://scripts/preview/prologue_08_taxi/taxi_lighting.gd")
const NIVALIS_ADS := preload("res://scripts/levels/chapter_01/air_chase/chase_nivalis_ads.gd")
const FONT := preload("res://scripts/ui/crisp_interaction_font.gd")

@onready var camera: Camera3D = $Camera3D
@onready var title_label: Label = $GalleryHUD/Title
@onready var hint_label: Label = $GalleryHUD/Hint

var _views := {
	0: [Vector3(2.0, 9.5, 48.0), Vector3(2.0, 6.2, 0.0), "1-8 · 全 36 组 Procedural 3D 霓虹 / 灯箱 / 照片大屏 / 全息总览"],
	1: [Vector3(-34.0, 6.4, 26.5), Vector3(-34.0, 6.0, 0.0), "A · 多语言 3D 霓虹招牌墙 (14 组: N01-N14)"],
	2: [Vector3(0.0, 6.6, 26.5), Vector3(0.0, 6.2, 0.0), "B · CC0 赛博摄影屏 / 歌舞伎町亚克力灯箱 / 竖向灯箱 (12 组: B01-B12)"],
	3: [Vector3(36.0, 6.2, 31.5), Vector3(36.0, 6.0, 2.0), "C · 3D 立体字招牌 (H05-H10) 与巨型全息投影 (H01-H04)"],
	4: [Vector3(6.8, 4.8, 17.5), Vector3(11.5, 5.4, 0.0), "D · 歌舞伎町夜景街角参考视角 (灯箱 / 竖招 / 3D 立体字)"],
	5: [Vector3(-18.5, 11.2, 22.0), Vector3(-13.0, 8.8, 0.0), "E · 高楼钢架霓虹 + 摩天巨幕参考视角"],
}
var _active_view := 0
var _entries: Array[Dictionary] = []
var _item_pos: Array[Vector3] = []
var _inspect_idx := -1


func _ready() -> void:
	get_window().title = "1-8 · Procedural 3D 霓虹 / 广告牌 / 全息展示廊 (36 组)"
	_entries = NIVALIS_ADS.all_catalog_entries()
	camera.environment = _setup_env()
	var palette := FINISH.build()
	var g := SET.new($World, palette)
	NIVALIS_ADS.add_finishes(g)
	_build_showcase(g)
	g.flush()
	title_label.add_theme_font_override(&"font", FONT.get_font())
	hint_label.add_theme_font_override(&"font", FONT.get_font())
	set_view(0)


func _build_windowed_facade(g: SET, wall_finish: String, cx: float, h: float, width: float) -> void:
	g.box(wall_finish, Vector3(cx, h * 0.5, -0.8), Vector3(width, h, 1.4))
	g.box("roof_flashing", Vector3(cx, h + 0.25, -0.7), Vector3(width + 0.4, 0.45, 1.7))
	# Recessed dark windows with horizontal Venetian blinds & sill boxes behind the open neon racks
	var win_cols := int(width / 5.0)
	for c in win_cols:
		var wx := cx - width * 0.5 + 2.5 + float(c) * 5.0
		for r in 2:
			var wy := 3.6 + float(r) * 4.4
			g.box("signal_steel", Vector3(wx, wy, -0.06), Vector3(2.8, 2.6, 0.16))
			g.box("chase_steel", Vector3(wx, wy, -0.01), Vector3(2.5, 2.3, 0.08))
			for slat in 5:
				var sy := wy - 0.8 + float(slat) * 0.4
				g.box("plant_sill", Vector3(wx, sy, 0.05), Vector3(2.4, 0.07, 0.06))
			# Window AC box under sill
			g.box("zinc", Vector3(wx + 0.75, wy - 1.45, 0.16), Vector3(0.75, 0.50, 0.44))


func _build_showcase(g: SET) -> void:
	g.box("market_base", Vector3(2.0, -0.5, 8.0), Vector3(132.0, 1.0, 56.0))
	_build_windowed_facade(g, "old_rainwall", -34.0, 13.8, 34.0)
	_build_windowed_facade(g, "old_sootwall", 0.0, 14.2, 34.0)
	_build_windowed_facade(g, "old_mineralwall", 36.0, 14.2, 34.0)

	# Concrete floor spandrels & sagging Kabukicho overhead utility cables across bays
	for cx: float in [-34.0, 0.0, 36.0]:
		for fy: float in [4.6, 9.2]:
			g.box("roof_flashing", Vector3(cx, fy, -0.02), Vector3(34.2, 0.34, 0.28))
		for wire_y: float in [13.9, 14.5]:
			g.rod("chase_steel", Vector3(cx - 16.0, wire_y, 0.48), Vector3(cx, wire_y - 0.55, 0.42), 0.03)
			g.rod("chase_steel", Vector3(cx, wire_y - 0.55, 0.42), Vector3(cx + 16.0, wire_y, 0.48), 0.03)

	# Wall 1: 14 Procedural 3D Multilingual Neon Signs (5x3 grid, crisp spacing + roof trusses on row 0)
	for i in NIVALIS_ADS.NEON_ITEMS.size():
		var col := i % 5
		var row := i / 5
		var pos := Vector3(-47.0 + float(col) * 6.4, 11.4 - float(row) * 3.8, 0.14)
		var is_cantilever := (i == 9 or i == 10)
		NIVALIS_ADS.place_neon_sign(g, Transform3D(Basis.IDENTITY, pos), i, 0.82, is_cantilever, 0.24, i % 3 == 0)
		_item_pos.append(pos)

	# Wall 2: 12 Billboards (CC0 Photo Skyscraper Screens + Kabukicho Acrylic Lightboxes + Sleeves + Ticker)
	for i in NIVALIS_ADS.BILLBOARD_ITEMS.size():
		var col := i % 6
		var row := i / 6
		var pos := Vector3(-13.5 + float(col) * 5.4, 10.6 - float(row) * 5.6, 0.14)
		NIVALIS_ADS.place_billboard(g, Transform3D(Basis.IDENTITY, pos), i, Vector2(4.6, 4.9), 0.35, 0.0, i % 3 == 0)
		_item_pos.append(pos)

	# Wall 3: 4 Giant Holograms (commanding front plaza Z=+7.4) + 6 3D Extruded Channel Brands (rear facade 3x2 grid)
	for i in NIVALIS_ADS.HOLOGRAM_ITEMS.size():
		var pos := Vector3(21.5 + float(i) * 9.6, 0.0, 7.4)
		NIVALIS_ADS.place_hologram(g, Transform3D(Basis.IDENTITY, pos), i, 1.28, 0, i % 2 == 0)
		_item_pos.append(pos + Vector3(0.0, 4.2, 0.0))
	for i in NIVALIS_ADS.BRAND_ITEMS.size():
		var col := i % 3
		var row := i / 3
		var pos := Vector3(26.0 + float(col) * 9.8, 11.0 - float(row) * 4.2, 0.16)
		NIVALIS_ADS.place_brand_emblem(g, Transform3D(Basis.IDENTITY, pos), i, 5.8, 0.32, i % 2 == 0)
		_item_pos.append(pos)


func _setup_env() -> Environment:
	var env := LIGHTING.environment(false)
	env.background_color = Color("070a12")
	env.ambient_light_color = Color("9ab0c4")
	env.ambient_light_energy = 0.24
	env.glow_intensity = 0.96
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.85
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32.0, -28.0, 0.0)
	key.light_color = Color("c5d4e6")
	key.light_energy = 0.42
	add_child(key)
	return env


func set_view(view_id: int) -> void:
	_active_view = view_id
	_inspect_idx = -1
	var v: Array = _views.get(view_id, _views[0])
	camera.look_at_from_position(v[0], v[1])
	title_label.text = v[2]


func focus_item(idx: int, angled := false) -> void:
	if _entries.is_empty():
		return
	_inspect_idx = posmod(idx, _entries.size())
	var pos := _item_pos[_inspect_idx]
	var cam_off := Vector3(3.4, -0.6, 5.2) if angled else Vector3(0.0, 0.4, 7.0)
	if _inspect_idx >= 26 and _inspect_idx <= 29:
		cam_off = Vector3(4.2, -0.8, 7.6) if angled else Vector3(0.0, 0.2, 8.6)
	camera.look_at_from_position(pos + cam_off, pos)
	var e: Dictionary = _entries[_inspect_idx]
	title_label.text = "[%02d/%d] %s · %s" % [_inspect_idx + 1, _entries.size(), e.category, e.title]


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_0:
			set_view(0)
		KEY_1:
			set_view(1)
		KEY_2:
			set_view(2)
		KEY_3:
			set_view(3)
		KEY_4:
			set_view(4)
		KEY_5:
			set_view(5)
		KEY_LEFT, KEY_A:
			focus_item(0 if _inspect_idx < 0 else _inspect_idx - 1)
		KEY_RIGHT, KEY_D:
			focus_item(0 if _inspect_idx < 0 else _inspect_idx + 1)
