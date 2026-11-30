extends TestSuite
## Walks the Part I critical path like a player: real movement input, steering
## toward waypoints, story triggers firing as they would in play. Fails with
## the exact spot if the player gets stuck anywhere (bad gap, blocking prop,
## floor seam, door that won't let you through).
##
##   Godot_console.exe --headless --path . res://tests/building_playthrough_test.tscn

const LEVEL := preload("res://levels/building/building_greybox.tscn")
const REACHED := 0.35          # metres, horizontal
const STUCK_SECONDS := 2.0     # no progress for this long (while in control) = stuck

# What the script (Scenes 1-3) says should happen, in order, when the player
# walks the route and takes the stairs (the stairs trigger cuts the power).
const EXPECTED_LINES: Array[String] = [
	"Right... this is it.", "Come on, Maya. Please be home.",
	"Hello?", "Some security...",
	"[The lights click off]", "Oh, you've got to be kidding me.", "Third floor. Great.",
	"HELP!", "Pu... Puja?", "That's Puja! I need to hurry!",
	"[Screaming from inside 307. A man is laughing.]",
	"PUJA! OPEN THE DOOR! IT'S ME!",
	"No way...", "Why is this here?",
]
const EXPECTED_OBJECTIVES: Array[String] = [
	"Find apartment 307", "Get to apartment 307", "Find a way to restore the power",
]
const EXPECTED_FLAGS: Array[StringName] = [
	&"power_out", &"heard_puja_scream", &"sprint_unlocked", &"door_307_breached", &"has_necklace",
]

# Each entry: [label, waypoint] or [label, Callable action].
var _route: Array = []
var _level: Node3D
var _player: Player
var _lines: Array[String] = []
var _objectives: Array[String] = []
var _flags: Array[StringName] = []


func _ready() -> void:
	Engine.time_scale = 3.0
	Voice.line_started.connect(func(line: DialogueLine) -> void: _lines.append(line.text))
	GameState.objective_changed.connect(func(text: String) -> void:
		if not text.is_empty():
			_objectives.append(text))
	GameState.flag_changed.connect(func(flag: StringName, value: bool) -> void:
		if value:
			_flags.append(flag))
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	await frames(5)
	_build_route()

	section("Critical path (Scenes 1-3), walked with real input")
	for step: Array in _route:
		var label: String = step[0]
		if step[1] is Callable:
			await (step[1] as Callable).call()
			continue
		if not await _walk_to(step[1], label):
			break  # Everything after a blockage would fail too.
	if Voice.is_playing:
		await Voice.sequence_finished
	check(GameState.has_item(&"necklace"), "critical path completes: necklace found")

	section("Story regression")
	check(_lines == EXPECTED_LINES, "dialogue plays in script order (%d lines)" % _lines.size(),
		"expected %s\n        actual   %s" % [EXPECTED_LINES, _lines])
	check(_objectives == EXPECTED_OBJECTIVES, "objectives change in order",
		"expected %s, actual %s" % [EXPECTED_OBJECTIVES, _objectives])
	check(_flags == EXPECTED_FLAGS, "story flags are set in order",
		"expected %s, actual %s" % [EXPECTED_FLAGS, _flags])
	for scene in ["Scenes 4-12 (blood trail ... basement chase)", "Part I ending"]:
		skip(scene, "not built yet - waiting on story decisions")
	finish()


func _build_route() -> void:
	_route = [
		["street, in front of the gate", Vector3(3.5, 0, 16.0)],
		["through the compound gate", Vector3(3.5, 0, 12.5)],
		["yard, at the building entrance", Vector3(4.0, 0, 9.2)],
		["inside the lobby", Vector3(4.0, 0, 5.0)],
		["lobby to the stair landing", Vector3(0.7, 0, -0.6)],
	]
	for n in 3:  # ground -> 1st -> 2nd -> 3rd floor
		var y := n * 3.0
		_route += [
			["floor %d: up flight A" % n, Vector3(0.7, y + 1.6, -4.4)],
			["floor %d: across the half-landing" % n, Vector3(2.3, y + 1.6, -4.4)],
			["floor %d: up flight B" % n, Vector3(2.3, y + 3.0, -1.0)],
			["floor %d: onto the landing" % (n + 1), Vector3(0.9, y + 3.0, -0.8)],
		]
	_route += [
		["3rd floor corridor to 307", Vector3(25.5, 9, -0.8)],
		["force the door of 307", _breach_307],
		["into 307", Vector3(25.5, 9, 1.4)],
		["to the bedroom doorway", Vector3(22.5, 9, 3.2)],
		["into the bedroom", Vector3(22.5, 9, 5.2)],
		["to the necklace", Vector3(24.0, 9, 6.4)],
		["pick up the necklace", _pick_up_necklace],
	]


## Steers with real input until the waypoint is reached. Story freezes (the
## scream) don't count as stuck; lack of progress while in control does.
func _walk_to(target: Vector3, label: String) -> bool:
	var best := INF
	var last_progress := Time.get_ticks_msec()
	var deadline := Time.get_ticks_msec() + 30000
	Input.action_press(&"move_forward")
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		var to_target := target - _player.global_position
		var flat := Vector2(to_target.x, to_target.z)
		if flat.length() < REACHED and absf(to_target.y) < 0.6:
			Input.action_release(&"move_forward")
			check(true, label)
			return true
		_player.rotation.y = atan2(-flat.x, -flat.y)
		if _player.is_input_locked():
			last_progress = Time.get_ticks_msec()  # frozen by the story, not stuck
			continue
		if flat.length() < best - 0.02:
			best = flat.length()
			last_progress = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - last_progress > STUCK_SECONDS * 1000.0 / Engine.time_scale:
			break
	Input.action_release(&"move_forward")
	check(false, "%s - STUCK at %s, %.2f m short of %s" % [label, _round(_player.global_position), best, target])
	return false


func _breach_307() -> void:
	var door := _level.get_node("Doors/Door_307") as Door
	_player.rotation.y = -PI  # face the door (south)
	await frames(3)
	var taps := 0
	while door.locked and taps < 25:
		if _player.interactor.current == door.interactable:
			_player.interactor.try_interact(_player)
		taps += 1
		await frames(6)
	check(door.is_open, "force the door of 307 through the interaction ray (%d taps)" % taps)
	await seconds(0.6)


func _pick_up_necklace() -> void:
	var pickup := _level.get_node("Props/Necklace") as Node3D
	var look := pickup.global_position - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	var picked := _player.interactor.try_interact(_player)
	await frames(2)
	if picked:
		_player.inspector.close()
	check(picked, "necklace is in reach and in view of the interaction ray")


# --- Helpers ---------------------------------------------------------------

func _round(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]
