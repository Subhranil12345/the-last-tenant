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

const FRIGHT := preload("res://assets/audio/sfx/breath_heavy_loop.wav")
const PANT := preload("res://assets/audio/sfx/pant_heavy_loop.wav")
const HEART := preload("res://assets/audio/sfx/heartbeat_loop.wav")
## Four whole beats of the take: its own end falls in the middle of one.
const HEART_LOOP := 5.36
## The take beats at 45 a minute, as low as a chest: this fast it is a
## frightened heart (79 to 112), and high enough for small speakers.
const HEART_PITCH := Vector2(1.75, 2.5)
const SIGHTING := 0.8
const NEAR := 0.55
const HOLD := 2.8
## The loudest each gets, in linear volume.
const HEART_VOLUME := 0.9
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

var heart: AudioStreamPlayer
var breath: AudioStreamPlayer
var pant: AudioStreamPlayer
## 0 calm to 1.
var intensity: float = 0.0

var _hold: float = 0.0
var _running: float = 0.0
var _held: float = 1.0
var _spots: Array[Node] = []


func _ready() -> void:
	var beats := HEART.duplicate() as AudioStreamWAV
	beats.loop_mode = AudioStreamWAV.LOOP_FORWARD
	beats.loop_begin = 0
	beats.loop_end = roundi(HEART_LOOP * beats.mix_rate)
	heart = _channel(beats)
	breath = _channel(FRIGHT)
	pant = _channel(PANT)
	_spots = get_parent().find_children("*", "HidingSpot", true, false)
	for figure: Occupant in [occupant, apparition]:
		figure.state_changed.connect(_on_state)
	for beat in get_parent().get_children():
		if beat is InvestigationBeat:
			(beat as InvestigationBeat).sighting.connect(startle)


func _channel(clip: AudioStream) -> AudioStreamPlayer:
	var channel := AudioStreamPlayer.new()
	channel.stream = clip
	channel.bus = &"SFX"
	channel.volume_db = -80.0
	add_child(channel)
	return channel


func _on_state(_encounter: StringName, state: Occupant.State) -> void:
	if state in [Occupant.State.MANIFEST, Occupant.State.PURSUE, Occupant.State.STALK, Occupant.State.SEARCH]:
		startle()


func startle() -> void:
	_hold = HOLD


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
	var chased := is_chased()
	_hold = maxf(_hold - delta, 0.0)
	var goal := 1.0 if chased else maxf(SIGHTING if _hold > 0.0 else 0.0, NEAR if is_near() else 0.0)
	intensity = move_toward(intensity, goal, delta * (3.5 if goal > intensity else 0.29))
	steps.chase_gain_db = move_toward(steps.chase_gain_db, CHASED_STEPS if chased else 0.0, delta * 22.0)
	var channels: Array[AudioStreamPlayer] = [heart, breath, pant]
	if intensity <= 0.0:
		for channel in channels:
			if channel.playing:
				channel.stop()
		return
	_running = move_toward(_running, 1.0 if chased else 0.0, delta * (2.5 if chased else 0.35))
	_held = move_toward(_held, HELD_BREATH if is_hiding() else 1.0, delta * 1.6)
	_mix(heart, HEART_VOLUME * intensity)
	_mix(breath, FRIGHT_VOLUME * intensity * _held * (1.0 - _running))
	_mix(pant, PANT_VOLUME * intensity * _held * _running)
	heart.pitch_scale = lerpf(HEART_PITCH.x, HEART_PITCH.y, intensity)
	pant.pitch_scale = 0.9 + 0.15 * intensity
	for channel in channels:
		if not channel.playing:
			channel.play()


func _mix(channel: AudioStreamPlayer, linear: float) -> void:
	channel.volume_db = linear_to_db(maxf(linear, 0.0001))
