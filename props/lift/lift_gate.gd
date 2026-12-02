class_name LiftGate
extends Node3D
## A landing's collapsible lift gate (props/lift/lift_gate.tscn). In Part I it
## never opens: the car stands at the 3rd floor and the building has no power
## (owner, 3 Dec 2026). Tried, it rattles in its track and its prompt says it
## won't open; the first try on a gate with `tried_lines` says them once.
##
## The gate's collider is the model's own (its exact bounding box); the
## Interactable sits just in front of it, so the interaction ray reaches it
## before the gate's body.

signal tried(count: int)

## Said the first time this gate is tried (none by default).
@export var tried_lines: Array[DialogueLine] = []

@export_group("Prompts")
@export var open_prompt: String = "Open the gate"
@export var stuck_prompt: String = "Won't open"

@export_group("Audio")
## [Phase 2: no recording yet, like the doors.]
@export var rattle_sound: AudioStream

## How far the gate shakes along its track when tried (metres).
const RATTLE := 0.006

var tries: int = 0

var _tween: Tween

@onready var _interactable: Interactable = $Interactable
@onready var _gate: Node3D = $Gate
@onready var _audio: AudioStreamPlayer3D = $Audio


func _ready() -> void:
	_interactable.prompt = open_prompt
	_interactable.interacted.connect(_on_interacted)


func _on_interacted(_by: Node3D) -> void:
	tries += 1
	_rattle()
	if tries == 1:
		_interactable.prompt = stuck_prompt
		Voice.play(tried_lines)
	tried.emit(tries)


## Shakes the gate a few millimetres along its track and lets it settle.
func _rattle() -> void:
	if rattle_sound:
		_audio.stream = rattle_sound
		_audio.play()
	if _tween and _tween.is_valid():
		_tween.kill()
	_gate.position.x = 0.0
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(_gate, "position:x", RATTLE, 0.04)
	_tween.tween_property(_gate, "position:x", -RATTLE * 0.6, 0.06)
	_tween.tween_property(_gate, "position:x", 0.0, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
