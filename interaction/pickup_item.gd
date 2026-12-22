class_name PickupItem
extends Node3D
## A world item the player can pick up and inspect (e.g. Puja's necklace).
## Needs an Interactable child named "Interactable".

signal picked_up(item: ItemData)

@export var item: ItemData
@export var inspect_on_pickup: bool = true
## Set after the inspection closes, so story reactions come after the look.
@export var flag_on_pickup: StringName = &""
@export var lines_after_inspect: Array[DialogueLine] = []

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)
	add_to_group(Camcorder.FOCUS_GROUP)       # the camcorder's autofocus settles on it
	if not flag_on_pickup.is_empty() and GameState.has_flag(flag_on_pickup):
		queue_free()                          # a saved game: he took it before


func _on_interacted(by: Node3D) -> void:
	_interactable.enabled = false
	hide()
	GameState.add_item(item.id)
	picked_up.emit(item)

	var player := by as Player
	if inspect_on_pickup and player and item.inspect_scene:
		player.inspector.open(item)
		await player.inspector.finished

	if not flag_on_pickup.is_empty():
		GameState.set_flag(flag_on_pickup)
	Voice.play(lines_after_inspect)
	queue_free()
