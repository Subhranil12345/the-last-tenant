class_name Scene4Sequence
extends Node
## From leaving 307 to coming to in flat 103 (owner, 3 Dec 2026; this replaces
## the order of the script's Scenes 4 to 6, see docs/story_change_2026-12-03.md):
##   1. He steps out of 307 with the necklace (trigger Leaving307 sets left_307):
##      the door slams shut behind him.
##   2. He turns to it on his own, gasping.
##   3. The blood trail appears (blood_trail_revealed: the Blood FlagReveal shows
##      it mid torch-stutter); he is scared for Puja.
##   4. At the 3rd-floor lift gate: no power ("Still no power...", the gate's own
##      line) -> lift_dead_seen.
##   5. Going down, on the landing between the 2nd and 1st floors (trigger
##      StairsGhost sets ghost_pounced), Maya's ghost rushes up the flight at
##      him. He faints: black.
##   6. He comes to on the floor of flat 103 (woke_in_103), dizzy, and gets up
##      slowly as it clears. A residents' circular there says the generator is
##      in the basement (generator_clue_read whenever he looks at it). 103
##      stands open from the start, so he may have read it on the way up: that
##      read plays no line and leaves the objective alone. Owner, 4 Dec 2026:
##      on coming to, read already: one recall line, "Go down to the
##      basement". Not yet: "Find clues in room 103", and reading it then says
##      "Of course. Basement." The objective moves on either way; no line twice.
## Lines marked DRAFT in levels/part1/part1.tscn are not in the script: they
## wait for the owner's dialogue review. Sounds are placeholders.

const LOCK := &"scene4"

@export var player: Player
@export var door_307: Door
## The 3rd floor's lift gate.
@export var lift_gate: LiftGate
@export var ghost: MayaGhost
## Where she comes from: the foot of the flight he is about to go down.
@export var ghost_start: Marker3D
## Where he stands when she comes: the head of that flight (he stumbles there).
@export var ghost_watch: Marker3D
## Where he comes to, in 103 (facing the way he looks when he gets up).
@export var wake_point: Marker3D
## 103's door: whoever brought him in left it wide open. (It stands ajar into
## the room; walking into it from inside swung it into him, and it shoved him
## in behind its leaf.)
@export var door_103: Door
@export var notice_item_id: StringName = &"notice_generator_flat_103"

@export_group("Sounds")
@export var slam_sound: AudioStream
@export var gasp_sound: AudioStream
## A loop: his breathing after the blood.
@export var breath_sound: AudioStream
## The ringing in his ears in the dark, and as he comes to.
@export var ring_sound: AudioStream

@export_group("Lines")
@export var lines_after_blood: Array[DialogueLine] = []
@export var lines_after_lift: Array[DialogueLine] = []
@export var lines_waking: Array[DialogueLine] = []
@export var lines_after_notice: Array[DialogueLine] = []
## On coming to in 103, if he read the circular on the way up.
@export var lines_recall: Array[DialogueLine] = []

@export_group("Timing")
@export var turn_seconds: float = 0.7
@export var pounce_seconds: float = 0.8
@export var black_seconds: float = 4.5
## Fading in from black (owner, 3 Dec 2026: "a little slower ... he is kinda
## dizzy and it gets better while he gets on his feet").
@export var fade_in_seconds: float = 4.5
## Lying there, coming round, before he starts to get up.
@export var lie_seconds: float = 3.0
@export var wake_seconds: float = 6.0

var _slam: AudioStreamPlayer
var _gasp: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _ring: AudioStreamPlayer


func _ready() -> void:
	_slam = _player_for(slam_sound)
	_gasp = _player_for(gasp_sound)
	_breath = _player_for(breath_sound)
	_ring = _player_for(ring_sound)
	if breath_sound is AudioStreamWAV:                         # the breathing loops
		var wav := breath_sound as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	GameState.flag_changed.connect(_on_flag_changed)
	if lift_gate:
		lift_gate.tried.connect(_on_lift_tried)
	Events.inspect_ended.connect(_on_inspect_ended)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if not value:
		return
	if flag == StoryFlags.LEFT_307:
		_door_slams()
	elif flag == StoryFlags.GHOST_POUNCED:
		_ghost_on_the_stairs()


## 1-3: the slam, the turn, the blood.
func _door_slams() -> void:
	player.lock_input(LOCK)
	door_307.slam_shut(false)
	_slam.play()
	player.add_trauma(0.6)
	await get_tree().create_timer(0.2, false).timeout
	_gasp.play()
	await player.look_toward(_door_centre(), turn_seconds)
	await get_tree().create_timer(0.6, false).timeout
	GameState.set_flag(StoryFlags.BLOOD_TRAIL_REVEALED)        # the trail, mid torch-stutter
	_breath.volume_db = -4.0
	_breath.play()
	player.add_trauma(0.25)
	await get_tree().create_timer(1.0, false).timeout
	player.unlock_input(LOCK)
	Voice.play(lines_after_blood, true)
	await get_tree().create_timer(7.0, false).timeout
	create_tween().tween_property(_breath, "volume_db", -40.0, 4.0)


## 4: the lift. The gate says its own line; this notes that he has seen it.
func _on_lift_tried(_count: int) -> void:
	if GameState.has_flag(StoryFlags.BLOOD_TRAIL_REVEALED) and not GameState.has_flag(StoryFlags.LIFT_DEAD_SEEN):
		GameState.set_flag(StoryFlags.LIFT_DEAD_SEEN)
		Voice.play(lines_after_lift)


## 5-6: the ghost, the faint, 103.
func _ghost_on_the_stairs() -> void:
	player.lock_input(LOCK)
	var camera := player.camera
	if ghost_watch:                                            # a stumbling step to the top of the flight
		var step := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		step.tween_property(player, "global_position", Vector3(ghost_watch.global_position.x,
			player.global_position.y, ghost_watch.global_position.z), 0.3)
	await player.look_toward(ghost_start.global_position + Vector3.UP * 1.4, 0.35)
	ghost.reached.connect(_on_ghost_reached, CONNECT_ONE_SHOT)
	player.add_trauma(0.4)
	ghost.pounce(ghost_start.global_position, camera, pounce_seconds)


func _on_ghost_reached() -> void:
	player.add_trauma(1.0)
	Events.screen_fade_requested.emit(true, 0.0)               # gone, like a light switched off
	Events.flashlight_flicker_requested.emit(0.1)
	ghost.vanish()
	_breath.stop()
	await get_tree().create_timer(0.6, false).timeout
	_ring.volume_db = -6.0
	_ring.play()
	# Where he comes to. Moved while the screen is black.
	player.global_transform = wake_point.global_transform
	player.velocity = Vector3.ZERO
	player.lie_down()
	if door_103 and (not door_103.is_open or door_103.is_ajar):
		door_103.open()
	GameState.set_flag(StoryFlags.WOKE_IN_103)
	await get_tree().create_timer(black_seconds, false).timeout
	# He comes round dizzy: the view swims and sways, and clears as he gets up.
	Events.screen_blur_requested.emit(1.0, 0.0)
	player.set_dizzy(1.0, 0.0)
	Events.screen_fade_requested.emit(false, fade_in_seconds)
	create_tween().tween_property(_ring, "volume_db", -40.0, 7.0)
	Voice.play(lines_waking, true)
	Events.screen_blur_requested.emit(0.65, fade_in_seconds + lie_seconds)
	await get_tree().create_timer(fade_in_seconds * 0.6 + lie_seconds, false).timeout
	Events.screen_blur_requested.emit(0.0, wake_seconds)
	player.set_dizzy(0.15, wake_seconds)
	await player.get_up(wake_seconds)
	player.set_dizzy(0.0, 3.0)
	player.unlock_input(LOCK)
	if GameState.has_flag(StoryFlags.GENERATOR_CLUE_READ):    # read on the way up: he remembers it
		_to_the_basement(lines_recall)
	else:
		GameState.set_objective("Find clues in room 103")


## 6: the circular, looked at and put back. The first read is remembered.
## Before he comes to in 103 that is all: he is racing to the scream. After,
## it sends him down. (He cannot read it while he lies there: his input is
## locked, and with it the interactor.)
func _on_inspect_ended(item: ItemData) -> void:
	if not item or item.id != notice_item_id or GameState.has_flag(StoryFlags.GENERATOR_CLUE_READ):
		return
	GameState.set_flag(StoryFlags.GENERATOR_CLUE_READ)
	if GameState.has_flag(StoryFlags.WOKE_IN_103):
		_to_the_basement(lines_after_notice)


func _to_the_basement(lines: Array[DialogueLine]) -> void:
	Voice.play(lines)
	GameState.set_objective("Go down to the basement")


func _door_centre() -> Vector3:
	var leaf := door_307.get_node_or_null("Hinge/Panel/CollisionShape3D") as Node3D
	return leaf.global_position if leaf else door_307.global_position + Vector3.UP * 1.2


func _player_for(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = &"SFX"
	add_child(p)
	return p
