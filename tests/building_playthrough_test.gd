extends TestSuite
## Walks Part I, The Investigation (docs/investigation/02 v2, owner approved
## 5 Dec 2026), like a player: real movement input, steering toward
## waypoints, the keys he would press (the camcorder, playback, interact),
## story triggers firing as they would in play. Fails with the exact spot if
## he gets stuck anywhere, and checks that lines, objectives and story flags
## come in the screenplay's order.
##
##   Godot_console.exe --headless --path . res://tests/building_playthrough_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const REACHED := 0.35          # metres, horizontal
const STUCK_SECONDS := 2.0     # no progress for this long (while in control) = stuck

# The lines he (and Maya's recording) speak on the critical path, in order.
# [Captions] sent straight to the HUD (the stair knocks, the tape) are not here.
const EXPECTED_LINES: Array[String] = [
	"All right. Shanti Niwas. I've had a few people send this place in. Apparently it's been empty for years, but someone keeps seeing a light on the third floor.",
	"Let's see if there's anything here besides a good thumbnail.",
	"Hello?",
	"[Footsteps. A door shuts at the end of the corridor]",
	"Probably a loose door.",
	"No watchman. That's convenient.",
	"[The lights click off]", "Third floor. Great.",
	"This is the flat from the photo.",
	"That was not normal.",
	"I didn't see anyone standing there.",
	"Maya Sen.",
	"Is it... gone?",
	"There's something in the empty rooms.",
	"I thought it was someone moving around. But there was nobody there.",
	"The camera keeps showing me things I can't see.",
	"I saw it in the camera before I saw it in front of me.",
	"The more I record... the closer it gets.",
	"I'm leaving tonight.",
	"Don't let it—",
	"Help me.",
]
const EXPECTED_OBJECTIVES: Array[String] = [
	"Investigate Shanti Niwas", "Find where the knocking came from", "Find the flat from the photo",
	"Review the footage", "Search the other flats", "Find out who lived in 307", "Go down to the basement",
	"Play Maya's card", "Hide", "Find the generator", "See what is on it", "Look at the clips", "GET OUT",
]
# Must come in this order (other flags may come between).
const EXPECTED_FLAGS: Array[StringName] = [
	&"submission_shown", &"lobby_called_out", &"corridor_sound_heard", &"corridor_end_reached",
	&"knocks_heard", &"lobby_desk_seen", &"power_out", &"tv_103_heard", &"knocks_on_stairs",
	&"second_floor_reached", &"entered_307", &"tv_woman_seen", &"footage_reviewed_307", &"maya_on_stairs",
	&"maya_apparition_seen", &"residents_register_read", &"basement_keys_taken", &"maya_archive_found",
	&"maya_card_played", &"occupant_seen", &"occupant_hunt_survived", &"generator_running",
	&"maya_final_recording_heard", &"false_footage_seen", &"escape_started", &"back_inside", &"figure_on_stairs",
	&"trapped_in_307",
]

# Each entry: [label, waypoint] or [label, Callable action].
var _route: Array = []
var _level: Node3D
var _player: Player
var _cam: Camcorder
var _phone: Phone
var _lines: Array[String] = []
var _objectives: Array[String] = []
var _flags: Array[StringName] = []
var _stopped: bool = false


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
	_cam = _player.camcorder
	_phone = _level.get_node("Phone") as Phone
	await frames(5)
	_build_route()
	# The hunt's search is at random; here it opens the two almirahs against
	# the north wall nearest the stairs, and he hides in the one on the south wall.
	(_level.get_node("Chase") as Chase).forced_search = [0, 1]

	section("Part I, The Investigation: the critical path, walked with real input")
	for step: Array in _route:
		if _stopped:
			break
		var label: String = step[0]
		if step[1] is Callable:
			await (step[1] as Callable).call()
			continue
		if not await _walk_to(step[1], label, label.begins_with("run:")):
			break  # Everything after a blockage would fail too.
	check(GameState.has_flag(StoryFlags.TRAPPED_IN_307) and (_level.get_node("EndCard") as CanvasLayer).visible,
		"Part I completes: trapped in 307, the title card")

	section("Story regression")
	check(_lines == EXPECTED_LINES, "dialogue plays in screenplay order (%d lines)" % _lines.size(),
		"expected %s\n        actual   %s" % [EXPECTED_LINES, _lines])
	check(_in_order(EXPECTED_OBJECTIVES, _objectives), "objectives change in order",
		"expected %s, actual %s" % [EXPECTED_OBJECTIVES, _objectives])
	check(_in_order(EXPECTED_FLAGS, _flags), "story flags are set in order",
		"expected %s, actual %s" % [EXPECTED_FLAGS, _flags])
	finish()


func _build_route() -> void:
	_route = [
		["Scene 0: the game opens through the viewfinder, recording", _opens_recording],
		["Scene 0: east along the back road", Vector3(11, -0.15, 61.2)],
		["Scene 0: up the east lane", Vector3(11, -0.15, 40.0)],
		["Scene 0: out of the lane onto the main road", Vector3(11, -0.15, 20.5)],
		["Scene 0: the tip, read on the phone", _the_tip],
		["Scene 0: across the road, up the kerb to the gate", Vector3(3.5, 0, 15.2)],
		["through the compound gate", Vector3(3.5, 0, 12.5)],
		["yard, at the building entrance", Vector3(4.0, 0, 9.2)],
		["inside the lobby", Vector3(4.0, 0, 5.0)],
		["Scene 1: the lure answers his 'Hello?'", _hear_the_lure],
		["lobby to the corridor", Vector3(3.6, 0, 0.6)],
		["into the ground-floor corridor", Vector3(6.0, 0, -0.8)],
		["to the corridor's far end", Vector3(25.3, 0, -0.8)],
		["try the door the sound came from: padlocked", _try_the_lure_door],
		["at the corridor's end: knocks from upstairs", _knocks_at_the_end],
		["back along the corridor", Vector3(6.0, 0, -0.8)],
		["into the lobby", Vector3(3.6, 0, 0.6)],
		["to the security desk", Vector3(5.6, 0, 5.8)],
		["the drawer is locked; the visitors' register", _the_desk_on_arrival],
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
		["Scene 2 on the way up: 103's TV, the stair knocks, the shadow", _scene_2_on_the_way],
		["3rd floor corridor to 307", Vector3(25.5, 9, -0.8)],
		["into 307 (its door stands open)", Vector3(25.5, 9, 1.4)],
		["to the TV", Vector3(22.45, 9, 1.65)],
		["Scene 3: the TV comes on; a woman behind him", _the_tv],
		["Scene 4: play back the 307 clip", _review_307],
		["back to 307's door", Vector3(25.5, 9, 1.2)],
		["out of 307", Vector3(25.5, 9, -0.5)],
		["back along the corridor", Vector3(0.9, 9, -0.85)],
		["3rd floor: to the top of flight B", Vector3(2.3, 9.0, -1.0)],
		["down flight B", Vector3(2.3, 7.6, -4.4)],
		["across the half-landing", Vector3(0.7, 7.6, -4.4)],
		["down flight A to the 2nd floor", Vector3(0.7, 6.0, -1.0)],
		["Scene 6: on the 2nd floor's landing", Vector3(0.9, 6.0, -0.8)],
		["Maya on the half-landing above; his own 'Hello?' below", _maya_on_the_stairs],
	]
	for n: int in [2, 1]:  # 2nd -> 1st -> ground
		var y := n * 3.0
		_route += [
			["floor %d: to the top of flight B" % n, Vector3(2.3, y, -1.0)],
			["floor %d: down flight B" % n, Vector3(2.3, y - 1.4, -4.4)],
			["floor %d: across the half-landing" % n, Vector3(0.7, y - 1.4, -4.4)],
			["floor %d: down flight A" % n, Vector3(0.7, y - 3.0, -1.0)],
		]
	_route += [
		["ground floor: into the lobby", Vector3(3.6, 0, 0.6)],
		["to the drawer cabinet beside the desk", Vector3(7.2, 0, 6.75)],
		["Scene 7: the drawer stands open; the register; the keys", _the_last_resident],
		["away from the desk, clear of its chair", Vector3(7.4, 0, 5.2)],
		["across the lobby", Vector3(4.6, 0, 4.4)],
		["back to the landing", Vector3(0.9, 0, -0.8)],
		["ground floor: to the top of flight B", Vector3(2.3, 0, -1.0)],
		["down flight B", Vector3(2.3, -1.4, -4.4)],
		["across the half-landing", Vector3(0.7, -1.4, -4.4)],
		["down flight A to the basement", Vector3(0.7, -3.0, -1.0)],
		["through the basement door (unlocked by the keys)", Vector3(4.5, -3.0, -0.8)],
		["along the hall", Vector3(11.5, -3.0, -0.6)],
		["to Maya's crate", Vector3(12.8, -3.0, 0.75)],
		["Scene 8: Maya's box; card 307", _maya_card],
		["Scene 9: the Occupant comes closer each time he raises the camera; he hides", _the_hunt],
		["to the generator-room door", Vector3(20.2, -3.0, -1.9)],
		["into the generator room", Vector3(22.4, -3.0, -1.9)],
		["to the fuel valve", Vector3(22.45, -3.0, -2.0)],
		["Scene 10: the valve, the switch: it runs", _start_the_generator],
		["back into the hall", Vector3(20.2, -3.0, -1.9)],
		["to Maya's camcorder on its charger", Vector3(11.5, -3.0, -5.1)],
		["her last recording", _watch_maya],
		["Scene 11: his steps go on; his double; the clips; behind him", _the_double],
		["run: round the pillar", Vector3(10.5, -3.0, -0.8)],
		# It shut behind the Occupant: come at it on the latch side, so it swings away.
		["run: to the basement door, latch side", Vector3(4.4, -3.0, -1.15)],
		["Scene 12: through it, and he is in the lobby", _through_the_basement_door],
		["run: out of the lobby", Vector3(4.0, 0, 9.2)],
		["run: through the yard", Vector3(3.5, 0, 12.5)],
		["out of the gate: and he is back inside", _out_of_the_gate],
		["turn round: a tall thin figure goes slowly up the stairs", _the_tall_figure],
		["run: back along the corridor", Vector3(6.0, 0, -0.8)],
		["run: into the lobby", Vector3(3.6, 0, 0.6)],
		["run: toward the way out", Vector3(4.0, 0, 7.4)],
		["out of the lobby: the 3rd floor", _out_of_the_lobby],
		["the corridor to 307", Vector3(25.5, 9, -0.8)],
		["into 307", Vector3(25.5, 9, 1.4)],
		["the TV, the cot, Maya, the end", _the_end],
	]


## Steers with real input until the waypoint is reached. Story freezes don't
## count as stuck; lack of progress while in control does. The tip on his
## phone is read and put away whenever it comes up.
func _walk_to(target: Vector3, label: String, sprint := false) -> bool:
	var best := INF
	var last_progress := Time.get_ticks_msec()
	var deadline := Time.get_ticks_msec() + 30000
	Input.action_press(&"move_forward")
	if sprint:
		Input.action_press(&"sprint")
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		if _phone.is_open and not _phone.is_delivering():
			Input.action_release(&"move_forward")
			await _press(&"phone")
			Input.action_press(&"move_forward")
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
	_stopped = true
	return false


# --- Scene 0 -------------------------------------------------------------------------

func _opens_recording() -> void:
	await _until(func() -> bool: return _cam.is_recording, 5.0)
	check(_cam.available and _cam.is_raised and _cam.is_recording, "he walks in with the camcorder at his eye, recording")
	await _press(&"camera_raise")                      # a press and release lowers it
	check(not _cam.is_raised and _cam.is_recording, "lowered, it keeps recording")


func _the_tip() -> void:
	await _until(func() -> bool: return GameState.has_flag(&"submission_shown"), 20.0)
	await _until(func() -> bool: return not _phone.is_open, 30.0)
	if _phone.is_open:
		await _press(&"phone")
	check(GameState.has_flag(&"submission_shown") and not _phone.is_open, "the tip came up on his phone and he put it away")


# --- Scene 1 -------------------------------------------------------------------------

func _hear_the_lure() -> void:
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.CORRIDOR_SOUND_HEARD), 15.0)
	var sighting := _level.get_node("Scene2") as StairsSighting
	var audio: AudioStreamPlayer3D = sighting.get(&"_audio")
	var door := _level.get_node("Building/Doors/Door_G-8") as Node3D
	check(GameState.has_flag(StoryFlags.CORRIDOR_SOUND_HEARD) and audio.global_position.distance_to(door.global_position) < 1.5,
		"after his 'Hello?' a door shuts at the far end of the ground floor's corridor (by G-8)")


func _try_the_lure_door() -> void:
	var door := _level.get_node("Building/Doors/Door_G-8") as Door
	await _aim_and_use(door.panel.global_position)
	check(door.padlocked and not door.is_open, "G-8 is padlocked: it clanks when he tries it and stays shut")


## At the corridor's far end (where the lure drew him): three knocks from
## upstairs. Nothing on the stairs yet: that is Scene 12's.
func _knocks_at_the_end() -> void:
	_player.rotation.y = PI / 2.0                       # facing -X: back along the corridor
	await _until(func() -> bool: return GameState.has_flag(&"knocks_heard"), 10.0)
	check(GameState.has_flag(&"knocks_heard") and not GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS)
		and not (_level.get_node("TallFigure") as Node3D).visible,
		"three knocks from upstairs; nobody on the stairs")
	await _wait_voice()


## Scene 12: back inside at the corridor's end, he turns round: the tall,
## thin figure crosses the lit landing, stops facing him, goes slowly up.
func _the_tall_figure() -> void:
	var sighting := _level.get_node("Scene2") as StairsSighting
	var figure := _level.get_node("TallFigure") as Occupant
	_player.rotation.y = PI / 2.0
	_player.head.rotation.x = 0.0
	var shown := 0.0
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS), 12.0)
	while sighting.is_walking:
		await get_tree().physics_frame
		if figure.visible:
			shown += get_physics_process_delta_time()
	var tall := 0.0                                         # its own model, 2.34 m (build_tall_figure.py)
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		tall = maxf(tall, (mesh.global_transform * mesh.get_aabb()).end.y - figure.global_position.y)
	check(GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS) and shown > 4.0 and tall > 2.2,
		"turning round, a tall thin figure (%.2f m) crosses the landing and goes slowly up (%.1f s)" % [tall, shown])


func _the_desk_on_arrival() -> void:
	var cabinet := _level.get_node("Building/Investigation/DrawerCabinet") as DrawerCabinet
	await _wait_voice()
	check(not cabinet.is_open(), "the watchman's drawer is locked")
	await _look_at_item(_level.get_node("Building/Investigation/VisitorsRegister") as Node3D)
	check(GameState.has_flag(&"lobby_desk_seen"), "the empty desk; the visitors' register can be read")


# --- Scenes 2 to 4 ------------------------------------------------------------------------

func _scene_2_on_the_way() -> void:
	check(GameState.has_flag(StoryFlags.POWER_OUT) and GameState.has_flag(&"tv_103_heard")
		and GameState.has_flag(&"knocks_on_stairs") and GameState.has_flag(&"second_floor_reached"),
		"on the way up: the power fails, a TV inside 103, knocks above, a shadow on the 2nd floor")
	await _wait_voice()


func _the_tv() -> void:
	var tv := _level.get_node("Building/Props/TV") as HauntedTV
	var look := tv.global_position - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	await _until(func() -> bool: return GameState.has_flag(&"tv_woman_seen"), 15.0)
	var maya := _level.get_node("MayaGhost") as MayaGhost
	var mesh := maya.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	check(tv.is_on and tv.is_glimpsing() and maya.visible and mesh.layers == CameraLayers.bit(CameraLayers.TAPE),
		"knocks behind it; the TV switches itself on and shows the room: a woman behind him, for screens and tape only")
	await _until(func() -> bool: return GameState.objective == "Review the footage", 15.0)
	check(not tv.is_on and GameState.objective == "Review the footage", "then off again: review the footage")


func _review_307() -> void:
	await _wait_voice()
	await _press(&"playback")
	check(_cam.playback.is_open() and _cam.playback.clip.has_tag(&"in_307"), "playback opens on his 307 clip")
	await seconds(3.0)
	await _press(&"playback")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.FOOTAGE_REVIEWED_307), 5.0)
	check(GameState.has_flag(StoryFlags.FOOTAGE_REVIEWED_307), "watched: 303 and 305 open, the figure leaves the tape")
	await _wait_voice()


# --- Scenes 6 and 7 ------------------------------------------------------------------------

func _maya_on_the_stairs() -> void:
	var maya := _level.get_node("MayaGhost") as MayaGhost
	var seen := false
	var deadline := Time.get_ticks_msec() + int(20000 / Engine.time_scale)
	while not GameState.has_flag(StoryFlags.MAYA_APPARITION_SEEN) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		seen = seen or (maya.visible and maya.global_position.y > 7.0)
	check(seen and GameState.has_flag(StoryFlags.MAYA_APPARITION_SEEN), "a woman in off-white on the half-landing above, then gone")
	await _until(func() -> bool: return GameState.objective == "Find out who lived in 307", 10.0)


func _the_last_resident() -> void:
	var cabinet := _level.get_node("Building/Investigation/DrawerCabinet") as DrawerCabinet
	check(cabinet.is_open(), "the drawer that was locked now stands open")
	await _look_at_item(_level.get_node("Building/Investigation/DeskRecords/ResidentsRegister") as Node3D)
	await _until(func() -> bool: return GameState.has_flag(&"residents_register_read"), 3.0)
	await _wait_voice()
	check(GameState.has_flag(&"residents_register_read"), "the residents' register: Maya Sen, 307")
	var keys := _level.get_node("Building/Investigation/DrawerCabinet/Drawer/Contents/BasementKeys") as Node3D
	await _aim_and_use(keys.global_position)
	await frames(3)
	if _player.inspector.is_active():
		_player.inspector.close()
	await frames(3)
	var door := _level.get_node("Building/Doors/Door_Basement") as Door
	check(GameState.has_flag(StoryFlags.BASEMENT_KEYS_TAKEN) and not door.locked, "he takes the building's keys: the basement door opens")


# --- Scenes 8 and 9 ------------------------------------------------------------------------

func _maya_card() -> void:
	await _look_at_item(_level.get_node("Building/Investigation/MayaBox") as Node3D)
	await _until(func() -> bool: return GameState.has_flag(&"maya_archive_found"), 5.0)
	await _press(&"playback")
	var basement := _level.get_node("Basement") as BasementHunt
	check(_cam.playback.is_open() and _cam.playback.clip == basement.card, "card 307 plays in his camera")
	await seconds(6.0)
	await _press(&"playback")
	check(GameState.has_flag(&"maya_card_played"), "card 307 watched")


func _the_hunt() -> void:
	var occupant := _level.get_node("Occupant") as Occupant
	var chase := _level.get_node("Chase") as Chase
	await _until(func() -> bool: return GameState.has_flag(&"occupant_seen"), 10.0)
	check(occupant.visible and occupant.seen == Occupant.Seen.LENS, "a dark shape at the hall's far end, for the camera only")
	var far := occupant.global_position.distance_to(_player.global_position)
	await _press(&"camera_raise")
	await seconds(0.5)
	check(occupant.global_position.distance_to(_player.global_position) < far - 1.0, "raised again, it is closer")
	for i in 2:
		await _press(&"camera_raise")
		await seconds(0.4)
	await _until(func() -> bool: return chase.state != Chase.State.IDLE, 15.0)
	check(occupant.seen == Occupant.Seen.EVERYONE and GameState.objective == "Hide", "the lamps die; it comes: hide")
	await _walk_to(Vector3(15.4, -3.0, 0.75), "run: deeper into the hall, to the almirah on the south wall", true)
	var almirah := _level.get_node("Building/Almirahs/Almirah4") as Almirah
	await _aim_and_use(almirah.global_position + Vector3.UP * 1.1)
	await _until(func() -> bool: return almirah.occupant == _player and not almirah.is_open, 5.0)
	check(almirah.occupant == _player, "he shuts himself in the almirah")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED), 40.0)
	check(GameState.has_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED) and chase.opened.size() == 2 and chase.opened[0] == 0 and chase.opened[1] == 1,
		"it opened two others (%s), not his, and went" % [chase.opened])
	almirah.let_out()
	await _until(func() -> bool: return almirah.occupant == null and not _player.is_input_locked(), 5.0)
	await _until(func() -> bool: return GameState.objective == "Find the generator", 10.0)
	check(GameState.objective == "Find the generator", "he steps out: find the generator")


# --- Scenes 10 to 12 ------------------------------------------------------------------------

func _start_the_generator() -> void:
	var generator := _level.get_node("Building/Investigation/Generator") as GeneratorSet
	await _aim_and_use((generator.get_node("Valve") as Node3D).global_position)
	check(generator.fuel_open, "the fuel valve, open")
	await _walk_to(Vector3(24.7, -3.0, -1.55), "round to the generator's control panel")
	await _aim_and_use((generator.get_node("Switch") as Node3D).global_position)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.GENERATOR_RUNNING), 8.0)
	var landing := _level.get_node("Building/Lights/Landing0") as PoweredLight
	check(generator.running and landing.is_powered, "the switch: it runs, and the stair lamps are back")
	await _until(func() -> bool: return GameState.objective == "See what is on it", 10.0)


func _watch_maya() -> void:
	var camera := _level.get_node("Building/Investigation/MayaCamcorder") as ChargingCamcorder
	check(camera.awake, "Maya's camcorder woke on its charger")
	await _aim_and_use(camera.global_position + Vector3(0, 1.15, 0.1))
	var generator := _level.get_node("Generator") as GeneratorAndDouble
	check(_cam.playback.is_open() and _cam.playback.clip == generator.maya_clip, "her last recording plays")
	# Alive on her own tape (owner, 6 Dec 2026), not her ghost.
	var her := _level.get_node("MayaRecorded") as MayaRecorded
	await frames(3)
	var alive_skin := false
	for mesh: MeshInstance3D in her.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var worn := mesh.get_active_material(i)
			alive_skin = alive_skin or (worn != null and worn.resource_path.ends_with("maya_alive_skin.tres"))
	var on_tape := true
	for mesh: MeshInstance3D in her.find_children("*", "MeshInstance3D", true, false):
		on_tape = on_tape and mesh.layers == CameraLayers.bit(CameraLayers.TAPE)
	check(her.visible and alive_skin and on_tape and not (_level.get_node("MayaGhost") as Node3D).visible,
		"on her tape: Maya alive (her own skin, the tape only), not her ghost")
	var lens_yaw := her.rotation.y
	var turned := 0.0
	var talked := false
	var deadline := Time.get_ticks_msec() + int(60.0 * 1000.0 / Engine.time_scale)
	while _cam.playback.t < _cam.playback.clip.last_time() - 0.05 and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		turned = maxf(turned, absf(angle_difference(lens_yaw, her.rotation.y)))
		for mesh: MeshInstance3D in her.find_children("*", "MeshInstance3D", true, false):
			var shape := mesh.find_blend_shape_by_name(&"Scream")
			talked = talked or (shape >= 0 and mesh.get_blend_shape_value(shape) > 0.05)
	check(talked, "her mouth moves with her lines")
	check(turned > 0.2 and absf(angle_difference(lens_yaw, her.rotation.y)) < 0.05,
		"at the knock she looks past the lens to her door (%.0f deg), and back for her last words" % rad_to_deg(turned))
	await seconds(0.5)
	await _press(&"playback")
	check(GameState.has_flag(StoryFlags.MAYA_FINAL_RECORDING_HEARD), "watched to its end: \"Don't let it—\"")


func _the_double() -> void:
	var double := _level.get_node("Double") as StandInMan
	# He walks a little and stops: his footsteps go on.
	await _walk_to(Vector3(11.5, -3.0, -2.6), "a few steps out from the wall")
	await seconds(2.5)
	_player.rotation.y = -PI / 2.0                      # facing +X: down the hall
	await frames(2)
	check(double.visible, "his double stands at the hall's far end (for the lens)")
	await _hold(&"camera_raise", 1.5)
	await _until(func() -> bool: return GameState.objective == "Look at the clips", 8.0)
	check(GameState.objective == "Look at the clips", "two clips on the card he never shot")
	await _press(&"playback")
	await seconds(4.0)
	await _press(&"playback")
	await _until(func() -> bool: return GameState.has_flag(&"false_footage_seen"), 5.0)
	await seconds(6.0)
	await _hold(&"camera_raise", 0.6)
	check(double.visible or GameState.has_flag(StoryFlags.ESCAPE_STARTED), "a figure behind him, through the camera")
	_player.rotation.y += PI                            # he turns: nobody
	await seconds(0.6)
	_player.rotation.y -= PI
	await _hold(&"camera_raise", 0.6)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.ESCAPE_STARTED), 16.0)
	check(GameState.objective == "GET OUT", "closer; GET OUT")


func _through_the_basement_door() -> void:
	await _walk_until(Vector3(2.0, -3.0, -1.05), func() -> bool: return _player.global_position.y > -0.5, "through the basement door")
	await frames(3)
	check(_player.global_position.y > -0.5 and _player.global_position.distance_to(Vector3(3.4, 0, 1.4)) < 1.0,
		"no stairs: he is in the lobby")
	var register := _level.get_node("Building/Investigation/VisitorsRegister") as ExamineItem
	check(register.item.description.contains("FLAT 307") and register.item.description.contains("name TBD"),
		"the register's last line is his name, flat 307")


func _out_of_the_gate() -> void:
	await _walk_until(Vector3(3.5, 0, 15.2), func() -> bool: return _player.global_position.x > 20.0, "out through the gate")
	await frames(3)
	check(_player.global_position.distance_to(Vector3(25.6, 0, -0.8)) < 1.0, "he is back inside, at the corridor's far end")


func _out_of_the_lobby() -> void:
	await _walk_until(Vector3(4.0, 0, 9.0), func() -> bool: return _player.global_position.y > 8.5, "out of the lobby's way out")
	await frames(3)
	check(_player.global_position.y > 8.5, "the 3rd floor's corridor")
	_player.global_position = Vector3(5.0, 6.05, -0.8)           # as if back down the stairs: the 2nd floor
	await frames(3)
	check(_player.global_position.distance_to(Vector3(5.0, 9.0, -0.8)) < 0.5,
		"back down the stairs: the 3rd floor again (the only way on is 307)")


func _the_end() -> void:
	var seated := _level.get_node("Seated") as StandInMan
	await _until(func() -> bool: return seated.visible, 8.0)
	check(seated.visible, "the TV shows him on the cot")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.TRAPPED_IN_307), 60.0)
	var door := _level.get_node("Building/Doors/Door_307") as Door
	check(not door.is_open and door.locked, "the door shut on him")


# --- Helpers ---------------------------------------------------------------------------

## Walks toward `target` until `arrived` (the building moved him somewhere else).
func _walk_until(target: Vector3, arrived: Callable, label: String) -> bool:
	Input.action_press(&"move_forward")
	var deadline := Time.get_ticks_msec() + int(15000 / Engine.time_scale)
	while not arrived.call() and Time.get_ticks_msec() < deadline:
		var to := target - _player.global_position
		if not _player.is_input_locked():
			_player.rotation.y = atan2(-to.x, -to.z)
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	return check(arrived.call(), label, "at %s" % _round(_player.global_position))


func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		for i in 3:
			await get_tree().process_frame


func _hold(action: StringName, held: float) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await seconds(held)
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	for i in 3:
		await get_tree().process_frame


func _aim_and_use(point: Vector3) -> bool:
	var look := point - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	var used := _player.interactor.try_interact(_player)
	await frames(2)
	_player.head.rotation.x = 0.0
	return used


## Picks up an ExamineItem, looks, puts it back.
func _look_at_item(item: Node3D) -> void:
	await _aim_and_use(item.global_position + Vector3.UP * 0.03)
	await frames(4)
	if _player.inspector.is_active():
		_player.inspector.close()
	await frames(4)


func _until(test: Callable, game_seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(game_seconds * 1000.0 / Engine.time_scale)
	while not test.call() and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	return test.call()


func _wait_voice() -> void:
	if Voice.is_playing:
		await Voice.sequence_finished


func _in_order(expected: Array, actual: Array) -> bool:
	var i := 0
	for item in actual:
		if i < expected.size() and item == expected[i]:
			i += 1
	return i == expected.size()


func _round(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]
