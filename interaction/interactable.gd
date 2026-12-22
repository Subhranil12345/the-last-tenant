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


## A fitted interaction area for a moving prop or a small control.
static func box_target(prop: Node3D, verb: String, size: Vector3) -> Interactable:
	var use := Interactable.new()
	use.name = "Use"
	use.prompt = verb
	var reach := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	reach.shape = box
	use.add_child(reach)
	prop.add_child(use)
	return use
