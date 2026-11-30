class_name ItemData
extends Resource
## Definition of a story item the player can carry and inspect.
## One .tres per item in res://story/items/.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## Scene shown in front of the camera while inspecting.
@export var inspect_scene: PackedScene
@export var inspect_scale: float = 1.0
## Initial orientation in the inspector, so the item faces the player.
@export var inspect_rotation_degrees: Vector3 = Vector3.ZERO
