class_name HeldTorch
extends Node3D
## A separate, spare flashlight the protagonist carries. It stays stowed
## outside the blackout and replaces the dead phone in his hand afterward.

@export var follow_sharpness: float = 20.0
@export var draw_seconds: float = 0.55

var active: bool = false
var _camera: Camera3D
var _model: Node3D
var _rest_position: Vector3

@onready var led: Marker3D = $Model/LED


func _ready() -> void:
	_camera = get_parent() as Camera3D
	_model = $Model
	_rest_position = _model.position
	top_level = true
	process_priority = 10
	global_transform = _camera.global_transform
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = CameraLayers.bit(CameraLayers.EYE_ONLY)
	visible = false


func _process(delta: float) -> void:
	if not active:
		return
	var target := _camera.global_transform
	var weight := 1.0 - exp(-follow_sharpness * delta)
	global_position = global_position.lerp(target.origin, weight)
	global_basis = Basis(global_basis.get_rotation_quaternion().slerp(target.basis.get_rotation_quaternion(), weight))


func activate() -> void:
	if active:
		return
	active = true
	visible = true
	global_transform = _camera.global_transform
	_model.position = _rest_position + Vector3(0.0, -0.34, 0.0)
	var draw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	draw.tween_property(_model, "position", _rest_position, draw_seconds)
