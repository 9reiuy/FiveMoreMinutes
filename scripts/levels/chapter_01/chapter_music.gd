extends Node
## One score per chapter run. Region swaps only change the mix of the current loop.
## The gallery is silent. Both introductions are one-shots timed to the actual events.

const SCORE := preload("res://scripts/levels/prologue/prologue_music.gd")
const WEST_FADE_SECONDS := 8.0 * 60.0 / 130.0 # Two bars of Acid Drift.
enum Cue { WAIT, WEST, EMPTY, GATE, CHASE, WORKER, RESCUE, DRIVE, APPROACH, LIFT, FIGHT, EXIT, DEAD }

# Load these only when the chapter is mounted, outside combat and region changes.
var _acid := load("res://art/Dream/BGM/h06_acid_drift.ogg") as AudioStreamOggVorbis
var _gate := load("res://art/Dream/BGM/h06_gate_lead.ogg") as AudioStreamOggVorbis
var _cyber := load("res://art/Dream/BGM/h06_cyberfighter.ogg") as AudioStreamOggVorbis
var _lift := load("res://art/Dream/BGM/h06_lift_lead.ogg") as AudioStreamOggVorbis
var _razor := load("res://art/Dream/BGM/h06_razor_wire.ogg") as AudioStreamOggVorbis
var _cue := Cue.WAIT
var _bed := SCORE.Stem.new()
var _lead := SCORE.Stem.new()


func _ready() -> void:
	_bed.name = "ChapterLoop"
	_bed.treble.cutoff_hz = 660.0
	add_child(_bed)
	_lead.name = "ChapterIntro"
	add_child(_lead)


func set_cue(next: Cue) -> void:
	if next == _cue:
		return
	var previous := _cue
	_cue = next
	match next:
		Cue.WAIT, Cue.DEAD, Cue.EXIT:
			var tail := .72 if next == Cue.EXIT else .17
			_bed.fade_out(tail)
			_lead.fade_out(tail)
		Cue.WEST:
			_mix(_acid, 1.0, WEST_FADE_SECONDS)
		Cue.EMPTY:
			_mix(_acid, .61, .56, .12)
			_bed.move_to(.68, 3.7, .16)
		Cue.GATE:
			_intro(_gate)
			_bed.reset_fade()
			_bed.move_to(.31, .9, .13)
			_bed.move_to(0.0, 2.48, .1)
			_bed.fade.tween_callback(_bed.stop)
		Cue.CHASE:
			# Leave space for the third impact. A checkpoint after the breach skips the lead.
			if previous == Cue.GATE:
				_lead.fade_out(.15)
				_bed.reset_fade()
				_bed.move_to(0.0, .14)
				_bed.fade.tween_interval(.08)
				_bed.fade.tween_callback(_start_loop.bind(_cyber, 1.0))
				_bed.move_to(1.06, .045)
				_bed.move_to(1.0, 1.1)
			else:
				_mix(_cyber, 1.0, .22)
		Cue.WORKER:
			_mix(_cyber, .55, .47, .2)
		Cue.RESCUE:
			_mix(_cyber, .71, .57, .43)
		Cue.DRIVE:
			_mix(_cyber, .94, .64)
		Cue.APPROACH:
			_mix(_cyber, .52, .83, .27)
		Cue.LIFT:
			# The filtered lead ends before the landing and applause.
			_bed.fade_out(.4)
			_intro(_lift)
		Cue.FIGHT:
			_lead.fade_out(.06)
			_mix(_razor, 1.12, .05 if previous == Cue.LIFT else .18)
			_bed.move_to(1.02, 1.8)
			_bed.move_to(1.0, 1.6)


func _intro(stream: AudioStream) -> void:
	if _lead.fade != null:
		_lead.fade.kill()
	_lead.stream = stream
	_lead.volume_linear = 1.0
	_lead.play()


func _start_loop(stream: AudioStream, highs: float) -> void:
	_bed.stream = stream
	_bed.volume_linear = 0.0
	_bed.treble.gain = highs
	_bed.play()


func _mix(stream: AudioStream, level: float, seconds: float, highs := 1.0) -> void:
	_bed.reset_fade()
	if not _bed.playing or _bed.stream != stream:
		_start_loop(stream, highs)
	_bed.move_to(level, seconds, highs)
