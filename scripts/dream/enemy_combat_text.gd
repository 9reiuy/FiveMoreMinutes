extends Node
## Floor-owned combat text and its accompanying audience reactions.
const COMIC=preload("res://scripts/ui/comic_pixel_text.gd")
const SFX := preload("res://scripts/audio/sfx_manager.gd")
const HOLD:=.6
const LIFETIME:=.85
const MAX_RECORDS:=48
const ALERT_INK := Color("#ff4149")
const QUESTION_INK := Color("#818181")
const KILL_WORD_CHANCE := .35
const LAUGHTER_CHANCE := 0.02
const CRITICAL_FILL=preload("res://shaders/comic_critical_fill.gdshader")
const KILL_WORDS: Array[String] = [
	"干得好", "爆了", "有意思", "就这", "太慢了", "秒了",
	"拿下", "痛快", "漂亮", "晚安", "下班", "没难度",
]
var world: Node3D
var layer: CanvasLayer
var surface: Control
var shadow: Control
var records: Dictionary={}
var status_marks: Dictionary = {}
var rng:=RandomNumberGenerator.new()
var _audience_rng := RandomNumberGenerator.new()
var last_kill:=-1
var kill_streak_count := 0
var last_kill_timestamp := -INF
var credited_kills: Dictionary = {}
var critical_surfaces: Dictionary={}

func configure(owner_world: Node3D) -> void:
	world=owner_world; process_mode=Node.PROCESS_MODE_ALWAYS; rng.randomize()
	_audience_rng.randomize()
	layer=CanvasLayer.new(); layer.name="EnemyCombatTextHUD"; layer.layer=38; add_child(layer)
	shadow=Control.new(); surface=Control.new()
	for canvas in [shadow,surface]:
		canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
		canvas.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST; layer.add_child(canvas)
	var material:=ShaderMaterial.new(); material.shader=COMIC.HALFTONE; shadow.material=material
	shadow.draw.connect(_draw.bind(shadow,true)); surface.draw.connect(_draw.bind(surface,false))
	layer.hide()
	var enemies: Node = world.get("enemy_root")
	if is_instance_valid(enemies):
		enemies.child_entered_tree.connect(_watch_status_marks)
		for enemy in enemies.get_children():
			_watch_status_marks(enemy)

func _watch_status_marks(node: Node) -> void:
	if get_parent() == world.floor_root and node is EmployeeEnemy and not node.status_mark_requested.is_connected(_on_status_mark):
		node.status_mark_requested.connect(_on_status_mark)

func _on_status_mark(enemy: EmployeeEnemy, mark: EmployeeEnemy.StatusMark) -> void:
	if not _active() or enemy.dead or enemy.get_parent() != world.enemy_root:
		return
	if not enemy.visible and mark != EmployeeEnemy.StatusMark.SUSPICION:
		return
	var id := enemy.get_instance_id()
	var existing: Dictionary = status_marks.get(id, {})
	if existing.get("mark") == mark:
		return
	if status_marks.size() >= MAX_RECORDS and existing.is_empty():
		status_marks.erase(status_marks.keys()[0])
	status_marks[id] = {"mark": mark, "age": 0.0, "position": Vector2.INF}
	layer.show()

func _status_position(enemy: EmployeeEnemy) -> Vector2:
	# The gameplay canvas is hidden on purpose. Use the visible 3D body and the
	# same viewport-to-HUD mapping as the weapon popup, even when the camera zooms.
	if not enemy.visible or enemy.get_meta(&"smoke_hidden_from_player", false) or not enemy.has_meta(&"depth_visual_bridge"):
		return Vector2.INF
	var reference: WeakRef = enemy.get_meta(&"depth_visual_bridge")
	var bridge: Node3D = reference.get_ref()
	if not is_instance_valid(bridge) or not is_instance_valid(bridge.actor_sprite) or not bridge.actor_sprite.is_visible_in_tree():
		return Vector2.INF
	var camera: Camera3D = world.camera_3d
	var top: Vector3 = bridge.get_status_mark_world_position()
	if not camera.is_position_in_frustum(top) or world.is_overhead_text_occluded(top):
		return Vector2.INF
	return world.player.get_presentation_hud_position(camera.unproject_position(top)).round() + Vector2(0, -3)

func _active() -> bool:
	return is_instance_valid(world) and is_inside_tree() and world.get("floor_root")==get_parent() and not get_tree().paused and world.get("floor_transition_in_progress")!=true and world.get("elevator_transition_in_progress")!=true and is_instance_valid(world.player) and not world.player.dead

static func health_owner(enemy: Node) -> Node:
	if not is_instance_valid(enemy): return null
	var drone: Variant=enemy.get("drone")
	return drone if is_instance_valid(drone) else enemy

static func health(enemy: Node) -> float:
	var owner:=health_owner(enemy)
	if owner==null: return 0
	for property in [&"current_health",&"hp"]:
		var value: Variant=owner.get(property)
		if value!=null: return maxf(0,float(value))
	return 0

static func hit_world_anchor(world_node: Node3D,enemy: Node2D) -> Vector3:
	var origin: Vector3=world_node.get_gameplay_world_position(enemy.global_position,.8)
	var drone: Variant=enemy.get("drone")
	if is_instance_valid(drone) and drone is Node3D: origin=drone.global_position+Vector3.UP*.3
	var reference: Variant=enemy.get_meta(&"depth_visual_bridge") if enemy.has_meta(&"depth_visual_bridge") else null
	var bridge: Node=reference.get_ref() if reference is WeakRef else null
	if is_instance_valid(bridge) and bridge.has_method("get_hit_feedback_world_position"):
		origin=bridge.get_hit_feedback_world_position()
	return origin

static func capture(world_node: Node3D,enemy: Node) -> Dictionary:
	if not is_instance_valid(enemy) or not enemy is Node2D: return {}
	return {"id":enemy.get_instance_id(),"health":health(enemy),"origin":hit_world_anchor(world_node,enemy)}

func accept(snapshot: Dictionary,enemy: Node,result: Dictionary) -> void:
	if snapshot.is_empty() or not _active(): return
	var amount:=float(snapshot.health)-health(enemy)
	if amount<=0: return
	var id: int=snapshot.id
	var previous: Dictionary=records.get(id,{})
	if previous.get("killed",false): return
	var killed:=health(enemy)<=0
	var total:=amount+(float(previous.get("total",0)) if float(previous.get("age",LIFETIME))<HOLD else 0.0)
	var critical:=bool(result.get("is_critical",false))
	var camera: Camera3D=world.camera_3d
	var origin: Vector3=snapshot.origin
	var depth:=maxf(.1,-(camera.global_transform.affine_inverse()*origin).z)
	var viewport_size:=camera.get_viewport().get_visible_rect().size
	var hud_width: float=world.player.get_presentation_hud_position(viewport_size).x-world.player.get_presentation_hud_position(Vector2.ZERO).x
	var units:=camera.project_position(camera.unproject_position(origin)+Vector2(viewport_size.x/maxf(1,hud_width),0),depth).distance_to(origin)
	var text := ""
	var show_kill_word := false
	if killed:
		if credited_kills.has(id): return
		credited_kills[id] = true
		while credited_kills.size() > MAX_RECORDS*6: credited_kills.erase(credited_kills.keys()[0])
		var now := Time.get_ticks_msec() / 1000.0
		if now - last_kill_timestamp <= float(world.run_interface.KILL_STREAK_WINDOW):
			kill_streak_count += 1
		else:
			kill_streak_count = 1
		last_kill_timestamp = now
		show_kill_word = kill_streak_count > 3 and rng.randf() < KILL_WORD_CHANCE
	if show_kill_word:
		last_kill=(last_kill+rng.randi_range(1,KILL_WORDS.size()-1))%KILL_WORDS.size(); text=KILL_WORDS[last_kill]
	# Keep the existing critical word, but never create numeric damage text.
	if text.is_empty() and not critical and not (previous.get("critical",false) and float(previous.get("crit_age",LIFETIME)) < LIFETIME): return
	records[id]={"age":0.0,"total":total,"text":text,"origin":origin,"up":camera.global_basis.y.normalized(),"units":units,"critical":critical,"crit_age":0.0 if critical else float(previous.get("crit_age",LIFETIME)),"killed":killed,"scale":1.0 if show_kill_word else damage_scale(total)}
	records[id].audience_pending = show_kill_word
	if not critical and not killed and previous.get("critical",false): records[id].critical=true
	if records[id].critical and not critical_surfaces.has(id):
		var canvas:=Control.new(); canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
		canvas.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		var fill:=ShaderMaterial.new(); fill.shader=CRITICAL_FILL; canvas.material=fill
		layer.add_child(canvas); critical_surfaces[id]=canvas
		canvas.draw.connect(_draw_critical.bind(canvas,id))
	while records.size()>MAX_RECORDS: _remove(records.keys()[0])
	layer.show(); _redraw()

static func damage_scale(total: float) -> float:
	return clampf(.55+.45*sqrt(maxf(0,total)/100.0),.55,1.0)

func clear() -> void:
	records.clear()
	for id: int in status_marks:
		var enemy := instance_from_id(id) as EmployeeEnemy
		if is_instance_valid(enemy) and enemy.last_status_mark == EmployeeEnemy.StatusMark.SUSPICION:
			enemy.last_status_mark = EmployeeEnemy.StatusMark.NONE
	status_marks.clear()
	kill_streak_count = 0
	last_kill_timestamp = -INF
	credited_kills.clear()
	for canvas in critical_surfaces.values():
		if is_instance_valid(canvas): canvas.queue_free()
	critical_surfaces.clear()
	if is_instance_valid(layer): layer.hide()

func _remove(id: int) -> void:
	records.erase(id)
	if critical_surfaces.has(id):
		var canvas: Control=critical_surfaces[id]
		if is_instance_valid(canvas): canvas.queue_free()
		critical_surfaces.erase(id)

func _process(delta: float) -> void:
	if not _active(): clear(); return
	if records.is_empty() and status_marks.is_empty(): return
	for id in records.keys():
		var record: Dictionary=records[id]; record.age+=delta; record.crit_age+=delta
		if record.age>=LIFETIME: _remove(id)
	for id: int in status_marks.keys():
		var mark: Dictionary = status_marks[id]
		var enemy := instance_from_id(id) as EmployeeEnemy
		if not is_instance_valid(enemy) or enemy.dead or enemy.is_queued_for_deletion() or enemy.get_parent() != world.enemy_root:
			status_marks.erase(id)
			continue
		if mark.mark == EmployeeEnemy.StatusMark.SUSPICION:
			if enemy.hostile or enemy.visual_awareness <= 0.0:
				status_marks.erase(id)
				continue
			# Keep the question opaque while the meter is active.
			mark.age = minf(mark.age + delta, HOLD)
			mark.progress = enemy.visual_awareness
		else:
			mark.age += delta
			if mark.age >= LIFETIME:
				status_marks.erase(id)
				if enemy.last_status_mark == EmployeeEnemy.StatusMark.SUSPICION:
					enemy.last_status_mark = EmployeeEnemy.StatusMark.NONE
				continue
		mark.position = _status_position(enemy)
	if records.is_empty() and status_marks.is_empty(): layer.hide()
	_redraw()

func _redraw() -> void:
	surface.queue_redraw(); shadow.queue_redraw()
	for id in critical_surfaces:
		var canvas: Control=critical_surfaces[id]
		canvas.visible=records.has(id) and records[id].critical and records[id].crit_age<LIFETIME
		if not canvas.visible: continue
		var position:=_screen_position(records[id])+Vector2(0,-24)
		var viewport_size:=canvas.get_viewport().get_visible_rect().size
		canvas.material.set_shader_parameter("word_rect",Vector4((position.x-21)/viewport_size.x,(position.y-25)/viewport_size.y,42/viewport_size.x,32/viewport_size.y))
		canvas.material.set_shader_parameter("dot_pixels",3.0*Vector2(canvas.get_viewport().get_texture().get_size()).x/maxf(1,viewport_size.x))
		canvas.queue_redraw()

func _screen_position(record: Dictionary) -> Vector2:
	var point: Vector3=record.origin+record.up*record.units*(22+maxf(0,record.age-HOLD)*35)
	return world.player.get_presentation_hud_position(world.camera_3d.unproject_position(point)).round()

func _draw_critical(canvas: Control,id: int) -> void:
	if not _active() or world.player.phone_input_locked or not records.has(id): return
	var record: Dictionary=records[id]
	if world.camera_3d.is_position_behind(record.origin): return
	COMIC.draw(canvas,"暴击",_screen_position(record)+Vector2(0,-24),record.crit_age,false,.8)

func _draw(target: Control,shadow_pass: bool) -> void:
	if not _active(): return
	var draw_text: bool = not world.player.phone_input_locked
	if draw_text:
		for mark: Dictionary in status_marks.values():
			if mark.position == Vector2.INF: continue
			var alert: bool = mark.mark == EmployeeEnemy.StatusMark.ALERT
			var text := "!!!" if alert else "？"
			var ink := ALERT_INK if alert else QUESTION_INK
			COMIC.draw(target, text, mark.position, mark.age, shadow_pass, 1.0, ink, LIFETIME, mark.get("progress", 0.0))
	for record in records.values():
		var t: float=record.age
		# Hold by the fixed impact position, then float away after the last hit.
		var point: Vector3=record.origin+record.up*record.units*(22+maxf(0,t-HOLD)*35)
		if world.camera_3d.is_position_behind(point): continue
		var position:=_screen_position(record)
		if not record.text.is_empty():
			if draw_text:
				COMIC.draw(target, record.text, position, t, shadow_pass, record.scale)
			if not shadow_pass and record.audience_pending and target.get_viewport_rect().has_point(position):
				record.audience_pending = false
				SFX.trigger_multi_kill_reaction(&"audience_applause")
				if _audience_rng.randf() < LAUGHTER_CHANCE:
					SFX.play_event(&"canned_laughter")
		if draw_text and shadow_pass and record.critical and record.crit_age<LIFETIME:
			COMIC.draw(target,"暴击",position+Vector2(0,-24),record.crit_age,true,.8)

func _exit_tree() -> void:
	clear()

func _notification(what: int) -> void:
	# Selective rendering may have reparented this clear HUD outside its floor.
	# Stash/rollback reparents the floor: exiting the tree is not destruction.
	if what==NOTIFICATION_PREDELETE and is_instance_valid(layer): layer.queue_free()
