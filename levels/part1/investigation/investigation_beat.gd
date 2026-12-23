class_name InvestigationBeat
extends Node
## Shared by the beats of The Investigation (story bible v1.0, screenplay
## docs/investigation/02 v2; owner approved 5 Dec 2026). Each scene's script
## extends it: they reach the building's markers (Building/Investigation/
## Marks), play sounds that the camcorder's microphone hears too, and show
## captions, hints, lines and objectives.

## A reveal outside the Occupant's state machine, timed to when he notices it.
signal sighting

@export var player: Player
## Building/Investigation/Marks: where the figures stand and clips are filmed.
@export var marks: Node3D


## A saved game: the flags are back, every node is ready and he stands at his
## checkpoint (part1.gd). Puts what this beat's scenes changed as they left it,
## without a sound, and takes up what it was waiting for. No flag is set here.
func resume() -> void:
	pass


func camcorder() -> Camcorder:
	return player.camcorder


func mark(name: StringName) -> Marker3D:
	return marks.get_node(NodePath(name)) as Marker3D


## Plays `stream` at `at` (unless `tape_only`: then only a recording running
## now keeps it), and lets the camcorder hear it. Returns the player, or null.
func sound(stream: AudioStream, at: Vector3, volume_db: float = 0.0, tape_only: bool = false,
		unit_size: float = 6.0) -> AudioStreamPlayer3D:
	if stream == null:
		return null
	camcorder().hear(stream, at, volume_db)
	if tape_only:
		return null
	var audio := AudioStreamPlayer3D.new()
	audio.bus = &"SFX"
	audio.stream = stream
	audio.volume_db = volume_db
	audio.unit_size = unit_size
	audio.max_distance = 60.0
	add_child(audio)
	audio.global_position = at
	audio.play()
	audio.finished.connect(audio.queue_free)
	return audio


func caption(text: String, seconds: float = 2.5) -> void:
	if Settings.subtitles_enabled:
		Events.subtitle_shown.emit("", text, seconds)


func hint(text: String, seconds: float = 5.0) -> void:
	Events.tutorial_prompt_shown.emit(InputHints.format(text), seconds)


func say(lines: Array[DialogueLine]) -> void:
	if lines.is_empty():
		return
	Voice.play(lines)
	await Voice.sequence_finished


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


func objective(text: String) -> void:
	GameState.set_objective(text)


## The game shows him something: his hands off the keys, bars over and under the
## picture. `reason` is the one lock_input() is given.
func cutscene(on: bool, reason: StringName, seconds: float = 0.6) -> void:
	if on:
		player.lock_input(reason)
		player.velocity = Vector3.ZERO
	else:
		player.unlock_input(reason)
	Events.letterbox_requested.emit(on, seconds)


func has(flag: StringName) -> bool:
	return GameState.has_flag(flag)


func flag(name: StringName) -> void:
	GameState.set_flag(name)


## Waits until `flag` is set (now or later).
func until_flag(name: StringName) -> void:
	while not GameState.has_flag(name):
		await GameState.flag_changed


## Waits until `test` is true, checking every frame (false once `seconds` pass).
func until(test: Callable, seconds: float = INF) -> bool:
	var left := seconds
	while not test.call():
		await get_tree().process_frame
		left -= get_process_delta_time()
		if left <= 0.0:
			return false
	return true


## Puts every mesh under `node` on `layers` (CameraLayers bits). Seen only by
## some cameras, it casts no shadow.
static func show_to(node: Node, layers: int) -> void:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = layers
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if layers == 1 \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Takes a figure away the way the brief wants it gone (owner, 13 Dec 2026:
## "the ghost just stands there after the scare ... we always need to keep the
## hint of mystery"): at once if he is not looking at it; if he is, at the
## next falter of his light, within `seconds`. Never left standing in plain
## view once its scare is over.
func gone(figure: MayaGhost, seconds: float = 1.2) -> void:
	if figure == null or not figure.visible:
		return
	var head := figure.global_position + Vector3.UP * 1.3
	await until(func() -> bool: return not figure.visible or looking_at(head) < 0.55, seconds)
	if figure.visible and looking_at(head) >= 0.55:
		Events.flashlight_flicker_requested.emit(0.45)
		await wait(0.15)
	figure.vanish()


## How much he is looking toward `point` (1 straight at it, -1 away).
func looking_at(point: Vector3) -> float:
	var eye := player.camera.global_transform
	return (-eye.basis.z).dot((point - eye.origin).normalized())


## Nothing solid between his eyes and `point` (the world layer), but what
## `exclude` names (the thing he is looking at, if it is itself solid).
## Facing something through a wall is not seeing it.
func in_sight(point: Vector3, exclude: Array[RID] = []) -> bool:
	var eye := player.camera.global_position
	var query := PhysicsRayQueryParameters3D.create(eye, point, 1)
	var skip: Array[RID] = [player.get_rid()]
	skip.append_array(exclude)
	query.exclude = skip
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
