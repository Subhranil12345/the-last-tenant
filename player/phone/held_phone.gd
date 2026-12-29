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
## The lock screen it shows while it is a torch (owner, 18 Dec 2026: "improve
## the graphics and looks": it was a black slab in the corner of every torch
## view): the time, dim, and the torch shortcut lit. Redraw only when the minute changes.
const START_MINUTE := 23 * 60 + 8
var _clock := Label.new()
var _minute := -1
const LOCK_SIZE := Vector2i(270, 585)
const LOCK_DIM := 0.3
var lock_screen: SubViewport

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
	lock_screen = _make_lock_screen()
	_torch_screen.albedo_texture = lock_screen.get_texture()
	_torch_screen.albedo_color = Color(LOCK_DIM, LOCK_DIM, LOCK_DIM)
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
	GameState.night_seconds += delta
	_update_clock()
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


## The lock screen, refreshed once a minute: night-blue glass, the time, a lit torch
## button and a dim camera one, as a phone shows them.
func _make_lock_screen() -> SubViewport:
	var view := SubViewport.new()
	view.name = "LockScreen"
	view.size = LOCK_SIZE
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	var sky := Gradient.new()
	sky.set_color(0, Color(0.2, 0.25, 0.36))
	sky.set_color(1, Color(0.07, 0.08, 0.12))
	var fill := GradientTexture2D.new()
	fill.gradient = sky
	fill.fill_from = Vector2(0.5, 0.0)
	fill.fill_to = Vector2(0.5, 1.0)
	var back := TextureRect.new()
	back.texture = fill
	back.stretch_mode = TextureRect.STRETCH_SCALE
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.add_child(back)
	var face := load("res://ui/theme/key_font.tres") as Font
	var time := _clock
	_update_clock()
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time.position = Vector2(0, 96)
	time.size = Vector2(LOCK_SIZE.x, 80)
	time.add_theme_font_override(&"font", face)
	time.add_theme_font_size_override(&"font_size", 54)
	time.add_theme_color_override(&"font_color", Color(0.75, 0.8, 0.88))
	view.add_child(time)
	for corner: Array in [[Vector2(36, 500), Color(0.92, 0.94, 0.98, 0.95)], [Vector2(LOCK_SIZE.x - 36 - 52, 500), Color(0.5, 0.55, 0.62, 0.35)]]:
		var button := Panel.new()
		var disc := StyleBoxFlat.new()
		disc.bg_color = corner[1]
		disc.set_corner_radius_all(26)
		button.add_theme_stylebox_override(&"panel", disc)
		button.position = corner[0]
		button.size = Vector2(52, 52)
		view.add_child(button)
	return view


func _snap() -> void:
	global_transform = _camera.global_transform * _offset


static func _pose_transform(which: Pose) -> Transform3D:
	var p: Array = POSES[which]
	var degrees: Vector3 = p[1]
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z))), p[0])


func _update_clock() -> void:
	var minute := (START_MINUTE + floori(GameState.night_seconds / 60.0)) % 1440
	if minute == _minute:
		return
	_minute = minute
	_clock.text = "%02d:%02d" % [floori(minute / 60.0), minute % 60]
	if lock_screen:
		lock_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
