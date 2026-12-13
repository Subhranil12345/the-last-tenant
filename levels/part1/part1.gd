extends Node3D
## Part I, The Investigation (story bible v1.0; screenplay
## docs/investigation/02 v2, owner approved 5 Dec 2026): the street (Scene 0)
## and Shanti Niwas (Scenes 1-12) as ONE seamless space. Chapter director:
## generic beats are StoryTriggers and props inside the sub-scenes
## (Building/Investigation, Building/Triggers); each scene's beats are a node
## here (levels/part1/investigation/*.gd); this starts the arrival and keeps
## what belongs to the whole night.
##
## The Puja story this replaced is tagged part1-puja-story in Git.

@onready var player: Player = $Player
@onready var power_cut_audio: AudioStreamPlayer = $PowerCutAudio
@onready var arrival: Arrival = $Arrival
@onready var _player_start: Marker3D = $Street/PlayerStart


func _ready() -> void:
	GameState.reset()
	GameState.flag_changed.connect(_on_flag_changed)
	player.global_transform = _player_start.global_transform
	# His body is seen by 307's TV only, never by his eyes or his camera.
	($Player/Body as StandInMan).seen_by(CameraLayers.bit(CameraLayers.BODY))
	if arrival.autostart:
		arrival.start()


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if not value:
		return
	if flag == StoryFlags.LOBBY_ENTERED:
		($Player/Body as StandInMan).holds_camcorder = false
	if flag == StoryFlags.POWER_OUT and power_cut_audio.stream:
		power_cut_audio.play()
	if flag == StoryFlags.POWER_OUT:
		($Phone as Phone).power_down()
		player.switch_to_spare_torch()
