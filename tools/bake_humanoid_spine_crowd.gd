extends SceneTree
## Rebuild the distant MultiMesh crowd projection after editing the shared rig.
## Run with a graphical renderer: godot --path . --script res://tools/bake_humanoid_spine_crowd.gd
const GAIT := preload("res://scripts/story/pixel_actor_gait.gd")
const DISPLAY := preload("res://scripts/story/humanoid_spine_display.gd")
const RIG := preload("res://scripts/story/humanoid_spine.gd")
const SKINS := [&"engineer",&"scientist",&"scientist2",&"tourist",&"tourist2"]
const CELL := 48
const STEPS := 32
const COLS := STEPS + 2
const TARGET := "res://art/characters/humanoid_spine/crowd.png"

func _initialize() -> void:
	bake.call_deferred()

func bake(target := TARGET) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Rendering the crowd atlas requires a graphics device.")
		quit(2)
		return
	var view := SubViewport.new()
	view.disable_3d = true
	view.transparent_bg = true
	view.size = Vector2i(COLS * CELL,4 * CELL)
	view.world_2d = World2D.new()
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(view)
	var actors: Array[DISPLAY] = []
	for i in COLS * 4:
		var actor := DISPLAY.new()
		view.add_child(actor)
		actors.append(actor)
	var texture := Image.create_empty(view.size.x,view.size.y*SKINS.size(),false,Image.FORMAT_RGBA8)
	for outfit in SKINS.size():
		for i in actors.size():
			var col := i % COLS
			var row := floori(float(i)/COLS)
			var actor := actors[i]
			var clip := &"walk" if col >= 2 else (&"sit" if col == 1 else &"stand")
			var time := 0.0
			var grip := Vector4.INF
			if clip == &"walk":
				var cycle := float(col - 2) / STEPS
				time = GAIT.stride_phase(cycle, false) * RIG.duration(clip)
				actor.stride_soles = GAIT.route_soles(cycle, false, -1.0)
				grip = GAIT.stride_hands(cycle, false, RIG.hands())
			var facing := &"back" if row == 3 else &"front"
			var eye: StringName = [&"front",&"blink",&"closed",&"front"][row]
			actor.pose(SKINS[outfit], clip, time, facing, eye, false, grip)
			var base := Vector2(24,45-actor.ink_bounds().end.y)
			if col == 1: base = Vector2(25,39)-actor.socket(&"hips").origin
			actor.position = Vector2(col,row)*CELL+base
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
		var strip := view.get_texture().get_image()
		strip.convert(Image.FORMAT_RGBA8)
		texture.blit_rect(strip,Rect2i(Vector2i.ZERO,view.size),Vector2i(0,view.size.y*outfit))
	var err := texture.save_png(ProjectSettings.globalize_path(target))
	print("Crowd atlas ",texture.get_size()," ",error_string(err))
	view.queue_free()
	await process_frame
	quit(0 if err == OK else 1)
