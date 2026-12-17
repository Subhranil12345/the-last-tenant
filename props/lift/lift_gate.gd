class_name LiftGate
extends Node3D
## A landing's collapsible lift gate (props/lift/lift_gate.tscn). He can
## never open it (owner, 3 Dec 2026): tried, it rattles in its track and its
## prompt says it won't open; the first try on a gate with `tried_lines` says
## them once. Only the lift itself folds it back (`fold()`: S2 of the
## Japanese conversion, M2, the car arriving with a figure in it).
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
## Half the gate's width (Lift_Landing_Gate, tests/specs/lift_kit.json).
const GATE_HALF_WIDTH := 0.497

var tries: int = 0
## Folded back (opened by itself, S2 of the Japanese conversion, M2).
var is_folded: bool = false

var _tween: Tween
## Folded, the gate's own collider is off; this named proxy holds the
## doorway instead (the car behind it has no floor to stand on).
var _proxy: StaticBody3D

@onready var _interactable: Interactable = $Interactable
@onready var _gate: Node3D = $Gate
@onready var _audio: AudioStreamPlayer3D = $Audio


func _ready() -> void:
	_interactable.prompt = open_prompt
	_interactable.interacted.connect(_on_interacted)
	_proxy = StaticBody3D.new()
	_proxy.name = "DoorwayProxy"
	_proxy.add_to_group(&"collision_proxy")
	_proxy.set_meta(&"_doc", "Holds the lift's doorway while its gate is folded back (S2): the car beyond has no collision.")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 2.1, 0.05)
	shape.shape = box
	shape.disabled = true
	_proxy.add_child(shape)
	add_child(_proxy)
	_proxy.position = Vector3(0.0, 1.05, -0.1)


## Folds the collapsible gate back toward its +X jamb (open) or draws it
## across again. Only its drawing is squeezed; while it is folded its own
## collider is off and the doorway's proxy holds the doorway.
func fold(open: bool, seconds: float = 1.0) -> void:
	is_folded = open
	_interactable.enabled = not open
	for body: CollisionObject3D in _gate.find_children("*", "CollisionObject3D", true, false):
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", false, false):
			shape.set_deferred(&"disabled", open)
	(_proxy.get_child(0) as CollisionShape3D).set_deferred(&"disabled", not open)
	var k := 0.14 if open else 1.0
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for mesh: MeshInstance3D in _gate.find_children("*", "MeshInstance3D", true, false):
		_tween.tween_property(mesh, "scale:x", k, seconds).set_trans(Tween.TRANS_SINE)
		_tween.tween_property(mesh, "position:x", GATE_HALF_WIDTH * (1.0 - k), seconds).set_trans(Tween.TRANS_SINE)
	if rattle_sound:
		_audio.stream = rattle_sound
		_audio.play()
	await _tween.finished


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
