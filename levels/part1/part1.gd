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
@onready var _world_environment: WorldEnvironment = $WorldEnvironment

const BLACKOUT_AMBIENT_ENERGY := 0.035
var _normal_ambient_energy: float = 0.2


func _ready() -> void:
	GameState.reset()
	GameState.flag_changed.connect(_on_flag_changed)
	# This level changes its ambient contribution when the building loses
	# power. Give each instance its own Environment so a replay starts normally.
	if _world_environment.environment:
		_world_environment.environment = _world_environment.environment.duplicate() as Environment
		_normal_ambient_energy = _world_environment.environment.ambient_light_energy
	player.global_transform = _player_start.global_transform
	# His body is seen by 307's TV only. He carries no camcorder in this story.
	var body := $Player/Body as StandInMan
	body.seen_by(CameraLayers.bit(CameraLayers.BODY))
	body.holds_camcorder = false
	if arrival.autostart:
		arrival.start()


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if not value:
		return
	if flag == StoryFlags.POWER_OUT and power_cut_audio.stream:
		power_cut_audio.play()
	if flag == StoryFlags.POWER_OUT:
		if _world_environment.environment:
			_world_environment.environment.ambient_light_energy = BLACKOUT_AMBIENT_ENERGY
		# His phone's torch stays his light all night (owner, 18 Dec 2026: the
		# switch to a spare torch at the power cut was "weird"): it only
		# stutters as the building goes dark round it.
		player.flashlight.flicker(0.8)
	elif flag == StoryFlags.GENERATOR_RUNNING and _world_environment.environment:
		_world_environment.environment.ambient_light_energy = _normal_ambient_energy
