class_name GeneratorSet
extends Node3D
## The basement's old diesel generator (The Investigation, Scene 10:
## docs/investigation/02 v2). Two things to do: open the fuel valve, then
## turn the start switch. Without fuel it cranks and dies. With it, it
## coughs, catches and runs: `GENERATOR_RUNNING` is set (the stair and
## corridor tubes, the basement hall and its sockets come back: PoweredLight),
## its work lamp comes on, and it hums on.
##
## [PLACEHOLDER: boxes, until the generator set and its room are modelled; the
## room's layout is for the owner's approval.]

signal started

@export var crank_sound: AudioStream
@export var start_sound: AudioStream
@export var run_sound: AudioStream
@export var valve_sound: AudioStream
@export_multiline var no_fuel_caption: String = "[It cranks, coughs, and dies]"
## How far the ceiling is above its feet (metres): the work lamp's cord runs
## up to it (the flooded room's plinth stands 3.4 m under its ceiling).
@export var ceiling_above: float = 2.8

var fuel_open: bool = false
var running: bool = false

@onready var _valve: Interactable = $Valve
@onready var _switch: Interactable = $Switch
@onready var _audio: AudioStreamPlayer3D = $Audio
@onready var _hum: AudioStreamPlayer3D = $Hum
@onready var _lamp: OmniLight3D = $WorkLamp/Light
@onready var _bulb: MeshInstance3D = $WorkLamp/Bulb
var _bulb_on := StandardMaterial3D.new()
var _bulb_off := StandardMaterial3D.new()


func _ready() -> void:
	_valve.interacted.connect(_on_valve)
	_switch.interacted.connect(_on_switch)
	_bulb_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bulb_on.albedo_color = Color(1.0, 0.86, 0.55)
	_bulb_off.albedo_color = Color(0.25, 0.24, 0.22)
	_hang_lamp()
	_set_lamp(GameState.has_flag(StoryFlags.GENERATOR_RUNNING))
	if GameState.has_flag(StoryFlags.GENERATOR_RUNNING):
		running = true                      # a saved game: he started it before
		fuel_open = true
		_valve.enabled = false
		_switch.enabled = false
		_run()


## The cord from the bulb up into the ceiling, 1 cm into it.
func _hang_lamp() -> void:
	var lamp := $WorkLamp as Node3D
	var cord := $WorkLamp/Cord_Detail as MeshInstance3D
	var bottom := 0.03                                        # the bulb's top (its radius is 6 cm)
	var length := ceiling_above + 0.01 - lamp.position.y - bottom
	var mesh := (cord.mesh as CylinderMesh).duplicate() as CylinderMesh
	mesh.height = maxf(length, 0.05)
	cord.mesh = mesh
	cord.position.y = bottom + mesh.height / 2.0


func _on_valve(_by: Node3D) -> void:
	if fuel_open:
		return
	fuel_open = true
	_valve.prompt = "The fuel valve is open"
	_valve.enabled = false
	_play(valve_sound)


func _on_switch(_by: Node3D) -> void:
	if running:
		return
	_switch.enabled = false
	if not fuel_open:
		_play(crank_sound)
		if Settings.subtitles_enabled:
			Events.subtitle_shown.emit("", no_fuel_caption, 2.4)
		await get_tree().create_timer(2.4, false).timeout
		_switch.enabled = true
		return
	_play(start_sound)
	await get_tree().create_timer(2.2, false).timeout
	running = true
	_set_lamp(true)
	_run()
	GameState.set_flag(StoryFlags.GENERATOR_RUNNING)
	started.emit()


func _run() -> void:
	if run_sound:
		_hum.stream = run_sound
		_hum.play()
	_switch.prompt = "Running"


func _set_lamp(on: bool) -> void:
	_lamp.visible = on
	_bulb.material_override = _bulb_on if on else _bulb_off


func _play(stream: AudioStream) -> void:
	if stream:
		_audio.stream = stream
		_audio.play()
