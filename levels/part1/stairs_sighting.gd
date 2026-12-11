class_name StairsSighting
extends Node
## Scene 2, on the way in: something draws him down the ground floor's
## corridor before he goes up, and when he turns round at its end a woman's
## silhouette goes up the stairs (owner, 5 Dec 2026: "We have to think of
## something in the ground floor such that when the player enters Shanti Niwas
## for the first time they go check the ground floor corridor first ... and
## when they go to the end of the corridor for that purpose and turn around
## they see that Maya just walks up the stairs in a eery creepy manner like a
## silhouette"). [PROPOSED: the lure.]
##
##   lure      He calls "Hello?" in the empty lobby (LobbyHello sets
##             lobby_called_out). A moment later, from the far end of the
##             ground floor's corridor, two slow bare footsteps and a door
##             pulled shut (`lure_from`: a flat door there, which turns out to
##             be padlocked from outside), captioned: corridor_sound_heard.
##             The dying tube at that end flickers (gen_building FLOOR_LIGHTS).
##   sighting  Once he has been to the corridor's end (trigger CorridorEnd:
##             corridor_end_reached) and looks back along it toward the
##             stairs: figure_on_stairs. She comes out of the lobby across the
##             lit landing, a dark shape, stops at the foot of the stairs and
##             turns to him, swaying, then goes up the first flight and is
##             gone. Slow, barefoot, silent but for faint steps.
## Before the power cut only (the stairs cut it): then it never happens. It is
## optional, never takes control away, never blocks the way. She is not named
## and nothing identifies her (Puja's call does that, Scene 11); first sight
## of her is the least clear (docs/part1_revised_design_2026-12-04.md, 3).

@export var ghost: MayaGhost
@export var player: Player
## The compound gate behind him, which slams after he steps inside.
@export var compound_gate: Door
## Where the lure's sounds come from: the door at the corridor's far end.
@export var lure_from: Node3D
## Story/Sighting/Path*: where she walks, in order (out of the lobby, the foot
## of the stairs, up the first flight to the half-landing).
@export var path: Array[Marker3D] = []
## Index in `path` where she stops and turns to him.
@export var turn_at: int = 1
## The landing's lamp: it stutters while she stands there facing him.
@export var landing_light: PoweredLight

@export_group("Sounds")
@export var lure_steps: Array[AudioStream] = []
@export var lure_door_sound: AudioStream
## The caption for the lure, shown as it sounds.
@export var lure_caption: Array[DialogueLine] = []
## Her own steps as she walks, faint.
@export var steps: Array[AudioStream] = []

@export_group("Timing")
## From the end of his "Hello?" to the first footstep.
@export var lure_after: float = 1.6
@export var lure_step_gap: float = 0.75
## How far he must be looking back along the corridor (the cosine of the angle
## off straight west) for her to come.
@export var look_back: float = 0.8
@export var walk_speed: float = 0.55
## The Walk animation's speed: slow and heavy.
@export var walk_animation_speed: float = 0.6
@export var turn_seconds: float = 1.8

@export_group("When")
## The flag that arms it: from then on, looking back along the ground floor's
## corridor sets it walking. (Owner, 5 Dec 2026: "remove the walking scene in
## the beginning try and put it somewhere else in the story": The
## Investigation arms it in Scene 12, when the gate puts him back inside at
## the corridor's far end: back_inside.)
@export var arm_flag: StringName = StoryFlags.CORRIDOR_END_REACHED
## The flag that cancels it (empty: nothing does).
@export var cancel_flag: StringName = StoryFlags.POWER_OUT

## The dark she is drawn in: her surfaces keep their shapes (the hair's
## alpha) but lose their colour.
const SILHOUETTE := Color(0.012, 0.012, 0.015)

var is_walking: bool = false
var _armed: bool = false
var _gate_slammed: bool = false
var _audio: AudioStreamPlayer3D
var _her_steps: AudioStreamPlayer3D
var _overrides: Array = []            # [mesh, surface, previous override]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.unit_size = 10.0                       # carried down the corridor and round into the lobby
	add_child(_audio)
	_her_steps = AudioStreamPlayer3D.new()
	_her_steps.bus = &"SFX"
	_her_steps.unit_size = 6.0                    # faint from the corridor's end, rising up the stairwell
	add_child(_her_steps)
	set_process(false)
	GameState.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if not value:
		return
	if flag == StoryFlags.LOBBY_CALLED_OUT:
		_slam_gate_after_entry()
		_lure()
	elif flag == arm_flag and not GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS):
		_armed = true
		set_process(true)
	elif flag == cancel_flag and not cancel_flag.is_empty():
		_armed = false
		set_process(false)
		if is_walking:
			_gone()


func _slam_gate_after_entry() -> void:
	if _gate_slammed or compound_gate == null:
		return
	_gate_slammed = true
	await get_tree().process_frame
	if Voice.is_playing:
		await Voice.sequence_finished
	await get_tree().create_timer(0.3, false).timeout
	# This catches his eye and shuts the steel gate, but leaves it unlocked for
	# the Scene 12 loop back through the yard.
	compound_gate.slam_shut(false, true)
	if Settings.subtitles_enabled:
		Events.subtitle_shown.emit("", "[The gate slams shut behind you. A chain swings.]", 2.8)


## Bare footsteps and a door shutting at the far end of the corridor.
func _lure() -> void:
	await get_tree().process_frame             # the trigger sets the flag, then starts his line
	if Voice.is_playing:
		await Voice.sequence_finished
	await get_tree().create_timer(lure_after, false).timeout
	if GameState.has_flag(StoryFlags.POWER_OUT):
		return
	_audio.global_position = lure_from.global_position + Vector3.UP * 1.2
	for step in lure_steps:
		_play(_audio, step, -4.0)
		await get_tree().create_timer(lure_step_gap, false).timeout
	_play(_audio, lure_door_sound, 0.0)
	GameState.set_flag(StoryFlags.CORRIDOR_SOUND_HEARD)
	Voice.play(lure_caption)


func _process(_delta: float) -> void:
	if not _armed or player.is_input_locked():
		return
	if _looks_back_along_corridor():
		_armed = false
		set_process(false)
		_walk()


## In the ground floor's corridor, beyond the stairs, facing them.
func is_looking_back() -> bool:
	return _looks_back_along_corridor()


func _looks_back_along_corridor() -> bool:
	var at := player.global_position
	if absf(at.y) > 0.5 or at.x < 8.0 or at.z < -1.6 or at.z > 0.0:
		return false
	var facing := -player.camera.global_basis.z
	return facing.dot(Vector3.LEFT) >= look_back


func _walk() -> void:
	is_walking = true
	GameState.set_flag(StoryFlags.FIGURE_ON_STAIRS)
	ghost.appear(path[0].global_position, path[1].global_position)
	_darken(true)
	_set_speed(walk_animation_speed)
	ghost.play(&"Walk")
	for i in range(1, path.size()):
		if not await _walk_to(path[i].global_position):
			return
		if i == turn_at:
			# She stops at the foot of the stairs and turns to him, swaying.
			ghost.face(player.global_position)
			_set_speed(1.0)
			ghost.play(&"Idle")
			if landing_light:
				landing_light.burst(turn_seconds * 0.7)
			await get_tree().create_timer(turn_seconds, false).timeout
			if not is_walking:
				return
			_set_speed(walk_animation_speed)
			ghost.play(&"Walk")
	_gone()


## Steps her toward `target` at walk_speed, on the ground (up the flight's
## ramp). False if she was taken away on the way.
func _walk_to(target: Vector3) -> bool:
	var step_timer := 0.0
	while is_walking:
		var at := ghost.global_position
		var to := Vector3(target.x - at.x, 0.0, target.z - at.z)
		if to.length() < 0.05:
			return true
		var delta := get_process_delta_time()
		await get_tree().process_frame
		if not is_walking:
			return false
		var next := at + to.normalized() * minf(walk_speed * delta, to.length())
		next.y = _ground(next, at.y, target.y)
		ghost.global_position = next
		ghost.face(next + to)
		step_timer -= delta
		if step_timer <= 0.0 and not steps.is_empty():
			step_timer = 0.8
			_her_steps.global_position = next
			_play(_her_steps, steps[_rng.randi_range(0, steps.size() - 1)], -4.0)
	return false


func _ground(p: Vector3, from_y: float, target_y: float) -> float:
	var top := maxf(from_y, target_y) + 0.75
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, minf(from_y, target_y) - 0.5, p.z), 1)
	query.exclude = [player.get_rid()]
	var hit := ghost.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit.position as Vector3).y if not hit.is_empty() else from_y


func _gone() -> void:
	is_walking = false
	_set_speed(1.0)
	ghost.vanish()
	_darken(false)


## Draws her as a dark shape, or gives her back her own surfaces.
func _darken(on: bool) -> void:
	if not on:
		for entry: Array in _overrides:
			(entry[0] as MeshInstance3D).set_surface_override_material(entry[1], entry[2])
		_overrides.clear()
		return
	for mesh: MeshInstance3D in ghost.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var own := mesh.get_active_material(i)
			var dark: BaseMaterial3D
			if own is BaseMaterial3D:
				dark = (own as BaseMaterial3D).duplicate() as BaseMaterial3D
			else:
				dark = StandardMaterial3D.new()
			dark.albedo_color = SILHOUETTE
			dark.metallic = 0.0
			dark.metallic_specular = 0.0
			dark.roughness = 1.0
			dark.emission_enabled = false
			dark.rim_enabled = false
			dark.normal_enabled = false
			_overrides.append([mesh, i, mesh.get_surface_override_material(i)])
			mesh.set_surface_override_material(i, dark)


func _set_speed(scale: float) -> void:
	for anim: AnimationPlayer in ghost.find_children("*", "AnimationPlayer", true, false):
		anim.speed_scale = scale


func _play(audio: AudioStreamPlayer3D, stream: AudioStream, volume_db: float) -> void:
	if stream:
		audio.stream = stream
		audio.volume_db = volume_db
		audio.pitch_scale = _rng.randf_range(0.95, 1.05)
		audio.play()
