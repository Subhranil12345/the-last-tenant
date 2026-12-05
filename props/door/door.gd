class_name Door
extends Node3D
## A hinged door. It can be opened/closed by the player, locked, forced open
## by rapid tapping (apartment 307), or slammed shut by a story event
## (Scene 8). A door that never opens can show it: `padlocked`. One that the
## story opens later waits for a flag: `unlock_flag`.
##
## The hinge is this node's origin; the panel extends along local -Z.

signal opened
signal closed
signal locked_attempted
signal breached

## The bolt with its padlock (props kit), by the side of the panel it goes on:
## +1 = the panel's +X face, -1 = its -X face. Its rod must point at the latch
## edge from either side, so there is a right-hand and a left-hand one.
const PADLOCK_BOLTS: Dictionary[int, PackedScene] = {
	1: preload("res://assets/models/props/Door_Bolt_Right.glb"),
	-1: preload("res://assets/models/props/Door_Bolt_Left.glb"),
}
## The bolt's height above the floor.
const PADLOCK_HEIGHT := 1.25
## From the panel's latch edge to the bolt's pivot: the plate ends 2 cm short
## of the edge and the rod runs 4 cm past it, into the frame.
const PADLOCK_INSET := 0.065
## The leaf's size (props kit Door_Panelled; the collider matches it): X
## thickness, Y height, Z width.
const PANEL_SIZE := Vector3(0.05, 2.08, 0.98)
## Seconds a door takes to come ajar when its unlock_flag is set.
const RELEASE_DURATION := 1.6

## Paint or varnish on the leaf. Empty = the model's own varnished wood.
@export var finish: Material
@export var locked: bool = false
## When locked, rapid interaction forces it open instead of just rattling.
@export var breachable: bool = false
## Negative swings toward +X, positive toward -X (relative to the hinge).
@export_range(-180.0, 180.0) var open_angle_degrees: float = -100.0
@export var open_duration: float = 0.9
## Starts ajar at this angle (0 = closed), e.g. the compound gate in Scene 1.
## Same sign convention as open_angle_degrees. An ajar door never blocks the
## way: interacting or walking into it pushes it fully open.
@export_range(-180.0, 180.0) var start_angle_degrees: float = 0.0
## Walking into the door (while unlocked and closed or ajar) pushes it open.
@export var push_open_on_contact: bool = false
## Bolted and padlocked from outside: it never opens (locked, not breachable),
## and it shows. The bolt hangs on the face the door does not swing toward
## and its prompt says so before the player has tried it. In the game only:
## the editor shows the bare door.
@export var padlocked: bool = false
## Story: locked until this flag is set (GameState). From then on it is
## unlocked and, if start_angle_degrees is set, found standing ajar at that
## angle: it turns there by itself, without a sound. A door that enters the
## level after the flag was set starts that way. A padlock overrules it.
@export var unlock_flag: StringName = &""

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
@export var padlocked_prompt: String = "Padlocked"
@export var breach_prompt: String = "Force the door (tap repeatedly)"
@export var push_prompt: String = "Push open"

@export_group("Dialogue")
## Played the first time the player finds it locked.
@export var first_locked_lines: Array[DialogueLine] = []

@export_group("Audio")
@export var open_sound: AudioStream
@export var close_sound: AudioStream
@export var slam_sound: AudioStream
## Tried while locked: the handle and the leaf rattling against the lock
## (owner, 5 Dec 2026: "when I open the locked doors which cannot be opened it
## does not make any sound").
@export var locked_sound: AudioStream
## Tried while padlocked: the bolt and the padlock clanking on the hasp.
## Falls back to `locked_sound` if empty.
@export var padlock_sound: AudioStream
@export var impact_sound: AudioStream
@export var breach_sound: AudioStream

var is_open: bool = false
## Open, but only partway (start_angle_degrees) - not yet passable.
var is_ajar: bool = false
var breach_progress: float = 0.0
var _has_tried_locked: bool = false
var _tween: Tween

@onready var hinge: Node3D = $Hinge
@onready var panel: AnimatableBody3D = $Hinge/Panel
@onready var interactable: Interactable = $Hinge/Panel/Interactable
@onready var _audio: AudioStreamPlayer3D = $Audio
@onready var _push_zone: Area3D = $Hinge/Panel/PushZone


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	_push_zone.body_entered.connect(_on_push_zone_body_entered)
	set_process(false)
	if finish:
		_apply_finish()
	if padlocked:
		locked = true
		breachable = false
		_fit_padlock()
	elif not unlock_flag.is_empty():
		# The story decides: shut until the flag, as it will be found after it.
		locked = not GameState.has_flag(unlock_flag)
		if locked:
			breachable = false
			GameState.flag_changed.connect(_on_flag_changed)
	if not locked and not is_zero_approx(start_angle_degrees):
		hinge.rotation.y = deg_to_rad(start_angle_degrees)
		is_open = true
		is_ajar = true
	_refresh_prompt()


## Only runs while a breach is in progress, to drain progress over time.
func _process(delta: float) -> void:
	breach_progress = maxf(breach_progress - breach_decay_per_second * delta, 0.0)
	if is_zero_approx(breach_progress):
		set_process(false)


func open() -> void:
	if locked or (is_open and not is_ajar):
		return
	is_open = true
	is_ajar = false
	_swing_to(open_angle_degrees, open_duration)
	_play(open_sound)
	_refresh_prompt()
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	is_ajar = false
	_swing_to(0.0, open_duration)
	_play(close_sound)
	_refresh_prompt()
	closed.emit()


## Story use: the door bangs shut behind the player and (optionally) locks.
## `seen`: he saw it happen, so the door already shows "Locked"; false (it
## slammed out of his sight, like the compound gate): he finds out by trying
## it, and its first_locked_lines play then.
func slam_shut(lock_it: bool = true, seen: bool = true) -> void:
	is_open = false
	is_ajar = false
	locked = lock_it
	breachable = false
	_has_tried_locked = seen
	_swing_to(0.0, 0.14, Tween.TRANS_EXPO, Tween.EASE_IN)
	_play(slam_sound)
	Events.camera_shake_requested.emit(0.5)
	_refresh_prompt()
	closed.emit()


func _on_interacted(_by: Node3D) -> void:
	if not locked:
		if is_open and not is_ajar:
			close()
		else:
			open()  # Closed, or ajar: push it all the way.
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


func _on_push_zone_body_entered(body: Node3D) -> void:
	if push_open_on_contact and not locked and (is_ajar or not is_open) and body is Player:
		open()


## The story has set unlock_flag: the door is no longer locked, and it comes to
## stand ajar if it has an angle for that. Slowly and without a sound: nobody
## is meant to be watching.
func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag != unlock_flag or not value or not locked:
		return
	GameState.flag_changed.disconnect(_on_flag_changed)
	locked = false
	breach_progress = 0.0
	set_process(false)
	if not is_zero_approx(start_angle_degrees):
		is_open = true
		is_ajar = true
		_swing_to(start_angle_degrees, RELEASE_DURATION)
	_refresh_prompt()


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
	_play(padlock_sound if padlocked and padlock_sound else locked_sound, 0.06)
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


## Puts `finish` on every surface of the leaf (not on its fittings).
func _apply_finish() -> void:
	for mesh: MeshInstance3D in $Hinge/Panel/Mesh.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, finish)


## Hangs the bolt and padlock on the panel's outside face (a child of the
## panel named "Padlock", so it rattles with the door).
func _fit_padlock() -> void:
	var outside := 1 if open_angle_degrees > 0.0 else -1
	var size := PANEL_SIZE
	var bolt := PADLOCK_BOLTS[outside].instantiate() as Node3D
	bolt.name = &"Padlock"
	bolt.position = Vector3(outside * size.x / 2.0, PADLOCK_HEIGHT - panel.position.y, PADLOCK_INSET - size.z / 2.0)
	bolt.rotation.y = outside * PI / 2.0
	panel.add_child(bolt)


func _refresh_prompt() -> void:
	if not locked:
		if is_ajar:
			interactable.prompt = push_prompt
		else:
			interactable.prompt = close_prompt if is_open else open_prompt
	elif padlocked:
		interactable.prompt = padlocked_prompt  # It can be seen.
	elif not _has_tried_locked:
		interactable.prompt = open_prompt  # The player doesn't know yet.
	else:
		interactable.prompt = breach_prompt if breachable else locked_prompt


## `pitch_spread`: a little either way, so a sound tried again and again
## (the rattle) is never twice exactly alike.
func _play(stream: AudioStream, pitch_spread: float = 0.0) -> void:
	if stream:
		_audio.stream = stream
		_audio.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
		_audio.play()
