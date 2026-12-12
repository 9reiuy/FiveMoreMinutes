extends SceneTree
const ATLAS := preload("res://scripts/data/player_character_atlas.gd")
const SECOND_HERO := preload("res://art/Dream/dream_chr2_32x32.png")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	var player = load("res://scenes/entities/dream_player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var config = load("res://resources/demo_config.tres")
	player.equip_weapon("",config)
	check(player.left_hand_part.visible and player.right_hand_part.visible,"Empty loadout shows both fists")
	check(not player.held_weapon_sprite.visible,"No fake weapon when empty")
	check(player.left_hand_part.texture.region==Rect2(37,16,5,4),"Original left fist atlas preserved")
	check(player.right_hand_part.texture.region==Rect2(52,16,5,4),"Original right fist atlas preserved")
	for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		player.set_meta("aim_direction_override",direction)
		player._update_direction_animation(Vector2.ZERO,1.0/60)
		check(player.left_hand_part.visible and player.right_hand_part.visible,"Fists visible in every facing")
		# Measure the orbit from the midpoint of the painted front palms in body-pivot space.
		var grip := Vector2(-.5, 10) + Vector2.from_angle(direction.angle() - 0.8) * Vector2(10, 5)
		check(player.left_hand_part.position.is_equal_approx(grip - player.left_hand_part.texture.get_size() * 0.5),"Empty guard follows aim around the painted wrists")
	var overlay = player.get_node("HealOverlay/BodyPivot/LeftHand")
	check(overlay.position==player.left_hand_part.position and overlay.visible,"Heal capture mirrors fist pose")
	player.left_hand_part.hide()
	player.right_hand_part.hide()
	player.set_attacking_enabled(false)
	check(player.left_hand_part.visible and player.right_hand_part.visible,"Cabin/dialogue attack lock keeps fists visible even without world group")
	check(not player._start_punch(),"Disabled combat still prevents punch")
	player.set_attacking_enabled(true)
	player.equip_weapon("basic",config)
	check(not player.left_hand_part.visible and not player.right_hand_part.visible,"Armed display keeps existing held-weapon pose")
	check(player.left_hand_part.position==player.left_hand_base_position,"Armed state does not keep fist guard offset")
	player.equip_weapon("",config)
	check(player.left_hand_part.visible and player.right_hand_part.visible,"Removing last weapon restores fists immediately")
	var neutral: Vector2 = player.left_hand_part.position
	player.punch_left_hand_offset = Vector2(8,-1)
	player._update_hands_visibility()
	check(player.left_hand_part.position.is_equal_approx(neutral+Vector2(8,-1)),"Punch offset adds to the current unarmed guard")
	player.dead = true
	player._update_hands_visibility()
	check(not player.left_hand_part.visible and not overlay.visible,"Dead player does not resurrect fist overlay")
	player.queue_free()
	check_second_hero(config)
	for i in 4: await process_frame
	print("DEFAULT_FISTS checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func check_second_hero(config: Resource) -> void:
	var player = load("res://scenes/entities/dream_player.tscn").instantiate()
	player.twintail_atlas = SECOND_HERO
	root.add_child(player)
	player.set_physics_process(false)
	player.equip_weapon("", config)
	player.set_attacking_enabled(false)
	for direction in 8:
		player.character_facing_index = direction
		player.character_facing_back = ATLAS.is_back(direction)
		player._update_hands_visibility()
		var painted := ATLAS.art_facing(direction, true)
		var rest := ATLAS.resting_hands(painted, true)
		for side in 2:
			var hand: Sprite2D = player.left_hand_part if side == 0 else player.right_hand_part
			var offset: Vector2 = hand.position - player.head_part.position
			var behind := ATLAS.palm_behind_coat(painted, side == 0)
			check(offset.is_equal_approx(Vector2(rest[side * 2], rest[side * 2 + 1])) and hand.z_index == (-1 if behind else 1), "Second hero sleeve and depth match the drawn view %d" % direction)
			if direction == ATLAS.Facing.DOWN_LEFT:
				check(offset == Vector2(4 if side == 0 else 19, 24), "Second hero uses the painted hand row")
	player.set_attacking_enabled(true)
	check(player.hand_presentation.guard_center().is_equal_approx(Vector2(0, 7)), "Second hero guards around her own coat")
	player.queue_free()
