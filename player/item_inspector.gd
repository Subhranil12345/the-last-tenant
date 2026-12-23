class_name ItemInspector
extends Node3D
## Holds a picked-up item in front of the camera so the player can turn it
## over with the mouse. Locks player input while open.
##
## Known limitation: the model can clip into a wall if the player is standing
## right against one. Fix later by rendering it on its own visual layer or
## in a SubViewport.

signal finished(item: ItemData)

@export var rotate_sensitivity: float = 0.008
## Ignore the close input for this long after opening, so one press can't
## open and close it.
@export var close_guard_seconds: float = 0.3

var current_item: ItemData = null

var _model: Node3D
var _opened_at_msec: int = 0

@onready var _player: Player = owner as Player


func _ready() -> void:
	visible = false


func is_active() -> bool:
	return current_item != null


func open(item: ItemData) -> void:
	if is_active() or item.inspect_scene == null:
		return
	current_item = item
	_model = item.inspect_scene.instantiate() as Node3D
	_model.rotation_degrees = item.inspect_rotation_degrees
	add_child(_model)
	if _model is NotePaper:
		(_model as NotePaper).write(item)
	visible = true
	_opened_at_msec = Time.get_ticks_msec()
	if _player:
		_player.lock_input(&"inspect")

	_model.scale = Vector3.ONE * item.inspect_scale * 0.6
	create_tween().tween_property(_model, "scale", Vector3.ONE * item.inspect_scale, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Events.inspect_started.emit(item)


func close() -> void:
	if not is_active():
		return
	var item := current_item
	current_item = null
	_model.queue_free()
	_model = null
	visible = false
	if _player:
		_player.unlock_input(&"inspect")
	Events.inspect_ended.emit(item)
	finished.emit(item)


func _unhandled_input(event: InputEvent) -> void:
	if not is_active():
		return
	if event is InputEventMouseMotion:
		var relative := (event as InputEventMouseMotion).screen_relative
		_model.global_rotate(global_basis.y, relative.x * rotate_sensitivity)
		_model.global_rotate(global_basis.x, relative.y * rotate_sensitivity)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"interact"):
		if Time.get_ticks_msec() - _opened_at_msec > int(close_guard_seconds * 1000.0):
			close()
		get_viewport().set_input_as_handled()
