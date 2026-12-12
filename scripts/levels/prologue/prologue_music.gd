extends Node
## One continuous score for the linked garage, warehouse, concourse, station and train.
## The route keeps its playback clock even when the boss mix takes over.

const ROUTE := preload("res://art/Dream/BGM/prologue_concrete_cathedral.ogg")
const INTRO := preload("res://art/Dream/BGM/prologue_after_hours_intro.ogg")
const BOSS := preload("res://art/Dream/BGM/prologue_after_hours.ogg")
const OPTIONS := preload("res://scripts/app/game_option_catalog.gd")
# The masters are already at listening level. Calibrate once against the default
# Music fader and leave both the player's fader and Master in control.
const REFERENCE_GAIN := 100.0 / float(OPTIONS.OPTIONS[&"music_volume"].default)
const GARAGE_FADE_SECONDS := 8.0 * 60.0 / 128.0 # Two bars of the B mix.

enum Cue { WAIT, GARAGE, ROUTE, DRIVE, CRASH, PHONE, BUZZ, PLATFORM, BOARD, APPROACH, TAUNT, FIGHT, BARK, RECOVER, DEAD, END }

var _cue := Cue.WAIT
var _route := Stem.new()
var _boss := Stem.new()


# Each stem can soften its upper frequencies independently, including during
# the handoff. Never change the shared Music effects used by menus and pause.
class Stem extends AudioStreamPlayer:
	var channel: StringName
	var treble := AudioEffectHighShelfFilter.new()
	var fade: Tween

	func _ready() -> void:
		var slot := AudioServer.bus_count
		AudioServer.add_bus()
		channel = StringName("PrologueMusic_%d" % get_instance_id())
		AudioServer.set_bus_name(slot, channel)
		AudioServer.set_bus_send(slot, &"Music")
		AudioServer.set_bus_volume_db(slot, linear_to_db(REFERENCE_GAIN))
		AudioServer.add_bus_effect(slot, treble)
		bus = channel

	func _exit_tree() -> void:
		stop()
		var slot := AudioServer.get_bus_index(channel)
		if slot > 0:
			AudioServer.remove_bus(slot)

	func reset_fade() -> void:
		if fade != null:
			fade.kill()
		fade = create_tween().set_ignore_time_scale(true)
		fade.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	func move_to(level: float, seconds: float, highs := 1.0) -> void:
		fade.tween_property(self, "volume_linear", level, seconds)
		fade.parallel().tween_property(treble, "gain", highs, seconds)

	func fade_out(seconds: float) -> void:
		reset_fade()
		move_to(0.0, seconds)
		fade.tween_callback(stop)


func _ready() -> void:
	_route.name = "ConcreteCathedral"
	_route.stream = ROUTE
	_route.treble.cutoff_hz = 745.0
	add_child(_route)
	_boss.name = "AfterHours"
	_boss.treble.cutoff_hz = 545.0
	add_child(_boss)


func set_cue(next: Cue) -> void:
	# A temporary input lock must not stop or restart an established route.
	if next == Cue.WAIT or next == _cue:
		return
	var previous := _cue
	_cue = next
	if next == Cue.DEAD or next == Cue.END:
		var duration := .62 if next == Cue.END else .25
		_route.fade_out(duration)
		_boss.fade_out(duration)
		return
	if next == Cue.FIGHT or next == Cue.BARK:
		_fight(next == Cue.BARK, previous != Cue.FIGHT and previous != Cue.BARK)
		return

	_route.reset_fade()
	if next == Cue.GARAGE and not _route.playing:
		_route.volume_linear = 0.0
		_route.play()
		_route.move_to(1.0, GARAGE_FADE_SECONDS)
		return
	if not _route.playing:
		_route.volume_linear = 1.0
		_route.play()
	match next:
		Cue.DRIVE:
			# Sprinting to the van can reach this cue partway through the fade.
			var rise := .41
			if previous == Cue.GARAGE and _route.volume_linear < .88:
				rise = maxf(rise, GARAGE_FADE_SECONDS - _route.get_playback_position())
			_route.move_to(.88, rise)
		Cue.CRASH:
			var recover := .64
			if _route.volume_linear < .65:
				recover = maxf(recover, GARAGE_FADE_SECONDS - _route.get_playback_position())
			_route.move_to(minf(.65, _route.volume_linear), .09)
			_route.move_to(1.0, recover)
		Cue.PHONE:
			_route.move_to(.90, 1.22, .73)
			_route.move_to(.88, 2.64, .55)
		Cue.BUZZ:
			_route.move_to(.68, .21, .37)
		Cue.PLATFORM:
			_route.move_to(.83, .47, .65)
			_route.move_to(1.0, 1.83, .88)
		Cue.BOARD:
			_route.move_to(1.0, .54, .66)
		Cue.APPROACH:
			_route.move_to(.75, 3.45, .78)
		Cue.TAUNT:
			_route.move_to(.72, 1.0, .73)
			_route.move_to(.695, 2.79, .59)
			_route.move_to(.55, .60, .54)
			_boss.stream = INTRO
			_boss.play()
		Cue.RECOVER:
			_route.move_to(.15, .31)
			_route.move_to(.65, .70)
			_route.move_to(.98, .27)
			_route.move_to(1.0, .39)
			_boss.reset_fade()
			_boss.move_to(.83, .22, .84)
			_boss.move_to(.69, .55, .26)
			_boss.move_to(.38, .52, .05)
			_boss.move_to(0.0, .69, .05)
			_boss.fade.tween_callback(_boss.stop)
		_:
			_route.move_to(1.0, .62)


func _fight(dialogue: bool, entering: bool) -> void:
	_boss.reset_fade()
	if entering:
		_route.reset_fade()
		_route.move_to(0.0, .095)
		_boss.stream = BOSS
		_boss.volume_linear = 1.18
		_boss.play()
	_boss.move_to(.825 if dialogue else 1.0, .90 if entering else .22)
