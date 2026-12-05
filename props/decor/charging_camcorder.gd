class_name ChargingCamcorder
extends Node3D
## Maya's camcorder, left on its charger at a socket on the basement hall's
## wall the night the power failed (The Investigation, Scenes 8 and 10:
## docs/investigation/02 v2). Dead until the generator brings the socket back;
## then it chirps, its lamp turns green and its screen lights: wake().

signal woke
## He asked to watch what is on it (its Interactable, once awake).
signal watch_requested

@export var chirp: AudioStream

var awake: bool = false

@onready var _led: MeshInstance3D = $Led_Detail
@onready var _screen_light: OmniLight3D = $ScreenLight
@onready var _audio: AudioStreamPlayer3D = $Audio
@onready var _interactable: Interactable = $Interactable
var _green := StandardMaterial3D.new()
var _dead := StandardMaterial3D.new()


func _ready() -> void:
	_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_green.albedo_color = Color(0.3, 1.0, 0.4)
	_dead.albedo_color = Color(0.08, 0.08, 0.08)
	_led.material_override = _dead
	_screen_light.visible = false
	_interactable.enabled = false
	_interactable.interacted.connect(func(_by: Node3D) -> void: watch_requested.emit())


func wake() -> void:
	if awake:
		return
	awake = true
	_led.material_override = _green
	_screen_light.visible = true
	_interactable.enabled = true
	if chirp:
		_audio.stream = chirp
		_audio.play()
	woke.emit()
