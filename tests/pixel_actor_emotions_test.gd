extends SceneTree
const ACTOR := preload("res://scripts/story/pixel_actor_performance.gd")
const STUDIO := preload("res://scenes/preview/pixel_action_gallery.tscn")
const LOOK := preload("res://scripts/story/pixel_actor_appearance.gd")
const DT := 1.0 / 120.0
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("verify")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 14: push_error(label)

func extent(a: ACTOR) -> Vector2:
	var lo := INF
	var hi := -INF
	var polygon: Array = a._outlines.CONTOURS[a._atlas_row][a.eye_cell]
	if a._emotion_frame >= 0:
		polygon = a._emotion_shapes.CONTACTS[2*a._atlas_row+int(a.eye_cell==3)][a._emotion_frame]
	for pt: Vector2 in polygon:
		var h := a.pixel_to_world(Vector2(24,24)+pt).y - a.global_position.y
		lo = minf(lo,h)
		hi = maxf(hi,h)
	return Vector2(lo,hi)

func reset(a: ACTOR, cam: Camera3D) -> void:
	a.travel_direction = Vector3.ZERO
	a.position = Vector3.ZERO
	a.reset_pose()
	a.play(&"stand")
	a.advance(0.0)
	a.align_to_camera(cam)

func advance(a: ACTOR, cam: Camera3D, dt: float) -> void:
	a.advance(dt)
	a.align_to_camera(cam)

func shake(a: ACTOR, cam: Camera3D) -> void:
	reset(a,cam)
	a.play(&"shiver")
	var facing := 1.0 if a.face_right else -1.0
	var peak_recoil := 0.0
	var floor_error := 0.0
	var peaks := 0
	var held := 0
	for i in 400:
		var previous := a.living_lean
		advance(a,cam,DT)
		peak_recoil=maxf(peak_recoil,-facing*a.living_lean)
		floor_error=maxf(floor_error,absf(extent(a).x-ACTOR.FLOOR_CLEARANCE))
		if i>70:
			if absf(previous-a.living_lean)<.00015: held+=1
			if absf(previous-a.living_lean)>.0016: peaks+=1
	check(a.action==&"shiver" and a.global_position.is_zero_approx() and floor_error<.0001,"fear stays on planted soles")
	check(peak_recoil>.12 and peaks>35 and held>75 and a._emotion_frame==33,"backward recoil with uneven tremors and pauses "+str([a.style,peak_recoil,peaks,held]))
	check(a.glove_centres.x>19.0 and a.glove_centres.z<26.2 and a.glove_centres.y>34 and a.eye_cell==(3 if a.face_away else 0),"wrists gather at the chest, gaze holds open")
	a.play(&"stand")
	advance(a,cam,DT)
	check(a._emotion_frame>=17,"releasing the tucked head follows the registered cells")
	advance(a,cam,.22)
	check(a._emotion_frame==-1,"fear releases into neutral")
	reset(a,cam)
	a.play(&"mock")
	var mock_sum := 0.0
	for i in 180:
		advance(a,cam,DT)
		if i>=60: mock_sum+=a.living_lean*facing
	check(mock_sum/120.0>.045 and a._emotion_frame==-1 and a.glove_centres.y<31.5,"mock leans forward, hand at mouth, original face")

func cover(a: ACTOR, cam: Camera3D) -> void:
	reset(a,cam)
	var standing := extent(a).y
	var start := a.glove_centres
	a.play(&"cover_head")
	for i in 15: advance(a,cam,DT)
	var left := Vector2(start.x-a.glove_centres.x,start.y-a.glove_centres.y).length()
	var right := Vector2(start.z-a.glove_centres.z,start.w-a.glove_centres.w).length()
	check(left>1.15 and right < left*.32, "first glove leads the cover")
	a.play(&"stand")
	var frac := a.emotion_amount
	var cell := a._emotion_frame
	advance(a,cam,0.0)
	check(absf(frac-a.emotion_amount)<.0002 and cell==a._emotion_frame,"shelter reversal popped a body frame")
	a.play(&"cover_head")
	for i in 150: advance(a,cam,DT)
	var full := extent(a)
	var sockets: Vector4=a._emotion_shapes.SHELTER_GRIPS[a._atlas_row][int(a.face_away)] + Vector4(-1.6,4.2,-1.6,4.2)
	check(a.action==&"cover_hold" and absf(full.x-ACTOR.FLOOR_CLEARANCE)<.0001 and standing-full.y>.115, "squat height and support " + str([a.skin,a.face_away,standing-full.y]))
	check(a.glove_centres.distance_to(sockets)<.035 and a.eye_cell==(3 if a.face_away else 2),
		"both gloves land at this costume's real head contour")
	var origin := a.global_position
	a.play(&"cover_head")
	advance(a,cam,2.8)
	check(a.action==&"cover_hold" and a.global_position.is_equal_approx(origin) and absf(extent(a).y-full.y)<.0001, "cover hold drift")
	a.play(&"idle")
	for i in 100: advance(a,cam,DT)
	check(a.action==&"idle" and a._emotion_frame == -1,"release returns to requested idle")
	a.play(&"cover_hold")
	advance(a,cam,0.1)
	a.fall_to(a.global_position + Vector3(0.3,0,0),1.45)
	for i in 100: advance(a,cam,DT)
	check(a.settled and a._emotion_frame == -1 and a.card.global_basis.z.normalized().dot(cam.global_basis.z)>.999,"interrupted cover hands back to the normal screen-facing fall")

func check_shoe_tips() -> void:
	var atlas := ACTOR.EMOTION_ATLAS.get_image()
	var sheets := [preload("res://art/Dream/enemy/Engineer.png"),preload("res://art/Dream/enemy/Scientist.png"),preload("res://art/Dream/enemy/Scientist2.png")]
	var col := (ACTOR.EMOTION_OUTLINE.FRAMES-1)*48
	for costume in 3:
		var source: Image = sheets[costume].get_image()
		for eye in 4:
			var row := (costume*4+eye)*48
			for x in [18,23]:
				var bottom := 47
				while bottom>31 and atlas.get_pixel(col+x+1,row+bottom).a<.05: bottom-=1
				var has_tip := bottom in range(39,43)
				for u in 4:
					for v in 2:
						var src := source.get_pixel(90+x+u,52-v)
						var drawn := atlas.get_pixel(col+x+u,row+bottom-v)
						has_tip = has_tip and src.a>.05 and drawn.is_equal_approx(src)
				check(has_tip and atlas.get_pixel(col+22,row+bottom).a<.05,"two separate original shoe tips survive the tucked hold "+str([costume,eye,x,bottom]))

func verify() -> void:
	if AudioServer.get_driver_name()!="Dummy" or not AudioServer.is_bus_mute(0):
		quit(2)
		return
	check_shoe_tips()
	var studio = STUDIO.instantiate()
	studio.set_process(false)
	root.add_child(studio)
	await process_frame
	var camera := root.get_camera_3d()
	for skin in 3:
		var a: ACTOR = studio.actors[skin]
		a.visible=true
		a.externally_driven=true
		a.set_process(false)
		a.skin=skin as ACTOR.Costume
		for style in 6:
			a.style = style as ACTOR.Style
			for direction in 4:
				a.face_right = direction in [1,2]
				a.face_away = direction >= 2
				shake(a,camera)
				cover(a,camera)
	var a: ACTOR=studio.actors[0]
	reset(a,camera)
	var legacy:=LOOK.new()
	legacy.body_atlas=preload("res://art/characters/workers/performance.png")
	legacy.step_atlas=ACTOR.STEPS
	legacy.contours=ACTOR.OUTLINE
	legacy.atlas_row=1
	a.custom_appearance=legacy
	reset(a,camera)
	a.play(&"cover_hold")
	advance(a,camera,0.2)
	check(a._emotion_frame==-1 and a._step_frame==-1 and a._atlas_row==1,"previously registered costume retains its own artwork")
	studio.select_action(&"cover_head")
	check(studio.actors[0].action==&"cover_head" and &"mock" in studio.catalogue and &"shiver" in studio.catalogue,"approved gallery entries")
	print("Emotions: ", checks-failures,"/",checks," across 3 costumes, 6 acting styles, 4 headings")
	studio.queue_free()
	await process_frame
	quit(1 if failures else 0)
