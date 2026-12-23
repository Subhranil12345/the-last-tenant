extends TestSuite
## Walks Part I, Matsubara Heights (the Japanese conversion, approved 13 Dec
## 2026; its screenplay S0-S11 in the proposal doc), like a player: real
## movement input, steering toward waypoints, the keys he would press,
## story triggers firing as they would in play. Fails with the exact spot if
## he gets stuck anywhere, and checks that lines, objectives and story flags
## come in the screenplay's order.
##
## The brief's rule, tested here: nothing needs the camcorder. He never
## raises it, records or plays anything back, and the game still ends; no
## door or trigger waits on a camcorder flag; every figure he meets is drawn
## for his eyes (the one exception is 407's TV, a screen in the room).
##
##   Godot_console.exe --headless --path . res://tests/building_playthrough_test.tscn
##
## It saves as it goes: the save at every checkpoint must be the one in
## tests/data/checkpoint_saves.json, which save_test loads. After the story's
## flags change on purpose, `-- --write-saves` writes that file again.
## `-- --from-save=<flag>` starts from that save instead and walks on to the
## end (or to `--to=<flag>`): run it for a checkpoint whose beat has changed.
## `--film=<folder>` (run without --headless) keeps a small picture of what he
## sees every FILM_EVERY game seconds, named by the time and where he stands.

const LEVEL := preload("res://levels/part1/part1.tscn")
const REACHED := 0.35          # metres, horizontal
const STUCK_SECONDS := 2.0     # no progress for this long (while in control) = stuck
const STARE_LIMIT := 5.5       # seconds a figure may stand still in his view (Maya's two lines are the longest)

# The lines spoken on the critical path, in order (English subtitles of the
# Japanese lines: story/text/text_table.json). [Captions] are not voice.
const EXPECTED_LINES: Array[String] = [
	"Hi, everyone. Tonight I'm checking out a tip a viewer sent in.",
	"...Who's there?",
	"Excuse me... is anyone here?",
	"...What was that?",
	"It's empty.",
	"Stop!",
	"...Third floor?",
	"...Is it gone?",
	"You can't stay here.",
	"Get out!",
]
const EXPECTED_OBJECTIVES: Array[String] = [
	"Look for the caretaker", "Room 407", "Find a way upstairs", "Room 407", "Hide", "Room 407",
	"Get out", "Get the power back", "Hide", "Get the power back", "Get out",
]
# Must come in this order (other flags may come between).
const EXPECTED_FLAGS: Array[StringName] = [
	&"submission_shown", &"gate_entered", &"window_figure_seen", &"yard_runner_seen", &"yard_gate_slammed", &"lobby_entered", &"lobby_called_out",
	&"caretaker_log_read", &"corridor_1_clear", &"knocks_ground_found", &"lift_called", &"lift_figure_seen",
	&"corridor_2_clear", &"entered_103", &"closet_103_slammed",
	&"screens_opened", &"water_from_above", &"corridor_3_clear", &"at_riser_203", &"charge_203_escaped", &"riser_knocks_heard", &"maya_landing",
	&"maya_landing_seen", &"stairs_wont_go_up", &"maya_lunged", &"store_vent_open", &"store_vent_out", &"has_stair_fuse", &"stair_fuse_fitted",
	&"stairs_freed", &"entered_303", &"portraits_matched", &"sat_in_the_ring", &"tape_stopped",
	&"footprints_followed", &"door_306_battered", &"entered_305", &"has_key_307",
	&"chase_305_survived", &"corridor_4_clear", &"entered_307", &"tv_307_seen", &"power_out", &"maya_warning_heard",
	&"bay_hatch_open", &"laundry_vent_open", &"escaped_307", &"occupant_seen", &"occupant_hunt_survived", &"generator_running", &"escape_started",
	&"looped_to_third", &"his_name_in_register", &"trapped_in_307",
]
# The Investigation's camcorder and playback flags: nothing may wait on one.
const CAMERA_FLAGS: Array[StringName] = [
	&"footage_reviewed_307", &"maya_card_played", &"maya_archive_found", &"maya_final_recording_heard",
	&"false_footage_seen", &"hum_103_recorded", &"tv_woman_seen", &"footprint_figure_seen", &"basement_keys_taken",
	&"maya_apparition_seen",
]

# Each entry: [label, waypoint] or [label, Callable action].
var _route: Array = []
var _level: Node3D
var _player: Player
var _cam: Camcorder
var _phone: Phone
var _lines: Array[String] = []
var _objectives: Array[String] = []
var _hints: Array[String] = []
var _flags: Array[StringName] = []
var _stopped: bool = false
## Each checkpoint as SaveGame wrote it: {place, flags (sorted), items}.
var _saves: Dictionary = {}
## The saved checkpoint this run started from ("": the street), and the one it ends at.
var _from: StringName = &""
var _to: StringName = &""
## Figures seen on a layer his eyes don't draw (outside 407's TV).
var _hidden_figures: Array[String] = []
var _figures_seen: Dictionary = {}
## Per figure, the longest it stood still in front of him (owner, 13 Dec
## 2026: "the ghost just stands there after the scare which is weird").
var _longest_stare: Dictionary = {}


const FILM_EVERY := 0.4


func _film(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var shot := 0
	get_window().unfocusable = true                          # whoever is at the computer keeps their mouse
	get_tree().process_frame.connect(func() -> void: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	while is_inside_tree():
		await get_tree().create_timer(FILM_EVERY, false).timeout
		await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		picture.resize(640, 360, Image.INTERPOLATE_BILINEAR)
		picture.save_jpg("%s/%04d_%s.jpg" % [folder, shot, _round(_player.global_position).replace(" ", "")], 0.85)
		shot += 1


func _ready() -> void:
	Engine.time_scale = 3.0
	Voice.line_started.connect(func(line: DialogueLine) -> void: _lines.append(line.text))
	Events.tutorial_prompt_shown.connect(func(text: String, _seconds: float) -> void: _hints.append(text))
	GameState.objective_changed.connect(func(text: String) -> void:
		if not text.is_empty():
			_objectives.append(text))
	GameState.flag_changed.connect(func(flag: StringName, value: bool) -> void:
		if value:
			_flags.append(flag))
	SaveGame.path = "user://test_playthrough_%d.json" % OS.get_process_id()
	SaveGame.enabled = true
	Events.game_saved.connect(func() -> void:
		var saved := SaveGame.read()
		_saves[String(saved.checkpoint)] = SavedGames.plain(saved))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from-save="):
			_from = StringName(arg.trim_prefix("--from-save="))
			SavedGames.go_on_from(_from)
		elif arg.begins_with("--to="):
			_to = StringName(arg.trim_prefix("--to="))
		elif arg.begins_with("--film="):
			_film.call_deferred(arg.trim_prefix("--film="))
	_level = LEVEL.instantiate()
	(_level.get_node("Arrival") as Arrival).cold_open_intro = false  # this test walks the street route with player control
	add_child(_level)
	_player = _level.get_node("Player")
	_cam = _player.camcorder
	_phone = _level.get_node("Phone") as Phone
	await frames(5)
	if Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--film=")):
		await get_tree().create_timer(12.0).timeout           # the GPU builds its shaders first
	_build_route()
	# The hunt's search is at random; here it opens the two almirahs against
	# the north wall nearest the stairs, and he hides in the one on the south wall.
	(_level.get_node("Chase") as Chase).forced_search = [0, 1]
	_watch_figures()

	if _from.is_empty():
		section("No gate needs the camcorder")
		_no_camera_gates()

	section("Part I, Matsubara Heights: the critical path, walked with real input")
	var waiting := not _from.is_empty()
	for step: Array in _route:
		if waiting:
			waiting = step[0] != SavedGames.AFTER[_from]
			continue
		if _stopped or (not _to.is_empty() and GameState.has_flag(_to)):
			break
		var label: String = step[0]
		if step[1] is Callable:
			await (step[1] as Callable).call()
			continue
		if not await _walk_to(step[1], label, label.begins_with("run:")):
			break  # Everything after a blockage would fail too.
	if not _from.is_empty():
		var goal := _to if not _to.is_empty() else StoryFlags.TRAPPED_IN_307
		check(GameState.has_flag(goal), "from the save at %s he walks on to %s" % [_from, goal])
		SaveGame.clear()
		finish()
		return
	check(GameState.has_flag(StoryFlags.TRAPPED_IN_307) and (_level.get_node("EndCard") as CanvasLayer).visible,
		"Part I completes: his name in the register, three knocks and a fourth, the title card")
	check(_cam.clips.is_empty() and not _cam.is_recording,
		"and he never filmed anything: the camcorder is optional (%d clips)" % _cam.clips.size())
	check(_hidden_figures.is_empty(), "every figure he met was drawn for his eyes (%s)" % [_figures_seen.keys()],
		", ".join(_hidden_figures))
	var lingered: Array[String] = []
	for who: String in _longest_stare:
		if float(_longest_stare[who]) > STARE_LIMIT:
			lingered.append("%s %.1f s" % [who, _longest_stare[who]])
	check(lingered.is_empty(), "no figure stands still in his view for more than %.0f s after its scare (longest: %s)"
		% [STARE_LIMIT, _longest_stare], ", ".join(lingered))

	section("Saved as he went")
	_saved_games()

	section("The Occupant: what it did, encounter by encounter")
	_occupant_log()

	section("Story regression")
	check(_lines == EXPECTED_LINES, "dialogue plays in screenplay order (%d lines)" % _lines.size(),
		"expected %s\n        actual   %s" % [EXPECTED_LINES, _lines])
	check(EXPECTED_OBJECTIVES == _objectives, "objectives change in order",
		"expected %s, actual %s" % [EXPECTED_OBJECTIVES, _objectives])
	check(_in_order(EXPECTED_FLAGS, _flags), "story flags are set in order",
		"expected %s, actual %s" % [EXPECTED_FLAGS, _flags])
	finish()


func _build_route() -> void:
	_route = [
		["S0: no camcorder, nothing filming; 407's window is lit", _arrives],
		["S0: east along the back road", Vector3(11, -0.15, 61.2)],
		["S0: up the east lane", Vector3(11, -0.15, 40.0)],
		["S0: out of the lane onto the main road", Vector3(11, -0.15, 20.5)],
		["S0: the tip, read on the phone", _the_tip],
		["S0: across the road, up the kerb to the gate", Vector3(3.5, 0, 15.2)],
		["through the compound gate", Vector3(3.5, 0, 12.5)],
		["S1: the window goes dark; a bicycle crashes over; its bell rings by itself", _the_yard],
		["yard, at the building entrance (the auto-lock doors part)", Vector3(4.0, 0, 9.2)],
		["inside the lobby", Vector3(4.0, 0, 5.0)],
		["to the desk", Vector3(5.6, 0, 5.8)],
		["S2: the caretaker's log", _the_log],
		["into the ground floor corridor", Vector3(8.5, 0, -0.8)],
		["1F: the number that belongs upstairs", _false_number],
		["S2: the knocks move farther away", _the_knocks],
		["1F: take the service passage behind 106", _passage.bind(SERVICE, 0.0)],
		["along the ground floor corridor to its far door", Vector3(24.5, 0, -1.0)],
		["S2: at the far door (padlocked), nothing", _at_the_far_door],
		["back along the corridor toward the lobby", Vector3(9.0, 0, -0.8)],
		["lobby to the stair landing, by the lift", Vector3(2.4, 0, -0.6)],
		["S2: a figure waiting at the lift", _the_lift],
		["across the landing, past the lift, to flight A", Vector3(0.9, 0, -0.8)],
	]
	_route += _up_a_floor(0)
	_route += [
		["2F: the way on up is shut", _stairs_shut.bind("Gate_2F")],
		["2F: around the laundry", _passage.bind(FAMILY, 3.0)],
		["2F: put the family upright", _family_portrait],
		["1st floor: the corridor to 103", Vector3(13.5, 3.0, -0.8)],
		["through 103's door, which stands ajar", Vector3(13.5, 3.0, 1.6)],
		["S3: a bang in the closet", _the_closet_slams],
		["S3: the two shadow screens", _shadow_screens],
		["to the bedroom doorway", Vector3(13.1, 3.0, 5.9)],
		["S3: looking in at the closet, it bangs again", _the_closet_bangs_again],
		["into the bedroom", Vector3(10.6, 3.0, 5.9)],
		["S3: he slides the closet open: futons, nothing else", _the_closet_is_empty],
		["to the nightstand under the bedroom window", Vector3(10.8, 3.0, 7.1)],
		["S3: the photograph; behind him the fusuma slides shut; he slides it open", _the_fusuma],
		["back to the bedroom doorway", Vector3(10.6, 3.0, 5.9)],
		["out of the bedroom", Vector3(13.1, 3.0, 5.9)],
		["S3: water from above", _water_from_above],
		["S3: and from the stairs, the gate", _the_gate_opens],
		["from the save: in by the screens' opening", _in_by_the_opening],
		["to the kitchen doorway", Vector3(13.1, 3.0, 2.7)],
		["into the kitchen", Vector3(10.4, 3.0, 2.7)],
		["S3: the drip, through the ceiling", _the_drip],
		["back to the kitchen doorway", Vector3(13.1, 3.0, 2.7)],
		["round the first open screen", Vector3(13.87, 3.0, 2.65)],
		["back through its opening", Vector3(13.87, 3.0, 1.5)],
		["to 103's door", Vector3(13.5, 3.0, 1.1)],
		["out of 103", Vector3(13.5, 3.0, -0.8)],
		["2F: return through the utility room", _passage.bind(LAUNDRY, 3.0, true)],
		["back along the corridor", Vector3(0.9, 3.0, -0.8)],
		["2F: the way up is open now", _stairs_open.bind("Gate_2F")],
	]
	_route += _up_a_floor(1)
	_route += [
		["3F: the next flight is shut too", _stairs_shut.bind("Gate_3F")],
		["3F: echo the three contacts", _relays],
		["3F: through the wet repair bay", _passage.bind(REPAIR.slice(1), 6.0)],
		["2nd floor: the corridor to 203", Vector3(13.5, 6.0, -0.8)],
		["through 203's door, open now", Vector3(13.5, 6.0, 1.6)],
		["to the kitchen doorway", Vector3(13.1, 6.0, 2.7)],
		["into the kitchen", Vector3(10.45, 6.0, 2.7)],
		["to the opened riser", Vector3(10.5, 6.0, 1.15)],
		["S4: the water runs to the riser and climbs it", _the_water_climbs],
		["back to the kitchen doorway", Vector3(10.45, 6.0, 2.7)],
		["out into the front room", Vector3(12.6, 6.0, 3.0)],
		["S4: a shape behind the frosted door; it bangs open; it charges", _the_charge],
		["run: to the front door", Vector3(13.5, 6.0, 1.6)],
		["S4: pull the jammed door free", _free_door.bind("Door_203")],
		["run: out of 203", Vector3(13.5, 6.0, -0.8)],
		["S4: the door shuts on it; knocks climb the riser", _the_riser_knocks],
		["3F: back around the damaged wall", _passage.bind(REPAIR, 6.0, true)],
		["back along the corridor", Vector3(0.9, 6.0, -0.8)],
		["3F: the way up stands open", _stairs_open.bind("Gate_3F")],
		["S5: Maya is there already, past the end of the wall", _maya_on_the_landing],
		["2nd floor: up flight A", Vector3(0.7, 7.6, -4.4)],
		["round the stair divider: nobody", Vector3(2.3, 7.6, -4.4)],
		["S5: up flight B... and he is on the 2nd floor again", _the_stairs_will_not_go_up],
		["2nd floor again: off the stairs", Vector3(2.3, 6.0, -1.0)],
		["3F: past the repairs to the breaker", _passage.bind(REPAIR, 6.0)],
		["to the red breaker on 3F", Vector3(18.05, 6.0, -0.8)],
		["S5: Maya strikes at the tripped breaker", _trip_breaker],
		["3F: back to the bay's doorway", Vector3(15.1, 6.0, -0.8)],
		["into the bay", Vector3(15.1, 6.0, -2.85)],
		["to the grating in its wall", Vector3(15.5, 6.0, -3.9)],
		["S5: off with the grating, and through the duct", _through_the_duct],
		["S5: the store that reads 306: the fuse", _take_fuse],
		["S5: back along the duct; legs go by the louvre", _back_past_the_louvre],
		["back to the bay's doorway", Vector3(15.1, 6.0, -2.85)],
		["out of the bay", Vector3(15.1, 6.0, -0.8)],
		["return to the breaker", Vector3(18.05, 6.0, -0.8)],
		["S5: restore the stair lights", _reset_breaker],
		["3F: back through the wet bay under power", _passage.bind(REPAIR, 6.0, true)],
		["to the stairs", Vector3(0.9, 6.0, -0.8)],
		["up flight A again", Vector3(0.7, 7.6, -4.4)],
		["across the half-landing", Vector3(2.3, 7.6, -4.4)],
		["up flight B", Vector3(2.3, 9.0, -1.0)],
		["onto the 3rd floor's landing", Vector3(0.9, 9.0, -0.8)],
		["4F: around the closed fire door", _west_wing],
		["3rd floor: the corridor to 303", Vector3(13.5, 9.0, -0.8)],
		["through 303's door, open now", Vector3(13.5, 9.0, 1.6)],
		["towards the kitchen", Vector3(12.2, 9.0, 2.2)],
		["S6: the deck plays; knocks travel; empty doorway", _the_knocks_in_303],
		["past the bed to where the hall begins", Vector3(13.4, 9.0, 4.3)],
		["round to the empty place in the ring", Vector3(13.6, 9.0, 4.7)],
		["S6: the photographs", _match_portraits],
		["S6: he takes the empty place; the seats creak in the dark; it is at his face", _the_eighth_place],
		["back past the bed", Vector3(13.4, 9.0, 4.3)],
		["back to 303's door", Vector3(13.5, 9.0, 1.6)],
		["out of 303", Vector3(13.5, 9.0, -0.8)],
		["along the footprints to 305", Vector3(19.5, 9.0, -0.8)],
		["S7: at 305's door, the door behind him is battered", _the_door_behind_him],
		["through 305's door, open now", Vector3(19.5, 9.0, 1.6)],
		["to the desk", Vector3(18.93, 9.0, 2.12)],
		["S7: 407's spare key in the desk", _the_key],
		["S7, the steps begin: back from the desk", Vector3(19.3, 9.0, 1.6)],
		["past the cartons", Vector3(16.5, 9.0, 2.3)],
		["to the bedroom doorway", Vector3(16.9, 9.0, 3.6)],
		["into the bedroom", Vector3(16.9, 9.0, 5.2)],
		["to the almirah", Vector3(16.45, 9.0, 6.1)],
		["S7: he hides in the almirah; it comes in, stands at its doors, and goes", _hide_from_it],
		["back to the bedroom doorway", Vector3(16.9, 9.0, 5.2)],
		["out of the bedroom", Vector3(16.9, 9.0, 3.6)],
		["across the front room", Vector3(18.2, 9.0, 1.9)],
		["back to 305's door", Vector3(19.5, 9.0, 1.5)],
		["out of 305", Vector3(19.5, 9.0, -0.8)],
		["4F: learn to move quietly", _silent_crossing],
		["the corridor to 407", Vector3(25.5, 9.0, -0.8)],
		["through 407's door, opened by the key", Vector3(25.5, 9.0, 1.4)],
		["to the TV", Vector3(22.45, 9.0, 1.65)],
		["S8: the TV fails; it is at his face; what the dead set shows him", _room_407],
		["run: to 407's door", Vector3(25.5, 9.0, 1.6)],
		["run: out of 407", Vector3(25.5, 9.0, -0.5)],
		["S8b: down the building, it after him and in his way", _the_flight],
		["ground floor: into the lobby", Vector3(3.6, 0, 0.6)],
		["to the entrance", Vector3(4.0, 0, 7.4)],
		["S9: the auto-lock doors are shut and dead", _the_doors_are_dead],
		["back to the landing", Vector3(0.9, 0, -0.8)],
		["ground floor: to the top of flight B", Vector3(2.3, 0, -1.0)],
		["down flight B", Vector3(2.3, -1.4, -4.4)],
		["S10: it followed him from upstairs", _pursuit_on_stairs],
		["run: across the half-landing", Vector3(0.7, -1.4, -4.4)],
		["run: down flight A to the basement", Vector3(0.7, -3.0, -1.0)],
		["run: through the basement door", Vector3(4.7, -3.0, -0.8)],
		["run: along the hall", Vector3(11.5, -3.0, -0.6)],
		["S10: lose it in the hall and hide", _the_hunt],
		["to the generator-room door", Vector3(20.2, -3.0, -1.9)],
		["through it, onto the landing", Vector3(22.2, -3.0, -2.0)],
		["down the five steps into the water", Vector3(24.6, -4.0, -2.0)],
		["S10: the mannequins: heard, one wakes and comes; quiet, it stops dead; creeping past", _past_the_mannequins],
		["up the step onto the plinth, to the fuel valve", Vector3(40.75, -3.6, -2.1)],
		["S10: the valve, the switch: it runs", _start_the_generator],
		["down off the plinth into the water", Vector3(39.4, -4.0, -0.6)],
		["back through the water to the steps", Vector3(24.6, -4.0, -2.0)],
		["up the steps to the landing", Vector3(22.2, -3.0, -2.0)],
		["back into the hall", Vector3(20.2, -3.0, -1.9)],
		["run: along the hall", Vector3(10.5, -3.0, -0.8)],
		["run: to the basement door, latch side", Vector3(4.4, -3.0, -1.15)],
		["run: through it", Vector3(2.0, -3.0, -1.05)],
		["to the foot of flight A", Vector3(0.7, -3.0, -1.0)],
		["up flight A", Vector3(0.7, -1.4, -4.4)],
		["across the half-landing", Vector3(2.3, -1.4, -4.4)],
		["up flight B to the ground floor", Vector3(2.3, 0.0, -1.0)],
		["run: into the lobby", Vector3(3.6, 0, 0.6)],
		["run: to the entrance", Vector3(4.0, 0, 7.4)],
		["S11: the attack outside and waking in 407", _out_of_the_entrance],
		["S11: the register by the TV; knocks; black", _the_end],
	]


const SERVICE: Array[Vector2] = [Vector2(17.7, -0.8), Vector2(17.7, -4.0), Vector2(23.6, -4.0), Vector2(23.6, -0.8)]
const FAMILY: Array[Vector2] = [Vector2(9.1, -0.8), Vector2(9.1, -2.47), Vector2(11.15, -2.47), Vector2(11.15, -0.8)]
const LAUNDRY: Array[Vector2] = [Vector2(9.1, -0.8), Vector2(9.1, -4.87), Vector2(11.38, -4.87), Vector2(11.14, -0.8)]
const REPAIR: Array[Vector2] = [Vector2(9.75, -0.8), Vector2(9.75, -5.04), Vector2(12.66, -5.04),
	Vector2(12.66, -2.85), Vector2(15.1, -2.85), Vector2(15.1, -0.8)]
const KITCHEN_LINK: Array[Vector2] = [Vector2(13.1, 2.7), Vector2(10.9, 2.7), Vector2(10.9, 5.82)]
const DOGLEG: Array[Vector2] = [Vector2(3.95, -0.8), Vector2(3.95, 2.7), Vector2(6.3, 2.7), Vector2(6.3, -0.8)]
## Under 3F's floor, from the hatch to the laundry's wall.
const SHAFT: Array[Vector2] = [Vector2(13.4, -4.9), Vector2(13.4, -4.3), Vector2(12.95, -4.3)]
## In the wall between the repair bay and the store.
const STORE_DUCT: Array[Vector2] = [Vector2(17.2, -3.9), Vector2(17.2, -2.4), Vector2(17.95, -2.4)]
const HIDDEN: Array[Vector2] = [Vector2(3.95, 2.7), Vector2(2.04, 2.7), Vector2(2.04, 4.56),
	Vector2(7.99, 4.56), Vector2(7.99, 2.7), Vector2(6.3, 2.7)]


func _passage(points: Array[Vector2], height: float, reverse := false, sprint := false) -> void:
	for i in points.size():
		var p := points[points.size() - 1 - i if reverse else i]
		var goal := Vector3(p.x, height, p.y)
		var near := 0.3 if sprint else 0.16
		if not await _walk_until(goal, func() -> bool:
					return Vector2(_player.global_position.x - goal.x, _player.global_position.z - goal.z).length() < near,
				"%s the passage to %s" % ["run" if sprint else "walk", goal], sprint):
			return


func _west_wing() -> void:
	var door := _level.get_node("Building/FireDoor") as SlidingDoor
	check(door.is_shut(), "the 4F cross-door is closed on the first climb")
	await _passage(DOGLEG, 9.0)
	await _passage(HIDDEN, 9.0, true)
	await _passage(DOGLEG, 9.0)


## Before a storey's own work is done, the flight up from it is shut (owner, 23
## Dec 2026: "the user can straight away run to the 4th floor and find 407
## locked"): he tries the gate, then walks at it.
func _stairs_shut(label: String) -> void:
	var gate := _level.get_node("Building/StairGates/" + label) as StairGate
	var y := gate.global_position.y
	await _walk_to(Vector3(0.7, y, -0.8), "to the gate")
	var asked := GameState.objective
	var used := await _aim_and_use(gate.to_global(Vector3(0.6, 1.2, 0.0)))
	check(used and gate.tries == 1 and not gate.is_open and gate.use.prompt == "Padlocked",
		"%s: he tries it: padlocked (\"%s\" still asked of him)" % [label, asked])
	_player.rotation.y = 0.0
	Input.action_press(&"move_forward")
	await seconds(1.2)
	Input.action_release(&"move_forward")
	check(_player.global_position.y < y + 0.1 and _player.global_position.z > -1.57, "%s holds: no way up yet" % label)
	await _walk_to(Vector3(0.9, y, -0.8), "back from the gate")


func _stairs_open(label: String) -> void:
	var gate := _level.get_node("Building/StairGates/" + label) as StairGate
	check(gate.is_open and gate.padlock.position.y < 0.02 and absf(gate.pitch - StairGate.OPEN_PITCH) < 0.0001,
		"%s stands open, its padlock on the floor" % label)


func _up_a_floor(n: int) -> Array:
	var y := n * 3.0
	return [
		["floor %d: up flight A" % n, Vector3(0.7, y + 1.6, -4.4)],
		["floor %d: across the half-landing" % n, Vector3(2.3, y + 1.6, -4.4)],
		["floor %d: up flight B" % n, Vector3(2.3, y + 3.0, -1.0)],
		["floor %d: onto the landing" % (n + 1), Vector3(0.9, y + 3.0, -0.8)],
	]


# --- Checks over the whole run ---------------------------------------------------------

func _saved_games() -> void:
	if OS.get_cmdline_user_args().has("--write-saves"):
		SavedGames.write_all(_saves)
		print("        wrote ", SavedGames.FILE)
	var expected := SavedGames.all()
	var wrong: Array[String] = []
	for point in Checkpoints.TABLE:
		var id := String(point.flag as StringName)
		if not _saves.has(id):
			wrong.append("%s was never saved" % id)
		elif _saves[id] != expected.get(id):
			wrong.append("%s: saved %s, the file has %s" % [id, _saves[id], expected.get(id)])
	check(wrong.is_empty() and _saves.size() == Checkpoints.TABLE.size(),
		"every checkpoint was saved once, as tests/data/checkpoint_saves.json has it (%d)" % _saves.size(), "\n        ".join(wrong))
	check(not SaveGame.has_save(), "at the end there is nothing to go on from")


## The doors and triggers on the chain never wait on The Investigation's
## camcorder or playback flags.
func _no_camera_gates() -> void:
	var offending: Array[String] = []
	for door: Door in _level.find_children("*", "Door", true, false):
		if CAMERA_FLAGS.has(door.unlock_flag):
			offending.append("%s unlocks on %s" % [door.name, door.unlock_flag])
	for trigger: StoryTrigger in _level.find_children("*", "StoryTrigger", true, false):
		for flag in trigger.required_flags:
			if CAMERA_FLAGS.has(flag):
				offending.append("%s needs %s" % [trigger.name, flag])
	check(offending.is_empty(), "no door or story trigger waits on a camcorder or playback flag", ", ".join(offending))
	var chain := {"Door_103": StoryFlags.CORRIDOR_2_CLEAR, "Door_203": StoryFlags.CORRIDOR_3_CLEAR,
		"Door_303": StoryFlags.RISER_KNOCKS_HEARD, "Door_305": StoryFlags.FOOTPRINTS_FOLLOWED, "Door_307": StoryFlags.CORRIDOR_4_CLEAR,
		"Door_Basement": StoryFlags.POWER_OUT}
	var wrong: Array[String] = []
	for door_name: String in chain:
		var door := _level.get_node("Building/Doors/" + door_name) as Door
		if not door.locked or door.unlock_flag != chain[door_name]:
			wrong.append("%s (%s, %s)" % [door_name, door.locked, door.unlock_flag])
	check(wrong.is_empty(), "the chain's doors are locked until the beat that leads to each", ", ".join(wrong))


## Every physics frame: a figure that is showing must be on layer 1 (his
## eyes), except the one on 407's TV picture (the BODY layer: a screen).
func _watch_figures() -> void:
	var figures: Array[Node3D] = []
	for figure_name: String in ["Occupant", "Apparition", "MayaGhost"]:
		figures.append(_level.get_node(figure_name) as Node3D)
	var tv_layer := CameraLayers.bit(CameraLayers.BODY)
	var still := {}
	var last := {}
	get_tree().physics_frame.connect(func() -> void:
		var dt := get_physics_process_delta_time()
		var eye := _player.camera.global_transform
		for figure in figures:
			var head := figure.global_position + Vector3.UP * 1.3
			var in_view := figure.visible and (-eye.basis.z).dot((head - eye.origin).normalized()) > 0.7
			var moved := figure.global_position.distance_to(last.get(figure.name, figure.global_position)) > 0.002
			last[figure.name] = figure.global_position
			var on_screen_only := figure.name == "Apparition" and figure.visible \
					and (figure.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).layers == tv_layer
			if in_view and not moved and not on_screen_only and not _player.is_input_locked():
				still[figure.name] = float(still.get(figure.name, 0.0)) + dt
				_longest_stare[figure.name] = maxf(float(_longest_stare.get(figure.name, 0.0)), still[figure.name])
			else:
				still[figure.name] = 0.0
			if not figure.visible:
				continue
			_figures_seen[figure.name] = true
			for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
				if mesh.layers != 1 and not (figure.name == "Apparition" and mesh.layers == tv_layer):
					var what := "%s on layers %d (%s)" % [figure.name, mesh.layers, GameState.objective]
					if not _hidden_figures.has(what):
						_hidden_figures.append(what)
					break)


# --- S0 to S2 -------------------------------------------------------------------------

func _arrives() -> void:
	await frames(3)
	var way_in := _level.get_node("WayIn") as WayIn
	# Owner, 13 Dec 2026: no camcorder in the opening, nor anywhere in this story.
	check(not _cam.available and not _cam.is_raised and not _cam.is_recording and way_in.window_lit,
		"no camcorder, nothing filming; 407's window is lit from the street")
	# Owner, 18 Dec 2026: "the sprint should come in earlier in the game".
	check(_player.sprint_unlock_flag.is_empty() and _player._can_sprint(), "he can run from the start")


func _the_tip() -> void:
	await _until(func() -> bool: return GameState.has_flag(&"submission_shown"), 20.0)
	await _until(func() -> bool: return not _phone.is_open, 30.0)
	if _phone.is_open:
		await _press(&"phone")
	check(GameState.has_flag(&"submission_shown") and not _phone.is_open, "the tip came up on his phone and he put it away")


func _the_yard() -> void:
	var occupant := _level.get_node("Occupant") as Occupant
	var seen := false
	var deadline := Time.get_ticks_msec() + int(10000 / Engine.time_scale)
	while not GameState.has_flag(StoryFlags.YARD_RUNNER_SEEN) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		seen = seen or occupant.visible
	var way_in := _level.get_node("WayIn") as WayIn
	check(not way_in.window_lit and GameState.has_flag(StoryFlags.WINDOW_FIGURE_SEEN), "in at the gate, the window goes dark")
	var gate := _level.get_node("Building/Doors/Gate_Compound") as Door
	# Owner, 21 Dec 2026: "You do not need any shadow entering the building".
	check(way_in.bell_rang and GameState.has_flag(StoryFlags.YARD_RUNNER_SEEN) and not seen,
		"no figure in the yard: the bicycle lying still, its bell rings once, by itself")
	var intercom := _level.get_node("Building/Investigation/Intercom") as Intercom
	check(way_in.intercom_blinked and intercom.blinks == 1 and not intercom.is_lit(),
		"walking up to the gate, its intercom's call light blinked once, by itself")
	var bike := _level.get_node("Building/Investigation/Bicycles/Bicycle2") as Bicycle
	var parked := (_level.get_node("Building/Investigation/Bicycles/Bicycle1") as Bicycle)
	check(bike.fallen and absf(bike.rotation.x) > deg_to_rad(60.0) and not parked.fallen
		and (bike.get_node("Model") as Node3D).find_children("*", "MeshInstance3D", true, false).all(
			func(m: MeshInstance3D) -> bool: return m.layers == 1),
		"inside the gate a bicycle by the wall went over, in sight; the others stand")
	var gate_direction := gate.global_position + Vector3.UP * 1.1 - _player.head.global_position
	_player.rotation.y = atan2(-gate_direction.x, -gate_direction.z)
	await frames(3)
	await _wait_voice()
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.YARD_GATE_SLAMMED), 2.0)
	check(GameState.has_flag(StoryFlags.YARD_GATE_SLAMMED) and not gate.is_open and not gate.locked,
		"when he turns back, the compound gate slams shut but stays unlocked")


func _the_log() -> void:
	var roaches := _level.get_node("DeskRoaches")
	check(roaches.scattered, "the insects scatter under the desk as he approaches")
	var moths := _level.get_node("LobbyMoths") as Node3D
	var moth := moths.get_node("Insect0") as Node3D
	var start := moth.position
	await frames(5)
	check(moths.visible and start.distance_to(moth.position) > 0.02, "moths flutter below the lit lobby tube")
	await _wait_voice()
	await _look_at_item(_level.get_node("Building/Investigation/CaretakerLog") as Node3D)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.CARETAKER_LOG_READ), 3.0)
	var log_item := (_level.get_node("Building/Investigation/CaretakerLog") as ExamineItem).item
	check(GameState.has_flag(StoryFlags.CARETAKER_LOG_READ) and GameState.objective == "Room 407"
		and log_item.full_description().contains("407号室の黒田さん"),
		"the caretaker's log: Ms Kuroda of 407 (in Japanese, with its English): find room 407")
	check(GameState.has_flag(StoryFlags.LOBBY_ENTERED) and not _cam.available
		and not (_level.get_node("Player/Body") as StandInMan).holds_camcorder,
		"crossing into the lobby, he puts the camcorder away for good")


func _the_knocks() -> void:
	await _until(func() -> bool: return (_level.get_node("WayIn") as WayIn).corridor_knocks, 8.0)
	check((_level.get_node("WayIn") as WayIn).corridor_knocks, "after the log, three knocks down the ground floor's corridor: find the knocking")


## Read the real numbers, photograph and pilot lights, not the puzzle's random choices.
func _false_number() -> void:
	await _walk_to(Vector3(13.5, 0, -0.8), "between the two 1F doors")
	var fake: NumberPlate
	var other: NumberPlate
	for sign: NumberPlate in _level.get_node("Building/Signs").find_children("*", "NumberPlate", false, false):
		if absf(sign.position.x - 13.5) < 0.01 and sign.position.y > 2.0 and sign.position.y < 2.8:
			if sign.text == "407":
				fake = sign
			else:
				other = sign
	if not check(fake != null and other != null, "one number is from the fourth floor"):
		return
	var start := _player.global_position
	check(await _aim_and_use(other.global_position), "knock on the other number")
	await seconds(1.4)
	check(not GameState.has_flag(StoryFlags.CORRIDOR_1_CLEAR) and fake.text == "407", "wrong door: the clue stays")
	check(await _aim_and_use(fake.global_position), "knock on 407 downstairs")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.CORRIDOR_1_CLEAR), 3.0)
	check(fake.text == ("103" if fake.position.z > -0.8 else "104") and _player.global_position.distance_to(start) < 0.15,
		"the correct number returns without moving the player")


func _family_portrait() -> void:
	var puzzles := _level.get_node("CorridorPuzzles") as CorridorPuzzles
	var door := _level.get_node("Building/Doors/Door_103") as Door
	check(door.locked and absf(puzzles.portrait.rotation.z) > 1.0, "203 waits for the tilted family")
	for step in 3:
		if absf(puzzles.portrait.rotation.z) < 0.1:
			break
		check(await _aim_and_use(puzzles.portrait.global_position), "turn the actual photograph a quarter turn")
		await seconds(0.6)
	await seconds(1.5)
	var to := (_player.global_position - puzzles.family_watcher.global_position).normalized()
	check(GameState.has_flag(StoryFlags.CORRIDOR_2_CLEAR) and not door.locked and absf(puzzles.portrait.rotation.z) < 0.1
		and (-puzzles.family_watcher.figure.global_basis.z).dot(to) > 0.9, "the family is upright and its watcher turns to him")


func _read_contacts(bank: RelayBank) -> Array[int]:
	var order: Array[int] = []
	var deadline := Time.get_ticks_msec() + int(6000 / Engine.time_scale)
	while bank.phase != RelayBank.Phase.INPUT and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		for i in bank.buttons.size():
			var glass := bank.buttons[i].material_override as StandardMaterial3D
			if glass.emission.r > 1.0 and not order.has(i):
				order.append(i)
	return order


func _relays() -> void:
	var bank := (_level.get_node("CorridorPuzzles") as CorridorPuzzles).relay
	await _walk_to(Vector3(9.75, 6.0, -0.8), "to the wet bay")
	await _walk_to(Vector3(9.75, 6.0, -3.35), "in front of the pilot lights")
	await _until(func() -> bool: return bank.phase == RelayBank.Phase.INPUT, 5.0)
	await _until(func() -> bool: return bank.phase == RelayBank.Phase.SHOW, 10.0)
	var order := await _read_contacts(bank)
	if not check(order.size() == 3, "waiting replays three distinct lamps"):
		return
	await _aim_and_use(bank.buttons[order[1]].global_position)
	check(bank.phase == RelayBank.Phase.MISS and not GameState.has_flag(StoryFlags.CORRIDOR_3_CLEAR),
		"out of order trips only the relay")
	var second := await _read_contacts(bank)
	check(second == order, "the same pattern plays again")
	for i in order:
		check(await _aim_and_use(bank.buttons[i].global_position), "press the lit contact %d" % i)
		await seconds(0.2)
	check(GameState.has_flag(StoryFlags.CORRIDOR_3_CLEAR) and not (_level.get_node("Building/Doors/Door_203") as Door).locked,
		"the relay releases 303")


func _silent_crossing() -> void:
	var door := _level.get_node("Building/Doors/Door_307") as Door
	var watcher := (_level.get_node("CorridorPuzzles") as CorridorPuzzles).mannequin
	await _walk_to(Vector3(22, 9, -0.8), "approach the listener noisily")
	check(door.locked and GameState.objective == "Room 407" and watcher.pivots == 1 and not watcher.awake,
		"he was heard: 407 stays closed, but the display cannot hunt")
	check(not _hints.is_empty() and _hints.back().contains("Back away"), "and he is told to back away, not where to (%s)" % _hints.back())
	await _walk_to(Vector3(19.5, 9, -0.8), "back away until it settles")
	Input.action_press(&"creep")
	await _walk_to(Vector3(24.75, 9, -0.8), "creep past the mannequin")
	Input.action_release(&"creep")
	check(not door.locked and GameState.has_flag(StoryFlags.CORRIDOR_4_CLEAR), "quiet footsteps and the spare key release 407")


func _at_the_far_door() -> void:
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.KNOCKS_GROUND_FOUND), 3.0)
	var door := _level.get_node("Building/Doors/Door_G-8") as Door
	check(GameState.has_flag(StoryFlags.KNOCKS_GROUND_FOUND) and not door.is_open and not GameState.has_flag(&"lift_called"),
		"the door at the far end, padlocked; nothing; the lift has not come")


func _the_lift() -> void:
	var occupant := _level.get_node("Occupant") as Occupant
	var way_in := _level.get_node("WayIn") as WayIn
	var shaft := _level.get_node("Building/Lift/Shaft") as LiftShaft
	var gate := _level.get_node("Building/Lift/Gates/Gate_Ground") as LiftGate
	await _until(func() -> bool: return occupant.visible, 12.0)
	var look := occupant.global_position + Vector3.UP * 1.2 - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	var inside := occupant.visible and absf(shaft.car_y) < 0.01 and occupant.global_position.x < -0.4 \
			and occupant.global_position.x > -1.45 and absf(occupant.global_position.z + 0.8) < 0.4
	var back_turned := (-occupant.global_basis.z).dot(Vector3.LEFT) > 0.9
	await _until(func() -> bool: return way_in.lift_opened, 4.0)
	var opened := gate.is_folded and shaft.car_light.light_energy > 0.0
	var lamp := _level.get_node("Building/Lights/LobbyLight") as PoweredLight
	var dropped := false
	var deadline := Time.get_ticks_msec() + int(12000 / Engine.time_scale)
	while not GameState.has_flag(StoryFlags.LIFT_FIGURE_SEEN) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		dropped = dropped or not lamp.is_powered
	check(way_in.lift_floors_passed == 3, "walking back, its motor starts above; the dial comes down floor by floor, the lobby lamps dipping (%d floors)"
		% way_in.lift_floors_passed)
	check(inside and back_turned and opened, "the lift comes down by itself and folds its gates open: lit, a figure inside, its back to him")
	check(dropped and not occupant.visible and lamp.is_powered and not gate.is_folded and shaft.car_light.light_energy == 0.0,
		"the lamps drop out: it is gone, the gates drawn")
	var dial := _level.get_node("Building/Lift/Dials/Dial_Ground") as FloorDial
	await _until(func() -> bool: return dial.showing == "3" and shaft.car_y > 8.95, 12.0)
	check(dial.showing == "3" and shaft.car_y > 8.95, "the car climbs away to 407's floor, the dial with it (%s)" % dial.showing)
	await _until(func() -> bool: return Voice.is_playing, 3.0)
	await _wait_voice()


# --- S3 to S7 -------------------------------------------------------------------------

func _the_closet_slams() -> void:
	var watcher := _level.get_node("Building/Investigation/CorridorMannequins/Corridor1") as Mannequin
	# From a save made after its turn, the display stands as the level has it.
	check(watcher.pivots == (1 if _from.is_empty() or _from in [&"lobby_entered", &"lift_figure_seen"] else 0) and not watcher.awake,
		"the first mannequin turned once but cannot hunt", "%d turns" % watcher.pivots)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.CLOSET_103_SLAMMED), 8.0)
	check(GameState.has_flag(StoryFlags.ENTERED_103) and GameState.has_flag(StoryFlags.CLOSET_103_SLAMMED),
		"inside 103, something bangs in the bedroom's closet")
	var chain := _level.get_node("FlatsChain") as FlatsChain
	check(_player.flashlight.is_on or (chain.torch_reminders == 1 and _hints.has(InputHints.format("{flashlight} Light"))),
		"his torch off in the first dark flat, he is told which key lights it", "hints %s" % [_hints])


func _shadow_screens() -> void:
	var puzzle := (_level.get_node("FlatsChain") as FlatsChain).puzzles
	var first := puzzle.get_node("Screens0/Leaf1") as SlidingPanel
	var start := first.position
	var wrong := await _aim_and_use(Vector3(12.7, 4.5, 2.09))
	await seconds(0.4)
	check(wrong and first.position == start and not GameState.has_flag(StoryFlags.SCREENS_OPENED),
		"the shadow answers with a bang, leaving the passage closed")
	await _aim_and_use(first.global_position)
	await seconds(1.3)
	check(start.x - first.position.x > 1.5 and not GameState.has_flag(StoryFlags.SCREENS_OPENED),
		"the clear leaf slides west; the second row still blocks the bedroom")
	await _walk_to(Vector3(13.95, 3.0, 1.65), "line up with the east opening")
	await _walk_to(Vector3(13.85, 3.0, 2.75), "through the east opening")
	await _walk_to(Vector3(13.17, 3.0, 3.65), "between the sofa and shelf")
	await _aim_and_use((puzzle.get_node("Screens1/Leaf0") as SlidingPanel).global_position)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.SCREENS_OPENED), 3.0)
	check(GameState.has_flag(StoryFlags.SCREENS_OPENED) and CollisionAudit.run(puzzle).is_empty(),
		"the second leaf slides east, its collision follows the moving screens")


func _the_closet_bangs_again() -> void:
	var closet := _level.get_node("Building/Flats/Flat103/Closet") as Closet
	var front := closet.to_global(Vector3(closet.opening_side * closet.width * 0.25, 1.0, 0.3))
	var bangs := closet.bangs
	var look := front - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	await _until(func() -> bool: return closet.bangs > bangs and not closet.is_busy(), 6.0)
	check(closet.bangs > bangs and closet.openness == 0.0,
		"from the bedroom's doorway, as he looks at the closet, a panel jumps and bangs shut",
		"bangs %d (were %d), busy %s, he is at %s" % [closet.bangs, bangs, closet.is_busy(), _round(_player.global_position)])


func _the_closet_is_empty() -> void:
	var closet := _level.get_node("Building/Flats/Flat103/Closet") as Closet
	await _aim_and_use(closet.to_global(Vector3(closet.opening_side * closet.width * 0.25, 1.1, 0.1)))
	await _until(func() -> bool: return closet.openness > 0.99, 3.0)
	await _until(func() -> bool: return Voice.is_playing, 3.0)
	await _wait_voice()
	# What is kept in it (the scares detailed, 18 Dec 2026): bedding on the
	# shelf, a clothes case under it; no one.
	var kept := _level.get_node("Building/Flats/Flat103/Furniture").find_children("Closet*", "", false, false)
	check(closet.openness > 0.99 and _lines.has("It's empty.") and kept.size() == 5,
		"he slides it open: bedding on the shelf, a clothes case under it, no one (\"It's empty.\")",
		"kept %s" % [kept.map(func(n: Node) -> String: return String(n.name))])


func _the_fusuma() -> void:
	# (It stood open, run into its wall: he walked in through it. It shuts once
	# his back is to it, or as he looks at the photograph.)
	var fusuma := _level.get_node("Building/Flats/Flat103/BedroomDoor") as SlidingDoor
	await _look_at_item(_level.get_node("Building/Flats/Flat103/Photo") as Node3D)
	await _until(func() -> bool: return fusuma.is_shut(), 5.0)
	check(fusuma.is_shut(), "with his back to the doorway, by the photograph, the fusuma has slid shut behind him")
	await _walk_to(Vector3(10.9, 3.0, 5.9), "back to the shut fusuma")
	await _aim_and_use(fusuma.global_position + Vector3.UP * 1.1)
	await _until(func() -> bool: return fusuma.is_open(), 3.0)
	check(fusuma.is_open(), "he slides it open again")


## 2F's work is done: he hears the way up open while he is still in 203.
func _the_gate_opens() -> void:
	if _from == &"water_from_above":
		return                                           # (that save finds it open)
	var gate := _level.get_node("Building/StairGates/Gate_2F") as StairGate
	var voice := gate.find_children("*", "AudioStreamPlayer3D", false, false)[0] as AudioStreamPlayer3D
	await _until(func() -> bool: return gate.is_open, 6.0)
	var ear := _player.camera.global_position.distance_to(voice.global_position)
	check(gate.is_open and voice.playing and voice.stream == gate.open_sound and ear < voice.unit_size * 2.5
		and (is_zero_approx(voice.max_distance) or ear < voice.max_distance),
		"from the stairs, %.0f m off: a lock falls and the gate runs open" % ear, "playing %s" % voice.playing)


## A save made here puts him before the screens; walked, he is past them.
func _in_by_the_opening() -> void:
	if _from == &"water_from_above":
		await _walk_to(Vector3(13.87, 3.0, 1.5), "to the opening between the screens")
		await _walk_to(Vector3(13.87, 3.0, 2.7), "through it")


func _water_from_above() -> void:
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.WATER_FROM_ABOVE), 15.0)
	await frames(3)
	var door := _level.get_node("Building/Doors/Door_203") as Door
	check(GameState.has_flag(StoryFlags.WATER_FROM_ABOVE) and door.locked
		and GameState.objective == "Room 407",
		"the water leads upstairs but the relay still holds 303 shut")


func _the_drip() -> void:
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var drip := chain.drip
	var look := drip.global_position + Vector3.UP * 1.6 - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	await _until(func() -> bool: return drip.drops >= 2, 6.0)
	check(drip.visible and drip.running and drip.drops >= 2 and drip.puddle.visible and drip.stain.layers == 1
		and drip.drop.layers == 1 and drip.ceiling > 2.4 and drip.ceiling < 3.0,
		"a stain spreading on the kitchen ceiling, drops falling from it, a puddle under it, for his eyes (%d drops)" % drip.drops)


func _the_water_climbs() -> void:
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.AT_RISER_203), 3.0)
	var chain := _level.get_node("FlatsChain") as FlatsChain
	await _until(func() -> bool: return chain.creep != null and chain.creep.progress >= 1.0, 10.0)
	var creep := chain.creep
	var top := creep.trail.global_transform * creep.trail.get_aabb()
	check(creep != null and creep.progress >= 1.0 and creep.trail.visible and creep.trail.layers == 1
		and top.end.y > 6.0 + 2.4, "the water on the floor runs to the riser and climbs the pipe to the ceiling (%.1f m)" % (top.end.y - 6.0))


func _the_charge() -> void:
	var occupant := _level.get_node("Occupant") as Occupant
	var frosted := _level.get_node("Building/Flats/Flat203/BedroomDoor") as SlidingDoor
	await _until(func() -> bool: return occupant.visible, 6.0)
	var backlight := (_level.get_node("FlatsChain") as FlatsChain).backlight
	var behind := occupant.visible and frosted.is_shut() and occupant.global_position.x < 11.6 \
			and backlight != null and backlight.light_energy > 0.0 and occupant.head != null \
			and occupant.head.target.z > 0.5
	check(behind, "behind the bedroom's frosted door a shape stands, the window's light behind it, its head hanging over",
		"visible %s, door openness %.2f, figure at %s, backlight %s, he is at %s" % [occupant.visible, frosted.openness,
			_round(occupant.global_position), backlight.light_energy if backlight else -1.0, _round(_player.global_position)])
	var glass := frosted.global_position + Vector3.UP * 1.3
	var look := glass - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	await _until(func() -> bool: return frosted.is_open(), 6.0)
	# Owner, 21 Dec 2026: it must not walk at him here; it stands, then leaps.
	var anim := occupant.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var stood_at := occupant.global_position
	var played := {}
	var stood := 0.0
	var nearest := INF
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var deadline := Time.get_ticks_msec() + int(6000 / Engine.time_scale)
	# Until the leap is over (it flickers in as it leaps: not "gone" yet).
	while not chain.leapt_203 and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		if not occupant.visible:
			continue
		played[anim.current_animation] = true
		if occupant.global_position.distance_to(stood_at) < 0.01:
			stood += get_physics_process_delta_time()
		var its_eyes := occupant.global_position + occupant.global_basis * occupant.eye_offset
		nearest = minf(nearest, its_eyes.distance_to(_player.camera.global_position))
	check(stood > 1.2 and stood_at.x < 11.6 and occupant.rattles >= 1,
		"the door bangs open: it stands there in the doorway, rattling (%.1f s)" % stood)
	check(not played.has(&"Walk") and not played.has(&"Run") and played.has(&"Pounce"),
		"it never walks or runs at him: it leaps (%s)" % ", ".join(PackedStringArray(played.keys())))
	check(chain.leapt_203 and occupant.shrieks >= 1 and nearest < 0.5 and not occupant.visible,
		"screaming, it leaps at his face (its eyes %.2f m from his), black, and it is gone" % nearest,
		"leapt %s, shrieks %d, still visible %s" % [chain.leapt_203, occupant.shrieks, occupant.visible])


func _free_door(door_name: String) -> void:
	var door := _level.get_node("Building/Doors/" + door_name) as Door
	check(not door.is_open and not door.push_open_on_contact and door.interactable.prompt == "Pull the door free",
		"the scare jammed the door; walking into it cannot open it")
	if not _player.flashlight.is_on:
		await _press(&"flashlight")
	await _aim_and_use(door.interactable.global_position)
	await seconds(1.05)
	check(door.is_open and door.push_open_on_contact, "using the handle frees it")


func _the_riser_knocks() -> void:
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.RISER_KNOCKS_HEARD), 8.0)
	await frames(3)
	var door_203 := _level.get_node("Building/Doors/Door_203") as Door
	var door_303 := _level.get_node("Building/Doors/Door_303") as Door
	check(GameState.has_flag(StoryFlags.CHARGE_203_ESCAPED) and not door_203.is_open
		and not (_level.get_node("Occupant") as Node3D).visible,
		"out of the door: it shuts on the shape",
		"escaped %s, door open %s (hinge %.0f degrees), shape visible %s, he is at %s" % [
			GameState.has_flag(StoryFlags.CHARGE_203_ESCAPED), door_203.is_open, rad_to_deg(door_203.hinge.rotation.y),
			(_level.get_node("Occupant") as Node3D).visible, _round(_player.global_position)])
	check(GameState.has_flag(StoryFlags.RISER_KNOCKS_HEARD) and not door_303.locked
		and GameState.objective == "Room 407", "three knocks climb the riser: 303 opens")


func _maya_on_the_landing() -> void:
	var maya := _level.get_node("MayaGhost") as MayaGhost
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var face := (maya.get_node("Voice") as Node3D).global_position
	var stood := maya.global_position
	check(maya.visible and stood.distance_to(chain.mark(&"MayaPeek").global_position) < 1.0 and maya.cries == 0 and maya.laughs == 0
		and not _player.is_input_locked(), "she is there before he is, without a word or a laugh, and nothing holds him")
	var look := face - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	var out := -_player.global_basis.x * 0.07
	check(GameState.has_flag(StoryFlags.MAYA_LANDING) and maya.visible and maya.global_position.is_equal_approx(stood)
		and chain.in_sight(face + out) and not chain.in_sight(face - out * 2.0)
		and not chain.in_sight(maya.global_position + Vector3.UP * 0.9 - out * 2.0),
		"half her face past the end of the wall; the rest of her is behind it",
		"past it %s, behind it %s" % [chain.in_sight(face + out), chain.in_sight(face - out * 2.0)])
	var fear := _level.get_node("FearAudio")
	var before: int = fear.beats
	await _until(func() -> bool: return fear.intensity > 0.5 and fear.rate > 90.0 and fear.beats > before, 4.0)
	check(maya.visible and fear.beats > before and fear.rate > 90.0 and fear.breath.playing
		and is_zero_approx(fear.steps.chase_gain_db), "when he sees Maya he hears his heart and breath, with walking volume unchanged")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.MAYA_LANDING_SEEN), 8.0)
	_player.head.rotation.x = 0.0
	check(GameState.has_flag(StoryFlags.MAYA_LANDING_SEEN) and not maya.visible and maya.laughs == 0 and not _player.is_input_locked(),
		"looked at, she draws back and is gone; nothing announced her")


func _the_knocks_in_303() -> void:
	var occupant := _level.get_node("Occupant") as Occupant
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var picture := _level.get_node("Building/Flats/Flat303/Walls/PortraitPair") as Node3D
	var tilt := picture.rotation.z
	var deck_lit := false
	var deadline := Time.get_ticks_msec() + int(20000 / Engine.time_scale)
	var appeared := false
	while not chain.puzzles.has_node("Print0") and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		appeared = appeared or occupant.visible
		deck_lit = deck_lit or (chain.deck_light != null and chain.deck_light.visible and chain.deck_light.light_energy > 0.0)
	check(deck_lit and not is_equal_approx(picture.rotation.z, tilt),
		"the cassette player starts by itself (its light on); at the knock on the wall the picture jumps on its nail")
	check(not appeared, "the doorway stays empty while the knocks travel")
	check(not occupant.visible and chain.seat == null and chain.puzzles.has_node("Print0"),
		"the prints appear, not the cushion")


func _match_portraits() -> void:
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var walls := chain.picture_303.get_parent()
	var row := walls.get_node("PortraitRow") as FramedPhoto
	var wrong := await _aim_and_use(row.global_position)
	await seconds(0.5)
	check(wrong and absf(row.rotation.z) > 2.9 and chain.seat == null, "a mismatched portrait tilts back")
	for frame_name: String in ["PortraitLone", "PortraitPair", "PortraitRow"]:
		var frame := walls.get_node(frame_name) as FramedPhoto
		var at := Vector3(12.95, 9.0, 4.96) if frame_name == "PortraitPair" else Vector3(13.92, 9.0, 5.35)
		await _walk_to(at, "in reach of " + frame_name)
		var used := await _aim_and_use(frame.global_position)
		await seconds(1.05)
		check(used and absf(frame.rotation.z) < 0.02, frame_name + " hangs upright", "from %s" % _player.global_position)
	await _walk_to(Vector3(13.6, 9.0, 4.7), "back to the empty place")
	await _until(func() -> bool: return chain.seat != null, 5.0)
	var occupant := _level.get_node("Occupant") as Occupant
	check(not occupant.visible and chain.cushion != null and chain.cushion.visible and chain.seat != null
		and chain.seat.prompt == "Sit", "the tape runs on; a cushion lies in the ring's empty place")
	if chain.seat == null:
		_stopped = true


func _the_eighth_place() -> void:
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var occupant := _level.get_node("Occupant") as Occupant
	var shrieks := occupant.shrieks
	await _aim_and_use(chain.seat.global_position)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.SAT_IN_THE_RING), 5.0)
	await _until(func() -> bool: return chain.seated_eye < 1.2, 5.0)
	check(chain.sat and _player.is_input_locked() and chain.seated_eye < 1.2,
		"he takes the empty place, sitting, eyes %.2f m up, facing the tape" % chain.seated_eye)
	var dark := false
	var nearest := INF
	var upside_down := false
	var under_ceiling := false
	var deadline := Time.get_ticks_msec() + int(30000 / Engine.time_scale)
	while (chain.cassette.get_node("Interactable") as Interactable).prompt != "Stop the cassette" and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		dark = dark or not _player.flashlight.is_on
		if occupant.visible:
			var its_eyes := occupant.global_position + occupant.global_basis * occupant.eye_offset
			nearest = minf(nearest, its_eyes.distance_to(_player.camera.global_position))
			if occupant.global_basis.y.y < -0.9:
				upside_down = true
				under_ceiling = under_ceiling or its_eyes.y > _player.camera.global_position.y + 0.3
	check(dark and occupant.shrieks > shrieks, "his torch dies; seats creak round the ring; the light comes back on an empty ring")
	# Owner, 21 Dec 2026: no coming out of the tape; a build-up, then the scare.
	check(chain.drips_303 >= FlatsChain.DRIPS_303 and chain.hung_303 and upside_down and under_ceiling,
		"drops fall from the ceiling in front of him; he looks up: it hangs head down out of the ceiling over him",
		"drops %d, hung %s, upside down %s, over his head %s" % [chain.drips_303, chain.hung_303, upside_down, under_ceiling])
	check(nearest < 0.5, "it drops onto his face, shrieking (its eyes %.2f m from his)" % nearest)
	check(chain.prints == null and chain.deck_light.visible and not _player.is_input_locked(), "the tape keeps playing after the drop")
	await _look_at_item(chain.cassette)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.FOOTPRINTS_FOLLOWED), 4.0)
	var last: MeshInstance3D = chain.prints.prints.back() if chain.prints and not chain.prints.prints.is_empty() else null
	var reaches_305: bool = last != null and last.global_position.x > 19.0 and last.global_position.z > 0.2
	check(reaches_305 and not (_level.get_node("Building/Doors/Door_305") as Door).locked and not _player.is_input_locked()
		and not occupant.visible, "black; then he is on his feet; wet footprints from the empty place out to 305 (%d prints)"
		% (chain.prints.prints.size() if chain.prints else 0))
	# Owner, 21 Dec 2026: the footprints had "no link to the story". They are
	# its tracks (its limp: a bare print, the bad foot dragged) and they lead
	# to the desk with 407's key.
	var key := (_level.find_child("SpareKey307", true, false) as Node3D).global_position
	check(chain.prints != null and chain.prints.drags.size() >= 6 and last != null
		and Vector2(last.global_position.x - key.x, last.global_position.z - key.z).length() < 0.9
		and occupant.global_basis.y.y > 0.99,
		"its tracks: a bare print and the drag of its stiff foot (%d drags), up to the desk where 407's key lies"
			% (chain.prints.drags.size() if chain.prints else 0))


func _the_door_behind_him() -> void:
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.DOOR_306_BATTERED), 6.0)
	check(GameState.has_flag(StoryFlags.DOOR_306_BATTERED), "at 305's door, the door behind him (406) is battered from inside")


# --- The way up to 4F (StairsUp) --------------------------------------------------------

func _the_stairs_will_not_go_up() -> void:
	await _walk_until(Vector3(2.3, 9.0, -1.0), func() -> bool: return GameState.has_flag(StoryFlags.STAIRS_WONT_GO_UP),
		"up flight B to the 3rd floor")
	check((_level.get_node("MayaGhost") as MayaGhost).cries == 1, "her one word came from the dark ahead of him, with nobody there")
	check(_player.global_position.y < 6.7 and GameState.objective == "Find a way upstairs"
		and not (_level.get_node("Building/Lights/Landing2") as PoweredLight).is_powered
		and not (_level.get_node("Building/Lights/Half2") as PoweredLight).is_powered,
		"back on 3F: the stair lights have tripped")
	check((_level.get_node("StairsUp") as StairsUp).breaker.tripped, "and the breaker's blades hang open")


func _trip_breaker() -> void:
	var stairs := _level.get_node("StairsUp") as StairsUp
	await _aim_and_use(stairs.breaker.global_position)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.MAYA_LUNGED), 5.0)
	check(not stairs.solved and not _player.flashlight.is_on and GameState.objective == "Find a way upstairs",
		"Maya strikes and the corridor goes dark; the breaker needs a fuse")
	await _press(&"flashlight")
	await _aim_and_use(stairs.breaker.global_position)
	check(not stairs.solved and not GameState.has_flag(StoryFlags.STAIR_FUSE_FITTED), "no reset without a fuse")


## The grating comes off in his hands; then in on hands and knees, round the
## corner, and the store's own grating pushed out from inside.
func _through_the_duct() -> void:
	var bay := _level.get_node("Building/Vents/BayGrille") as Vent
	var store := _level.get_node("Building/Vents/StoreGrille") as Vent
	check(await _aim_and_use(bay.global_position + Vector3.UP * 0.36), "pull off the grating")
	await _until(func() -> bool: return bay.is_open and not bay.busy, 3.0)
	check(await _aim_and_use(bay.global_position + Vector3.UP * 0.36), "crawl in")
	await _until(func() -> bool: return _player.is_crawling and not _player.is_input_locked(), 3.0)
	check(_player.is_crawling, "on his hands and knees in the duct")
	await _passage(STORE_DUCT, 6.13)
	check(await _aim_and_use(store.global_position + Vector3.UP * 0.36), "push the other one out")
	await _until(func() -> bool: return store.is_open and not store.busy, 3.0)
	await _walk_until(Vector3(19.4, 6.0, -2.4), func() -> bool: return not _player.is_crawling, "out into the store")
	await seconds(0.8)
	check(_player.global_position.x > 18.3 and _player.head.position.y > 1.4 and (_level.get_node("Building/Doors/Door_206") as Door).locked,
		"on his feet in a room whose door never opens")


func _take_fuse() -> void:
	await _walk_to(Vector3(20.4, 6.0, -3.8), "to the shelves")
	var fuse := _level.get_node("Building/Store306/StairFuse") as PickupItem
	await _aim_and_use(fuse.global_position + Vector3.UP * 0.02)
	await frames(3)
	if _player.inspector.is_active():
		_player.inspector.close()
	await frames(4)
	check(GameState.has_item(&"stair_fuse") and GameState.has_flag(StoryFlags.HAS_STAIR_FUSE), "the spare fuse, on the store's shelf")


func _back_past_the_louvre() -> void:
	var stairs := _level.get_node("StairsUp") as StairsUp
	var store := _level.get_node("Building/Vents/StoreGrille") as Vent
	var occupant := _level.get_node("Occupant") as Occupant
	await _walk_to(Vector3(19.4, 6.0, -2.6), "back to the opening")
	check(await _aim_and_use(store.global_position + Vector3.UP * 0.36), "crawl back in")
	await _until(func() -> bool: return _player.is_crawling and not _player.is_input_locked(), 3.0)
	await _passage([Vector2(17.45, -2.4)], 6.13)
	_player.rotation.y = PI                                     # out through the louvre, into the corridor
	await _until(func() -> bool: return occupant.visible and occupant.state == Occupant.State.SEARCH, 8.0)
	var slats: Array[RID] = [_player.get_rid()]                   # he looks between the louvre's slats
	for body: CollisionObject3D in _level.get_node("Building/Vents/StairLouvre").find_children("*", "CollisionObject3D", true, false):
		slats.append(body.get_rid())
	var sees := func(height: float) -> bool:
		var ray := PhysicsRayQueryParameters3D.create(_player.camera.global_position, occupant.global_position + Vector3.UP * height, 1)
		ray.exclude = slats
		return _player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	check(occupant.visible and sees.call(0.36) and not sees.call(1.5)
		and occupant.drags > 0, "through the louvre: a pair of legs, dragging, that stops in front of it",
		"visible %s at %s, shin %s, chest %s" % [occupant.visible, _round(occupant.global_position), sees.call(0.36), sees.call(1.5)])
	await _until(func() -> bool: return not occupant.visible, 12.0)
	check(stairs.legs_seen and not occupant.visible, "it strikes the metal by his head, and limps on")
	await _passage([Vector2(17.2, -2.4), Vector2(17.2, -3.9)], 6.13)
	await _walk_until(Vector3(15.4, 6.0, -3.9), func() -> bool: return not _player.is_crawling, "out into the bay")
	await seconds(0.8)


func _reset_breaker() -> void:
	var stairs := _level.get_node("StairsUp") as StairsUp
	await _aim_and_use(stairs.breaker.global_position)
	check(not GameState.has_item(&"stair_fuse") and GameState.has_flag(StoryFlags.STAIR_FUSE_FITTED)
		and stairs.breaker.fuse.visible and stairs.breaker.tripped
		and not stairs.solved, "the fuse is fitted but the circuit is still tripped")
	await _aim_and_use(stairs.breaker.global_position)
	await _until(func() -> bool: return stairs.solved, 2.0)
	check(stairs.solved and GameState.has_flag(StoryFlags.STAIRS_FREED) and not stairs.breaker.tripped
		and (_level.get_node("Building/Lights/Landing2") as PoweredLight).is_powered
		and (_level.get_node("Building/Lights/Half2") as PoweredLight).is_powered
		and (_level.get_node("Building/Lights/Landing3") as PoweredLight).is_powered,
		"reset restores both landings and releases the stairs")


func _take_from(cabinet: OpenableParts, item_name: String) -> void:
	var pickup := cabinet.find_child(item_name, true, false) as PickupItem
	var target := pickup.get_node("Interactable") as Interactable
	var suffix := String(pickup.get_parent().name).trim_suffix("_Pivot").rsplit("_", true, 1)[1]
	var drawer := cabinet.part_named(suffix)
	check(not target.enabled and target.collision_layer == 0, item_name + " cannot be taken through a shut drawer")
	var start := pickup.global_position
	await _aim_and_use(drawer.handle.global_position)
	await seconds(0.65)
	check(target.enabled and pickup.global_position.distance_to(start) > 0.2, item_name + " rides out with the drawer",
		"%s open %.2f from %s" % [suffix, drawer.amount, _round(_player.global_position)])
	await _aim_and_use(pickup.global_position + Vector3.UP * 0.02)
	await frames(3)
	if _player.inspector.is_active():
		_player.inspector.close()
	await frames(4)


func _the_key() -> void:
	var desk := _level.get_node("Building/Flats/Flat305/Furniture/Desk") as OpenableParts
	await _take_from(desk, "SpareKey307")
	check(GameState.has_flag(StoryFlags.HAS_KEY_307) and (_level.get_node("Building/Doors/Door_307") as Door).locked,
		"407's spare key is his, but he must survive 405 and pass the watcher")


func _hide_from_it() -> void:
	var almirah := _level.get_node("Building/Flats/Flat305/Almirah") as Almirah
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var occupant := _level.get_node("Occupant") as Occupant
	await _until(func() -> bool: return GameState.objective == "Hide", 8.0)
	await _aim_and_use(almirah.global_position + Vector3.UP * 1.1)
	await _until(func() -> bool: return almirah.occupant == _player and not almirah.is_open, 5.0)
	check(almirah.occupant == _player, "\"Hide\": he shuts himself in the bedroom's almirah")
	var walked := false
	var came_in := false
	var nearest := INF
	var deadline := Time.get_ticks_msec() + int(100000 / Engine.time_scale)       # its limp is slow
	while not GameState.has_flag(StoryFlags.CHASE_305_SURVIVED) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		if occupant.visible:
			walked = walked or (occupant.global_position.y > 8.5 and occupant.global_position.z < -0.2)
			came_in = came_in or occupant.global_position.z > 4.4
			nearest = minf(nearest, occupant.global_position.distance_to(almirah.global_position))
	check(walked and came_in and chain.stood_at_almirah and nearest < 1.4 and chain.deaths_305 == 0
		and GameState.has_flag(StoryFlags.CHASE_305_SURVIVED) and occupant.rattles > 0,
		"it comes along the corridor, in through 305 to the almirah (%.1f m from it), rattling, tries its doors, and goes" % nearest,
		"walked %s, came into the bedroom %s, stood at it %s, caught him %d times" % [walked, came_in, chain.stood_at_almirah, chain.deaths_305])
	check(not occupant.visible, "it is gone back down the stairs")
	check(chain.lit_at_almirah and not chain.tube_305_on and chain.tube_light_305 != null and not chain.tube_light_305.visible,
		"it switched the bedroom's light on coming in (lit while it stood at the doors) and off going out",
		"lit at the almirah %s, on now %s" % [chain.lit_at_almirah, chain.tube_305_on])
	await _wait_voice()
	almirah.let_out()
	await _until(func() -> bool: return almirah.occupant == null and not _player.is_input_locked(), 5.0)
	await _until(func() -> bool: return GameState.objective == "Room 407", 6.0)
	check(GameState.objective == "Room 407", "he steps out: room 407", "objective %s" % GameState.objective)


func _room_407() -> void:
	var maya := _level.get_node("MayaGhost") as MayaGhost
	var occupant := _level.get_node("Occupant") as Occupant
	var apparition := _level.get_node("Apparition") as Occupant
	var room := _level.get_node("Room407") as Room407
	var tv := _level.get_node("Building/Props/TV") as HauntedTV
	var look := tv.global_position - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.TV_307_SEEN) and apparition.visible, 15.0)
	var on_screen := false
	for mesh: MeshInstance3D in apparition.find_children("*", "MeshInstance3D", true, false):
		on_screen = mesh.layers == CameraLayers.bit(CameraLayers.BODY)
		break
	check(tv.is_on and apparition.visible and on_screen,
		"the TV comes on by itself: the room, him, and someone behind him, on the screen only")
	var gaps: Array[float] = []
	var torn := 0.0
	var walked_in := false
	var shrieks := occupant.shrieks
	var deadline := Time.get_ticks_msec() + int(16000 / Engine.time_scale)
	while not room.leapt and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		torn = maxf(torn, tv.trouble)
		var gap := snappedf(apparition.global_position.distance_to(_player.global_position), 0.1)
		if apparition.visible and (gaps.is_empty() or gap < gaps.back() - 0.3):
			gaps.append(gap)
		for figure: MayaGhost in [maya, occupant]:
			var anim := figure.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			walked_in = walked_in or figure.visible and String(anim.current_animation) in ["Walk", "Run"]
	check(gaps.size() == 3 and torn > 0.9, "the picture tears, and each time it holds the figure is nearer (%s m)" % [gaps])
	check(room.leapt and occupant.shrieks > shrieks and not walked_in and not maya.visible,
		"the set dies; in the dark it is at his face, screaming; nobody has walked in",
		"leapt %s, shrieks %d, walked in %s" % [room.leapt, occupant.shrieks - shrieks, walked_in])
	var bars := false
	var held := true
	var hud := get_tree().root.find_child("HUD", true, false)
	deadline = Time.get_ticks_msec() + int(45000 / Engine.time_scale)
	while not GameState.has_flag(StoryFlags.MAYA_WARNING_HEARD) and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		held = held and (_player.is_input_locked() or GameState.has_flag(StoryFlags.MAYA_WARNING_HEARD))
		bars = bars or (hud != null and (hud.letterbox as Array[ColorRect])[0].anchor_bottom > 0.1)
	var doors := _level.get_node("Building/Investigation/EntranceDoors") as AutoLockDoor
	check(room.shown == 5 and bars and held, "on the floor, held, the dead set shows him five pictures between two bars",
		"%d pictures, bars %s, held %s" % [room.shown, bars, held])
	check(GameState.has_flag(StoryFlags.POWER_OUT) and doors.is_locked
		and not (_level.get_node("Building/Lights/Landing0") as PoweredLight).is_powered
		and not (_level.get_node("Building/Doors/Door_Basement") as Door).locked
		and (_level.get_node("Building/FireDoor") as SlidingDoor).release_flag == StoryFlags.MAYA_WARNING_HEARD,
		"the power is gone: the entrance locks, the basement opens, 4F's fire door lets go")
	await frames(3)
	check(not _player.is_input_locked() and _player.flashlight.is_on and _player.camera.current and not tv.is_on
		and not occupant.visible and not apparition.visible and not maya.visible and GameState.objective == "Get out"
		and _phone.powered and not _player.held_torch.visible and _player.head.position.y > 1.4,
		"he is on his feet with his phone's torch, and alone")


## He runs; it follows his own way, over his footsteps, and is in front of him
## three times. Run the other way each time, it never has him.
func _the_flight() -> void:
	var flight := _level.get_node("Flight") as Flight
	var occupant := _level.get_node("Occupant") as Occupant
	var maya := _level.get_node("MayaGhost") as MayaGhost
	var fire_door := _level.get_node("Building/FireDoor") as SlidingDoor
	var hatch := _level.get_node("Building/Vents/BayHatch") as Vent
	var grille := _level.get_node("Building/Vents/LaundryGrille") as Vent
	var run := func(to: Vector3, label: String) -> bool: return await _walk_to(to, "run: " + label, true)
	check(fire_door.is_open(), "the fire door stands open again")
	await run.call(Vector3(12.0, 9.0, -0.8), "along the corridor; he looks back, and it comes out of 407")
	check(flight.cuts == 1 and flight.stage == Flight.Stage.CORRIDOR and occupant.visible and occupant.shrieks > 0
		and GameState.objective == "Get out", "a cut: it comes out, screams, and is after him",
		"cuts %d, stage %d, visible %s" % [flight.cuts, flight.stage, occupant.visible])
	var fear := _level.get_node("FearAudio")
	var steps := _player.get_node("FootstepPlayer") as Footsteps
	check(fear.rate > 125.0 and fear.breath.playing and fear.intensity > 0.9 and steps.chase_gain_db < -6.0,
		"his heart races (%.0f a minute) and his breathing takes over from the running footsteps" % fear.rate)
	await run.call(Vector3(7.2, 9.0, -0.8), "toward the stairs")
	await _until(func() -> bool: return fire_door.is_shut() and flight.blocked.has(&"fire_door"), 2.0)
	check(fire_door.is_shut() and occupant.visible and occupant.global_position.x < Flight.FIRE_DOOR_X,
		"the fire door slams across the way, and it is already behind the glass")
	await _passage(DOGLEG, 9.0, true, true)
	await run.call(Vector3(2.3, 9.0, -1.0), "to the top of flight B")
	await run.call(Vector3(2.3, 7.6, -4.4), "down flight B")
	await run.call(Vector3(0.7, 7.6, -4.4), "across the half-landing")
	await run.call(Vector3(0.7, 6.0, -1.0), "down flight A to 3F")
	check(flight.cuts == 2 and flight.blocked.has(&"stairs") and occupant.visible
		and occupant.global_position.distance_to(Flight.BLOCKS_STAIRS) < 2.0,
		"he looks back once more; and it stands on the next flight down", "blocked %s, it is at %s" % [flight.blocked, _round(occupant.global_position)])
	await run.call(Vector3(3.9, 6.0, -0.8), "along 3F instead")
	await _passage(REPAIR.slice(0, 4), 6.0, false, true)
	var maya_seen := maya.visible
	await _walk_until(Vector3(14.2, 6.0, -3.3), func() -> bool: return hatch.is_open and not hatch.busy, "the grating in the floor is thrown open", true)
	check((maya_seen or _figures_seen.has("MayaGhost")) and flight.blocked.has(&"bay") and occupant.visible,
		"it stands in the bay's other doorway (Maya pointed him to the floor)")
	await _walk_until(Vector3(14.9, 6.0, -4.9), func() -> bool: return _player.is_crawling, "down through the floor", true)
	await _until(func() -> bool: return not _player.is_input_locked(), 3.0)
	await _passage(SHAFT, 3.13)
	check(await _aim_and_use(grille.global_position + Vector3.UP * 0.36), "push the laundry's grating out")
	await _until(func() -> bool: return grille.is_open and not grille.busy, 3.0)
	await _walk_until(Vector3(11.4, 3.0, -4.2), func() -> bool: return not _player.is_crawling, "out into the laundry on 2F")
	check(flight.cuts == 3 and flight.grabbed == 1 and occupant.landed[&"Crawl"] > 4,
		"in the duct it dropped in behind him, came after him on its hands, and had him by the ankle once",
		"cuts %d, grabbed %d, %d hands and knees heard" % [flight.cuts, flight.grabbed, occupant.landed[&"Crawl"]])
	check(flight.blocked.has(&"lane") and occupant.visible, "it is in the lane by the machines")
	await run.call(Vector3(11.2, 3.0, -2.6), "the other lane")
	await _passage([Vector2(9.1, -2.47), Vector2(9.1, -0.8)], 3.0, false, true)
	await run.call(Vector3(2.3, 3.0, -1.0), "along 2F to the stairs")
	await run.call(Vector3(2.3, 1.6, -4.4), "down flight B")
	await run.call(Vector3(0.7, 1.6, -4.4), "across the half-landing")
	await run.call(Vector3(0.7, 0.0, -1.0), "down flight A to 1F")
	await _until(func() -> bool: return not occupant.visible, 2.0)
	check(GameState.has_flag(StoryFlags.ESCAPED_307) and flight.deaths == 0 and not occupant.visible
		and flight.blocked == [&"fire_door", &"stairs", &"bay", &"lane"],
		"in the lobby the steps stop: never caught, and in his way four times",
		"escaped %s, deaths %d, blocked %s" % [GameState.has_flag(StoryFlags.ESCAPED_307), flight.deaths, flight.blocked])


# --- S9 to S11 ------------------------------------------------------------------------

func _the_doors_are_dead() -> void:
	var doors := _level.get_node("Building/Investigation/EntranceDoors") as AutoLockDoor
	await seconds(1.0)
	await _aim_and_use(doors.global_position + Vector3.UP * 1.2)
	check(is_zero_approx((_player.get_node("FootstepPlayer") as Footsteps).chase_gain_db), "footsteps return after the chase")
	check(doors.is_locked and doors.openness < 0.01 and GameState.objective == "Get the power back",
		"the auto-lock doors stay shut, dead: find the generator")


func _pursuit_on_stairs() -> void:
	var chase := _level.get_node("Chase") as Chase
	await _until(func() -> bool: return chase.ghost.visible and not _player.is_input_locked(), 6.0)
	check(chase.ghost.visible and chase.ghost.global_position.y > -0.5 and not _player.is_input_locked(),
		"the Occupant starts a flight above him and he can turn and run")


func _the_hunt() -> void:
	var chase := _level.get_node("Chase") as Chase
	var maya := _level.get_node("MayaGhost") as MayaGhost
	check(chase.state == Chase.State.CHASE and not maya.visible and chase.ghost.global_position.y < -2.4
		and chase.ghost.global_position.x < _player.global_position.x and GameState.objective == "Hide",
		"it chased him down the stairs and into the hall, no Maya", str(chase.ghost.global_position))
	await _walk_to(Vector3(15.4, -3.0, 0.75), "run: deeper into the hall, to the almirah on the south wall", true)
	var almirah := _level.get_node("Building/Almirahs/Almirah4") as Almirah
	await _aim_and_use(almirah.global_position + Vector3.UP * 1.1)
	await _until(func() -> bool: return almirah.occupant == _player and not almirah.is_open, 5.0)
	check(almirah.occupant == _player, "he shuts himself in the almirah")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED), 90.0)   # it searches limping
	check(GameState.has_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED) and chase.opened.size() == 2 and chase.opened[0] == 0 and chase.opened[1] == 1,
		"it opened two others (%s), not his, and went" % [chase.opened])
	almirah.let_out()
	await _until(func() -> bool: return almirah.occupant == null and not _player.is_input_locked(), 5.0)
	check(GameState.objective == "Get the power back" and not maya.visible, "he steps out: start the generator")


## Owner, 21 Dec 2026: the flooded room's mannequins. Walking in the water is
## heard: the one he faces wakes (black from the head down, drawn out) and is
## the Occupant; heard, it comes; quiet, it stops dead. Creeping, he gets past.
func _past_the_mannequins() -> void:
	var hunt := _level.get_node("MannequinHunt") as MannequinHunt
	check(_level.get_node("Building/FloodBatteries").get_children().all(
		func(post: Node) -> bool: return (post.get_node("Light") as PoweredLight).is_powered),
		"the battery pairs light the mannequins before the generator starts")
	var meter := {"shown": false, "highest": 0.0, "last": 0.0}
	var on_meter := func(level: float, _cold: float, shown: bool) -> void:
		meter.shown = meter.shown or shown
		meter.highest = maxf(meter.highest, level)
		meter.last = level
	Events.noise_meter_changed.connect(on_meter)
	await _walk_to(Vector3(26.8, -4.0, -2.0), "walking (heard) into the water")
	check(hunt.active and GameState.objective == "Get the power back"
		and _hints.has(InputHints.format("Hold {creep} to move without a sound. The water carries every step")),
		"wading in, he is told to go quietly: hold the creep key")
	await _until(func() -> bool: return hunt.awake != null and hunt.awake.awake, 8.0)
	var m := hunt.awake
	check(m != null and m.awake and is_equal_approx(m.blackened, 1.0) and m.figure.stretch != null
		and is_equal_approx(m.figure.stretch.amount, 1.0) and hunt.woken == 1,
		"heard, a mannequin he faces wakes: black down it from the head, its arms drawn out: the Occupant")
	if m == null:
		return
	var came_before := hunt.came
	await _walk_to(Vector3(28.2, -4.0, -2.0), "a few more steps, heard")
	await seconds(0.2)
	check(hunt.came > came_before + 0.2, "heard, it comes at him (%.1f m)" % (hunt.came - came_before))
	await seconds(1.0)
	var stopped_at := m.figure.global_position
	Input.action_press(&"creep")
	await _walk_to(Vector3(39.4, -4.0, -2.0), "creeping the length of the room, between the columns")
	Input.action_release(&"creep")
	check(hunt.froze >= 1 and m.figure.global_position.distance_to(stopped_at) < 0.05 and hunt.deaths == 0,
		"quiet, it stops dead where it is, mid-step, and stays; creeping, he gets by")
	Events.noise_meter_changed.disconnect(on_meter)
	check(meter.shown and meter.highest >= 0.99 and meter.last < 0.2 and hunt.shivers == 0,
		"a noise meter shows how near he is to waking one: full as it hears him, low as he creeps (no shivering yet: %.0f%% cold)"
			% (hunt.cold * 100.0))


func _start_the_generator() -> void:
	var generator := _level.get_node("Building/Investigation/Generator") as GeneratorSet
	await _aim_and_use((generator.get_node("Valve") as Node3D).global_position)
	check(generator.fuel_open, "the fuel valve, open")
	await _walk_to(Vector3(40.75, -3.6, -0.6), "round the generator's end on the plinth")
	var hunt := _level.get_node("MannequinHunt") as MannequinHunt
	await frames(3)
	check(hunt.done and hunt.awake != null and not hunt.awake.awake and is_zero_approx(hunt.awake.blackened),
		"up on the plinth he is past it: out in the water it is a mannequin again, where it stopped")
	await _walk_to(Vector3(43.2, -3.6, -0.6), "to its control panel")
	await _aim_and_use((generator.get_node("Switch") as Node3D).global_position)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.GENERATOR_RUNNING), 8.0)
	check(_level.get_node("Building/FloodBatteries").get_children().all(
		func(post: Node) -> bool: return not (post.get_node("Light") as PoweredLight).is_powered),
		"the battery pairs go dark when the mains lamps take over")
	var doors := _level.get_node("Building/Investigation/EntranceDoors") as AutoLockDoor
	check(generator.running and (_level.get_node("Building/Lights/Landing0") as PoweredLight).is_powered
		and not doors.is_locked and GameState.objective == "Get out",
		"the switch: it runs; the stair lamps are back and the entrance's doors live again: get out")


func _out_of_the_entrance() -> void:
	var way := _level.get_node("WayOut") as WayOut
	await _walk_to(Vector3(4.0, 0, 10.0), "out through the auto-lock doors into the yard")
	await _walk_to(Vector3(3.5, 0, 12.9), "across the yard to the gate")
	check(way.stage == WayOut.Stage.ENTRANCE and not way.window_glow.visible, "the building lets him out into its yard")
	await _walk_until(Vector3(3.5, 0, 16.2), func() -> bool: return way.stage == WayOut.Stage.STREET, "out of the gate, onto the street")
	await _until(func() -> bool: return way.echo == WayOut.Echo.RECOGNITION, 6.0)
	check(is_instance_valid(way.double) and way.double.global_position.z > 16.2 and not way.window_glow.visible,
		"his double approaches in the road before the window lights")
	await _until(func() -> bool: return way.echo == WayOut.Echo.YARD, 12.0)
	check(is_instance_valid(way.double) and way.double.global_position.z < 14.0 and _player.is_input_locked(),
		"another arrival through the gate while he is still outside")
	await _until(func() -> bool: return way.window_glow.visible, 9.0)
	check(way.echo == WayOut.Echo.WINDOW and not is_instance_valid(way.double), "the yard empties before his voice comes from 407")
	check(_player.global_position.z > 14.3, "he is out of the compound", str(_player.global_position))
	check(way.window_glow.visible and _player.global_position.y < 0.5, "407 lights up again, with him outside on the street")
	await _until(func() -> bool: return way.stage == WayOut.Stage.ATTACK, 12.0)
	var figure := _level.get_node("Occupant") as Occupant
	await _until(func() -> bool: return figure.visible, 3.0)
	check(figure.visible and (figure.global_position - _player.global_position).dot(_player.global_basis.z) > 1.0
		and _player.is_input_locked(), "while he listens to his voice the attack starts behind him")
	await _until(func() -> bool: return _player.head.position.y < 0.3 and figure.visible, 5.0)
	var over := figure.global_position - _player.global_position
	check(figure.visible and over.dot(-_player.global_basis.z) > 1.0 and Vector2(over.x, over.z).length() < 2.5,
		"on the ground, he sees it stand over him", str(over))
	check(_player.get_world_3d().environment.adjustment_brightness < 0.95, "and the light sinks")
	await _until(func() -> bool: return way.stage == WayOut.Stage.WAKING, 9.0)
	check(is_equal_approx(_player.get_world_3d().environment.adjustment_brightness, 1.0) and not figure.visible and not way.window_glow.visible and _player.head.position.y < 0.4
		and not _player.flashlight.is_on, "blackout, then on the floor in 407")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.LOOPED_TO_THIRD), 9.0)
	check(is_equal_approx(_player.camera.fov, 72.0) or is_equal_approx(_player.camera.fov, way._eye_fov), "his eyes are his own again")
	check(way.stage == WayOut.Stage.ROOM and not _player.is_input_locked() and _player.head.position.y > 1.3
		and _player.global_position.distance_to(way.register.global_position) < 1.8, "he wakes facing the register")


func _the_end() -> void:
	var register := _level.get_node("Building/Investigation/TenantRegister") as ExamineItem
	check(register.global_position.distance_to((_level.get_node("Building/Investigation/Marks/Register307") as Node3D).global_position) < 0.1
		and register.item.description.contains("My own name") and register.item.placeholder.contains("TBD")
		and not register.item.full_description().contains("[") and register.item.full_description().contains("黒田 麻耶"),
		"the register from the desk lies in 407 now: Kuroda Maya's row, and his name")
	var open := register.held_visual as OpenRegister
	var pages := open.get_node("Pages") as MeshInstance3D
	var book := (open.get_node("Cover") as MeshInstance3D).get_aabb().size
	var body := ((register.get_node("Body/CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size
	check(open.is_visible_in_tree() and absf(book.x - body.x) < 0.01 and absf(book.z - body.z) < 0.01
		and absf(pages.get_aabb().end.y - body.y) < 0.01 and register.item.inspect_scene == WayOut.HELD_REGISTER,
		"it lies open on its pages, and is as big as it looks", "cover %s, pages %s, body %s" % [book, pages.get_aabb(), body])
	await _walk_to(register.global_position + Vector3(0.6, -register.global_position.y + 9.0, 0.3), "to the register")
	await _look_at_item(register)
	await seconds(3.0)
	check(not (_level.get_node("Building/Props/TV") as HauntedTV).is_on and not _player.is_input_locked()
		and not GameState.has_flag(StoryFlags.TRAPPED_IN_307), "the TV falls silent; time to take in the last entry before the knocks")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.TRAPPED_IN_307), 22.0)
	check(GameState.has_flag(StoryFlags.HIS_NAME_IN_REGISTER) and GameState.has_flag(StoryFlags.TRAPPED_IN_307),
		"three knocks at the door, then a fourth; black")
	check(GameState.objective == "Get out", "\"Get out\" is never ticked: he did not get out",
		"objective %s" % GameState.objective)


# --- The Occupant's states -------------------------------------------------------------

## The plan's state table (proposal doc, "Occupant states"), as the figures
## logged it: per encounter, the states in order, and the encounters in the
## screenplay's order.
const OCCUPANT_STORY := {
	&"street": ["OBSERVE", "HIDDEN"],
	&"lobby": ["MANIFEST", "WITHDRAW", "HIDDEN"],
	&"203": ["MANIFEST", "PURSUE", "HIDDEN"],
	# Its legs, past the louvre.
	&"duct": ["STALK", "SEARCH", "WITHDRAW", "HIDDEN"],
	# The first sighting in this flat is above the ring.
	&"303": ["MANIFEST", "PURSUE", "HIDDEN"],
	&"305": ["STALK", "SEARCH", "WITHDRAW", "HIDDEN"],
	# On the TV's picture (the apparition), at his face, and on the dead set's last picture.
	&"407": ["MANIFEST", "HIDDEN", "PURSUE", "HIDDEN", "MANIFEST", "HIDDEN"],
	# How often it comes on from where it blocks him depends on how long he looks.
	&"flight": ["MANIFEST", "PURSUE", "HIDDEN", "MANIFEST", "HIDDEN", "PURSUE", "HIDDEN", "MANIFEST", "HIDDEN", "MANIFEST", "HIDDEN"],
	&"basement": ["STALK", "PURSUE", "SEARCH", "WITHDRAW", "HIDDEN"],
	&"way_out": ["PURSUE", "HIDDEN"],
}


func _occupant_log() -> void:
	var entries: Array[Dictionary] = []
	for figure_name: String in ["Occupant", "Apparition"]:
		for entry: Dictionary in (_level.get_node(figure_name) as Occupant).history:
			entries.append(entry)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	var by_encounter := {}
	var order: Array[StringName] = []
	for entry in entries:
		var encounter: StringName = entry["encounter"]
		if not by_encounter.has(encounter):
			by_encounter[encounter] = []
			order.append(encounter)
		(by_encounter[encounter] as Array).append(Occupant.state_name(entry["state"]))
	var wrong: Array[String] = []
	for encounter: StringName in OCCUPANT_STORY:
		var did: Array = by_encounter.get(encounter, [])
		if not _in_order(OCCUPANT_STORY[encounter] as Array, did) if encounter == &"flight" else did != OCCUPANT_STORY[encounter]:
			wrong.append("%s: %s" % [encounter, by_encounter.get(encounter, [])])
	check(wrong.is_empty(), "in each encounter it did what the plan says, in order", "; ".join(wrong))
	check(order == Array(OCCUPANT_STORY.keys(), TYPE_STRING_NAME, &"", null),
		"the encounters came in the screenplay's order (%s)" % [order])


# --- Helpers ---------------------------------------------------------------------------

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


## Walks toward `target` until `arrived` (the building moved him somewhere else).
func _walk_until(target: Vector3, arrived: Callable, label: String, sprint := false) -> bool:
	Input.action_press(&"move_forward")
	if sprint:
		Input.action_press(&"sprint")
	var deadline := Time.get_ticks_msec() + int(15000 / Engine.time_scale)
	while not arrived.call() and Time.get_ticks_msec() < deadline:
		var to := target - _player.global_position
		if not _player.is_input_locked():
			_player.rotation.y = atan2(-to.x, -to.z)
		await get_tree().physics_frame
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	var ok := check(arrived.call(), label, "at %s" % _round(_player.global_position))
	if not ok:
		_stopped = true
	return ok


func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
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
