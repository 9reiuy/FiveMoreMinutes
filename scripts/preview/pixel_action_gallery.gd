extends Node3D
## Standalone rehearsal. The three actors are the same scene used by level directors.
const ACTOR := preload("res://scripts/story/pixel_actor_performance.gd")
const CAST := preload("res://scenes/story/pixel_actor.tscn")
const BENCH := preload("res://scripts/preview/worker_bench.gd")
const BASIC := {
	&"stand": "站立", &"idle": "待机", &"walk": "走路", &"run": "跑步",
	&"sit_down": "坐下", &"sit": "坐姿", &"bench_doze": "长椅打盹", &"stand_up": "起身", &"jump": "原地起跳",
}
const SCENE_ACTIONS := {
	&"stomp": "跺脚", &"mock": "嘲笑", &"shiver": "害怕发抖",
	&"cover_head": "蹲下抱头", &"uncover": "松手起身",
	&"wave": "招手", &"gun_breathe": "持枪呼吸", &"gun_ready_up": "枪口朝上预备",
	&"signal": "示意过来", &"rear": "回身", &"ride": "稳住身体", &"relief": "松一口气",
	&"flinch": "受惊", &"contact": "侧倒", &"rest": "倒地停留", &"wait": "等候",
}
const SEATING := [&"sit_down", &"sit", &"bench_doze", &"stand_up"]
const EXTRA_ACTIONS := {
	&"hit_fold": "受击收腹", &"hit_reel": "受击后仰", &"disarm": "缴械",
	&"jab_staged": "直拳", &"cross_staged": "后手拳", &"uppercut_staged": "上勾拳", &"kick": "踢击",
	&"dive_roll": "翻滚", &"vault": "翻越障碍", &"get_up": "倒地起身",
	&"wound_hold": "捂住伤口", &"death_stagger": "失血踉跄", &"death_buckle": "屈膝倒下",
	&"death_clutch": "捂伤倒下", &"death_turn_fall": "转身倒下", &"death_heel_fall": "仰面倒下",
	&"reload": "换弹", &"throw": "投掷", &"phone_hold": "拿手机", &"drink": "喝水",
	&"repair": "检修", &"board_vehicle": "上车", &"breath_preview": "呼吸小样",
}
const COMPARISON_CAST := [&"player", &"player2", &"employee"]
const SKIN_LABELS := {&"player":"主角 1", &"player2":"主角 2", &"employee":"普通员工", &"engineer":"工程师",
	&"scientist":"研究员 A", &"scientist2":"研究员 B", &"waitress":"服务员", &"tourist":"游客 A",
	&"tourist2":"游客 B", &"manager":"经理", &"reception":"前台", &"metro_boss":"地铁首领", &"mannequin":"人形靶"}
# First four entries keep the existing left/right and rear stage marks.
const HEADINGS := [4, 0, 7, 5, 3, 1, 2, 6]
const SPACING := 1.72
var actors: Array[ACTOR] = []
var seats: Array[BENCH] = []
var contact_marks: Array[MeshInstance3D] = []
var picker := OptionButton.new()
var wardrobe := OptionButton.new()
var turn := Button.new()
var catalogue: Array = []
var marks: Array[float] = []
var selected: StringName = &"idle"
var direction := -1
var heading := 0

func _ready() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.35
	add_child(camera)
	camera.position = Vector3(0, 2.55, 7)
	camera.look_at(Vector3(0, 0.58, 0))
	camera.make_current()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("252f32")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("cbd5d6")
	env.environment.ambient_light_energy = 0.64
	add_child(env)
	var key := DirectionalLight3D.new()
	add_child(key)
	key.rotation_degrees = Vector3(-58,-24,0)
	key.light_color = Color("fff1dc")
	key.light_energy = 0.83
	key.shadow_enabled = true
	var ground := _material("485256")
	var line := _material("536064")
	_box(self, Vector3(0,-0.11,0), Vector3(28,0.2,12), ground)
	for i in range(-14,15): _box(self,Vector3(i*0.68,-0.006,0),Vector3(0.012,0.005,12),line)
	for i in range(-6,7): _box(self,Vector3(0,-0.006,i*0.7),Vector3(28,0.005,0.012),line)
	var contact := CylinderMesh.new()
	contact.top_radius = 1
	contact.bottom_radius = 1
	contact.radial_segments = 16
	contact.rings = 0
	contact.height = 0.002
	contact.material = _material("394247")
	for i in 3:
		var actor := CAST.instantiate() as ACTOR
		actor.skin = i as ACTOR.Costume
		actor.style = [ACTOR.Style.STEADY, ACTOR.Style.BRISK, ACTOR.Style.GUIDE][i]
		add_child(actor)
		actors.append(actor)
		marks.append((i - 1) * SPACING)
		var shadow := MeshInstance3D.new()
		shadow.mesh = contact
		shadow.scale = Vector3(0.25,1,0.105)
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shadow)
		contact_marks.append(shadow)
		var seat := BENCH.new()
		add_child(seat)
		seats.append(seat)
	_make_controls()
	select_action(&"idle")

func _material(colour: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(colour)
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m

func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var body := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	body.mesh = shape
	body.material_override = material
	parent.add_child(body)
	body.position = at

func _make_controls() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	layer.add_child(panel)
	panel.position = Vector2(12,10)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("20292c")
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: panel_style.set_content_margin(side,4.0)
	panel.add_theme_stylebox_override("panel",panel_style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	panel.add_child(row)
	var item := Label.new()
	item.text = "  动作库"
	row.add_child(item)
	row.add_child(picker)
	for group: Dictionary in [BASIC, SCENE_ACTIONS, EXTRA_ACTIONS]:
		var category := "基础动作" if group.has(&"walk") else ("演出动作" if group.has(&"wave") else "骨骼动作")
		picker.add_separator(category)
		for action_name: StringName in group:
			catalogue.append(action_name)
			picker.add_item(group[action_name])
			picker.set_item_metadata(picker.item_count-1, action_name)
	picker.item_selected.connect(func(index: int): select_action(picker.get_item_metadata(index)))
	row.add_child(wardrobe)
	for label in ["职员三人对照", "黄帽工人", "白衣同事 A", "白衣同事 B", "主角与敌人对照"]:
		wardrobe.add_item(label)
	for skin: SpineSkin in ACTOR.RIG.DATA.get_skins():
		var outfit := StringName(skin.get_name())
		wardrobe.add_item(SKIN_LABELS.get(outfit, String(outfit)))
		wardrobe.set_item_metadata(wardrobe.item_count - 1, outfit)
	wardrobe.item_selected.connect(func(_index: int): select_action(selected))
	row.add_child(turn)
	turn.text = "转身"
	turn.pressed.connect(func():
		var directional := ACTOR.DIRECTION.uses_views(actors[0].spine_skin)
		heading = (heading + 1) % (HEADINGS.size() if directional else 4)
		_apply_heading())
	var replay := Button.new()
	replay.text = "重播"
	row.add_child(replay)
	replay.pressed.connect(func(): select_action(selected))

func _unhandled_key_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo: return
	var offset := -1 if event.keycode == KEY_LEFT else (1 if event.keycode == KEY_RIGHT else 0)
	if offset:
		select_action(catalogue[posmod(catalogue.find(selected) + offset, catalogue.size())])
		get_viewport().set_input_as_handled()

func _place_cast() -> void:
	for i in actors.size():
		var choice := wardrobe.selected
		var group := choice == 0 or choice == 4
		actors[i].spine_skin = COMPARISON_CAST[i] if choice == 4 else &""
		if choice > 4:
			actors[i].spine_skin = wardrobe.get_item_metadata(choice)
		marks[i] = (i - 1) * SPACING if group else 0.0
		actors[i].visible = group or choice == i+1 or (choice > 4 and i == 0)
		actors[i].position = Vector3(marks[i],0,0)
		seats[i].visible = actors[i].visible and selected in SEATING

func _travel_for_view(facing: int) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var origin := camera.unproject_position(Vector3.ZERO)
	var to_screen := Transform2D(camera.unproject_position(Vector3.RIGHT) - origin,
		camera.unproject_position(Vector3.BACK) - origin, Vector2.ZERO)
	var map := to_screen.affine_inverse().basis_xform(Vector2.RIGHT.rotated(facing * PI / 4.0))
	return Vector3(map.x, 0, map.y).normalized()

func _apply_heading() -> void:
	var facing: int = HEADINGS[heading]
	direction = -1 if facing in [3, 4, 5] else 1
	var travel := Vector3.ZERO
	if selected in [&"walk", &"run"]:
		travel = _travel_for_view(facing) if ACTOR.DIRECTION.uses_views(actors[0].spine_skin) else Vector3.RIGHT * direction
	for actor in actors:
		actor.sprite_facing = facing if ACTOR.DIRECTION.uses_views(actor.spine_skin) else -1
		actor.face_right = direction > 0
		actor.face_away = ACTOR.DIRECTION.ATLAS.is_back(facing)
		actor.travel_direction = travel
	if selected in SEATING:
		for i in actors.size():
			var a:=actors[i]
			seats[i].fit(a.position,a.card.pixel_size,a.face_right,a.face_away,get_viewport().get_camera_3d())

func select_action(clip: StringName) -> void:
	var armed := [&"gun_breathe", &"gun_ready_up"]
	var carry_prop := clip != selected and clip in armed and selected in armed
	var keep_seat := clip!=selected and clip in SEATING and selected in SEATING
	selected = clip
	for i in picker.item_count:
		if picker.get_item_metadata(i) == clip: picker.select(i)
	if carry_prop or keep_seat:
		for actor in actors:
			actor.play(clip)
		return
	_place_cast()
	if not ACTOR.DIRECTION.uses_views(actors[0].spine_skin):
		heading = 0
	_apply_heading()
	for actor in actors:
		actor.reset_pose()
		if clip == &"stand_up":
			actor.play(&"sit")
			actor.advance(0.0)
		if clip == &"contact":
			actor.fall_to(actor.global_position + Vector3(-0.22,0,0), -1.48)
		else:
			actor.play(clip)

func _process(_delta: float) -> void:
	for i in actors.size():
		if seats[i].visible: seats[i].set_pressure(smoothstep(.12,.84,actors[i].seat_amount))
		contact_marks[i].scale.x = 0.25 * (1.0 - 0.035 * actors[i].air_pixels) if selected == &"jump" else 0.25
		contact_marks[i].visible = actors[i].visible
		contact_marks[i].position = actors[i].position + Vector3(0,0.002,-0.02)
	if selected not in [&"walk",&"run"] or actors.is_empty(): return
	var travelled := actors[0].position - Vector3(marks[0], 0.0, 0.0)
	if travelled.dot(actors[0].travel_direction) > 0.50:
		if ACTOR.DIRECTION.uses_views(actors[0].spine_skin):
			heading = HEADINGS.find((HEADINGS[heading] + 4) % 8)
		elif heading >= 2:
			heading = 2 if direction < 0 else 3
		else:
			heading = 1 if direction < 0 else 0
		_apply_heading()
