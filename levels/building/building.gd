extends Node3D
## Part I building (Phase 1 greybox). Chapter director: generic beats are
## StoryTriggers / props in the scene; reactions to story progress live here.
##
## Implemented so far: Scenes 1-3 (arrival, lobby, lift + power cut, scream,
## forcing 307, the radio, the necklace). Scenes 4-12 follow once the open
## story decisions are made (blood trail payoff, Scene 5 continuity, chase).

@onready var player: Player = $Player
@onready var power_cut_audio: AudioStreamPlayer = $PowerCutAudio


func _ready() -> void:
	GameState.reset()
	GameState.flag_changed.connect(_on_flag_changed)
	await get_tree().create_timer(1.0, false).timeout
	GameState.set_objective("Find apartment 307")


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if not value:
		return
	if flag == StoryFlags.POWER_OUT:
		if power_cut_audio.stream:
			power_cut_audio.play()
	elif flag == StoryFlags.HAS_NECKLACE:
		GameState.set_objective("Find a way to restore the power")
