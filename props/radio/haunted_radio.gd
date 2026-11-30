class_name HauntedRadio
extends Node3D
## The old radio in 307. Plays a broadcast (the scream and laughter), jitters
## while on, and switches itself back on after the player turns it off.
##
## Until real audio exists, it generates AM-style static procedurally so the
## scene is still readable by ear.

signal switched(is_on: bool)

@export var start_on: bool = true
## The scream/laughter recording. Leave empty to hear only generated static.
@export var broadcast: AudioStream
@export var static_volume: float = 0.35
@export var turns_itself_back_on: bool = true
## Random delay range (seconds) before it switches itself back on.
@export var restart_delay: Vector2 = Vector2(2.0, 3.5)
@export var jitter_degrees: float = 2.0
@export var switched_off_flag: StringName = &""
## Caption shown when it turns itself back on.
@export var restart_caption: String = "[The radio crackles back on by itself]"

var is_on: bool = false

var _playback: AudioStreamGeneratorPlayback
var _lowpass_sample: float = 0.0
var _crackle: float = 0.0
var _jitter_timer: float = 0.0

@onready var _body: Node3D = $Body
@onready var _dial_light: OmniLight3D = $Body/DialLight
@onready var _broadcast_player: AudioStreamPlayer3D = $BroadcastPlayer
@onready var _static_player: AudioStreamPlayer3D = $StaticPlayer
@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 22050.0
	generator.buffer_length = 0.15
	_static_player.stream = generator
	_interactable.interacted.connect(_on_interacted)
	set_on(start_on, false)


func _exit_tree() -> void:
	# Stop first so the AudioServer releases the generator playback, then drop
	# our own reference; otherwise it leaks on quit.
	_static_player.stop()
	_playback = null


func _process(delta: float) -> void:
	if not is_on:
		return
	_fill_static()
	_jitter_timer -= delta
	if _jitter_timer <= 0.0:
		_jitter_timer = randf_range(0.03, 0.08)
		var j := deg_to_rad(jitter_degrees)
		_body.rotation = Vector3(randf_range(-j, j) * 0.3, randf_range(-j, j), randf_range(-j, j) * 0.3)
		_dial_light.light_energy = randf_range(0.5, 1.2)


func set_on(value: bool, from_player: bool = true) -> void:
	is_on = value
	_interactable.prompt = "Switch off" if is_on else "Switch on"
	_dial_light.visible = is_on
	if is_on:
		_static_player.play()
		_playback = _static_player.get_stream_playback() as AudioStreamGeneratorPlayback
		if broadcast:
			_broadcast_player.stream = broadcast
			_broadcast_player.play()
	else:
		_static_player.stop()
		_broadcast_player.stop()
		_playback = null
		_body.rotation = Vector3.ZERO
		if from_player and not switched_off_flag.is_empty():
			GameState.set_flag(switched_off_flag)
	switched.emit(is_on)


func _on_interacted(_by: Node3D) -> void:
	set_on(not is_on)
	if not is_on and turns_itself_back_on:
		_restart_after_delay()


func _restart_after_delay() -> void:
	await get_tree().create_timer(randf_range(restart_delay.x, restart_delay.y), false).timeout
	if is_on or not turns_itself_back_on:
		return
	_crackle = 1.0
	set_on(true, false)
	if not restart_caption.is_empty() and Settings.subtitles_enabled:
		Events.subtitle_shown.emit("", restart_caption, 2.5)


## Low-passed noise with random crackle bursts reads as "old AM radio" far
## better than plain white noise.
func _fill_static() -> void:
	if _playback == null:
		return
	for i in _playback.get_frames_available():
		_lowpass_sample = lerpf(_lowpass_sample, randf_range(-1.0, 1.0), 0.3)
		_crackle = maxf(_crackle - 0.0004, 0.0)
		if randf() < 0.0003:
			_crackle = randf_range(0.4, 1.0)
		var sample := (_lowpass_sample * 0.7 + randf_range(-1.0, 1.0) * _crackle * 0.6) * static_volume
		_playback.push_frame(Vector2(sample, sample))
