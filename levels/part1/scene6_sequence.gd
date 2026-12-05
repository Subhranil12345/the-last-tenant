class_name Scene6Sequence
extends Node
## From the locked generator room to the guard's keys and the chase (owner,
## 3 Dec 2026; this changes the script's Scenes 6, 7 and 9, see
## docs/story_change_2026-12-03.md):
##   1. In the basement the generator-room door is locked (the door's own lines,
##      script Scene 6) -> generator_door_tried: "Find the generator-room key".
##   2. A sticky note on that door: the key is with the security guard
##      (key_note_read once he has read it; his body is at the desk from then
##      on, the GuardBody FlagReveal): "Find the security guard".
##   3. Back at the desk by the entrance (trigger GuardFound -> guard_found): the
##      guard is in his chair, dead. He gasps and looks at him; outside, the
##      compound gate slams shut and locks (gate_locked) and he spins toward the
##      bang; his breathing goes, and he says so. "Take the guard's keys". Tried
##      later, the gate says the script's Scene 7 lines. THE CHECKPOINT.
##   4. He takes the key ring off the guard's belt (has_generator_key): the
##      battery emergency lamps come on red, dead ones too, from the far end of
##      the ground floor's corridor toward him (lights_red; owner, 4 Dec 2026:
##      only the emergency lamps, never the mains ones), a woman's manic laughter, and
##      Maya's ghost comes running out of the ground floor's corridor at him
##      (chase_started; levels/part1/chase.gd). His sight swims, he pants. "Run!
##      Hide somewhere!"
##   5. Steel almirahs stand in the basement by the generator room. Hidden in
##      one, he waits while she opens two of the five: if not his, she goes back
##      out and shuts the basement door behind her (chase_survived): "Get to the
##      generator room" [Scene 10, not built yet]. If she catches him, or opens
##      his, he dies: black, and he is back at the guard, keys on the belt,
##      lights as they were (the checkpoint).
## Lines marked DRAFT in levels/part1/part1.tscn are not in the script: they
## wait for the owner's dialogue review. Sounds are placeholders
## (tools/audio/gen_scene6_sfx.py).

const LOCK := &"scene6"

@export var player: Player
@export var generator_door: Door
@export var note_item_id: StringName = &"sticky_note_generator_key"
@export var guard: DeadGuard
## The compound gate, standing ajar since he came in: it slams when he finds the guard.
@export var compound_gate: Door
@export var ghost: MayaGhost
@export var chase: Chase
@export var basement_door: Door
@export var almirahs: Node3D
## The garbage drum (Building/Drums), reset with the almirahs.
@export var drums: Node3D

@export_group("Sounds")
@export var gasp_sound: AudioStream
## A loop: his breathing when he finds the guard.
@export var breath_sound: AudioStream
@export var lights_sound: AudioStream
@export var laugh_sound: AudioStream
## A loop: his panting in the red light.
@export var pant_sound: AudioStream

@export_group("Lines")
@export var lines_after_note: Array[DialogueLine] = []
@export var lines_guard: Array[DialogueLine] = []
@export var lines_after_escape: Array[DialogueLine] = []

@export_group("Timing")
@export var blur_amount: float = 0.85
## The blur while he runs: he has to see where he is going.
@export var chase_blur: float = 0.35
@export var restart_black_seconds: float = 2.5

## Times he has died in the chase.
var deaths: int = 0

var _gasp: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _lights: AudioStreamPlayer
var _pant: AudioStreamPlayer
var _laugh: AudioStreamPlayer3D
var _checkpoint := Transform3D()
var _checkpoint_pitch: float = 0.0


func _ready() -> void:
	_gasp = _player_for(gasp_sound)
	_breath = _player_for(breath_sound)
	_lights = _player_for(lights_sound)
	_pant = _player_for(pant_sound)
	for loop: AudioStream in [breath_sound, pant_sound, laugh_sound]:
		if loop is AudioStreamWAV:
			var wav := loop as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_laugh = AudioStreamPlayer3D.new()                   # her laughter comes with her
	_laugh.bus = &"SFX"
	_laugh.unit_size = 14.0
	_laugh.max_db = 4.0
	_laugh.stream = laugh_sound
	ghost.add_child(_laugh)
	_laugh.position = Vector3.UP * 1.5
	if generator_door:
		generator_door.locked_attempted.connect(_on_generator_door_locked)
	Events.inspect_ended.connect(_on_inspect_ended)
	GameState.flag_changed.connect(_on_flag_changed)
	chase.caught.connect(_on_caught)
	chase.escaped.connect(_on_escaped)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if not value:
		return
	if flag == StoryFlags.GUARD_FOUND:
		_find_guard()
	elif flag == StoryFlags.HAS_GENERATOR_KEY:
		_lights_go_red()


## 1: locked. The door says its lines itself.
func _on_generator_door_locked() -> void:
	GameState.set_flag(StoryFlags.GENERATOR_DOOR_TRIED)
	if not GameState.has_flag(StoryFlags.KEY_NOTE_READ):
		GameState.set_objective("Find the generator-room key")


## 2: the note, read and stuck back.
func _on_inspect_ended(item: ItemData) -> void:
	if item and item.id == note_item_id and not GameState.has_flag(StoryFlags.KEY_NOTE_READ):
		GameState.set_flag(StoryFlags.KEY_NOTE_READ)
		Voice.play(lines_after_note)
		GameState.set_objective("Find the security guard")


## 3: the guard, dead in his chair; the gate slams. Then the checkpoint.
func _find_guard() -> void:
	player.lock_input(LOCK)
	_gasp.play()
	player.add_trauma(0.35)
	await player.look_toward(guard.face_position(), 0.9)
	_breath.volume_db = -6.0
	_breath.play()
	await get_tree().create_timer(1.1, false).timeout
	if compound_gate:
		compound_gate.slam_shut(true, false)            # out there, by the road: he finds out it is locked by trying it
		GameState.set_flag(StoryFlags.GATE_LOCKED)
		player.add_trauma(0.45)
		await get_tree().create_timer(0.12, false).timeout
		await player.look_toward(compound_gate.global_position + Vector3.UP * 1.2, 0.45)
		await get_tree().create_timer(1.0, false).timeout
	player.unlock_input(LOCK)
	_checkpoint = player.global_transform
	_checkpoint_pitch = player.head.rotation.x
	Voice.play(lines_guard, true)
	GameState.set_objective("Take the guard's keys")
	await get_tree().create_timer(9.0, false).timeout
	if not GameState.has_flag(StoryFlags.HAS_GENERATOR_KEY):
		create_tween().tween_property(_breath, "volume_db", -40.0, 4.0)


## 4: the keys taken, the red light, the laughter: she comes.
func _lights_go_red() -> void:
	_breath.stop()
	Voice.stop()                                         # whatever he was saying, he stops
	player.lock_input(LOCK)
	GameState.set_flag(StoryFlags.LIGHTS_RED)            # the emergency lamps turn red, one after another
	_lights.play()
	Events.flashlight_flicker_requested.emit(0.5)
	player.add_trauma(0.3)
	await get_tree().create_timer(0.7, false).timeout
	GameState.set_flag(StoryFlags.CHASE_STARTED)
	chase.start()
	_laugh.volume_db = 0.0
	_laugh.play()
	Events.screen_blur_requested.emit(blur_amount, 1.0)
	_pant.volume_db = -3.0
	_pant.play()
	await player.look_toward(chase.start_marker.global_position + Vector3.UP * 1.4, 0.8)   # down the corridor: her
	await get_tree().create_timer(0.5, false).timeout
	player.unlock_input(LOCK)
	GameState.set_objective("Run! Hide somewhere!")
	Events.screen_blur_requested.emit(chase_blur, 2.5)


## 5: she opened two almirahs, not his, and went.
func _on_escaped() -> void:
	create_tween().tween_property(_laugh, "volume_db", -40.0, 1.5)
	GameState.set_flag(StoryFlags.CHASE_SURVIVED)
	await get_tree().create_timer(2.0, false).timeout
	_laugh.stop()
	Voice.play(lines_after_escape)
	GameState.set_objective("Get to the generator room")
	if generator_door:
		generator_door.locked_prompt = "Unlock [the generator room: Scene 10, not built yet]"
		generator_door.interactable.prompt = generator_door.locked_prompt
	Events.screen_blur_requested.emit(0.0, 6.0)
	var fade := create_tween()
	fade.tween_property(_pant, "volume_db", -40.0, 8.0)
	fade.tween_callback(_pant.stop)


## She has him: at his face, black, and back to the checkpoint.
func _on_caught() -> void:
	deaths += 1
	player.lock_input(LOCK)
	ghost.reached.connect(_on_killed, CONNECT_ONE_SHOT)
	ghost.pounce(ghost.global_position, player.camera, 0.45)


func _on_killed() -> void:
	player.add_trauma(1.0)
	Events.screen_fade_requested.emit(true, 0.0)
	chase.stop()
	_laugh.stop()
	_pant.stop()
	_breath.stop()
	Voice.stop()
	await get_tree().create_timer(restart_black_seconds, false).timeout
	_restart_from_checkpoint()


## Back at the guard, as he was when the gate slammed: the keys on the belt,
## the lamps as they were, the almirahs shut, the basement door open.
func _restart_from_checkpoint() -> void:
	for flag: StringName in [StoryFlags.HAS_GENERATOR_KEY, StoryFlags.LIGHTS_RED, StoryFlags.CHASE_STARTED]:
		GameState.set_flag(flag, false)
	GameState.remove_item(&"generator_key")
	guard.respawn_keys()
	for group: Node3D in [almirahs, drums]:
		for node: Node in group.get_children() if group else []:
			if node is HidingSpot:
				(node as HidingSpot).reset()
	if basement_door and not basement_door.is_open:
		basement_door.open()
	if generator_door:
		generator_door.locked_prompt = "Locked"
		generator_door.interactable.prompt = "Locked"
	player.global_transform = _checkpoint
	player.head.rotation = Vector3(_checkpoint_pitch, 0.0, 0.0)
	player.velocity = Vector3.ZERO
	Events.screen_blur_requested.emit(0.0, 0.0)
	await get_tree().create_timer(0.4, false).timeout
	Events.screen_fade_requested.emit(false, 2.0)
	player.unlock_input(LOCK)
	GameState.set_objective("Take the guard's keys")


func _player_for(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = &"SFX"
	add_child(p)
	return p
