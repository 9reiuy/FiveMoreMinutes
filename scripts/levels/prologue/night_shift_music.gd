extends Node
## 0-7 through 0-9. Owned by Main so the two handoffs survive scene teardown.
## Each cue follows the player's progress, including waits at dialogue choices.

const SCORE := preload("res://scripts/levels/prologue/prologue_music.gd")
const DINER := "res://scenes/preview/rooftop_diner.tscn"
const TAXI := "res://scenes/preview/prologue_08_taxi.tscn"
const GARAGE := "res://scenes/levels/prologue/level_09/GarageReturn.tscn"

var _diner := SCORE.Stem.new()
var _taxi := SCORE.Stem.new()
var _garage := SCORE.Stem.new()
var _screen := ""
var _descending := false


static func handles(world: Node) -> bool:
	if world.scene_file_path not in [DINER, TAXI, GARAGE] or not world.story_mode:
		return false
	var settings := world.get_node_or_null("/root/SettingsManager")
	return settings == null or not settings.is_music_suppressed()


func _ready() -> void:
	# Load only when the night shift is reached. Don't load a song during a line.
	_diner.name = "CoffeeHouseBump"
	_diner.stream = load("res://art/Dream/BGM/prologue_coffee_house.ogg")
	_diner.treble.cutoff_hz = 1150.0
	add_child(_diner)
	_taxi.name = "ColdAndRainy"
	_taxi.stream = load("res://art/Dream/BGM/prologue_cold_rainy.ogg")
	_taxi.treble.cutoff_hz = 772.0
	add_child(_taxi)
	_garage.name = "UnsolvedInvestigation"
	_garage.stream = load("res://art/Dream/BGM/prologue_unsolved.ogg")
	add_child(_garage)


func enter(world: Node) -> void:
	var next := world.scene_file_path
	# A checkpoint restart or a backwards jump must not inherit a later cue.
	if not _screen.is_empty() and not ((_screen == DINER and next == TAXI) or (_screen == TAXI and next == GARAGE)):
		for stem in [_diner, _taxi, _garage]:
			if stem.fade != null:
				stem.fade.kill()
			stem.stop()
		_descending = false
	_screen = next
	match next:
		DINER:
			_start(_diner)
			_diner.move_to(1.0, .28)
			world.taxi_boarding_started.connect(_board, CONNECT_ONE_SHOT)
			world.get_story_cutscene().get_dialogue().line_started.connect(_diner_line)
		TAXI:
			if not _taxi.playing:
				if _diner.playing:
					_board()
				else:
					_start(_taxi)
					_taxi.move_to(1.0, .46)
			world.get_story_director().get_dialogue().line_started.connect(_taxi_line)
		GARAGE:
			if not _descending:
				_descend(.67)
			world.get_node("GarageStoryDirector").get_dialogue().line_started.connect(_garage_line)


func _start(stem: SCORE.Stem, highs := 1.0) -> void:
	stem.reset_fade()
	stem.volume_linear = 0.0
	stem.treble.gain = highs
	stem.play()


func _diner_line(id: StringName, _line: Dictionary) -> void:
	match id:
		&"mgr_hold_back", &"branch_rag_reply", &"branch_soup_reply":
			_diner.reset_fade()
			_diner.move_to(.83, .23)
		&"p2_chat_choice", &"p2_ramen_more":
			_diner.reset_fade()
			_diner.move_to(1.0, .37)
		&"phone_rings":
			_diner.reset_fade()
			_diner.move_to(.57, .14, .66)
			_diner.fade.tween_interval(.37)
			_diner.move_to(1.0, .87)
		&"p2_back_soon":
			_diner.reset_fade()
			_diner.move_to(1.10, .86)
			_diner.move_to(1.0, 1.02)


func _board() -> void:
	_diner.reset_fade()
	_diner.move_to(.71, .32, .15)
	_diner.move_to(0.0, 1.68, .05)
	_diner.fade.tween_callback(_diner.stop)
	_start(_taxi, .14)
	_taxi.move_to(.83, 1.70, .35)
	_taxi.move_to(.91, 2.13, .69)
	_taxi.move_to(1.24, 1.52)
	_taxi.fade.tween_interval(1.85)
	_taxi.move_to(1.0, .79)


func _taxi_line(id: StringName, line: Dictionary) -> void:
	# All three fares share the same playback. Only the mix changes under the cut.
	match id:
		&"start":
			match str(line.get("voice", "")):
				"worker":
					_taxi.reset_fade()
					_taxi.move_to(.92, .38, .78)
					_taxi.move_to(.97, 1.65, .93)
				"employee":
					_taxi.reset_fade()
					_taxi.move_to(.78, .23, .52)
					_taxi.move_to(.96, 2.18, .75)
		&"t_cam_1", &"t_gasp":
			_taxi.reset_fade()
			_taxi.move_to(.88 if id == &"t_cam_1" else .80, .22)
			_taxi.fade.tween_interval(.79)
			_taxi.move_to(1.06, .71)
		&"w_pill_1":
			_taxi.reset_fade()
			_taxi.move_to(.84, .38, .89)
		&"w_snap":
			_taxi.reset_fade()
			_taxi.move_to(.98, .51, .86)
		&"p2_probe":
			_taxi.reset_fade()
			_taxi.move_to(.78, 1.28, .43)
		&"p2_ask_rei":
			_taxi.reset_fade()
			_taxi.move_to(.72, .61, .38)
			_taxi.move_to(.78, 2.66, .36)
		&"e_lights":
			_taxi.reset_fade()
			_taxi.move_to(1.04, 1.45, .71)
			_start(_garage)
			_garage.move_to(.22, 1.55)
		&"p2_boost":
			_descend(3.3)


func _descend(seconds: float) -> void:
	_descending = true
	if _taxi.playing:
		_taxi.reset_fade()
		_taxi.move_to(.96, seconds * .46, .44)
		_taxi.move_to(0.0, seconds * .86, .05)
		_taxi.fade.tween_callback(_taxi.stop)
	if not _garage.playing:
		_start(_garage)
	else:
		_garage.reset_fade()
	_garage.move_to(.60, seconds * .68)
	_garage.move_to(1.12, seconds * .32)


func _garage_line(id: StringName, _line: Dictionary) -> void:
	match id:
		&"start":
			_garage.reset_fade()
			_garage.move_to(.85, .36)
		&"p2_step_out":
			_garage.reset_fade()
			_garage.move_to(.97, 1.67)
		&"p2_notice_glint":
			_garage.reset_fade()
			_garage.move_to(.60, 1.23)
		&"p2_recognize_rei":
			_garage.reset_fade()
			_garage.move_to(1.22, .46)
		&"p2_pocket_silent":
			_garage.reset_fade()
			_garage.move_to(1.03, 1.31)
		&"p2_sorry_urgent":
			_garage.reset_fade()
			_garage.move_to(1.24, 1.16)
		&"employee_after_exit":
			_garage.reset_fade()
			_garage.move_to(.66, .51)
		&"employee_order_ride":
			_garage.fade_out(1.56)
