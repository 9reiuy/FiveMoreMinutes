extends SceneTree
## GPU evidence that ordinary RGB passes unchanged through the shared display.
var out := "res://.runtime/tutorial_maintenance/native_colour"
var checks: Array[Dictionary]=[]
func _init() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--artifact-dir="):out=argument.trim_prefix("--artifact-dir=")
	call_deferred("_run")
func check(value: bool, title: String) -> void:
	checks.append({"pass":value,"description":title});print("PASS: " if value else "FAIL: ",title)
func snapshot(view: Viewport) -> Image:
	for frame in 6:await process_frame
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()
func _run() -> void:
	await process_frame
	var master := AudioServer.get_bus_index(&"Master")
	if master<0 or not AudioServer.is_bus_mute(master):
		if master>=0:AudioServer.set_bus_mute(master,true)
		quit(1);return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var view := SubViewport.new();view.size=Vector2i(512,64);view.world_2d=World2D.new();view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var gradient := ColorRect.new();gradient.size=Vector2(view.size)
	var source := ShaderMaterial.new();var shader := Shader.new()
	shader.code="shader_type canvas_item; render_mode unshaded; void fragment(){COLOR=vec4(UV.x,0.23+UV.y*0.42,0.41,1.0);}"
	source.shader=shader;gradient.material=source;view.add_child(gradient)
	var fire := ColorRect.new();fire.position=Vector2(0,48);fire.size=Vector2(32,16);fire.color=Color(1,0,.2);view.add_child(fire)
	var green := ColorRect.new();green.position=Vector2(32,48);green.size=Vector2(32,16);green.color=Color.GREEN;view.add_child(green)
	var before: Image=await snapshot(view);before.save_png(out.path_join("rgb_before.png"))
	var layer := CanvasLayer.new();layer.layer=18;view.add_child(layer)
	var resolve := ColorRect.new();resolve.size=Vector2(view.size);layer.add_child(resolve)
	var material := ShaderMaterial.new();material.shader=load("res://shaders/world_semantic_decode.gdshader");resolve.material=material
	var after: Image=await snapshot(view);after.save_png(out.path_join("rgb_after.png"))
	var max_error := 0.0;var colours := {}
	for y in 48:
		for x in 512:
			var a := before.get_pixel(x,y);var b := after.get_pixel(x,y)
			max_error=maxf(max_error,maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b))))
			colours[b.to_rgba32()]=true
	check(max_error<=2.0/255.0,"Ordinary RGB is unchanged by the shared colour resolver")
	check(colours.size()>128,"Rendered colours are not reduced to a fixed palette")
	check(after.get_pixel(48,56).is_equal_approx(before.get_pixel(48,56)),"Ordinary green RGB no longer uses the tutorial indicator remap")
	var flame := after.get_pixel(16,56)
	check(flame.r>.98 and absf(flame.g-.960784)<.02 and absf(flame.b-.698039)<.02,"Reserved combat fire code still resolves to its authored warm colour")
	view.queue_free()
	await process_frame
	var result := {
		"pid": OS.get_process_id(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"audio": AudioServer.get_driver_name(),
		"checks": checks,
		"max_channel_error": max_error,
		"ordinary_colour_count": colours.size(),
	}
	var file := FileAccess.open(out.path_join("native-colour.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	var failures := checks.filter(func(item): return not item.pass).size()
	quit(1 if failures else 0)
