extends SceneTree
const ADAPTER=preload("res://scripts/dream/dream_3d_run_interface.gd")
const CRT=preload("res://scripts/ui/death_crt_effect.gd")
const SAVE=preload("res://scripts/app/game_save_store.gd")
class Player extends Node2D:
	signal dying
	signal died
	var dead:=true
	var last_damage_source:StringName=&"projectile"
	var death_hit_direction := Vector2.ZERO
	var resumes := 0
	var attack_enabled:=true
	var dash_enabled:=true
	func set_attacking_enabled(value:bool)->void:attack_enabled=value
	func set_dash_enabled(value:bool)->void:dash_enabled=value
	func resume_crt_death_motion() -> void:
		resumes += 1
class CaptureBridge extends Node:
	var locked := false
	func freeze_death_frame() -> Array[Dictionary]:
		locked = true
		return get_death_frame_planes()
	func get_death_frame_planes() -> Array[Dictionary]:
		var image := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		return [{"texture": ImageTexture.create_from_image(image),
			"screen": Transform2D(0.0, Vector2.ZERO if locked else Vector2(5.0, 0.0)),
			"head": Vector2(0.35, 0.39) if locked else Vector2(0.61, 0.48),
			"bounds": Rect2(0.45, 0.35, 0.15, 0.14)}]
	func release_death_frame() -> void:
		locked = false
class World extends Node3D:
	var persist_profile:=true
	var resets:=0
	var player_depth_bridge := CaptureBridge.new()
	func reset_hit_stop()->void:resets+=1
class Host extends Node:
	var saved:=0
	func _on_dream_profile_changed(profile:Dictionary)->void:
		if SAVE.save_game(profile):saved+=1
var checks:=0
var failures:Array[String]=[]
func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures.append(label);push_error(label)
func _initialize()->void:call_deferred("run")
func run()->void:
	AudioServer.set_bus_mute(0,true);CRT.prepare_audio()
	var world:=World.new();root.add_child(world)
	world.add_child(world.player_depth_bridge)
	var player:=Player.new();world.add_child(player)
	var host:=Host.new();root.add_child(host)
	var adapter:=ADAPTER.new();world.add_child(adapter);adapter.world=world;adapter.player=player;adapter.host=host;adapter.set_process(false)
	adapter.profile={"balance":42,"ram":3,"melatonin_inventory":2,"weekday_index":1,"permanent_upgrades":{}}
	player.dying.connect(adapter._capture_death_pose)
	player.died.connect(adapter._on_death)
	var monitor:Node=root.get_node("PerformanceMonitor");monitor.start_recording("user://death_chain_test")
	player.dying.emit()
	player.died.emit()
	expect(not player.attack_enabled and not player.dash_enabled and world.resets==1,"death signal synchronously disables controls and resets time state")
	expect(host.saved==1 and SAVE.load_game()==JSON.parse_string(JSON.stringify(adapter.profile)),"save remains synchronous and complete through JSON numeric normalization")
	expect(is_instance_valid(adapter.death_effect) and adapter.death_effect.active
		and adapter.death_effect.silhouettes.visible and world.player_depth_bridge.locked,
		"death immediately starts the blue CRT with the captured player")
	for stage in ["death_save_io","death_audio_ctrl","death_crt_init","death_actor_cleanup"]:expect(monitor._stage_calls.get(stage,0)>0,"death stage captured: "+stage)
	var old:WeakRef=weakref(adapter.death_effect)
	adapter._clear_death_presentation()
	await process_frame;await process_frame
	expect(old.get_ref()==null and not world.player_depth_bridge.locked,"quick clear retires the CRT and releases its capture")
	adapter.profile.balance=43;player.dying.emit();player.died.emit()
	expect(host.saved==2 and SAVE.load_game().balance==43,"rapid repeat death preserves save ordering")
	adapter._clear_death_presentation()
	player.dying.emit()
	player.died.emit()
	var crt: DeathCrtEffect = adapter.death_effect
	crt.set_process(false)
	crt._process(CRT.MOTION_HOLD_SECONDS * 0.5)
	expect(world.player_depth_bridge.locked and player.resumes == 0, "the impact silhouette holds on the first blue frames")
	crt._process(CRT.MOTION_HOLD_SECONDS * 0.75)
	crt._process(0.016)
	expect(not world.player_depth_bridge.locked and player.resumes == 1
		and crt._silhouette_planes[0].screen.origin.x > 0.0, "the cutout follows the live fall after the hold")
	var flash_start := crt.effect_duration - CRT.CLEAR_FLASH_SECONDS
	crt._process(flash_start - crt._crt_elapsed - 0.02)
	var heading = crt.slice_pool[0]
	var subtitle = crt.slice_pool[1]
	var body = crt.slice_pool[2]
	expect(heading.draw_text == "致命错误" and subtitle.draw_text == "FATAL ERROR"
		and heading.get_parent() == body.get_parent() and subtitle.get_parent() == body.get_parent()
		and heading.font_ref == body.font_ref and subtitle.font_ref == body.font_ref
		and heading.font_size == body.font_size and subtitle.font_size == body.font_size
		and heading.text_origin.y < subtitle.text_origin.y and subtitle.text_origin.y < body.text_origin.y,
		"the bilingual header is drawn in the same type and terminal layer as the report")
	expect(crt._log_rows.any(func(row: Dictionary) -> bool: return row.start > 0)
		and crt._log_rows.all(func(row: Dictionary) -> bool: return not crt._log_exclusion.intersects(row.rect))
		and int(crt._log_rows[-1].source) == CRT.BIOS_LINES.size() - 1
		and int(crt._log_rows[-1].start) + int(crt._log_rows[-1].count) == String(CRT.BIOS_LINES[-1]["text"]).length(),
		"all records fit the screen and wrapped rows leave the player area clear")
	var printed: Array[Dictionary] = []
	for band in crt.slice_pool:
		if band.visible and not band.draw_text.is_empty():
			printed.append({"band": band, "text": band.draw_text, "origin": band.text_origin})
	var fully_printed := printed.size() == crt._log_rows.size()
	for index in mini(printed.size(), crt._log_rows.size()):
		var row := crt._log_rows[index]
		var full_line := String(CRT.BIOS_LINES[row.source]["text"])
		fully_printed = fully_printed and printed[index].text == full_line.substr(row.start, row.count).strip_edges(false, true)
	expect(fully_printed and not crt.retry_prompt.visible, "every report row is complete before the flash")
	crt._process(0.03)
	var intact := printed.all(func(entry: Dictionary) -> bool:
		return entry.band.visible and entry.band.draw_text == entry.text and entry.band.text_origin == entry.origin
	)
	expect(intact and not crt.retry_prompt.visible and crt.material.get_shader_parameter("fault_burst") > 0.9
		and crt.text_shader_material.get_shader_parameter("fault_burst") > 0.9,
		"the full report is displaced together in one flash")
	paused = true
	var progress := crt.effect_progress
	crt._process(0.5)
	expect(is_equal_approx(crt.effect_progress, progress), "the cut holds while the game is paused")
	paused = false
	crt._process(CRT.CLEAR_TEXT_DELAY)
	expect(not crt.text_display.visible and not crt.retry_prompt.visible
		and crt.slice_pool.all(func(band): return not band.visible) and crt.material.get_shader_parameter("fault_burst") > 0.0,
		"all text disappears on a single frame before the flash has settled")
	crt._process(crt.effect_duration - crt._crt_elapsed + 0.02)
	expect(crt.retry_prompt.visible and crt.retry_prompt.text != CRT.TAKEOVER_TEXT
		and not crt.text_display.visible and not adapter.death_transition_finished
		and is_zero_approx(crt.material.get_shader_parameter("fault_burst")),
		"the retry prompt begins with scrambled glyphs after the one flash")
	crt._process(0.10)
	expect(crt.retry_prompt.text.begins_with("按 R") and crt.retry_prompt.text != CRT.TAKEOVER_TEXT,
		"the retry prompt resolves from left to right")
	crt._process(CRT.RETRY_REVEAL_SECONDS)
	var final_head: Vector2 = crt._silhouette_planes[0].head * crt.overlay.size
	var hint := crt.retry_prompt.get_rect()
	expect(adapter.death_transition_finished and adapter.death_label == crt.retry_prompt
		and crt.retry_prompt.text == CRT.TAKEOVER_TEXT and crt.silhouettes.visible
		and crt.slice_pool.all(func(band): return not band.visible)
		and crt.text_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and crt.visible,
		"retry appears after every error row and both titles are cleared")
	expect(absf(hint.get_center().x - final_head.x) <= 1.0 and hint.end.y <= final_head.y - 6.0,
		"retry is centered above the last projected head after the fall")
	var crt_time := float(crt.material.get_shader_parameter("elapsed_seconds"))
	crt._process(0.24)
	expect(is_equal_approx(crt.effect_progress, 1.0) and not crt.active
		and is_equal_approx(float(crt.material.get_shader_parameter("elapsed_seconds")), crt_time + 0.24)
		and crt.retry_prompt.text == CRT.TAKEOVER_TEXT,
		"the fault clock advances during retry without replaying the report")
	var failure_prompt := "楼层准备未完成\n按 R 重试"
	crt.show_retry_prompt(failure_prompt)
	crt._process(CRT.RETRY_REVEAL_SECONDS)
	expect(crt.retry_prompt.visible and crt.retry_prompt.text == failure_prompt,
		"a custom restart message is shown directly and keeps its text")
	print("DEATH_CHAIN_STAGES ",JSON.stringify(monitor._stage_ms))
	monitor.recorder.close("death chain test");monitor.recording_enabled=false
	root.get_node("SFXManager").stop(&"crt_off")
	world.queue_free();host.queue_free()
	for frame in 6:
		await process_frame
	print("DEATH_CHAIN checks=%d failures=%s"%[checks,failures])
	quit(0 if failures.is_empty() else 1)
