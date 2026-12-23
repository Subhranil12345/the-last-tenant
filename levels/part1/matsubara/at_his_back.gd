class_name AtHisBack
extends Node
## It is right behind him, and he feels it without looking (owner, 23 Dec 2026: "add
## some buildups like the player can feel the ghost is right behind"). Over whatever
## chase is on, from how near the Occupant is while it is after him (PURSUE):
##
##   closeness  0 at FAR, 1 at NEAR; his heart races with it (fear_audio.gd)
##   strings    chase_near_loop, louder the closer it is
##   its tread  each foot, hand or knee that comes down shakes him
##   a miss     within REACH behind him it swipes: the rush of it past his ear, a
##              rip at his jacket, his torch falters. `missed`: the Flight has it
##              stumble, so a surge costs it the ground it made
##
## Its breath and its steps are its own, from where it is (occupant.gd).

signal missed

const STRINGS := preload("res://assets/audio/sfx/chase_near_loop.wav")
const SWIPE := preload("res://assets/audio/sfx/near_miss.wav")
const NEAR := 1.6
const FAR := 7.5
const REACH := 2.5
const SWIPE_EVERY := 5.0
## The strings at their loudest, in linear volume.
const STRINGS_VOLUME := 0.34
const TREAD := Vector2(0.10, 0.30)

@onready var player: Player = $"../Player"
@onready var occupant: Occupant = $"../Occupant"

var closeness: float = 0.0
## How often it has reached for him and missed (tests).
var misses: int = 0
var _strings: AudioStreamPlayer
var _until_swipe: float = 1.5


func _ready() -> void:
	_strings = AudioStreamPlayer.new()
	_strings.bus = &"SFX"
	_strings.stream = STRINGS
	add_child(_strings)
	occupant.came_down.connect(_on_came_down)


## It is after him and he could be caught: not a cut, not behind glass.
func is_after_him() -> bool:
	return occupant.visible and occupant.state == Occupant.State.PURSUE and occupant.seen == Occupant.Seen.EVERYONE


func distance() -> float:
	var to := occupant.global_position - player.global_position
	return Vector2(to.x, to.z).length() + 1.5 * absf(to.y)         # a flight of stairs is between them


func _process(delta: float) -> void:
	var after := is_after_him()
	var goal := clampf(inverse_lerp(FAR, NEAR, distance()), 0.0, 1.0) if after else 0.0
	closeness = move_toward(closeness, goal, delta * (2.6 if goal > closeness else 0.7))
	if closeness > 0.01:
		_strings.volume_db = linear_to_db(maxf(STRINGS_VOLUME * pow(closeness, 1.6), 0.0001))
		if not _strings.playing:
			_strings.play(randf() * 8.0)
	elif _strings.playing:
		_strings.stop()
	_until_swipe = maxf(_until_swipe - delta, 0.0)
	if after and _until_swipe <= 0.0 and not player.is_crawling and not player.is_input_locked() \
			and distance() < REACH and _is_behind() and (occupant.is_running() or occupant.is_crawling()):
		_swipe()


func _is_behind() -> bool:
	return (occupant.global_position - player.global_position).normalized().dot(player.global_basis.z) > 0.5


func _swipe() -> void:
	_until_swipe = SWIPE_EVERY
	misses += 1
	var ear := AudioStreamPlayer3D.new()
	ear.bus = &"SFX"
	ear.stream = SWIPE
	ear.volume_db = 2.0
	ear.unit_size = 4.0
	player.camera.add_child(ear)
	ear.position = Vector3(0.28, 0.0, 0.3)
	ear.play()
	ear.finished.connect(ear.queue_free)
	Events.camera_shake_requested.emit(0.42)
	Events.flashlight_flicker_requested.emit(0.3)
	missed.emit()


func _on_came_down(weight: float) -> void:
	if is_after_him() and closeness > 0.2:
		Events.camera_shake_requested.emit(lerpf(TREAD.x, TREAD.y, closeness) * weight)
