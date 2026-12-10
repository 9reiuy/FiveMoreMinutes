extends Node3D

const ATLAS := preload("res://art/Dream/enemy/Manager.png")
const PIXEL_SHADOW := preload("res://scripts/dream/staged_sprite_shadow.gd")
const FX_3D := preload("res://scripts/story/world_expression_fx_3d.gd")
const FX_LOOKUP := preload("res://scripts/entities/player_expression_effect.gd")
const CUP_WIPE := preload("res://sfx/diner/cup_wipe.tres")
const PIXEL_SIZE := 1.0 / 32.0
const WIPE_PERIOD := 2.72
const WIPE_START := 0.23
const WIPE_SPAN := 1.49
const WIPE_FOLEY_START := WIPE_START + 0.06
const WIPE_FOLEY_SECOND := WIPE_FOLEY_START + WIPE_SPAN / 2.0
const BLINK_PERIOD := 5.8

var listener_feet: Node3D
var _view := Node3D.new()
var _cup_pivot := Node3D.new()
var _body: Sprite3D
var _body_shadow: Sprite3D
var _planted_boot: Sprite3D
var _stomp_boot: Sprite3D
var _wipe_hand: Sprite3D
var _wipe_audio: AudioStreamPlayer
var _faces: Array[AtlasTexture] = []
var _fx: FX_3D
var _shadow_parts: Dictionary[Sprite3D, Sprite3D] = {}
var _elapsed := 0.0
var _forced_face := -1
var _forced_face_timer := 0.0
var _speech_elapsed := -1.0


func _ready() -> void:
	# Use the final camera angles after the dining room updates its framing.
	process_priority = 1
	_view.name = "View"
	add_child(_view)
	for row in 3:
		_faces.append(_atlas_region(Rect2(32, 32 * row, 32, 32)))
	# Split boots (Rect2(108,44,4,9) & Rect2(113,44,4,9)) so only one foot stomps while the other stays planted.
	_planted_boot = _part(_view, "PlantedBoot", _atlas_region(Rect2(113, 44, 4, 9)), Vector3(-1.0, 4.5, -0.24), true)
	_stomp_boot = _part(_view, "StompBoot", _atlas_region(Rect2(108, 44, 4, 9)), Vector3(4.0, 4.5, -0.24), true)
	_body = _part(_view, "Body", _faces[0], Vector3(0, 20, 0), true)
	_body_shadow = _shadow_parts[_body]
	_fx = FX_3D.new()
	_fx.name = "ExpressionFX"
	_view.add_child(_fx)
	_fx.configure(Vector3(0.0, 24.5, 2.5) * PIXEL_SIZE, 0.92, 6)

	_cup_pivot.name = "HeldCup"
	_view.add_child(_cup_pivot)
	_part(_cup_pivot, "Cup", _atlas_region(Rect2(107, 15, 7, 5)), Vector3(0, 0, 0.17))
	_part(_cup_pivot, "SupportHand", _atlas_region(Rect2(102, 79, 5, 4)), Vector3(-2.60, -2.02, 0))
	_wipe_hand = _part(_cup_pivot, "WipeHand", _atlas_region(Rect2(117, 79, 5, 4)), Vector3.ZERO)
	_wipe_audio = AudioStreamPlayer.new()
	_wipe_audio.name = &"CupWipe"
	_wipe_audio.stream = CUP_WIPE
	_wipe_audio.bus = &"Environment"
	add_child(_wipe_audio)
	_process(0.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var view_basis := camera.global_basis.orthonormalized()
		# The bar's local +Z faces the guests. Keep the gaze and the cup on that side.
		if view_basis.x.dot(global_basis.z) < 0.0:
			view_basis.x = -view_basis.x
		_view.global_basis = view_basis

	var previous_phase := fposmod(_elapsed, WIPE_PERIOD)
	_elapsed += delta
	var phase := fposmod(_elapsed, WIPE_PERIOD)
	_play_wipe_foley(previous_phase if previous_phase <= phase else 0.0, phase)
	var raised := smoothstep(0.0, 0.29, phase) * (1.0 - smoothstep(2.25, WIPE_PERIOD, phase))
	var passes := clampf((phase - WIPE_START) / WIPE_SPAN, 0.0, 1.0)
	var stroke := (1.0 - cos(passes * TAU * 2.0)) * 0.5
	var check_cup := smoothstep(1.72, 1.94, phase) * (1.0 - smoothstep(2.20, 2.51, phase))

	# Both hands share the cup pivot. The lower hand stays under the cup as the
	# other makes two passes across its rim, then the manager tips it to inspect.
	var cup_height := 9.85 + raised * 0.95 + check_cup * 0.65
	_cup_pivot.position = Vector3(4.35 + raised * 0.85, cup_height, 0.55) * PIXEL_SIZE
	_cup_pivot.rotation.z = sin(passes * TAU * 2.0) * 0.09 - check_cup * 0.17
	var wipe_x := -3.30 + stroke * 5.10 - check_cup * 0.40
	var wipe_y := 2.68 + stroke * 0.62 - (1.0 - raised) * 0.40
	_wipe_hand.position = Vector3(wipe_x, wipe_y, 0.36) * PIXEL_SIZE
	_body.position.x = (-0.28 * raised + 0.35 * check_cup) * PIXEL_SIZE
	if _speech_elapsed >= 0.0:
		_body.rotation.z = sin(_speech_elapsed * 21.0) * 0.042
	else:
		_body.rotation.z = lerpf(_body.rotation.z, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	var blink := fposmod(_elapsed + 2.2, BLINK_PERIOD)
	var face := _faces[0]
	if blink < 0.085:
		face = _faces[2]
	elif blink < 0.155 or blink > BLINK_PERIOD - 0.055 or check_cup > 0.8:
		face = _faces[1]
	if _forced_face_timer > 0.0:
		_forced_face_timer -= delta
		if _forced_face_timer <= 0.0:
			_forced_face = -1
	if _forced_face >= 0 and _forced_face < _faces.size():
		face = _faces[_forced_face]
	if _body.texture != face:
		_body.texture = face
		_body_shadow.texture = face
	if camera != null:
		var upright := PIXEL_SHADOW.upright_basis(camera)
		if upright.x.dot(_view.global_basis.x) < 0.0:
			upright.x = -upright.x
		# Apply the current cup and limb poses in an upright plane planted at the feet.
		var to_shadow := Transform3D(upright, _view.global_position) * _view.global_transform.affine_inverse()
		for part: Sprite3D in _shadow_parts:
			var caster: Sprite3D = _shadow_parts[part]
			caster.global_transform = to_shadow * part.global_transform


func _play_wipe_foley(previous_phase: float, phase: float) -> void:
	var crossed_stroke := (previous_phase < WIPE_FOLEY_START and phase >= WIPE_FOLEY_START) \
		or (previous_phase < WIPE_FOLEY_SECOND and phase >= WIPE_FOLEY_SECOND)
	if not crossed_stroke or not is_instance_valid(listener_feet):
		return
	var proximity := 1.0 - smoothstep(2.0, 4.4, global_position.distance_to(listener_feet.global_position))
	if proximity <= 0.0:
		return
	_wipe_audio.volume_db = -22.0 + linear_to_db(proximity)
	_wipe_audio.play()


func set_annoyed_expression(face_index: int, duration: float) -> void:
	_forced_face = clampi(face_index, 0, _faces.size() - 1)
	_forced_face_timer = maxf(0.0, duration)


func apply_story_expression(expr_key: Variant, fx_key: Variant = null, loop: bool = true) -> void:
	var expr_str := str(expr_key).strip_edges().to_lower()
	match expr_str:
		"", "neutral", "normal", "none", "clear", "reset":
			_forced_face = -1
			_forced_face_timer = 0.0
		"1", "annoyed", "glare", "speechless", "gloom", "half":
			_forced_face = 1
			_forced_face_timer = 9999.0
		"2", "closed", "eyes_closed", "sigh", "done":
			_forced_face = 2
			_forced_face_timer = 9999.0
		"angry", "fierce":
			_forced_face = 1
			_forced_face_timer = 9999.0
		_:
			_forced_face = clampi(int(expr_str), 0, _faces.size() - 1) if expr_str.is_valid_int() else -1
			_forced_face_timer = 9999.0 if _forced_face >= 0 else 0.0

	if _fx != null:
		var resolved_fx: Variant = fx_key
		if resolved_fx == null and expr_str in ["annoyed", "speechless", "gloom"]:
			resolved_fx = &"gloom"
		elif resolved_fx == null and expr_str in ["angry", "fierce"]:
			resolved_fx = &"angry"
		elif resolved_fx == null and expr_str in ["eyes_closed", "sigh", "closed"]:
			resolved_fx = &"sigh"
		elif resolved_fx == null and expr_str in ["", "neutral", "normal", "none", "clear", "reset"]:
			resolved_fx = -1
		if resolved_fx != null:
			_fx.play_effect(resolved_fx, loop)


func clear_story_expression() -> void:
	apply_story_expression(&"neutral", -1, false)
	_speech_elapsed = -1.0


func set_dialogue_speech_time(elapsed: float) -> void:
	_speech_elapsed = elapsed


func get_expression_state() -> Dictionary:
	return {
		"face": _forced_face,
		"fx_row": _fx.fx_row if _fx != null else -1,
		"fx_visible": _fx != null and _fx.visible,
	}


func _atlas_region(region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = ATLAS
	texture.region = region
	texture.filter_clip = true
	return texture


func _part(parent: Node3D, part_name: String, texture: AtlasTexture, pixels: Vector3, flipped := false) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.name = part_name
	sprite.texture = texture
	sprite.pixel_size = PIXEL_SIZE
	sprite.position = pixels * PIXEL_SIZE
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.flip_h = flipped
	parent.add_child(sprite)
	_shadow_parts[sprite] = PIXEL_SHADOW.attach(sprite)
	return sprite
