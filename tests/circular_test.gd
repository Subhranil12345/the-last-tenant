extends TestSuite
## Flat 103's residents' circular, both ways round (owner, 4 Dec 2026, Phase 1:
## "an early read must not advance the objective ... the objective advances in
## both cases; no duplicated dialogue; the player can never get stuck").
## 103's door stands ajar from the start, so he can read the circular on the
## way up, before 307 (levels/part1/scene4_sequence.gd).
##
##   A. Read on the way up: no line, the objective stays. After Maya's ghost he
##      comes to in 103: one recall line, and straight to "Go down to the
##      basement" ("Find clues in room 103" never shows, "Of course.
##      Basement." never plays). Reading it again does nothing.
##   B. Not read before: "Find clues in room 103"; reading it says "Of course.
##      Basement." once and moves the objective on. Reading it again does
##      nothing.
## Both walk into 103 and back out with real movement input, and read the
## circular through the real interaction. The ghost, the faint and the waking
## run as in the game. building_playthrough_test walks B as part of the whole
## critical path.
##
##   Godot_console.exe --headless --path . res://tests/circular_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const NOTICE_LINE := "Of course. Basement."
const CLIMB_OBJECTIVE := "Get to apartment 307"
const FIND_CLUES := "Find clues in room 103"
const BASEMENT := "Go down to the basement"
# The way into 103 from the 1st-floor landing, and back out (its door stands
# ajar into the room, hinged on the west jamb: through on the latch side).
const CORRIDOR_WEST := Vector3(2.3, 3.0, -0.8)
const OUTSIDE_103 := Vector3(13.5, 3.0, -0.8)
const DOOR_103_LATCH := Vector3(13.75, 3.0, 0.75)
const INSIDE_103 := Vector3(13.85, 3.0, 1.4)
const BENCH_103 := Vector3(12.75, 3.0, 1.55)
# The half-landing above the 1st floor, and the way down where she comes.
const HALF_LANDING := Vector3(2.3, 4.6, -4.4)
const GHOST_WAY := Vector3(0.7, 4.6, -4.4)

var _level: Node3D
var _player: Player
var _recall_line := ""
var _lines: Array[String] = []
var _objectives: Array[String] = []


func _ready() -> void:
	Engine.time_scale = 3.0
	Voice.line_started.connect(func(line: DialogueLine) -> void: _lines.append(line.text))
	GameState.objective_changed.connect(func(text: String) -> void:
		if not text.is_empty():
			_objectives.append(text))

	section("A: read on the way up, before 307")
	await _load_level()
	var recall := (_level.get_node("Scene4") as Scene4Sequence).lines_recall
	check(recall.size() == 1 and not recall[0].text.is_empty() and recall[0].text != NOTICE_LINE,
		"Scene 4 has one recall line for a circular read early (%s)" % [recall.map(func(l: DialogueLine) -> String: return l.text)])
	_recall_line = recall[0].text if recall.size() == 1 else "<none>"
	await _on_the_way_up()
	if await _walk_into_103():
		await _read_circular("he reads the circular on 103's bench on the way up")
		check(GameState.has_flag(StoryFlags.GENERATOR_CLUE_READ), "the read is remembered (generator_clue_read)")
		await seconds(1.0)
		check(GameState.objective == CLIMB_OBJECTIVE and _objectives.is_empty(),
			"an early read does not move the objective on (still \"%s\")" % GameState.objective, str(_objectives))
		check(_lines.is_empty(), "an early read plays no line", str(_lines))
		await _walk_out_of_103()
	await _faint_and_wake()
	await _voice_done()
	check(_lines.count(_recall_line) == 1, "coming to in 103, he remembers the circular: one recall line", str(_lines))
	check(not _lines.has(NOTICE_LINE), "\"%s\" does not play" % NOTICE_LINE, str(_lines))
	check(GameState.objective == BASEMENT and not _objectives.has(FIND_CLUES),
		"the objective goes straight to \"%s\"" % BASEMENT, str(_objectives))
	await _read_again()
	await _walk_out_of_103()

	section("B: not read before he comes to in 103")
	await _load_level()
	await _on_the_way_up()
	await _faint_and_wake()
	check(GameState.objective == FIND_CLUES and not GameState.has_flag(StoryFlags.GENERATOR_CLUE_READ),
		"not read yet: \"%s\"" % FIND_CLUES, "objective \"%s\"" % GameState.objective)
	await _voice_done()
	check(not _lines.has(_recall_line) and not _lines.has(NOTICE_LINE), "no circular line before he reads it", str(_lines))
	_clear_log()
	if await walk_to(_player, BENCH_103, "103: to the bench by the door"):
		await _read_circular("he reads the circular")
		await _voice_done()
		check(_lines == [NOTICE_LINE], "reading it now: \"%s\", once" % NOTICE_LINE, str(_lines))
		check(GameState.objective == BASEMENT and _objectives == [BASEMENT] and GameState.has_flag(StoryFlags.GENERATOR_CLUE_READ),
			"the objective moves on to \"%s\"" % BASEMENT, str(_objectives))
	await _read_again()
	await _walk_out_of_103()
	finish()


func _load_level() -> void:
	if _level:
		_level.queue_free()
		await frames(2)
	Voice.stop()
	_level = LEVEL.instantiate() as Node3D            # part1.gd resets GameState
	(_level.get_node("Prologue") as Prologue).autostart = false
	add_child(_level)
	_player = _level.get_node("Player") as Player
	await frames(5)
	_clear_log()


## Where the story stands on the climb: the message read, the power out.
func _on_the_way_up() -> void:
	for flag: StringName in [StoryFlags.MESSAGE_RECEIVED, StoryFlags.MESSAGE_READ, StoryFlags.POWER_OUT]:
		GameState.set_flag(flag)
	GameState.set_objective(CLIMB_OBJECTIVE)
	await frames(3)
	await _voice_done()
	_clear_log()


## From the 1st-floor landing along the corridor and in through 103's door.
func _walk_into_103() -> bool:
	teleport(_player, CORRIDOR_WEST + Vector3.UP * 0.02, -PI / 2.0)
	await frames(3)
	for step: Array in [[OUTSIDE_103, "along the 1st-floor corridor to 103"], [DOOR_103_LATCH, "through 103's ajar door"],
			[INSIDE_103, "into 103's front room"], [BENCH_103, "to the bench by the door"]]:
		if not await walk_to(_player, step[0], step[1]):
			return false
	return true


func _walk_out_of_103() -> void:
	for step: Array in [[INSIDE_103, "103: across to the latch side of its door"], [DOOR_103_LATCH, "up to the door"],
			[OUTSIDE_103, "out into the 1st-floor corridor"]]:
		if not await walk_to(_player, step[0], step[1]):
			return


## Scenes 3-4 up to the stairs (the blood seen, the lift dead), then walks
## across the half-landing above the 1st floor to the flight down until she
## comes, and waits for him to come to in 103 and get up.
func _faint_and_wake() -> void:
	for flag: StringName in [StoryFlags.HEARD_PUJA_SCREAM, StoryFlags.SPRINT_UNLOCKED, StoryFlags.DOOR_307_BREACHED,
			StoryFlags.HAS_NECKLACE, StoryFlags.BLOOD_TRAIL_REVEALED, StoryFlags.LIFT_DEAD_SEEN]:
		GameState.set_flag(flag)
	teleport(_player, HALF_LANDING + Vector3.UP * 0.02, PI / 2.0)
	await frames(3)
	await _voice_done()
	_clear_log()
	Input.action_press(&"move_forward")
	var deadline := Time.get_ticks_msec() + int(15000.0 / Engine.time_scale)
	while not GameState.has_flag(StoryFlags.GHOST_POUNCED) and Time.get_ticks_msec() < deadline:
		var to := GHOST_WAY - _player.global_position
		if not _player.is_input_locked():
			_player.rotation.y = atan2(-to.x, -to.z)
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	check(GameState.has_flag(StoryFlags.GHOST_POUNCED), "stepping across to the flight down, Maya's ghost comes at him")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.WOKE_IN_103) and not _player.is_input_locked(), 40.0)
	var p := _player.global_position
	check(p.x > 11.8 and p.x < 15.0 and p.z > 0.2 and p.z < 8.2 and absf(p.y - 3.0) < 0.1 and not _player.is_input_locked(),
		"he comes to in 103's front room and gets up (%.2f, %.2f, %.2f)" % [p.x, p.y, p.z])


## Reading it once more changes nothing.
func _read_again() -> void:
	await _voice_done()
	_clear_log()
	if await walk_to(_player, BENCH_103, "103: back to the bench"):
		await _read_circular("he reads the circular again")
		await seconds(1.0)
		check(_lines.is_empty() and _objectives.is_empty() and GameState.objective == BASEMENT,
			"reading it again: no line, the objective stays", "lines %s, objectives %s" % [_lines, _objectives])


## Turns to the circular and uses it like a player (the interact key, then
## puts it back).
func _read_circular(label: String) -> void:
	var circular := _level.get_node("Building/Flats/Flat103/Circular") as Node3D
	var look := circular.global_position - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	var picked := _player.interactor.try_interact(_player)
	await frames(2)
	if picked:
		_player.inspector.close()
	await frames(2)
	_player.head.rotation.x = 0.0
	check(picked, label)


func _voice_done() -> void:
	if Voice.is_playing:
		await Voice.sequence_finished


func _clear_log() -> void:
	_lines.clear()
	_objectives.clear()


func _until(condition: Callable, timeout: float) -> void:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0 / Engine.time_scale)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await frames(1)
