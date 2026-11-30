class_name Door
extends Node3D
## A hinged door. It can be opened/closed by the player, locked, forced open
## by rapid tapping (apartment 307), or slammed shut by a story event
## (Scene 8).
##
## The hinge is this node's origin; the panel extends along local -Z.

signal opened
signal closed
signal locked_attempted
signal breached

@export var locked: bool = false
## When locked, rapid interaction forces it open instead of just rattling.
@export var breachable: bool = false
## Negative swings toward +X, positive toward -X (relative to the hinge).
@export_range(-180.0, 180.0) var open_angle_degrees: float = -100.0
@export var open_duration: float = 0.9
## Starts ajar at this angle (0 = closed), e.g. the compound gate in Scene 1.
## Same sign convention as open_angle_degrees.
@export_range(-180.0, 180.0) var start_angle_degrees: float = 0.0

@export_group("Breach")
@export var hits_to_breach: int = 8
## Progress lost per second when the player stops tapping, so it has to be a
## real burst of effort rather than eight slow presses.
@export var breach_decay_per_second: float = 0.8
@export var breach_flag: StringName = &""

@export_group("Prompts")
@export var open_prompt: String = "Open"
@export var close_prompt: String = "Close"
@export var locked_prompt: String = "Locked"
@export var breach_prompt: String = "Force the door (tap repeatedly)"

@export_group("Dialogue")
## Played the first time the player finds it locked.
@export var first_locked_lines: Array[DialogueLine] = []

@export_group("Audio")
@export var open_sound: AudioStream
@export var close_sound: AudioStream
@export var slam_sound: AudioStream
@export var locked_sound: AudioStream
@export var impact_sound: AudioStream
@export var breach_sound: AudioStream

var is_open: bool = false
var breach_progress: float = 0.0
var _has_tried_locked: bool = false
var _tween: Tween

@onready var hinge: Node3D = $Hinge
@onready var interactable: Interactable = $Hinge/Panel/Interactable
@onready var _audio: AudioStreamPlayer3D = $Audio


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	set_process(false)
	if not is_zero_approx(start_angle_degrees):
		hinge.rotation.y = deg_to_rad(start_angle_degrees)
		is_open = true
	_refresh_prompt()


## Only runs while a breach is in progress, to drain progress over time.
func _process(delta: float) -> void:
	breach_progress = maxf(breach_progress - breach_decay_per_second * delta, 0.0)
	if is_zero_approx(breach_progress):
		set_process(false)


func open() -> void:
	if locked or is_open:
		return
	is_open = true
	_swing_to(open_angle_degrees, open_duration)
	_play(open_sound)
	_refresh_prompt()
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_swing_to(0.0, open_duration)
	_play(close_sound)
	_refresh_prompt()
	closed.emit()


## Story use: the door bangs shut behind the player and (optionally) locks.
func slam_shut(lock_it: bool = true) -> void:
	is_open = false
	locked = lock_it
	breachable = false
	_has_tried_locked = true
	_swing_to(0.0, 0.14, Tween.TRANS_EXPO, Tween.EASE_IN)
	_play(slam_sound)
	Events.camera_shake_requested.emit(0.5)
	_refresh_prompt()
	closed.emit()


func _on_interacted(_by: Node3D) -> void:
	if not locked:
		if is_open:
			close()
		else:
			open()
		return

	if not _has_tried_locked:
		_has_tried_locked = true
		_rattle()
		Voice.play(first_locked_lines)
		locked_attempted.emit()
		_refresh_prompt()
		return

	if breachable:
		_hit()
	else:
		_rattle()


func _hit() -> void:
	breach_progress += 1.0
	set_process(true)
	_play(impact_sound)
	Events.camera_shake_requested.emit(0.2)
	if breach_progress >= hits_to_breach:
		_breach()
		return
	# The frame gives a little more with each hit.
	var give := lerpf(2.0, 9.0, breach_progress / hits_to_breach)
	_kick(give)


func _breach() -> void:
	locked = false
	breachable = false
	is_open = true
	breach_progress = 0.0
	set_process(false)
	_swing_to(open_angle_degrees, 0.35, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_play(breach_sound)
	Events.camera_shake_requested.emit(0.55)
	if not breach_flag.is_empty():
		GameState.set_flag(breach_flag)
	_refresh_prompt()
	breached.emit()
	opened.emit()


func _rattle() -> void:
	_play(locked_sound)
	_kick(1.2)


## Pushes the panel open by a few degrees and lets it spring back.
func _kick(degrees: float) -> void:
	var direction := signf(open_angle_degrees)
	_kill_tween()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(hinge, "rotation:y", deg_to_rad(degrees * direction), 0.05)
	_tween.tween_property(hinge, "rotation:y", 0.0, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _swing_to(degrees: float, duration: float,
		trans: Tween.TransitionType = Tween.TRANS_SINE, ease_type: Tween.EaseType = Tween.EASE_IN_OUT) -> void:
	_kill_tween()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(hinge, "rotation:y", deg_to_rad(degrees), duration).set_trans(trans).set_ease(ease_type)


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


func _refresh_prompt() -> void:
	if not locked:
		interactable.prompt = close_prompt if is_open else open_prompt
	elif not _has_tried_locked:
		interactable.prompt = open_prompt  # The player doesn't know yet.
	else:
		interactable.prompt = breach_prompt if breachable else locked_prompt


func _play(stream: AudioStream) -> void:
	if stream:
		_audio.stream = stream
		_audio.play()
