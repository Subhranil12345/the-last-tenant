class_name FlagReveal
extends Node3D
## Keeps its children hidden until a story flag is set, then shows them.
##
## For things that were not there before a beat, such as the blood trail of
## Scene 4, which appears only once the player leaves 307 with the necklace.
## The reveal can ask the phone torch to stutter first, so the change happens
## while the light is unsteady instead of popping in under a steady beam.

signal revealed

## The flag that brings the children into view.
@export var reveal_flag: StringName = &""
## Seconds the torch stutters for at the reveal (Events.flashlight_flicker_requested).
## 0 = no flicker.
@export_range(0.0, 3.0, 0.05) var flicker_seconds: float = 0.0
## Seconds after the flicker starts before the children appear; keep it
## shorter than flicker_seconds so they show up during the flicker.
@export_range(0.0, 3.0, 0.05) var reveal_delay: float = 0.0

var is_revealed: bool = false


func _ready() -> void:
	if not reveal_flag.is_empty() and GameState.has_flag(reveal_flag):
		_show()   # flag already set (e.g. a loaded game): no flicker
		return
	visible = false
	GameState.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if value and flag == reveal_flag and not is_revealed:
		_reveal()


func _reveal() -> void:
	is_revealed = true   # before the await, so a second flag change can't start another
	if flicker_seconds > 0.0:
		Events.flashlight_flicker_requested.emit(flicker_seconds)
	if reveal_delay > 0.0:
		await get_tree().create_timer(reveal_delay, false).timeout
	_show()


func _show() -> void:
	is_revealed = true
	visible = true
	revealed.emit()
