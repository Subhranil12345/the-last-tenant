class_name GarbageDrum
extends HidingSpot
## The basement's garbage drum, a place to hide (owner, 5 Dec 2026: "When I go
## down in the basement near the generator room there should be a drum for
## garbage where i should be able to hide"). An open-head steel drum
## (tools/blender/build_drum.py) with a loose lid, hung here on LidHinge at its
## back edge so it can be tipped up.
##
## Interact in front of it: he lifts the lid, crouches in and pulls the lid
## down over him, leaving a crack at the front to see out through (no moving,
## no looking round). Interact again: he climbs out and puts the lid back. The
## ghost tips the lid up with search_open(), like the almirahs' doors.

const LOCK := &"garbage_drum"

## The lid lifted (degrees up from its back edge), to get in or out, or by her.
@export var open_degrees: float = 80.0
## The lid with him inside: down, but a crack open at the front (degrees).
@export var peek_degrees: float = 8.0
## The lid lifted: steel scraping on the rim (drum_lid_open.wav).
@export var open_sound: AudioStream
## The lid pulled down onto the rim (drum_lid_close.wav).
@export var close_sound: AudioStream

var _busy: bool = false
var _hide_at: Node3D
var _eyes_at: Node3D
var _head_y: float = NAN          # his head's height before he crouched

@onready var _lid: Node3D = $LidHinge
@onready var _interactable: Interactable = $Interactable
@onready var _audio: AudioStreamPlayer3D = $Audio


func _ready() -> void:
	add_to_group(&"hiding_spots")
	_hide_at = ($Model as Node3D).find_child("HideSocket", true, false) as Node3D
	_eyes_at = ($Model as Node3D).find_child("EyeSocket", true, false) as Node3D
	_interactable.interacted.connect(_on_interacted)


func _on_interacted(by: Node3D) -> void:
	var player := by as Player
	if player and occupant == null and not _busy:
		hide_player(player)


func _unhandled_input(event: InputEvent) -> void:
	if occupant and not _busy and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		let_out()


## He lifts the lid, crouches in and pulls it down over him, looking out of
## the crack at its front.
func hide_player(player: Player) -> void:
	_busy = true
	occupant = player
	player.lock_input(LOCK)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)                  # no body inside: nothing to fall or push
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = true
	await tip(open_degrees, 0.35, open_sound)
	_head_y = player.head.position.y
	# Crouched on its floor, his eyes at the crack (EyeSocket), facing out of its front (+Z).
	player.global_position = Vector3(_eyes_at.global_position.x, _hide_at.global_position.y, _eyes_at.global_position.z)
	player.rotation.y = global_rotation.y + PI
	player.head.position.y = _eyes_at.global_position.y - _hide_at.global_position.y
	player.head.rotation = Vector3.ZERO
	await tip(peek_degrees, 0.5, close_sound)
	_interactable.enabled = false
	_busy = false
	hidden.emit(player)


## He tips the lid up, climbs out in front and puts the lid back on.
func let_out() -> void:
	if occupant == null:
		return
	_busy = true
	var player := occupant
	await tip(open_degrees, 0.3, open_sound)
	_release(player)
	await tip(0.0, 0.45, close_sound)
	_busy = false


## The ghost tips the lid up. Returns who was inside (or null).
func search_open() -> Player:
	_busy = true
	await tip(open_degrees, 0.5, open_sound)
	_busy = false
	return occupant


## Shut, empty, as it stands at the start (a checkpoint restart).
func reset() -> void:
	if occupant:
		_release(occupant)
	_busy = false
	_lid.rotation.x = 0.0
	is_open = false


func _release(player: Player) -> void:
	occupant = null
	if not is_nan(_head_y):
		player.head.position.y = _head_y
	player.global_position = global_position + global_basis.z * 0.75
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = false
	player.set_physics_process(true)
	player.unlock_input(LOCK)
	_interactable.enabled = true
	came_out.emit(player)


## Turns the lid up from its back edge to `degrees` (0: on the rim) over
## `seconds`, with `sound`. More than the crack counts as open.
func tip(degrees: float, seconds: float, sound: AudioStream) -> void:
	is_open = degrees > peek_degrees + 1.0
	if sound:
		_audio.stream = sound
		_audio.pitch_scale = randf_range(0.96, 1.04)      # never twice exactly alike
		_audio.play()
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if degrees > 0.0 else Tween.EASE_IN)
	tween.tween_property(_lid, "rotation:x", -deg_to_rad(degrees), seconds)
	await tween.finished
