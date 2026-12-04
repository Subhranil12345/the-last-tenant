class_name Scene5Sequence
extends Node
## Scene 5, "Something above" (owner, 4 Dec 2026, Phase 2: "Scene 5: a subtle
## optional sound from the floor above"; docs/part1_revised_design_2026-12-04.md,
## section 1, its placement PROPOSED there). Back on the 1st floor's landing
## after 103, on his way down to the basement (trigger SoundAbove sets
## sound_above_heard), a creak and one heavy footstep come from the floor
## above. He says the script's Scene 5 line. If he stops and looks up the
## stairwell there is nothing: one more faint step, then quiet, and he goes on.
## No laugh and no figure: the glimpse of the smiling man is deferred (owner).
## It never takes control away and never blocks the way.
## Sounds are placeholders (tools/audio/gen_scene5_sfx.py).

## Where the sounds come from: the 2nd floor's corridor, above the landing.
@export var source: Marker3D
@export var creak_sound: AudioStream
@export var step_sound: AudioStream

@export_group("Lines")
## "What was that?" (owner, 5 Dec 2026, cutting the dialogue down: "Must be
## someone on the second floor..." is gone).
@export var lines_heard: Array[DialogueLine] = []
## Said as he moves on. Empty since the owner's cut of 5 Dec 2026 ("Whatever. I
## need to find that generator." is gone); kept so a line can come back.
@export var lines_moving_on: Array[DialogueLine] = []

@export_group("Timing")
## From the creak to the footstep.
@export var step_after: float = 0.8
## From the footstep to his first line.
@export var lines_after: float = 0.9
## From his first line to the last, faint step.
@export var faint_step_after: float = 3.0
## From the faint step to his moving on (queued after his first lines).
@export var move_on_after: float = 1.5

var _audio: AudioStreamPlayer3D


func _ready() -> void:
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 8.0                     # carried down the stairwell
	add_child(_audio)
	GameState.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if value and flag == StoryFlags.SOUND_ABOVE_HEARD:
		_above()


func _above() -> void:
	_audio.global_position = source.global_position
	_play(creak_sound, -4.0)
	await get_tree().create_timer(step_after, false).timeout
	_play(step_sound, 0.0)
	await get_tree().create_timer(lines_after, false).timeout
	Voice.play(lines_heard)
	await get_tree().create_timer(faint_step_after, false).timeout
	_play(step_sound, -12.0)
	await get_tree().create_timer(move_on_after, false).timeout
	if not GameState.has_flag(StoryFlags.GENERATOR_DOOR_TRIED):   # not if he ran on down and is at the door already
		Voice.play(lines_moving_on)


func _play(stream: AudioStream, volume_db: float) -> void:
	if stream:
		_audio.stream = stream
		_audio.volume_db = volume_db
		_audio.play()
