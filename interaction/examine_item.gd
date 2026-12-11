class_name ExamineItem
extends Node3D
## A world item the player can take a close look at and put back: a framed
## photograph on a nightstand. Unlike PickupItem it stays where it stands and
## is not added to the inventory, so it can be looked at again.
## Needs an Interactable child named "Interactable".

signal examined(item: ItemData)

@export var item: ItemData
## Hidden while the item is being looked at: it is in his hands then.
## Empty: nothing is hidden.
@export var held_visual: Node3D
## Set when the first look ends. Empty: no flag.
@export var flag_on_first_look: StringName = &""
## Spoken after the first look only.
@export var lines_after_first_look: Array[DialogueLine] = []

var times_examined: int = 0

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)
	add_to_group(Camcorder.FOCUS_GROUP)       # the camcorder's autofocus settles on it


func _on_interacted(by: Node3D) -> void:
	var player := by as Player
	if player == null or item == null or item.inspect_scene == null or player.inspector.is_active():
		return
	_interactable.enabled = false
	if held_visual:
		held_visual.hide()
	player.inspector.open(item)
	await player.inspector.finished

	if held_visual:
		held_visual.show()
	_interactable.enabled = true
	times_examined += 1
	examined.emit(item)
	if times_examined == 1:
		if not flag_on_first_look.is_empty():
			GameState.set_flag(flag_on_first_look)
		Voice.play(lines_after_first_look)
