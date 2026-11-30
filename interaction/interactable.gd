class_name Interactable
extends Area3D
## Makes its parent prop interactive.
##
## Add as a child of any prop, give it a CollisionShape3D slightly LARGER than
## the prop's own collider (so the player's ray hits it first), and connect to
## `interacted`. Collision layers are set in code so they can't drift.

signal interacted(interactor: Node3D)

const LAYER_INTERACTABLE := 1 << 2

## Verb shown on the HUD, e.g. "Pick up", "Open", "Switch off".
@export var prompt: String = "Interact"
@export var enabled: bool = true


func _ready() -> void:
	collision_layer = LAYER_INTERACTABLE
	collision_mask = 0
	monitoring = false


func interact(interactor: Node3D) -> void:
	if enabled:
		interacted.emit(interactor)
