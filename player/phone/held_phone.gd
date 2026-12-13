class_name HeldPhone
extends Node3D
## The phone in the protagonist's hand (first person). Follows the camera
## with a little lag, like a real hand, in one of three poses:
##   POCKET   out of sight
##   TORCH    held low on the right while the flashlight is on
##   READING  raised in front of the eyes, the screen showing a rendered UI
## The flashlight (PhoneFlashlight with `mount` = $LED) shines from the LED
## flash on its back, so the light comes from where the phone is.
##
## Lives under the player's Camera3D but is top_level: it computes its own
## transform from the camera every frame (after the player has moved it).

enum Pose { POCKET, TORCH, READING }

## Camera-space placement per pose: [position, rotation in degrees].
## READING is close enough that the message is easy to read; TORCH stays
## inside the player's 0.3 m capsule so it never pokes into walls.
const POSES := {
	Pose.POCKET: [Vector3(0.13, -0.42, -0.22), Vector3(-50, 0, 0)],
	Pose.TORCH: [Vector3(0.115, -0.16, -0.175), Vector3(-30, -12, -8)],
	Pose.READING: [Vector3(0.0, -0.008, -0.175), Vector3(0, 0, 0)],
}

## The flashlight; while it's on the phone is out (TORCH pose).
@export var flashlight: PhoneFlashlight
## How tightly the phone's rotation follows the camera (lower = more lag).
@export var follow_sharpness: float = 16.0
## How quickly it moves between poses.
@export var pose_sharpness: float = 10.0

var pose: Pose = Pose.POCKET
var is_reading: bool = false
var powered: bool = true

var _camera: Node3D
var _offset: Transform3D
var _screen: MeshInstance3D
var _screen_material := StandardMaterial3D.new()
## Torch mode: the screen is on but dim (flashlight toggle UI), so the phone
## reads as a phone rather than a black slab.
var _torch_screen := StandardMaterial3D.new()

@onready var led: Marker3D = $LED


func _ready() -> void:
	_camera = get_parent() as Node3D
	top_level = true
	process_priority = 10           # after the player has moved the camera this frame
	_offset = _pose_transform(Pose.POCKET)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # a hand-held light must not shadow itself
		mesh.layers = CameraLayers.bit(CameraLayers.EYE_ONLY)               # his eyes see his hands; the camcorder's lens does not
	_screen = find_child("Phone_Smartphone_Screen", true, false) as MeshInstance3D
	_screen_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED   # the screen gives its own light
	_torch_screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_torch_screen.albedo_color = Color(0.05, 0.065, 0.09)
	if flashlight:
		flashlight.switched.connect(func(_on: bool) -> void: _update_pose())
	_update_pose()
	_snap()


## Raises the phone to read `screen` (a ViewportTexture with the UI), or
## lowers it again (pass false).
func set_reading(reading: bool, screen: Texture2D = null) -> void:
	if not powered:
		return
	is_reading = reading
	if reading and screen:
		_screen_material.albedo_texture = screen
	_update_pose()


## The phone dies at the building's blackout and stays out of view.
func power_down() -> void:
	powered = false
	is_reading = false
	pose = Pose.POCKET
	visible = false


## True once the phone has (nearly) reached its pose.
func is_settled() -> bool:
	return _offset.origin.distance_to(_pose_transform(pose).origin) < 0.003


func _process(delta: float) -> void:
	if not powered:
		visible = false
		return
	var target := _pose_transform(pose)
	_offset = _offset.interpolate_with(target, 1.0 - exp(-pose_sharpness * delta))
	var desired := _camera.global_transform * _offset
	global_position = desired.origin
	var weight := 1.0 - exp(-follow_sharpness * delta)
	global_basis = Basis(global_basis.get_rotation_quaternion().slerp(desired.basis.get_rotation_quaternion(), weight))
	visible = not (pose == Pose.POCKET and is_settled())


func _update_pose() -> void:
	if not powered:
		pose = Pose.POCKET
		visible = false
		return
	if is_reading:
		pose = Pose.READING
	elif flashlight and flashlight.is_on:
		pose = Pose.TORCH
	else:
		pose = Pose.POCKET
	visible = visible or pose != Pose.POCKET
	match pose:
		Pose.READING:
			_screen.material_override = _screen_material
		Pose.TORCH:
			_screen.material_override = _torch_screen
		_:
			_screen.material_override = null      # screen off: black glass


func _snap() -> void:
	global_transform = _camera.global_transform * _offset


static func _pose_transform(which: Pose) -> Transform3D:
	var p: Array = POSES[which]
	var degrees: Vector3 = p[1]
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z))), p[0])
