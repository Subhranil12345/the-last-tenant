extends Node3D
## Part I (greybox): the opening street (Scene 0) and Maya's building
## (Scenes 1-12) as ONE seamless space. Chapter director: generic beats are
## StoryTriggers / props inside the sub-scenes; the prologue (stroll, Puja's
## message) is the Prologue node; reactions to story progress live here.
##
## Implemented: Scene 0 (street, stroll, message), Scenes 1-3 (arrival ->
## necklace). Next: Scenes 4-12 once the open story decisions are made.

@onready var player: Player = $Player
@onready var power_cut_audio: AudioStreamPlayer = $PowerCutAudio
@onready var prologue: Prologue = $Prologue
@onready var _player_start: Marker3D = $Street/PlayerStart


func _ready() -> void:
	GameState.reset()
	GameState.flag_changed.connect(_on_flag_changed)
	player.global_transform = _player_start.global_transform
	if prologue.autostart:
		prologue.start()


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if not value:
		return
	if flag == StoryFlags.POWER_OUT:
		if power_cut_audio.stream:
			power_cut_audio.play()
	elif flag == StoryFlags.HAS_NECKLACE:
		GameState.set_objective("Find a way to restore the power")
