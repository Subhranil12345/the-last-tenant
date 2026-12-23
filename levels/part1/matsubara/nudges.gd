class_name Nudges
extends InvestigationBeat
## The objectives say what he needs, not where it is (owner, 23 Dec 2026:
## "leave some clues here and there in the building for the player to find it").
## The notes on the walls say where to look; this is for whoever has read none:
## when nothing has come of his search for a while, what he is looking for makes
## a small sound of its own, where it is, and again every so often.

## Seconds without progress before the first, and between one and the next.
const FIRST := 80.0
const AGAIN := 42.0
const TOO_FAR := 45.0

## From `after` until `until`: `sound` at `node` (under Part1), or at `at`.
const TABLE: Array[Dictionary] = [
	{after = StoryFlags.LOBBY_ENTERED, until = StoryFlags.CARETAKER_LOG_READ, node = ^"Building/Investigation/CaretakerLog",
		sound = preload("res://assets/audio/sfx/chair_creak.wav")},
	{after = StoryFlags.CARETAKER_LOG_READ, until = StoryFlags.CORRIDOR_1_CLEAR, at = Vector3(13.5, 1.2, -0.8),
		sound = preload("res://assets/audio/sfx/knock_single.wav")},
	{after = StoryFlags.LIFT_FIGURE_SEEN, until = StoryFlags.CORRIDOR_2_CLEAR, at = Vector3(9.6, 4.5, -0.6),
		sound = preload("res://assets/audio/sfx/mannequin_joint.wav")},
	{after = StoryFlags.CORRIDOR_2_CLEAR, until = &"entered_103", node = ^"Building/Doors/Door_103",
		sound = preload("res://assets/audio/sfx/door_creak_open.wav")},
	{after = StoryFlags.WATER_FROM_ABOVE, until = StoryFlags.CORRIDOR_3_CLEAR, node = ^"Building/Investigation/RelayBank",
		sound = preload("res://assets/audio/sfx/relay_tick.wav")},
	{after = StoryFlags.CORRIDOR_3_CLEAR, until = StoryFlags.AT_RISER_203, at = Vector3(10.5, 7.0, 1.15),
		sound = preload("res://assets/audio/sfx/water_trickle.wav")},
	{after = StoryFlags.RISER_KNOCKS_HEARD, until = StoryFlags.MAYA_LANDING, at = Vector3(0.7, 7.6, -3.4),
		sound = preload("res://assets/audio/sfx/stair_rail.wav")},
	{after = StoryFlags.STAIRS_WONT_GO_UP, until = StoryFlags.MAYA_LUNGED, node = ^"Building/Investigation/StairBreaker",
		sound = preload("res://assets/audio/sfx/drawer_metal_shut.wav")},
	{after = StoryFlags.MAYA_LUNGED, until = StoryFlags.HAS_STAIR_FUSE, node = ^"Building/Vents/BayGrille",
		sound = preload("res://assets/audio/sfx/duct_beaten.wav")},
	{after = StoryFlags.HAS_STAIR_FUSE, until = StoryFlags.STAIRS_FREED, node = ^"Building/Investigation/StairBreaker",
		sound = preload("res://assets/audio/sfx/relay_tick.wav")},
	{after = StoryFlags.STAIRS_FREED, until = StoryFlags.ENTERED_303, node = ^"Building/Doors/Door_303",
		sound = preload("res://assets/audio/sfx/door_creak_open.wav")},
	{after = StoryFlags.FOOTPRINTS_FOLLOWED, until = StoryFlags.HAS_KEY_307, node = ^"Building/Flats/Flat305/Furniture/Desk",
		sound = preload("res://assets/audio/sfx/drawer_wood_open.wav")},
	{after = StoryFlags.ESCAPED_307, until = &"in_basement_hall", node = ^"Building/Doors/Door_Basement",
		sound = preload("res://assets/audio/sfx/door_creak_open.wav")},
	{after = StoryFlags.OCCUPANT_HUNT_SURVIVED, until = &"in_generator_room", node = ^"Building/Doors/Door_GeneratorRoom",
		sound = preload("res://assets/audio/sfx/water_drip.wav")},
]

## How many it has made, and the last one's place in TABLE (tests).
var made: int = 0
var last: int = -1
var _quiet: float = 0.0
var _wait: float = FIRST


func _ready() -> void:
	GameState.flag_changed.connect(func(_name: StringName, _value: bool) -> void: _start_over())


func _physics_process(delta: float) -> void:
	if player == null or player.is_input_locked():
		return
	_quiet += delta
	if _quiet < _wait:
		return
	_quiet = 0.0
	_wait = AGAIN
	nudge()


## What he is looking for now (its place in TABLE), or -1.
func looking_for() -> int:
	for i in range(TABLE.size() - 1, -1, -1):
		if has(TABLE[i].after as StringName):
			return -1 if has(TABLE[i].until as StringName) else i
	return -1


## Where TABLE[i] is heard.
func place(i: int) -> Vector3:
	if TABLE[i].has("at"):
		return TABLE[i].at as Vector3
	return (get_parent().get_node(TABLE[i].node as NodePath) as Node3D).global_position + Vector3.UP * 0.9


func nudge() -> void:
	var i := looking_for()
	if i < 0 or place(i).distance_to(player.global_position) > TOO_FAR:
		return
	made += 1
	last = i
	sound(TABLE[i].sound as AudioStream, place(i), -7.0, false, 7.0)


func _start_over() -> void:
	_quiet = 0.0
	_wait = FIRST
