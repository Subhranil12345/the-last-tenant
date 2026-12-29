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
## The title card stays this long before the menu comes back.
const END_CARD_SECONDS := 7.0
const MENU := "res://ui/main_menu.tscn"
var _normal_ambient_energy: float = 0.2
## The saved game he goes on from (SaveGame.read()), or {}; and its place in
## Checkpoints.TABLE, later the last one he reached (-1: none yet).
var _saved: Dictionary = {}
var _checkpoint: int = -1


## Before the level's nodes are ready: doors, lamps and triggers read the
## flags as they start.
func _enter_tree() -> void:
	GameState.reset()
	_saved = SaveGame.take_pending()
	if _saved.is_empty():
		return
	_saved = Checkpoints.brought_up_to_date(_saved)
	_checkpoint = Checkpoints.index_of(_saved.checkpoint as StringName)
	if _checkpoint < 0:
		push_warning("The saved game's checkpoint is not in this level: %s" % _saved.checkpoint)
		_saved = {}
		return
	GameState.night_seconds = _saved.get("night_seconds", 0.0)
	GameState.restore(Checkpoints.flags_for(_checkpoint, _saved.flags as Array[StringName]),
		_saved.items as Array[StringName])


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)
	# This level changes its ambient contribution when the building loses
	# power. Give each instance its own Environment so a replay starts normally.
	if _world_environment.environment:
		_world_environment.environment = _world_environment.environment.duplicate() as Environment
		_normal_ambient_energy = _world_environment.environment.ambient_light_energy
	_tag_furnishings()
	Settings.graphics_changed.connect(_apply_graphics)
	_apply_graphics()
	player.global_transform = _player_start.global_transform
	# His body is seen by 307's TV only. He carries no camcorder in this story.
	var body := $Player/Body as StandInMan
	body.seen_by(CameraLayers.bit(CameraLayers.BODY))
	body.holds_camcorder = false
	if not _saved.is_empty():
		_go_on()
	elif arrival.autostart:
		arrival.start()


## From the saved checkpoint: every beat puts back what it had changed, and he
## stands there, his torch on, as the picture comes up.
func _go_on() -> void:
	var point := Checkpoints.TABLE[_checkpoint]
	player.global_position = (point.at as Vector3) + Vector3.UP * 0.02
	player.rotation = Vector3(0.0, deg_to_rad(point.yaw as float), 0.0)
	if GameState.has_flag(StoryFlags.POWER_OUT) and not GameState.has_flag(StoryFlags.GENERATOR_RUNNING) \
			and _world_environment.environment:
		_world_environment.environment.ambient_light_energy = BLACKOUT_AMBIENT_ENERGY
	GameState.set_objective(point.objective as String)
	for flag in Checkpoints.PASSED:
		if GameState.has_flag(flag):
			(get_node("Building/Doors/" + Checkpoints.PASSED[flag]) as Door).stand_open()
	for beat: Node in find_children("*", "InvestigationBeat", true, false):
		(beat as InvestigationBeat).resume()
	player.flashlight.set_on(true, false)
	Events.screen_fade_requested.emit(true, 0.0)
	Events.screen_fade_requested.emit(false, 1.6)


## The flag's own scene goes on for a line or two (an objective, a second
## flag): saved once it has.
func _save(index: int) -> void:
	if index <= _checkpoint:
		return
	_checkpoint = index
	SaveGame.write(Checkpoints.TABLE[index].flag as StringName, Checkpoints.TABLE[index].place as String)


## The end: nothing to go on from any more, and after the card, the menu.
func _the_end() -> void:
	SaveGame.clear()
	if get_tree().current_scene != self:
		return                          # a test's level
	await get_tree().create_timer(END_CARD_SECONDS, false).timeout
	get_tree().change_scene_to_file(MENU)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if not value:
		return
	var point := Checkpoints.index_of(flag)
	if point >= 0:
		_save.call_deferred(point)
	if flag == StoryFlags.TRAPPED_IN_307:
		_the_end()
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


func _apply_graphics() -> void:
	var env := _world_environment.environment
	env.ssr_enabled = Settings.quality >= Settings.Quality.HIGH
	env.ssao_enabled = Settings.quality >= Settings.Quality.MEDIUM
	# Each split draws the casters again, including the interiors above the street.
	var moon := $Moonlight as DirectionalLight3D
	var ultra := Settings.quality == Settings.Quality.ULTRA
	moon.shadow_caster_mask = 0xFFFFF if ultra else 0xFFFFF & ~CameraLayers.bit(CameraLayers.FURNISHINGS)
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if ultra else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_split_1 = 0.08 if ultra else 0.24
	moon.directional_shadow_max_distance = [28.0, 42.0, 56.0, 72.0][Settings.quality]


## Interior clutter still casts flashlight and lamp shadows. Only move default
## layer meshes, so story-specific visibility and camera masks remain intact.
func _tag_furnishings() -> void:
	var groups := $Building/Flats.find_children("Furniture", "Node3D", true, false)
	groups.append_array([$Building/Furniture307, $Building/Clutter, $Building/Fixtures,
		$Building/Frames, $Building/HouseCables, $Building/Almirahs, $Building/Props])
	for group in groups:
		for child in group.find_children("*", "MeshInstance3D", true, false):
			var mesh := child as MeshInstance3D
			if mesh.layers == 1:
				mesh.layers = CameraLayers.bit(CameraLayers.FURNISHINGS)
