extends Node3D
## Phase 0 sandbox: rehearses Part I scenes 2-3 (power cut, Puja's scream,
## sprint tutorial, forcing 307, the TV, the necklace) to prove the core
## systems before the full building is blocked out.
##
## This script is the "chapter director": generic beats live in StoryTriggers
## in the scene; anything that reacts to story progress lives here.

@onready var player: Player = $Player
@onready var power_cut_audio: AudioStreamPlayer = $PowerCutAudio


func _ready() -> void:
	GameState.reset()
	player.camcorder.available = true          # the camera core is tried out here first (docs/investigation/04)
	GameState.flag_changed.connect(_on_flag_changed)
	# Let the HUD finish its first frame before the objective fades in.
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
