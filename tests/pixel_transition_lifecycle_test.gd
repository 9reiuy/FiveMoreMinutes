extends SceneTree
const DIRECTOR=preload("res://scripts/ui/transition_director.gd")
var checks:=0
var failures:=0
var jobs: Dictionary={}
class Probe extends Control:
	var sequence: Array
	var main: Node
	var observations: Dictionary
	var loaded_under_overlay:=false
	signal generation_progress(ratio: float,message: String)
	func _ready()->void:
		sequence.append(name)
		loaded_under_overlay=main.loading_overlay.is_active
		observations[name]=loaded_under_overlay
func _initialize()->void: call_deferred("run")
func check(value:bool,label:String)->void:
	checks+=1
	if not value: failures+=1; push_error(label)
func frames(count:int)->void:
	for i in count: await process_frame
func cover(d:Control,key:String,seconds:float)->void: jobs[key]=await d.cover("pixel_blocks",seconds)
func reveal(d:Control,key:String,seconds:float)->void: jobs[key]=await d.reveal(seconds)
func run()->void:
	var d:=DIRECTOR.new(); root.add_child(d); await frames(2)
	cover(d,"cover",.06); await frames(1)
	check(not await d.reveal(.01) and d.current_state==DIRECTOR.State.COVERING,"Premature reveal cannot tear down a cover in progress")
	var key:=InputEventKey.new(); key.keycode=KEY_E; key.pressed=true; root.push_input(key)
	check(root.is_input_handled(),"Cover consumes keyboard interaction")
	while not jobs.has("cover"): await process_frame
	check(jobs.cover and d.current_state==DIRECTOR.State.WAITING_FOR_SCENE,"Cover finishes opaque and waits for scene readiness")
	reveal(d,"reveal",.06)
	check(float(d.material_instance.get_shader_parameter("progress"))>.99 and not d.material_instance.get_shader_parameter("invert"),"Reveal starts fully covered without an inversion flash")
	while not jobs.has("reveal"): await process_frame
	check(jobs.reveal and not d.color_rect.visible and d.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Finished reveal releases its overlay and input")
	cover(d,"cancelled",.2); await frames(1); d.cancel_transition()
	cover(d,"replacement",.03)
	while not jobs.has("cancelled") or not jobs.has("replacement"): await process_frame
	check(not jobs.cancelled and jobs.replacement and d.current_state==DIRECTOR.State.WAITING_FOR_SCENE,"A cancelled coroutine cannot reset a newer cover")
	await d.reveal(.01); d.free()
	var loading=load("res://scenes/ui/loading_overlay.tscn").instantiate(); root.add_child(loading)
	check(not loading.is_processing() and loading.feed.render_target_update_mode == SubViewport.UPDATE_DISABLED,"An idle loading display does not render its CRT feed")
	loading.show_loading("正在准备第一章..."); loading.set_progress(.7, "正在准备战斗光效..."); loading.set_progress(.2)
	check(loading.target_ratio>=.7,"Loading progress does not visibly move backward")
	check(loading.status_label.text == "正在移交控制器","Each entry starts with the controller handover caption")
	loading.terminal.advance(4.0, 0.0)
	check(not loading.terminal.logo_clip.visible,"Elapsed time alone cannot complete the read phase")
	loading.terminal.advance(0.1, 0.7)
	check(loading.terminal.logo_clip.visible,"Actual loading progress triggers the company mark")
	loading.set_progress(.9, "神经同步完成")
	check(loading.status_label.text == "正在调取录像画面","The footage caption survives later diagnostic messages")
	loading.hide_loading(); loading.show_loading("replacement"); await frames(3)
	check(loading.visible and loading.is_active,"An obsolete hide cannot remove a new loading overlay")
	check(loading.target_ratio == 0.0 and not loading.terminal.logo_clip.visible and loading.status_label.text == "正在移交控制器","Replacement restarts with the handover caption")
	paused = true
	loading.set_progress(.4); await frames(3)
	check(loading.terminal.elapsed > 0.0 and loading.current_ratio > 0.0,"Loading advances while gameplay is paused")
	await loading.hide_loading(false)
	check(not loading.visible and not loading.is_processing() and loading.feed.render_target_update_mode == SubViewport.UPDATE_DISABLED and loading.current_ratio < 1.0,"Cancelling releases the display without reporting success")
	paused = false
	loading.show_loading()
	await loading.hide_loading()
	check(loading.status_label.text == "正在调取录像画面","Fast loads reach the footage caption on their final frame")
	loading.free()
	var main=load("res://scenes/app/main.tscn").instantiate(); root.add_child(main); await frames(2)
	var sequence: Array=[]
	var observations: Dictionary={}
	var screens: Array=[]
	for label in ["first","dream","last"]:
		var screen:=Probe.new(); screen.name=label; screen.sequence=sequence; screen.main=main; screen.observations=observations; screens.append(screen)
	main._transition_to(screens[0],.02)
	main._transition_to_dream(screens[1],.02)
	main._transition_to(screens[2],.02)
	while main.transition_running: await process_frame
	check(sequence==[&"first",&"dream",&"last"],"Mixed scene and dream requests drain in their original order")
	check(observations.dream and not observations.first and not observations.last,"A queued dream still receives its loading preparation path")
	check(main.current_screen==screens[2] and main.transition_queue.is_empty(),"Queued final scene remains interactive")
	check(main.scene_container.process_mode==Node.PROCESS_MODE_PAUSABLE and not paused,"Scene process mode and global pause are restored")
	main.free(); print("PIXEL_TRANSITION_LIFECYCLE checks=",checks," failures=",failures)
	quit(1 if failures else 0)
