class_name Closet
extends HidingSpot
## A closet (押入れ) with two sliding fusuma on twin tracks (the Japanese
## conversion, M2): 103's, where something slams inside and nothing is there
## (S3), and the hiding places of M3. Its carcass (the sides, the soffit over
## the doors, a shelf) is masonry in the flat's own Built body
## (tools/greybox/gen_building.py `closet()`); this node is its doors.
##
## The node stands at the middle of the closet's opening, on the floor, at
## the face of its carcass; local +Z points out into the room, local X runs
## along the front. The left panel runs on the back track, the right one on
## the front track and slides over the left to open. With `can_hide` he can
## shut himself in (interact again to come out); without it, interact slides
## the right panel open or shut. "Right" is the panel on the front track,
## the one that opens (`opening_side`).

const LOCK := &"closet"
## How far open the right panel stays with him inside: a slit to look out of
## (about 2.5 cm).
const SLIT := 0.03

## The opening between the carcass's sides (metres).
@export var width: float = 1.7
@export var height: float = 1.8
@export var thickness: float = 0.03
## Clear of the sides, the floor and the soffit (ZFightAudit).
@export var gap: float = 0.006
## The panels overlap this much in the middle when shut.
@export var meet: float = 0.04
@export var can_hide: bool = false
## Which half opens: the panel on the front track stands at local +X (1) or
## -X (-1) and slides over the other.
@export var opening_side: float = 1.0
@export var slide_sound: AudioStream
## A panel hitting its stop: shut hard, or knocked from inside.
@export var bang_sound: AudioStream
@export var open_prompt: String = "Slide open"
@export var shut_prompt: String = "Slide shut"
@export var hide_prompt: String = "Hide"

## 0 shut, 1 the right panel over the left.
var openness: float = 0.0
## How many times a panel has banged against its stop (rattle()).
var bangs: int = 0
var left: SlidingPanel
var right: SlidingPanel

var _busy: bool = false
var _tween: Tween
var _interactable: Interactable
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group(&"closets")
	var size := Vector3(panel_length(), height - 2.0 * gap, thickness)
	# Each panel's pull at its edge in the middle of the closet.
	left = SlidingPanel.make(size, SlidingPanel.Look.FUSUMA, "PanelLeft", opening_side, &"shippo")
	right = SlidingPanel.make(size, SlidingPanel.Look.FUSUMA, "PanelRight", -opening_side, &"shippo")
	add_child(left)
	add_child(right)
	left.position = Vector3(-opening_side * ((width - size.x) * 0.5 - gap), height * 0.5, -track_offset())
	_set_openness(0.0)
	_interactable = Interactable.new()
	_interactable.name = "Interactable"
	var reach := CollisionShape3D.new()
	var reach_box := BoxShape3D.new()
	reach_box.size = Vector3(width, height - 0.2, 0.1)
	reach.shape = reach_box
	_interactable.add_child(reach)
	_interactable.position = Vector3(0.0, height * 0.5, thickness + gap + 0.06)
	add_child(_interactable)
	_interactable.interacted.connect(_on_interacted)
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 5.0
	_audio.position = Vector3(0.0, height * 0.6, 0.0)
	add_child(_audio)
	_update_prompt()


## Each panel: half the opening, and half the overlap in the middle.
func panel_length() -> float:
	return width * 0.5 + meet * 0.5 - gap


## Front track forward of the closet's face plane by this, back track behind it.
func track_offset() -> float:
	return (thickness + gap) * 0.5


## Where the right panel's middle is at `amount` open.
func right_at(amount: float) -> Vector3:
	var shut := Vector3(opening_side * ((width - panel_length()) * 0.5 - gap), height * 0.5, track_offset())
	return shut - Vector3(opening_side * amount * (panel_length() - meet), 0.0, 0.0)


func _on_interacted(by: Node3D) -> void:
	if _busy:
		return
	var player := by as Player
	if can_hide and player and occupant == null:
		hide_player(player)
	elif not can_hide:
		slide(openness < 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if occupant and not _busy and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		let_out()


## Slides the right panel open or shut.
func slide(open: bool, seconds: float = 0.7, bang: bool = false) -> void:
	is_open = open
	await _slide_to(1.0 if open else 0.0, seconds, bang)


func _slide_to(to: float, seconds: float, bang: bool = false) -> void:
	if is_equal_approx(openness, to):
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_play(slide_sound, -4.0)
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(_set_openness, openness, to, seconds * absf(to - openness)) \
			.set_trans(Tween.TRANS_QUAD if bang else Tween.TRANS_SINE).set_ease(Tween.EASE_IN if bang else Tween.EASE_IN_OUT)
	await _tween.finished
	if bang:
		_play(bang_sound, 2.0)
	_update_prompt()


## Something inside throws the right panel against its stop: it jumps open a
## hand's breadth and bangs shut, `times` over. Seen from the room.
func rattle(times: int = 2) -> void:
	if _busy or occupant:
		return
	_busy = true
	for i in times:
		var jolt := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		jolt.tween_method(_set_openness, openness, 0.09, 0.06).set_ease(Tween.EASE_OUT)
		jolt.tween_method(_set_openness, 0.09, 0.0, 0.08).set_ease(Tween.EASE_IN)
		await jolt.finished
		bangs += 1
		_play(bang_sound, 3.0)
		# Old dust shaken out of the top track, into the room.
		DustPuff.burst(self, Vector3(0.0, height - 0.02, 0.04), width * 0.9, 64 if i == 0 else 32)
		await get_tree().create_timer(0.32, false).timeout
	is_open = false
	_busy = false


## Moving (a rattle, someone getting in or out, a search): a new rattle waits.
func is_busy() -> bool:
	return _busy


## He slides it open, steps in and pulls it shut, looking out at the room.
func hide_player(player: Player) -> void:
	_busy = true
	occupant = player
	player.lock_input(LOCK)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = true
	await slide(true, 0.35)
	player.global_position = to_global(Vector3(opening_side * width * 0.25, 0.0, -0.4))
	player.rotation.y = global_rotation.y + PI         # its front is +Z; he faces out
	player.head.rotation = Vector3.ZERO
	# Pulled to, not quite shut: he looks out through the slit.
	await _slide_to(SLIT, 0.45)
	is_open = false
	_busy = false
	_update_prompt()
	hidden.emit(player)


## He slides it open and steps out.
func let_out() -> void:
	if occupant == null:
		return
	_busy = true
	var player := occupant
	await slide(true, 0.35)
	_release(player)
	await slide(false, 0.45)
	_busy = false
	_update_prompt()


## The Occupant slides it open. Returns who was inside, or null.
func search_open() -> Player:
	_busy = true
	await slide(true, 0.5)
	_busy = false
	return occupant


## Shut and empty, as at the start (a checkpoint restart).
func reset() -> void:
	if occupant:
		_release(occupant)
	if _tween and _tween.is_valid():
		_tween.kill()
	_busy = false
	_set_openness(0.0)
	is_open = false
	_update_prompt()


func _release(player: Player) -> void:
	occupant = null
	player.global_position = to_global(Vector3(opening_side * width * 0.25, 0.0, 0.75))
	(player.get_node("CollisionShape3D") as CollisionShape3D).disabled = false
	player.set_physics_process(true)
	player.unlock_input(LOCK)
	came_out.emit(player)


func _set_openness(amount: float) -> void:
	openness = amount
	if right:
		right.position = right_at(amount)


func _update_prompt() -> void:
	if _interactable == null:
		return
	if can_hide:
		_interactable.prompt = hide_prompt
		_interactable.enabled = occupant == null
	else:
		_interactable.prompt = open_prompt if openness < 0.5 else shut_prompt


func _play(stream: AudioStream, volume_db: float) -> void:
	if stream == null or _audio == null:
		return
	_audio.stream = stream
	_audio.volume_db = volume_db
	_audio.pitch_scale = randf_range(0.95, 1.05)
	_audio.play()
