class_name DeadGuard
extends Node3D
## The night security guard, dead in his chair at the desk by the entrance
## (owner, 3 Dec 2026: "he finds the dead body of the security guard on the
## chair ... and collects the key from his guard"). The model
## (tools/blender/build_guard.py) is posed in the lobby chair's own frame, so
## this node stands exactly where the chair stands. [His look is PROPOSED.]
##
## His key ring (the PickupItem "Keys") is hung on the model's KeysSocket, his
## right hip, when he enters the scene.

const KEYS := preload("res://props/keys/key_ring_pickup.tscn")

@onready var _model: Node3D = $Model


func _ready() -> void:
	var socket := _model.find_child("KeysSocket", true, false) as Node3D
	var keys := get_node_or_null(^"Keys") as Node3D
	if socket and keys:
		keys.global_transform = socket.global_transform


## Between his eyes: where you look when you find him.
func face_position() -> Vector3:
	var face := _model.find_child("FaceSocket", true, false) as Node3D
	return face.global_position if face else global_position + Vector3.UP * 1.25


## His key ring back on his belt (a checkpoint restart), if it was taken.
func respawn_keys() -> void:
	if has_node(^"Keys"):
		return
	var keys := KEYS.instantiate() as Node3D
	keys.name = &"Keys"
	add_child(keys)
	var socket := _model.find_child("KeysSocket", true, false) as Node3D
	if socket:
		keys.global_transform = socket.global_transform
