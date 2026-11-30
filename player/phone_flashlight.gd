class_name PhoneFlashlight
extends SpotLight3D
## The phone's torch. It's held in a hand, not bolted to the eyes, so it
## trails the camera slightly. Story events can flicker or kill it.
##
## Uses top_level so it can lag behind its parent (the camera); `hand_offset`
## positions it relative to the camera instead of the node's own transform.

signal switched(is_on: bool)

@export var on_energy: float = 2.4
## Higher = tighter follow, lower = more lag.
@export var follow_sharpness: float = 16.0
## Where the phone is held, in camera space.
@export var hand_offset: Vector3 = Vector3(0.12, -0.12, -0.15)
@export var start_on: bool = false
## While false, the player can't toggle it (e.g. a story-forced blackout).
@export var player_can_toggle: bool = true

var is_on: bool = false
var _follow_target: Node3D
var _is_flickering: bool = false

@onready var _click_sound: AudioStreamPlayer = $ClickSound


func _ready() -> void:
	_follow_target = get_parent() as Node3D
	top_level = true
	_snap_to_target()
	set_on(start_on, false)


func _process(delta: float) -> void:
	var target := _follow_target.global_transform
	global_position = target * hand_offset
	var weight := 1.0 - exp(-follow_sharpness * delta)
	var rotation_now := global_basis.get_rotation_quaternion()
	global_basis = Basis(rotation_now.slerp(target.basis.get_rotation_quaternion(), weight))


func toggle() -> void:
	if player_can_toggle:
		set_on(not is_on)


func set_on(value: bool, play_click: bool = true) -> void:
	is_on = value
	visible = value
	light_energy = on_energy
	if play_click and _click_sound.stream:
		_click_sound.play()
	switched.emit(is_on)


## Stutters the light for `duration` seconds, then restores its state.
func flicker(duration: float = 0.8) -> void:
	if _is_flickering or not is_on:
		return
	_is_flickering = true
	var end_msec := Time.get_ticks_msec() + int(duration * 1000.0)
	while Time.get_ticks_msec() < end_msec:
		light_energy = on_energy * (randf_range(0.0, 0.35) if randf() < 0.6 else 1.0)
		await get_tree().create_timer(randf_range(0.03, 0.11), false).timeout
	light_energy = on_energy
	_is_flickering = false


func _snap_to_target() -> void:
	global_transform = Transform3D(_follow_target.global_basis, _follow_target.global_transform * hand_offset)
