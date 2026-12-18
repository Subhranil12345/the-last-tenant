class_name ItemData
extends Resource
## Definition of a story item the player can carry and inspect.
## One .tres per item in res://story/items/.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## What in this item is still a placeholder ("DRAFT text", "TBD"), for us:
## never shown to the player (a cold playtest, 18 Dec 2026, read "[DRAFT]" on
## the caretaker's log and the key as a bug).
@export_multiline var placeholder: String = ""
## Scene shown in front of the camera while inspecting.
@export var inspect_scene: PackedScene
@export var inspect_scale: float = 1.0
## Initial orientation in the inspector, so the item faces the player.
@export var inspect_rotation_degrees: Vector3 = Vector3.ZERO
## What is written on it, as keys of the text table (story/text/text_table.gd):
## shown in Japanese, each with its English layer, after `description`.
@export var text_keys: Array[StringName] = []


## What the inspector shows: the description, then each written text in
## Japanese with its English under it.
func full_description() -> String:
	var parts: Array[String] = []
	if not description.is_empty():
		parts.append(description)
	for key in text_keys:
		parts.append("%s\n(%s)" % [TextTable.ja(key), TextTable.en(key)])
	return "\n\n".join(parts)
