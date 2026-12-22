class_name SlidingDoor
extends Node3D
## A sliding door that runs into its wall (引き込み戸): the fusuma of 103's
## bedroom, the frosted door of 203's (the Japanese conversion, M2: the
## direct scares). Shut, it fills the doorway and he slides it open with the
## interact key; open, it is inside the wall and nothing of it shows. A
## scene can slide it shut behind him (`slide(false)`) or bang it open.
##
## The node stands at the doorway's middle, on its floor; local X runs across
## the doorway, local Z through the wall. The panel parks toward
## `pocket_side` (local +X for 1), so the wall must run on solid for the
## doorway's width beyond that jamb. Its collider is its own box
## (SlidingPanel), so what blocks him is what he sees.

signal moved(open: bool)

@export var look: SlidingPanel.Look = SlidingPanel.Look.FUSUMA
## The doorway it fills (metres).
@export var width: float = 1.0
@export var height: float = 2.1
@export var thickness: float = 0.03
## Clear of the far jamb, the floor and the lintel, so no face shares
## another's plane (ZFightAudit).
@export var gap: float = 0.006
## How far the panel stays inside the wall when shut.
@export var overlap: float = 0.05
## Which way along local X it runs into the wall: 1 or -1.
@export var pocket_side: float = 1.0
@export var start_open: bool = true
## A held fire door: automatic release, not a player-operated panel.
@export var release_flag: StringName = &""
@export var open_seconds: float = 0.8
@export var slide_sound: AudioStream
## Its stile hitting the jamb, shut hard or banged open.
@export var bang_sound: AudioStream
@export var open_prompt: String = "Slide open"

## 0 shut, 1 open (inside the wall).
var openness: float = 0.0
var panel: SlidingPanel

var _tween: Tween
var _interactable: Interactable
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	panel = SlidingPanel.make(Vector3(width - gap + overlap, height - 2.0 * gap, thickness), look, "Panel", -pocket_side)
	add_child(panel)
	_interactable = Interactable.new()
	_interactable.name = "Interactable"
	_interactable.prompt = open_prompt
	var reach := CollisionShape3D.new()
	var reach_box := BoxShape3D.new()
	reach_box.size = Vector3(width - 2.0 * gap, height - 0.2, thickness + 0.12)
	reach.shape = reach_box
	_interactable.add_child(reach)
	_interactable.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(_interactable)
	_interactable.interacted.connect(func(_who: Node3D) -> void: slide(true))
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 5.0
	_audio.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(_audio)
	_set_openness(1.0 if start_open else 0.0)
	if not release_flag.is_empty():
		if GameState.has_flag(release_flag):
			_set_openness(1.0)
		GameState.flag_changed.connect(func(key: StringName, value: bool) -> void:
			if key == release_flag and value:
				slide(true))


## Where the panel's middle is at `amount` open (0 shut, 1 in the wall).
func panel_at(amount: float) -> Vector3:
	var shut := Vector3(pocket_side * (overlap + gap) * 0.5, height * 0.5, 0.0)
	return shut + Vector3(pocket_side * amount * (width + gap), 0.0, 0.0)


func is_open() -> bool:
	return openness > 0.99


func is_shut() -> bool:
	return openness < 0.01


## Slides it open (into the wall) or shut, over `seconds` (its usual pace if
## negative). Shut hard (`bang`), the stile hits the jamb.
func slide(open: bool, seconds: float = -1.0, bang: bool = false) -> void:
	var to := 1.0 if open else 0.0
	if is_equal_approx(openness, to):
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	var time := (open_seconds if seconds < 0.0 else seconds) * absf(to - openness)
	_play(slide_sound, -4.0 if not bang else 0.0)
	_interactable.enabled = false
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(_set_openness, openness, to, maxf(time, 0.05)) \
			.set_trans(Tween.TRANS_QUAD if bang else Tween.TRANS_SINE).set_ease(Tween.EASE_IN if bang else Tween.EASE_IN_OUT)
	await _tween.finished
	if bang:
		_play(bang_sound, 2.0)
		# Dust shaken off the head of the doorway, both sides of it.
		for side: float in [1.0, -1.0]:
			DustPuff.burst(self, Vector3(0.0, height - 0.03, side * 0.05), width * 0.8, 24).rotation.y = 0.0 if side > 0.0 else PI
	moved.emit(open)


## Open, and not a sound (a saved game: it was banged open before).
func stand_open() -> void:
	_set_openness(1.0)


## Bangs it open, all at once: something on the other side threw it.
func bang_open() -> void:
	await slide(true, 0.22, true)


func _set_openness(amount: float) -> void:
	openness = amount
	if panel:
		panel.position = panel_at(amount)
	if _interactable:
		_interactable.enabled = release_flag.is_empty() and amount < 0.01


func _play(stream: AudioStream, volume_db: float) -> void:
	if stream == null or _audio == null:
		return
	_audio.stream = stream
	_audio.volume_db = volume_db
	_audio.pitch_scale = randf_range(0.95, 1.05)
	_audio.play()
