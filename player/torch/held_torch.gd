class_name HeldTorch
extends Node3D
## A separate, spare flashlight the protagonist carries. It stays stowed
## outside the blackout and replaces the dead phone in his hand afterward.

@export var follow_sharpness: float = 20.0

var active: bool = false
var _camera: Camera3D

@onready var led: Marker3D = $Model/LED


func _ready() -> void:
	_camera = get_parent() as Camera3D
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
	active = true
	visible = true
	global_transform = _camera.global_transform
