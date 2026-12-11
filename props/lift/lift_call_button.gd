class_name LiftCallButton
extends Node3D
## Scene 2: calling the lift starts its motor and drops the car a short way.
## The building's power fails before it reaches him. The stairs trigger still
## cuts power if he never calls it.

signal pressed(count: int)

const MOTOR_SOUND := preload("res://assets/audio/sfx/lift_motor.wav")

@export var lift_car: Node3D
@export var car_drop: float = 1.4
@export var power_cut_delay: float = 2.4
@export var power_out_flag: StringName = StoryFlags.POWER_OUT
@export var lines_after_power_cut: Array[DialogueLine] = []
## Supports {action} placeholders.
@export_multiline var tutorial_after_power_cut: String = ""

var presses: int = 0
var _motion: Tween
var _motor: AudioStreamPlayer3D

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)
	_motor = AudioStreamPlayer3D.new()
	_motor.name = "LiftMotor"
	_motor.bus = &"SFX"
	_motor.stream = MOTOR_SOUND
	_motor.volume_db = -7.0
	_motor.unit_size = 7.0
	_motor.max_distance = 28.0
	add_child(_motor)
	GameState.flag_changed.connect(_on_flag_changed)


func _on_interacted(_by: Node3D) -> void:
	if GameState.has_flag(power_out_flag) or presses > 0:
		return
	presses = 1
	pressed.emit(presses)
	_interactable.enabled = false
	if lift_car:
		_motor.global_position = lift_car.global_position
		_motor.play()
		_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_motion.tween_property(lift_car, "position:y", lift_car.position.y - car_drop, power_cut_delay)
	else:
		_motor.play()
	await get_tree().create_timer(power_cut_delay, false).timeout
	if GameState.has_flag(power_out_flag):
		return  # The stairs trigger got there first.
	GameState.set_flag(power_out_flag)
	Voice.play(lines_after_power_cut, true)
	if not tutorial_after_power_cut.is_empty():
		Events.tutorial_prompt_shown.emit(tutorial_after_power_cut, 5.0)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag != power_out_flag or not value:
		return
	if _motion and _motion.is_running():
		_motion.kill()
	if _motor and _motor.playing:
		_motor.stop()
