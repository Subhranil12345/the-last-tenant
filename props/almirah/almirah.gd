class_name Almirah
extends HidingSpot
## A steel almirah the player can hide in (owner, 3 Dec 2026: "keep a wardrobe
## or a few wardrobes down outside the generator room so that the player can
## hide there and the ghost will open lets say 2 out 5 of them to search for
## the player"). The model (tools/blender/build_almirah.py) has its doors
## closed in place; they are hung here on hinges at its HingeL/RSocket.
##
## Interact in front of it: he steps in and the doors close; he looks out
## through the gap between them (no moving, no looking round). Interact again:
## he steps out. The ghost opens it with search_open().

const LOCK := &"almirah"
## Degrees the doors swing open (the left one one way, the right the other).
@export var open_degrees: float = 105.0
## Opening: the handle, the rods, the thin steel doors (almirah_open.wav,
## tools/audio/gen_sfx.py; owner, 5 Dec 2026: "change the almirah hiding place
## opening and closing sound").
@export var door_sound: AudioStream
## Shutting: the sheet-metal clang, the rods locking (almirah_shut.wav). Falls
## back to `door_sound` if empty.
@export var close_sound: AudioStream

var _hinge_l: Node3D
var _hinge_r: Node3D
var _hide_at: Node3D
var _busy: bool = false

@onready var _interactable: Interactable = $Interactable
@onready var _audio: AudioStreamPlayer3D = $Audio


func _ready() -> void:
	add_to_group(&"almirahs")
	_hinge_l = $HingeL
	_hinge_r = $HingeR
	_hide_at = ($Model as Node3D).find_child("HideSocket", true, false) as Node3D
	_interactable.interacted.connect(_on_interacted)


func _on_interacted(by: Node3D) -> void:
	var player := by as Player
	if player and occupant == null and not _busy:
		hide_player(player)


func _unhandled_input(event: InputEvent) -> void:
	if occupant and not _busy and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		let_out()


## He steps in and pulls the doors shut. Looking out of its front.
func hide_player(player: Player) -> void:
	_busy = true
	occupant = player
	player.lock_input(LOCK)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)                  # no body inside: nothing to fall or push
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = true
	await swing(true, 0.3)
	player.global_position = _hide_at.global_position
	player.rotation.y = global_rotation.y + PI        # its front is +Z; he faces out
	player.head.rotation = Vector3.ZERO
	await swing(false, 0.45)
	_interactable.enabled = false
	_busy = false
	hidden.emit(player)


## He pushes the doors open and steps out in front.
func let_out() -> void:
	if occupant == null:
		return
	_busy = true
	var player := occupant
	await swing(true, 0.3)
	_release(player)
	await swing(false, 0.4)
	_busy = false


## The ghost pulls both doors open. Returns who was inside (or null): she
## has found him.
func search_open() -> Player:
	_busy = true
	await swing(true, 0.55)
	_busy = false
	return occupant


## Its doors pulled from outside and let go: they give a finger's width and
## clap shut again (the Occupant's hand on them, in 405; S7). Nothing opens.
func jolt() -> void:
	if _busy or is_open:
		return
	_busy = true
	var sound := close_sound if close_sound else door_sound
	if sound:
		var was := _audio.volume_db
		_audio.stream = sound
		_audio.volume_db = was - 8.0
		_audio.pitch_scale = 1.12
		_audio.play()
		_audio.finished.connect(func() -> void: _audio.volume_db = was, CONNECT_ONE_SHOT)
	var give := deg_to_rad(3.5)
	var tween := create_tween().set_parallel()
	tween.tween_property(_hinge_l, "rotation:y", -give, 0.1)
	tween.tween_property(_hinge_r, "rotation:y", give, 0.1)
	tween.chain().tween_property(_hinge_l, "rotation:y", 0.0, 0.08)
	tween.parallel().tween_property(_hinge_r, "rotation:y", 0.0, 0.08)
	await tween.finished
	_busy = false


## Shut, empty, as it stands at the start (a checkpoint restart).
func reset() -> void:
	if occupant:
		_release(occupant)
	_busy = false
	_set_doors(0.0)
	is_open = false


func _release(player: Player) -> void:
	occupant = null
	player.global_position = global_position + global_basis.z * 0.75
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = false
	player.set_physics_process(true)
	player.unlock_input(LOCK)
	_interactable.enabled = true
	came_out.emit(player)


func swing(open: bool, seconds: float) -> void:
	if open == is_open:
		return
	is_open = open
	var sound := door_sound if open or close_sound == null else close_sound
	if sound:
		_audio.stream = sound
		_audio.pitch_scale = randf_range(0.96, 1.04)      # never twice exactly alike
		_audio.play()
	var angle := deg_to_rad(open_degrees) if open else 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	tween.tween_property(_hinge_l, "rotation:y", -angle, seconds)
	tween.tween_property(_hinge_r, "rotation:y", angle, seconds)
	await tween.finished


func _set_doors(angle: float) -> void:
	_hinge_l.rotation.y = -angle
	_hinge_r.rotation.y = angle
