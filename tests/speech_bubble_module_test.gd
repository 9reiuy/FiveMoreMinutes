extends SceneTree

const SPEECH := preload("res://scripts/ui/dialogue/speech_bubble_host.gd")
const DEFAULT_STYLE := preload("res://resources/themes/speaker_bubble.tres")

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func run() -> void:
	if AudioServer.get_driver_name() != "Dummy" or not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
		quit(2)
		return
	var parent := Control.new()
	root.add_child(parent)
	var ordinary := SPEECH.mount(parent)
	var style := DEFAULT_STYLE.duplicate() as SPEECH.BUBBLE.STYLE
	style.font_size = 18
	style.minimum_size = Vector2(95, 42)
	style.maximum_width = 126
	style.space_below = 32
	style.fade_out_seconds = 0.0
	style.panel_color = Color(0.19, 0.26, 0.38, 0.73)
	var custom := SPEECH.mount(parent, &"Subtitle", style)
	var head := Vector2(320, 12)
	custom.begin_caption("这段很长的文字会按新样式换行并且不会超出字幕的宽度。", head)
	check(custom.size == style.minimum_size, "Minimum size comes from the selected profile")
	check(not custom.progress_bar_container.visible, "A caption has no countdown by default")
	check(custom.position.y == head.y + style.space_below, "A high speaker flips the caption to the configured clearance")
	custom.set_typing_progress(0.5, 100)
	check(custom.size.x == style.maximum_width and custom.size.y > style.minimum_size.y, "Wrapping and growth follow the profile")
	check(custom.dialogue_label.get_theme_font_size(&"font_size") == 18, "Text takes the profile font size")
	check(custom.gradient_material.get_shader_parameter(&"panel_tint") == style.panel_color, "The real panel material takes the profile color")
	custom.begin_caption("倒计时", head, true)
	check(custom.progress_bar_container.visible, "A timed caption restores the countdown on the same instance")
	custom.dismiss()
	check(not custom.visible, "A zero-duration profile dismisses synchronously")
	check(ordinary.speech_style == DEFAULT_STYLE and ordinary.speech_style.font_size != style.font_size, "Other mounted captions retain the shared default")

	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	root.add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	var host := SPEECH.new()
	viewport.add_child(host)
	var point := Vector3(0.45, 0.2, -3)
	for canvas_size in [Vector2i(960, 540), Vector2i(1280, 720)]:
		viewport.size = canvas_size
		host.follow(camera, point)
		var pixels := camera.unproject_position(point)
		check((host.bubble.get_speaker_hud_position() * host.scale).is_equal_approx(pixels), "Tracking matches real camera pixels after a viewport resize")
	parent.set_meta(&"presentation_world_to_hud", func(p: Vector2) -> Vector2: return p + Vector2(7, 5))
	check(SPEECH.to_canvas(head, Vector2(1280, 720), Vector2(640, 360), parent) == head + Vector2(7, 5), "A selective-display mapping takes precedence")
	parent.queue_free()
	viewport.queue_free()
	await process_frame
	await process_frame
	print("SPEECH_BUBBLE_MODULE pid=", OS.get_process_id(), " checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
