extends Node3D
## Room-local machinery. The same footprints are used by walking, dashing and vehicle clearance.
const SIGNAL := preload("res://scripts/levels/chapter_01/equipment_signal.gd")
const M := preload("res://scripts/levels/prologue/level_01/maintenance_environment.gd")
const FREIGHT := preload("res://scripts/levels/chapter_01/freight_art.gd")
const HINT := preload("res://scripts/ui/interaction_key_hint.gd")
var area
var barriers := {}
var key_hint: Control
var hold_caption: Label
var near_handle := false
var pad_down := false
var notice: Label
var _notice_text := ""
var _notice_time := 0.
var yard_marks: Array[Node3D] = []
const RACK_ART := preload("res://scripts/levels/chapter_01/warehouse_art.gd")

func worn_floor() -> void:
	# Keep the escape paint clear, with tyre scuffs, damaged seams and litter
	# concentrated along the edges of equipment rather than a screen overlay.
	var kit = area.fittings.kit
	var mat := RACK_ART.materials()
	var batch := RACK_ART.MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 911+area.visit
	for key: String in area.PLAN.VISIT_ROOMS[area.visit]:
		if not (key=="winch_well" or key.begins_with("power_") or key.begins_with("salvage_") or key=="transfer_bay"): continue
		var r: Rect2 = area.PLAN.LOWER[key]
		for i in ceili(r.get_area()/36.):
			var p := Vector3(rng.randf_range(r.position.x+1.3,r.end.x-1.3),.009+.001*(i%3),rng.randf_range(r.position.y+1.4,r.end.y-1.4))
			var finish: Material = [kit.decal_scuff_streak,kit.decal_crack,kit.decal_oil_stain,kit.decal_scuff_streak][i%4]
			if finish!=null:
				var spot: MeshInstance3D = kit.quad(self,"DeckWear",Vector2(rng.randf_range(2.15,4.4),1.62),p,finish,Vector3(-90.,rng.randf_range(-17.,17.)+90.*(i%2),0.))
				spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if i%3==0:
				for j in 5:
					var piece := Vector3(rng.randf_range(-.84,.84),.012,rng.randf_range(-.67,.67))
					batch.box(mat.steel_bright if j%2==0 else mat.stripe_white,p+piece,Vector3(.08+.028*j,.014,.17))
		for side: float in [-1.,1.]:
			var vertical := r.size.y>r.size.x
			var length := r.size.y if vertical else r.size.x
			var width := r.size.x if vertical else r.size.y
			var along := Vector2.DOWN if vertical else Vector2.RIGHT
			for i in range(1,int(length)-1,2):
				var pt := r.get_center()+along*(float(i)-length*.5)+along.orthogonal()*side*(width*.5-1.10)
				batch.box(mat.safety_yellow if i%4==1 else mat.steel_dark,Vector3(pt.x,.015,pt.y),Vector3(.072,.012,1.22) if vertical else Vector3(1.22,.012,.072))
	var deck := MeshInstance3D.new()
	deck.mesh = batch.bake()
	deck.name = "LoadingLaneEdges"
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(deck)

func crate(r: Rect2,h := 2.15,rack := false) -> Node3D:
	var id := 812+roundi(r.position.x*3.+r.position.y)
	var n: Node3D
	if rack:
		n = RACK_ART.build_giant_rack(self,r,0.,h,id,area.cutout)
	else:
		n = RACK_ART.build_cargo_stack(self,r,0.,h,id,area.cutout)
	area._fixture_body("LoadingStack",r)
	return n

func route(points: Array) -> void:
	for arrow in yard_marks: arrow.queue_free()
	yard_marks.clear()
	for v: Vector3 in points:
		area._arrow(Vector3(v.x,.052,v.y),v.z)
		var arrow: MeshInstance3D = area.floor_root.get_child(-1)
		arrow.scale *= .76
		yard_marks.append(arrow)

func show_hint(message: String,seconds := 3.) -> void:
	_notice_time = seconds
	_notice_text = message

func update_hint(delta: float,status := "",urgent := false) -> void:
	_notice_time -= delta
	if _notice_time<=0. and status.is_empty():
		if is_instance_valid(notice): notice.hide()
		return
	if not is_instance_valid(notice):
		notice = Label.new()
		notice.name = "PassageStatus"
		notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.world.ui_layer.add_child(notice)
		notice.add_theme_font_size_override("font_size",12)
		notice.add_theme_constant_override("outline_size",4)
		notice.add_theme_color_override("font_outline_color",Color("0c131b"))
		notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice.text = status+("\n" if not status.is_empty() and _notice_time>0. else "")+(_notice_text if _notice_time>0. else "")
	notice.modulate = Color("ff9377") if urgent else Color("ffe6a2")
	notice.reset_size()
	notice.position = Vector2((notice.get_viewport_rect().size.x-notice.size.x)*.5,17.).round()
	notice.visible = not area.world.player.dead and not area.world.player.phone_input_locked

func pressed() -> bool:
	return Input.is_action_pressed(&"pickup_weapon") or pad_down

func lamp_panel(pos: Vector2) -> MeshInstance3D:
	var m := RACK_ART.materials()
	M.box(self,"SteelFoot",Vector3(1.36,.12,.89),Vector3(pos.x,.08,pos.y),m.steel_dark)
	M.box(self,"Box",Vector3(1.14,1.02,.71),Vector3(pos.x,.6,pos.y),m.steel_mid)
	M.box(self,"Mark",Vector3(1.14,.24,.73),Vector3(pos.x,.8,pos.y),m.hazard)
	return RACK_ART.indicator(self,"Indicator",Vector3(.87,.1,.46),Vector3(pos.x,1.14,pos.y),m.beacon_red)


func obstacle(id: String, r: Rect2) -> void:
	var body: StaticBody2D = area._dynamic_freight_body(id,r,false)
	barriers[id] = {"body":body,"r":r,"blocked":false}

func block(id: String, enabled: bool) -> void:
	var state: Dictionary = barriers[id]
	if state.blocked==enabled: return
	state.blocked = enabled
	area.set_freight_body_enabled(state.body,enabled)
	if enabled: area.fixture_barriers.append(state.r)
	else: area.fixture_barriers.erase(state.r)

func rail(r: Rect2, height := 1.05) -> void:
	var fm := FREIGHT.materials()
	var mid := r.get_center()
	area._fixture_body("ServiceRail",r)
	var span := Vector3(r.size.x,height,r.size.y)
	M.box(self,"Panel",span,Vector3(mid.x,height*.5,mid.y),fm.trench_steel)
	M.box(self,"YellowCap",Vector3(span.x+.018,.095,span.z+.018),Vector3(mid.x,height,mid.y),fm.safety_yellow)

func light(at: Vector3, tint: Color, energy: float, reach: float) -> OmniLight3D:
	var source := OmniLight3D.new()
	add_child(source)
	source.position = at
	source.light_color = tint
	source.light_energy = energy
	source.omni_range = reach
	source.light_specular = .18
	source.shadow_enabled = true
	return source

func prompt(enabled: bool, continuous := false) -> bool:
	var w = area.world
	near_handle = enabled and not w.player.dead and w.player.movement_enabled and not w.player.phone_input_locked and not w.player.dashing and not w.player.vault_active and not w.floor_transition_in_progress and not get_tree().paused
	if not near_handle:
		if is_instance_valid(key_hint): key_hint.hide()
		pad_down = false
		return false
	_present_handle(w.player_depth_bridge.get_player_head_hud_position(),continuous)
	return true

func _present_handle(head: Vector2, continuous: bool) -> void:
	if not is_instance_valid(key_hint):
		key_hint = HINT.new()
		key_hint.name = "PassageHandle"
		area.world.ui_layer.add_child(key_hint)
		if continuous:
			hold_caption = Label.new()
			key_hint.add_child(hold_caption)
			hold_caption.text = "按住"
			hold_caption.add_theme_font_size_override("font_size",10)
			hold_caption.add_theme_constant_override("outline_size",3)
			hold_caption.add_theme_color_override("font_outline_color",Color("151919"))
			hold_caption.position = Vector2(-hold_caption.get_minimum_size().x-2.,0.)
			hold_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(key_hint as HINT).present_above(head)

func _unhandled_input(event: InputEvent) -> void:
	if not near_handle or not is_visible_in_tree() or not area.live: return
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X:
		pad_down = event.pressed
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if is_instance_valid(key_hint): key_hint.queue_free()
	if is_instance_valid(notice): notice.queue_free()
	area = null
