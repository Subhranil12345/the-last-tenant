extends TestSuite
## Walks the Part I critical path like a player: real movement input, steering
## toward waypoints, story triggers firing as they would in play. Fails with
## the exact spot if the player gets stuck anywhere (bad gap, blocking prop,
## floor seam, door that won't let you through).
##
##   Godot_console.exe --headless --path . res://tests/building_playthrough_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const REACHED := 0.35          # metres, horizontal
const STUCK_SECONDS := 2.0     # no progress for this long (while in control) = stuck

# What the script (Prologue, Scenes 1-3) says should happen, in order, when
# the player strolls, reads Puja's message, walks the route and takes the
# stairs (the stairs trigger cuts the power). The stroll line is DRAFT (not in
# the script). 25 of the 51 spoken lines were cut (owner, 5 Dec 2026: "we have way too many dialogues we should reduce it" (chose "Heavy: cut 25")).
const EXPECTED_LINES: Array[String] = [
	"Another night walking around because I can't sleep.",
	"[Phone buzzes]", "...Puja?",
	"Seriously... Maya's place? After a whole fucking month?",
	"Come on, Maya. Please be home.",
	"Hello?",
	# Owner, 5 Dec 2026 (levels/part1/stairs_sighting.gd): the lure down the ground floor's corridor
	"[Footsteps. A door shuts at the end of the corridor]",
	"[The lights click off]", "Third floor. Great.",
	"HELP!", "Pu... Puja?",
	"[Screaming from inside 307. A man is laughing.]",
	"PUJA! OPEN THE DOOR! IT'S ME!",
	"Why is this here?",
	# Owner's sequence, 3 Dec 2026 (levels/part1/scene4_sequence.gd; DRAFT lines marked in part1.tscn)
	"Blood...", "Puja? PUJA!",
	"Still no power...", "Generator... where the hell is the generator?",
	"Ugh... fuck...", "How did I get in here?",
	"Of course. Basement.",
	# Owner, 4 Dec 2026 (levels/part1/scene5_sequence.gd): the script's Scene 5, leaving the 1st floor
	"What was that?",
	# Owner's sequence, 3 Dec 2026 (levels/part1/scene6_sequence.gd): the door's line is the script's Scene 6
	"Where the hell is the key?",
	"Security? There was nobody at that desk...",
	"Uncle...?",
	"Is it... gone?",
]
const EXPECTED_OBJECTIVES: Array[String] = [
	"Go to Shanti Niwas Apartments", "Find apartment 307", "Get to apartment 307", "Find a way to restore the power",
	"Find clues in room 103", "Go down to the basement",
	"Find the generator-room key", "Find the security guard", "Take the guard's keys", "Run! Hide somewhere!",
	"Get to the generator room",
]
const EXPECTED_FLAGS: Array[StringName] = [
	&"message_received", &"message_read", &"lobby_called_out", &"corridor_sound_heard", &"corridor_end_reached",
	&"figure_on_stairs", &"power_out", &"heard_puja_scream", &"sprint_unlocked", &"door_307_breached", &"has_necklace",
	&"left_307", &"blood_trail_revealed", &"lift_dead_seen", &"ghost_pounced", &"woke_in_103", &"generator_clue_read",
	&"sound_above_heard", &"generator_door_tried", &"key_note_read", &"guard_found", &"gate_locked", &"has_generator_key", &"lights_red",
	&"chase_started", &"chase_survived",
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
	# The chase's search is at random; here she opens the two almirahs against
	# the north wall nearest the stairs, and he hides in the one on the south wall.
	(_level.get_node("Chase") as Chase).forced_search = [0, 1]

	section("Critical path (Prologue, Scenes 1-3, the owner's 307-to-103 and basement-to-guard sequences), walked with real input")
	for step: Array in _route:
		var label: String = step[0]
		if step[1] is Callable:
			await (step[1] as Callable).call()
			continue
		if not await _walk_to(step[1], label, label.begins_with("run:")):
			break  # Everything after a blockage would fail too.
	if Voice.is_playing:
		await Voice.sequence_finished
	check(GameState.has_item(&"necklace") and GameState.has_item(&"generator_key"),
		"critical path completes: the necklace found, the generator-room key taken")

	section("Story regression")
	check(_lines == EXPECTED_LINES, "dialogue plays in script order (%d lines)" % _lines.size(),
		"expected %s\n        actual   %s" % [EXPECTED_LINES, _lines])
	check(_objectives == EXPECTED_OBJECTIVES, "objectives change in order",
		"expected %s, actual %s" % [EXPECTED_OBJECTIVES, _objectives])
	check(_flags == EXPECTED_FLAGS, "story flags are set in order",
		"expected %s, actual %s" % [EXPECTED_FLAGS, _flags])
	for scene in ["The generator room and starting the generator (owner's plan, Phase 4)",
			"Puja's call, the final chase (owner's plan, Phase 5: its design is reviewed first)", "Part I ending"]:
		skip(scene, "not built yet")
	finish()


func _build_route() -> void:
	_route = [
		["Scene 0: stroll, then read Puja's message", _read_message],
		["Scene 0: east along the back road", Vector3(11, -0.15, 61.2)],
		["Scene 0: up the east lane", Vector3(11, -0.15, 40.0)],
		["Scene 0: out of the lane onto the main road", Vector3(11, -0.15, 20.5)],
		["Scene 0: across the road, up the kerb to the gate", Vector3(3.5, 0, 15.2)],
		["through the compound gate", Vector3(3.5, 0, 12.5)],
		["yard, at the building entrance", Vector3(4.0, 0, 9.2)],
		["inside the lobby", Vector3(4.0, 0, 5.0)],
		# Owner, 5 Dec 2026: drawn down the ground floor's corridor, and from its
		# end he sees her go up the stairs (levels/part1/stairs_sighting.gd).
		["Scene 2: the lure answers his 'Hello?'", _hear_the_lure],
		["lobby to the corridor", Vector3(3.6, 0, 0.6)],
		["into the ground-floor corridor", Vector3(6.0, 0, -0.8)],
		["to the corridor's far end", Vector3(25.3, 0, -0.8)],
		["try the door the sound came from: padlocked", _try_the_lure_door],
		["turn round: a woman's silhouette goes up the stairs", _see_her_on_the_stairs],
		["back along the corridor", Vector3(6.0, 0, -0.8)],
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
		["to the necklace", Vector3(25.2, 9, 6.5)],   # it lies half under the cot by the east wall
		["pick up the necklace", _pick_up_necklace],
		["no blood trail while still inside 307", _check_no_blood_yet],
		["back to the bedroom doorway", Vector3(22.5, 9, 5.2)],
		["into the front room", Vector3(22.5, 9, 3.2)],
		["to 307's door", Vector3(25.5, 9, 1.4)],
		["out of 307 into the corridor", Vector3(25.5, 9, -0.5)],
		["the door slams, he turns to it, the blood trail appears", _check_slam_turn_blood],
		["out to the middle of the corridor", Vector3(25.0, 9, -0.85)],
		["follow the trail to the lift", Vector3(0.9, 9, -0.85)],
		["try the lift gate: no power", _try_lift_gate],
		["3rd floor: to the top of flight B", Vector3(2.3, 9.0, -1.0)],
		["down flight B", Vector3(2.3, 7.6, -4.4)],
		["across the half-landing", Vector3(0.7, 7.6, -4.4)],
		["down flight A to the 2nd floor", Vector3(0.7, 6.0, -1.0)],
		["2nd floor: to the top of flight B", Vector3(2.3, 6.0, -1.0)],
		["down flight B to the half-landing above the 1st floor", Vector3(2.3, 4.6, -4.4)],
		["across to the way down: the ghost comes", _walk_into_ghost],
		["Maya's ghost: he faints, comes to in 103", _check_ghost_and_waking],
		["in 103: to the bench by the door", Vector3(12.75, 3.0, 1.55)],
		["look at the residents' circular", _read_circular],
		# Owner, 3 Dec 2026: the basement door, the note, the guard, his keys.
		# Its door stands ajar into the room, hinged on the west jamb: come at it
		# on the latch side, so it swings open away from him (from the middle it
		# shoved him in behind the leaf).
		["103: across to the latch side of its door", Vector3(13.85, 3.0, 1.4)],
		["up to the door", Vector3(13.75, 3.0, 0.75)],
		["out into the 1st-floor corridor", Vector3(13.5, 3.0, -0.8)],
		["west along the corridor to the landing", Vector3(2.3, 3.0, -0.8)],
		["Scene 5: a creak and a footstep from the floor above", _check_sound_above],
	]
	for n: int in [1, 0]:  # 1st -> ground -> basement
		var y := n * 3.0
		_route += [
			["floor %d: to the top of flight B" % n, Vector3(2.3, y, -1.0)],
			["floor %d: down flight B" % n, Vector3(2.3, y - 1.4, -4.4)],
			["floor %d: across the half-landing" % n, Vector3(0.7, y - 1.4, -4.4)],
			["floor %d: down flight A" % n, Vector3(0.7, y - 3.0, -1.0)],
		]
	_route += [
		["basement: off the landing into the hall", Vector3(4.5, -3.0, -0.8)],
		["along the hall", Vector3(18.0, -3.0, -0.8)],
		["to the generator-room door", Vector3(20.2, -3.0, -1.9)],
		["try the generator-room door: locked", _try_generator_door],
		["read the sticky note on it", _read_sticky_note],
		["back along the hall", Vector3(4.5, -3.0, -0.8)],
		["basement landing", Vector3(0.7, -3.0, -1.0)],
		["basement: up flight A", Vector3(0.7, -1.4, -4.4)],
		["across the half-landing", Vector3(2.3, -1.4, -4.4)],
		["up flight B to the ground floor", Vector3(2.3, 0.0, -1.0)],
		["into the lobby", Vector3(3.0, 0.0, 2.5)],
		["toward the security desk", Vector3(3.6, 0.0, 3.3)],
		["up to the desk: the guard, dead in his chair", _walk_up_to_guard],
		["take his keys: the red light, the laughter, she comes", _take_keys_and_chase_starts],
		["run: across the lobby", Vector3(3.0, 0.0, 2.5)],
		["run: to the top of the flight down", Vector3(2.3, 0.0, -1.0)],
		["run: down flight B", Vector3(2.3, -1.4, -4.4)],
		["run: across the half-landing", Vector3(0.7, -1.4, -4.4)],
		["run: down flight A to the basement", Vector3(0.7, -3.0, -1.0)],
		["run: through the basement door", Vector3(4.5, -3.0, -0.8)],
		["run: along the hall", Vector3(12.0, -3.0, -0.6)],
		["run: to the almirah on the south wall", Vector3(15.4, -3.0, 0.75)],
		["hide in it", _hide_in_almirah],
		["she searches two others and goes, shutting the basement door", _wait_out_the_search],
	]


## Steers with real input until the waypoint is reached. Story freezes (the
## scream) don't count as stuck; lack of progress while in control does.
func _walk_to(target: Vector3, label: String, sprint := false) -> bool:
	var best := INF
	var last_progress := Time.get_ticks_msec()
	var deadline := Time.get_ticks_msec() + 30000
	Input.action_press(&"move_forward")
	if sprint:
		Input.action_press(&"sprint")
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		var to_target := target - _player.global_position
		var flat := Vector2(to_target.x, to_target.z)
		if flat.length() < REACHED and absf(to_target.y) < 0.6:
			Input.action_release(&"move_forward")
			Input.action_release(&"sprint")
			check(true, label)
			return true
		if _player.is_input_locked():
			last_progress = Time.get_ticks_msec()  # frozen by the story, not stuck (and not steered)
			continue
		_player.rotation.y = atan2(-flat.x, -flat.y)
		if flat.length() < best - 0.02:
			best = flat.length()
			last_progress = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - last_progress > STUCK_SECONDS * 1000.0 / Engine.time_scale:
			break
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	check(false, "%s - STUCK at %s, %.2f m short of %s" % [label, _round(_player.global_position), best, target])
	return false


## Stands at the start while he talks to himself, waits for the message and
## the phone coming out, reads for a moment, puts it away with the phone key.
func _read_message() -> void:
	var phone := _level.get_node("Phone") as Phone
	var deadline := Time.get_ticks_msec() + 60000.0 / Engine.time_scale
	while not phone.is_open and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if not check(phone.is_open, "Puja's message arrives and he takes the phone out"):
		return
	while phone.is_delivering() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame     # she is still typing: read to the end
	await seconds(1.0)
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = &"phone"
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)
	check(not phone.is_open and not _player.is_input_locked(), "phone put away with the phone key")


func _breach_307() -> void:
	var door := _level.get_node("Building/Doors/Door_307") as Door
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
	var pickup := _level.get_node("Building/Props/Necklace") as Node3D
	var look := pickup.global_position - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	var picked := _player.interactor.try_interact(_player)
	await frames(2)
	if picked:
		_player.inspector.close()
	check(picked, "necklace is in reach and in view of the interaction ray")


## Scene 4 (owner, 3 Dec 2026): the trail appears only on leaving 307 with the necklace.
func _check_no_blood_yet() -> void:
	var blood := _level.get_node("Building/Blood") as Node3D
	check(not blood.visible and not GameState.has_flag(StoryFlags.BLOOD_TRAIL_REVEALED),
		"necklace in hand, still in 307: no blood trail yet")


## Owner, 3 Dec 2026: out of 307 the door slams behind him, he turns to it on
## his own (gasping), and then the blood trail appears.
func _check_slam_turn_blood() -> void:
	var door := _level.get_node("Building/Doors/Door_307") as Door
	var blood := _level.get_node("Building/Blood") as FlagReveal
	var leaf := door.get_node("Hinge/Panel/CollisionShape3D") as Node3D
	var best_facing := -1.0
	var deadline := Time.get_ticks_msec() + 15000
	await frames(2)
	while (_player.is_input_locked() or not blood.visible) and Time.get_ticks_msec() < deadline:
		var to := leaf.global_position - _player.head.global_position
		var forward := -_player.global_basis.z
		best_facing = maxf(best_facing, Vector2(forward.x, forward.z).normalized().dot(Vector2(to.x, to.z).normalized()))
		await frames(1)
	check(not door.is_open, "307's door slammed shut behind him")
	check(best_facing > 0.94, "he turned to face the door on his own (facing %.2f)" % best_facing)
	check(GameState.has_flag(StoryFlags.BLOOD_TRAIL_REVEALED) and blood.visible and not _player.is_input_locked(),
		"then the blood trail appeared, and he has control again")


func _try_lift_gate() -> void:
	var gate := _level.get_node("Building/Lift/Gates/Gate_Floor3") as LiftGate
	var target := gate.get_node("Interactable") as Node3D
	var look := target.global_position - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	_player.interactor.try_interact(_player)
	await frames(2)
	_player.head.rotation.x = 0.0
	check(GameState.has_flag(StoryFlags.LIFT_DEAD_SEEN), "tried the 3rd-floor lift gate after the blood: no power")


## On the half-landing between the 2nd and 1st floors Maya's ghost rushes at
## him; black; he comes to on the floor of 103 and gets up.
func _check_ghost_and_waking() -> void:
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	var hud_black := [false]
	Events.screen_fade_requested.connect(func(to_black: bool, _s: float) -> void:
		if to_black:
			hud_black[0] = true, CONNECT_ONE_SHOT)
	var seen := false
	var deadline := Time.get_ticks_msec() + 25000
	while not GameState.has_flag(StoryFlags.WOKE_IN_103) and Time.get_ticks_msec() < deadline:
		seen = seen or ghost.visible
		await frames(1)
	check(GameState.has_flag(StoryFlags.GHOST_POUNCED) and seen, "Maya's ghost came at him on the stairs")
	check(hud_black[0], "he fainted: the screen went black")
	while _player.is_input_locked() and Time.get_ticks_msec() < deadline:
		await frames(1)
	var p := _player.global_position
	check(p.x > 11.8 and p.x < 15.0 and p.z > 0.2 and p.z < 8.2 and absf(p.y - 3.0) < 0.1 and not _player.is_input_locked()
		and not ghost.visible, "he came to on the floor of 103's front room and got up (%s)" % _round(p))


## Scene 5 (owner, 4 Dec 2026; levels/part1/scene5_sequence.gd): onto the 1st
## floor's landing after 103, a creak and a footstep come from the floor above.
## It never stops him: he walks on down while he talks.
func _check_sound_above() -> void:
	var scene5 := _level.get_node("Scene5") as Scene5Sequence
	check(GameState.has_flag(StoryFlags.SOUND_ABOVE_HEARD) and not _player.is_input_locked()
		and scene5.source.global_position.y > _player.global_position.y + 2.5,
		"on the 1st floor's landing a sound comes from the floor above, and he keeps control")


## Owner, 3 Dec 2026 (levels/part1/scene6_sequence.gd). Tries the door low on
## its latch side (the note is up by the hinge): locked, its lines.
func _try_generator_door() -> void:
	var door := _level.get_node("Building/Doors/Door_GeneratorRoom") as Door
	await _aim_and_use(door.global_position + Vector3(-0.03, 1.0, -0.75))
	check(door.locked and GameState.has_flag(StoryFlags.GENERATOR_DOOR_TRIED)
		and GameState.objective == "Find the generator-room key", "the generator-room door is locked")
	if Voice.is_playing:
		await Voice.sequence_finished


func _read_sticky_note() -> void:
	var note := _level.get_node("Building/Doors/Door_GeneratorRoom/Hinge/Panel/StickyNote") as Node3D
	var picked := await _aim_and_use(note.global_position)
	if picked:
		_player.inspector.close()
	await frames(4)
	check(picked and GameState.has_flag(StoryFlags.KEY_NOTE_READ) and GameState.objective == "Find the security guard"
		and (_level.get_node("Building/GuardBody") as Node3D).visible,
		"the sticky note: the key is with security; the guard's body is at the desk now")
	if Voice.is_playing:
		await Voice.sequence_finished


## Walks toward the guard until the trigger at the desk takes him (then lets
## go): he gasps and turns to the guard's face.
func _walk_up_to_guard() -> void:
	var guard := _level.get_node("Building/GuardBody/DeadGuard") as DeadGuard
	Input.action_press(&"move_forward")
	var deadline := Time.get_ticks_msec() + 15000
	while not GameState.has_flag(StoryFlags.GUARD_FOUND) and Time.get_ticks_msec() < deadline:
		var to := guard.global_position - _player.global_position
		if not _player.is_input_locked():
			_player.rotation.y = atan2(-to.x, -to.z)
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	while not _player.is_input_locked() and Time.get_ticks_msec() < deadline:
		await frames(1)
	# Looking at him, then (the gate's bang) toward the gate.
	var off_guard := 180.0
	var gate_seen := false
	var gate_at := (_level.get_node("Building/Doors/Gate_Compound") as Node3D).global_position + Vector3.UP * 1.2
	while _player.is_input_locked() and Time.get_ticks_msec() < deadline:
		var forward := -_player.camera.global_basis.z
		var eye := _player.camera.global_position
		off_guard = minf(off_guard, rad_to_deg(forward.angle_to((guard.face_position() - eye).normalized())))
		gate_seen = gate_seen or rad_to_deg(forward.angle_to((gate_at - eye).normalized())) < 6.0
		await frames(1)
	check(GameState.has_flag(StoryFlags.GUARD_FOUND) and off_guard < 6.0,
		"coming up to the desk he finds the guard dead and looks at his face (%.1f degrees off)" % off_guard)
	var gate := _level.get_node("Building/Doors/Gate_Compound") as Door
	check(GameState.has_flag(StoryFlags.GATE_LOCKED) and gate.locked and not gate.is_open and gate_seen,
		"the compound gate slams shut, locked, and he spins toward it")
	check(GameState.objective == "Take the guard's keys", "objective: take the guard's keys")
	if Voice.is_playing:
		await Voice.sequence_finished


## Takes the key ring off his belt; then the red light, the laughter, the
## blur, and Maya's ghost coming out of the ground floor's corridor.
func _take_keys_and_chase_starts() -> void:
	var guard := _level.get_node("Building/GuardBody/DeadGuard") as DeadGuard
	var keys := guard.get_node("Keys") as Node3D
	var stand := keys.global_position - guard.global_basis.x * 0.75
	_player.global_position = Vector3(stand.x, guard.global_position.y + 0.02, stand.z)
	await frames(3)
	var picked := await _aim_and_use(keys.global_position + Vector3.DOWN * 0.03)
	if picked:
		await frames(4)
		_player.inspector.close()
	var lamp := _level.get_node("Building/Emergency/Lobby/Light") as PoweredLight
	var mains := _level.get_node("Building/Lights/LobbyLight") as PoweredLight
	var blur := get_node("/root/UI/HUD/ScreenBlur") as CanvasItem
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	var start := (_level.get_node("Building/Story/GhostChaseStart") as Node3D).global_position
	var red_seen := false
	var blurred := false
	var came := false
	var deadline := Time.get_ticks_msec() + 15000
	while GameState.objective != "Run! Hide somewhere!" and Time.get_ticks_msec() < deadline:
		red_seen = red_seen or (lamp.is_red and lamp.visible and lamp.light_color.g < 0.2)
		blurred = blurred or (blur.visible and float((blur.material as ShaderMaterial).get_shader_parameter(&"amount")) > 0.5)
		came = came or (ghost.visible and ghost.global_position.distance_to(start) < 6.0)
		await frames(1)
	check(picked and GameState.has_flag(StoryFlags.HAS_GENERATOR_KEY) and GameState.has_flag(StoryFlags.LIGHTS_RED),
		"he takes the guard's key ring: the lamps come on")
	check(red_seen and not mains.visible and not mains.is_red,
		"the lobby's emergency lamp burns red with the power out; its mains lamp stays dark")
	check(blurred, "his sight swims (the screen blurs)")
	check(came and GameState.has_flag(StoryFlags.CHASE_STARTED) and not _player.is_input_locked(),
		"Maya's ghost comes out of the ground floor's corridor; he has control: run, hide")


## Shuts himself in the almirah on the south wall.
func _hide_in_almirah() -> void:
	var almirah := _level.get_node("Building/Almirahs/Almirah4") as Almirah
	await _aim_and_use(almirah.global_position + Vector3.UP * 1.1)
	var deadline := Time.get_ticks_msec() + 5000
	while (almirah.occupant == null or almirah.is_open) and Time.get_ticks_msec() < deadline:
		await frames(1)                                    # in, and the doors pulled shut
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	check(almirah.occupant == _player and not almirah.is_open and _player.is_input_locked(),
		"he shuts himself in the almirah (the ghost %.1f m behind him)" % ghost.global_position.distance_to(_player.global_position))


## She opens two others (forced: 0 and 1), not his, goes out through the
## basement door and pulls it shut behind her.
func _wait_out_the_search() -> void:
	var chase := _level.get_node("Chase") as Chase
	var scene6 := _level.get_node("Scene6") as Scene6Sequence
	var door := _level.get_node("Building/Doors/Door_Basement") as Door
	var deadline := Time.get_ticks_msec() + 40000
	while not GameState.has_flag(StoryFlags.CHASE_SURVIVED) and scene6.deaths == 0 and Time.get_ticks_msec() < deadline:
		await frames(1)
	var opened := _level.get_node("Building/Almirahs").get_children().filter(func(a: Almirah) -> bool: return a.is_open)
	check(scene6.deaths == 0 and GameState.has_flag(StoryFlags.CHASE_SURVIVED) and chase.opened.size() == 2 and chase.opened[0] == 0
		and chase.opened[1] == 1 and opened.size() == 2,
		"she opened two almirahs (%s), not his, and went" % [chase.opened])
	check(not door.is_open and not (_level.get_node("MayaGhost") as Node3D).visible,
		"she pulled the basement door shut behind her and is gone")
	var almirah := _level.get_node("Building/Almirahs/Almirah4") as Almirah
	almirah.let_out()
	deadline = Time.get_ticks_msec() + 5000
	while (almirah.occupant != null or GameState.objective != "Get to the generator room") and Time.get_ticks_msec() < deadline:
		await frames(1)
	check(almirah.occupant == null and not _player.is_input_locked() and GameState.objective == "Get to the generator room",
		"he steps out: get to the generator room")
	if Voice.is_playing:
		await Voice.sequence_finished


## Looks at `point` and presses interact; true if something took it.
## His "Hello?" in the lobby, then two footsteps and a door shutting at the
## far end of the ground floor's corridor (from the padlocked G-8), captioned.
func _hear_the_lure() -> void:
	var deadline := Time.get_ticks_msec() + int(15000 / Engine.time_scale)
	while not GameState.has_flag(StoryFlags.CORRIDOR_SOUND_HEARD) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	var sighting := _level.get_node("Scene2") as StairsSighting
	var audio: AudioStreamPlayer3D = sighting.get(&"_audio")
	var door := _level.get_node("Building/Doors/Door_G-8") as Node3D
	check(GameState.has_flag(StoryFlags.CORRIDOR_SOUND_HEARD) and audio.global_position.distance_to(door.global_position) < 1.5
		and audio.playing and audio.stream == sighting.lure_door_sound,
		"after his 'Hello?' a door shuts at the far end of the ground floor's corridor (by G-8)")


## The door the sound came from is padlocked from outside: it clanks.
func _try_the_lure_door() -> void:
	var door := _level.get_node("Building/Doors/Door_G-8") as Door
	await _aim_and_use(door.panel.global_position)
	var audio := door.get_node("Audio") as AudioStreamPlayer3D
	check(door.padlocked and not door.is_open and audio.playing and audio.stream == door.padlock_sound,
		"G-8 is padlocked: it clanks when he tries it and stays shut")


## He turns round toward the stairs; she comes out of the lobby across the
## lit landing, dark, stops at the foot of the stairs facing him, goes up and
## is gone. He keeps control all the while; she never comes into the corridor.
func _see_her_on_the_stairs() -> void:
	var sighting := _level.get_node("Scene2") as StairsSighting
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	check(GameState.has_flag(StoryFlags.CORRIDOR_END_REACHED) and not ghost.visible,
		"at the corridor's end, with his back to the stairs, nothing yet")
	_player.rotation.y = PI / 2.0                       # facing -X: back along the corridor
	_player.head.rotation.x = 0.0
	var start := Time.get_ticks_msec()
	var deadline := start + int(30000 / Engine.time_scale)
	var seen_dark := false
	var shown := 0.0
	var furthest_x := -INF
	var locked := false
	while not GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	while sighting.is_walking and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		locked = locked or _player.is_input_locked()
		if ghost.visible:
			shown += get_physics_process_delta_time()
			furthest_x = maxf(furthest_x, ghost.global_position.x)
			var mesh := ghost.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			var dark := mesh.get_surface_override_material(0) as BaseMaterial3D
			seen_dark = seen_dark or (dark != null and dark.albedo_color.get_luminance() < 0.05)
	var mesh := ghost.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	check(GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS) and seen_dark and shown > 4.0,
		"turning round, he sees her: a dark shape, %.1f s out of the lobby, to the foot of the stairs and up" % shown)
	check(not sighting.is_walking and not ghost.visible and ghost.global_position.y > 1.0 and mesh.get_surface_override_material(0) == null,
		"then she is gone, up the stairs (last seen %.1f m up), her own look given back" % ghost.global_position.y)
	check(furthest_x < 3.2 and not locked, "she never comes into the corridor, and he keeps control all the while")


func _aim_and_use(point: Vector3) -> bool:
	var look := point - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	var used := _player.interactor.try_interact(_player)
	await frames(2)
	_player.head.rotation.x = 0.0
	return used


# --- Helpers ---------------------------------------------------------------

func _round(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]


func _read_circular() -> void:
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
	check(picked and GameState.has_flag(StoryFlags.GENERATOR_CLUE_READ) and GameState.objective == "Go down to the basement",
		"the residents' circular in 103: the generator is in the basement")


## Walks across the half-landing toward the flight down until the ghost comes
## (then lets go: she, the faint and 103 take over).
func _walk_into_ghost() -> void:
	var target := Vector3(0.7, 4.6, -4.4)
	Input.action_press(&"move_forward")
	var deadline := Time.get_ticks_msec() + 15000
	while not GameState.has_flag(StoryFlags.GHOST_POUNCED) and Time.get_ticks_msec() < deadline:
		var to := target - _player.global_position
		if not _player.is_input_locked():
			_player.rotation.y = atan2(-to.x, -to.z)
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	check(GameState.has_flag(StoryFlags.GHOST_POUNCED),
		"stepping across to the flight down from the half-landing above the 1st floor sets her off (at %s)" % _round(_player.global_position))
