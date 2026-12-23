class_name FearAudio
extends Node
## What he hears of himself when he is afraid (owner, 23 Dec 2026: "heavy
## breathing and loud beating heart" at a sighting and in the chases, and "the
## footsteps sound should go lighter"): his heart, his breath, and his own
## steps falling back behind them. Not in the world: inside his head.
##
##   a sighting   startle(): loud at once, then it lets go of him slowly
##   near him     it searches, or stands over where he hides: his heart stays up
##   chased       both at their loudest, his breath a run's; his steps CHASED_STEPS down
##   hidden       he holds his breath: only the heart
##
## His heart is not a loop (owner, the same night: "the heart beat sounds can be made
## better"; one played faster is a higher one, and a chest is not high): every beat is
## started here, at `rate` a minute, from tools/audio/gen_heart.py's takes. It climbs in
## a breath and comes down slowly, and in a chase it races as it gains on him
## (AtHisBack.closeness). Each beat draws the dark in (Events.heart_beat).

const FRIGHT := preload("res://assets/audio/sfx/breath_heavy_loop.wav")
const PANT := preload("res://assets/audio/sfx/pant_heavy_loop.wav")
const HEART := "res://assets/audio/sfx/heart/heart_%s_%d.wav"
## The takes for a rate up to this many a minute.
const PACES := {&"slow": 92.0, &"quick": 128.0, &"racing": INF}
const TAKES := 3
## Beats a minute: calm, at a sighting, with it about, chased, and chased with it at his back.
const CALM := 70.0
const STARTLED := 116.0
const ABOUT := 104.0
const CHASED := Vector2(130.0, 172.0)
## How fast his heart gets there, and how slowly it comes back (a minute, a second).
const CLIMBS := 60.0
const SETTLES := 5.0
const SIGHTING := 0.8
const NEAR := 0.55
const HOLD := 2.8
## The loudest each gets, in linear volume; his heart, chased, from this to that.
const HEART_VOLUME := Vector2(0.62, 1.0)
const FRIGHT_VOLUME := 1.0
const PANT_VOLUME := 0.75
## What is left of his breath while he hides.
const HELD_BREATH := 0.18
const CHASED_STEPS := -8.0

@onready var steps: Footsteps = $"../Player/FootstepPlayer"
@onready var flight: Flight = $"../Flight"
@onready var chase: Chase = $"../Chase"
@onready var hunt: MannequinHunt = $"../MannequinHunt"
@onready var occupant: Occupant = $"../Occupant"
@onready var apparition: Occupant = $"../Apparition"
@onready var at_his_back: AtHisBack = $"../AtHisBack"

var score: AudioStreamPlayer
var sting: AudioStreamPlayer
var _cooldown := 0.0
var heart: AudioStreamPlayer
var breath: AudioStreamPlayer
var pant: AudioStreamPlayer
## 0 calm to 1.
var intensity: float = 0.0
## His heart, beats a minute, and how many it has made (tests).
var rate: float = CALM
var beats: int = 0
var _until_beat: float = 0.0
var _heart_takes: Dictionary[StringName, Array] = {}

var _hold: float = 0.0
var _running: float = 0.0
var _held: float = 1.0
var _spots: Array[Node] = []


func _ready() -> void:
	for pace: StringName in PACES:
		_heart_takes[pace] = []
		for n in range(1, TAKES + 1):
			_heart_takes[pace].append(load(HEART % [pace, n]))
	score = _channel(preload("res://assets/audio/music/pursuit.ogg"), &"Music")
	sting = _channel(preload("res://assets/audio/music/fright.ogg"), &"Music")
	heart = _channel(null)
	heart.max_polyphony = 3
	breath = _channel(FRIGHT)
	pant = _channel(PANT)
	_spots = get_parent().find_children("*", "HidingSpot", true, false)
	for figure: Occupant in [occupant, apparition]:
		figure.state_changed.connect(_on_state)
	for beat in get_parent().get_children():
		if beat is InvestigationBeat:
			(beat as InvestigationBeat).sighting.connect(startle)


func _channel(clip: AudioStream, bus := &"SFX") -> AudioStreamPlayer:
	var channel := AudioStreamPlayer.new()
	channel.stream = clip
	channel.bus = bus
	channel.volume_db = -80.0
	add_child(channel)
	return channel


func _on_state(_encounter: StringName, state: Occupant.State) -> void:
	if state in [Occupant.State.MANIFEST, Occupant.State.PURSUE, Occupant.State.STALK, Occupant.State.SEARCH]:
		startle()


func startle() -> void:
	_hold = HOLD
	if _cooldown <= 0.0 and not score.playing and not is_chased() and not is_hiding():
		_cooldown = 16.0
		sting.volume_linear = 0.52
		sting.play()


func _music(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var running := flight.stage not in [Flight.Stage.WAITING, Flight.Stage.DONE] or chase.state == Chase.State.CHASE
	if running:
		if not score.playing:
			score.play()
		if sting.playing:
			sting.volume_linear = move_toward(sting.volume_linear, 0.0, delta)
	if score.playing:
		var gain := move_toward(score.volume_linear, 0.46 if running else 0.0, delta * (0.65 if running else 0.4))
		score.volume_linear = gain
		if gain <= 0.0:
			score.stop()


## It is after him.
func is_chased() -> bool:
	return (flight.stage != Flight.Stage.WAITING and flight.stage != Flight.Stage.DONE) \
		or chase.state == Chase.State.CHASE or (occupant.visible and occupant.state == Occupant.State.PURSUE)


## It is about and looking for him.
func is_near() -> bool:
	if hunt.awake and hunt.awake.awake:
		return true
	return [occupant, apparition].any(func(it: Occupant) -> bool:
		return it.visible and it.state in [Occupant.State.STALK, Occupant.State.SEARCH])


func is_hiding() -> bool:
	return _spots.any(func(spot: Node) -> bool: return (spot as HidingSpot).occupant != null)


func _process(delta: float) -> void:
	_music(delta)
	var chased := is_chased()
	_hold = maxf(_hold - delta, 0.0)
	var goal := 1.0 if chased else maxf(SIGHTING if _hold > 0.0 else 0.0, NEAR if is_near() else 0.0)
	intensity = move_toward(intensity, goal, delta * (3.5 if goal > intensity else 0.29))
	steps.chase_gain_db = move_toward(steps.chase_gain_db, CHASED_STEPS if chased else 0.0, delta * 22.0)
	_beat(delta, chased)
	var channels: Array[AudioStreamPlayer] = [breath, pant]
	if intensity <= 0.0:
		for channel in channels:
			if channel.playing:
				channel.stop()
		return
	_running = move_toward(_running, 1.0 if chased else 0.0, delta * (2.5 if chased else 0.35))
	_held = move_toward(_held, HELD_BREATH if is_hiding() else 1.0, delta * 1.6)
	_mix(breath, FRIGHT_VOLUME * intensity * _held * (1.0 - _running))
	_mix(pant, PANT_VOLUME * intensity * _held * _running)
	pant.pitch_scale = 0.9 + 0.15 * intensity
	for channel in channels:
		if not channel.playing:
			channel.play()


## What his heart is doing now, a minute.
func _wants(chased: bool) -> float:
	if chased:
		return lerpf(CHASED.x, CHASED.y, at_his_back.closeness)
	if _hold > 0.0:
		return STARTLED
	return ABOUT if is_near() else CALM


func _beat(delta: float, chased: bool) -> void:
	var goal := _wants(chased)
	rate = move_toward(rate, goal, delta * (CLIMBS if goal > rate else SETTLES))
	_until_beat -= delta
	if _until_beat > 0.0:
		return
	_until_beat = maxf(_until_beat + 60.0 / rate, 0.0) if _until_beat > -0.2 else 60.0 / rate
	if intensity <= 0.02:
		return
	beats += 1
	var pace: StringName = PACES.keys().filter(func(p: StringName) -> bool: return rate <= PACES[p]).front()
	heart.stream = (_heart_takes[pace] as Array).pick_random() as AudioStream
	heart.pitch_scale = randf_range(0.97, 1.03)
	var hard := intensity * lerpf(HEART_VOLUME.x, HEART_VOLUME.y, maxf(at_his_back.closeness, 1.0 - _held))
	_mix(heart, hard)
	heart.play()
	Events.heart_beat.emit(hard * intensity)


func _mix(channel: AudioStreamPlayer, linear: float) -> void:
	channel.volume_db = linear_to_db(maxf(linear, 0.0001))
