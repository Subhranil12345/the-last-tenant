extends TestSuite
## 305's "Hide" (S7, re-planned 18 Dec 2026: it comes along the corridor, in
## to the almirah, and goes; seen, or not hidden, it catches him and he is
## back in the bedroom) and the Occupant's hunt in the basement (Matsubara Heights S10:
## levels/part1/matsubara/descent.gd driving levels/part1/chase.gd; seen by his
## eyes from the start, nothing through the camcorder):
## dying and the restart, and the hiding places. building_playthrough_test
## walks the way he lives through it; this has him caught in the open, found
## in the almirah it opens, found in the garbage drum, and safe in the drum,
## and checks what each restart puts back.
##
##   Godot_console.exe --headless --path . res://tests/chase_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const HALF_LANDING := Vector3(2.3, -1.4, -4.4)

var _level: Node3D
var _player: Player
var _chase: Chase
var _hunt: Descent
var _occupant: Occupant


func _ready() -> void:
	Engine.time_scale = 2.0
	_level = LEVEL.instantiate() as Node3D
	(_level.get_node("Arrival") as Arrival).autostart = false
	add_child(_level)
	_player = _level.get_node("Player") as Player
	_chase = _level.get_node("Chase") as Chase
	_hunt = _level.get_node("Descent") as Descent
	_occupant = _level.get_node("Occupant") as Occupant
	await frames(5)
	if wanted("vent"):
		await _vent_return()
	if wanted("305"):
		await _hide_in_305()
	if wanted("basement"):
		await _the_hunt()
	if wanted("water"):
		GameState.set_flag(StoryFlags.POWER_OUT)
		GameState.set_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED)
		await _caught_by_a_mannequin()
		await _the_cold()
	if wanted("flight"):
		await _caught_on_the_way_down()
	finish()


## Out of 407 (Flight): standing still it has him, and he is back at the
## start of that stretch with it behind him; back up the stairs, it is there.
func _caught_on_the_way_down() -> void:
	section("Caught on the way down from 407")
	var flight := _level.get_node("Flight") as Flight
	var fire_door := _level.get_node("Building/FireDoor") as SlidingDoor
	GameState.set_flag(StoryFlags.POWER_OUT)
	GameState.set_flag(StoryFlags.ESCAPED_307, false)
	teleport(_player, Vector3(22.4, 9.02, -0.8), PI / 2.0)
	var door := _level.get_node("Building/Doors/Door_307") as Door
	door.locked = false
	door.stand_shut()
	GameState.set_flag(StoryFlags.MAYA_WARNING_HEARD)
	await _until(func() -> bool: return flight.maya.visible, 3.0)
	var fear := _level.get_node("FearAudio") as FearAudio
	check(fear.sting.playing and not fear.sting.stream.loop and fear.sting.bus == &"Music", "one musical sting at the peek")
	check(door.is_open and flight.maya.visible and not _occupant.visible and flight.maya.global_position.x > 24.8,
		"Maya alone peeks out of 407")
	await _until(func() -> bool: return flight.stage == Flight.Stage.CORRIDOR and not _player.is_input_locked(), 10.0)
	check(_occupant.is_crawling() and _occupant.crawler.figure.visible and not flight.maya.visible,
		"the same face comes out on all fours")
	await frames(2)
	check(fear.score.playing, "the pursuit music takes over from the sting")
	check(flight.cuts == 1 and _occupant.visible, "he looks back: it is out of 407 and after him")
	var behind := _level.get_node("AtHisBack") as AtHisBack
	await _until(func() -> bool: return behind.misses > 0 or flight.deaths > 0, 5.0)
	check(behind.misses == 1 and behind.closeness > 0.5 and flight.deaths == 0,
		"before it catches him there is a swipe from behind as the sound builds",
		"misses %d, closeness %.2f, deaths %d" % [behind.misses, behind.closeness, flight.deaths])
	for part: Array in [[Flight.Stage.CORRIDOR, Vector3.INF, "the 4F corridor"], [Flight.Stage.BAY, Vector3(6.0, 6.02, -0.8), "3F"],
			[Flight.Stage.LAUNDRY, Vector3(11.4, 3.02, -3.7), "the laundry"]]:
		var stage := part[0] as Flight.Stage
		var deaths := flight.deaths
		if (part[1] as Vector3).is_finite():
			flight.stage = stage
			teleport(_player, part[1] as Vector3, PI / 2.0)
			flight._run_after((Flight.AGAIN[stage] as Array)[2] as Vector3)
		await _until(func() -> bool: return flight.deaths > deaths, 14.0)
		await _until(func() -> bool: return not _player.is_input_locked(), 8.0)
		var again := Flight.AGAIN[stage] as Array
		check(flight.deaths == deaths + 1 and flight.stage == stage and _player.global_position.distance_to(again[0] as Vector3) < 0.5
			and _occupant.visible and _occupant.global_position.distance_to(_player.global_position) > 1.5,
			"standing still on %s it catches him: black, and he starts that stretch again, it behind him" % part[2],
			"deaths %d, stage %d, he is at %s, it at %s" % [flight.deaths, flight.stage, _player.global_position, _occupant.global_position])
	check(fire_door.is_open(), "the fire door is open again for the next try")
	await _caught_in_a_duct(flight)
	flight.stage = Flight.Stage.BAY
	flight._stop()
	teleport(_player, Vector3(0.7, 6.62, -2.4), 0.0)
	await _until(func() -> bool: return flight.blocked.has(&"turned_back"), 3.0)
	check(flight.blocked.has(&"turned_back") and _occupant.visible and _occupant.global_position.y > 7.0,
		"back up the stairs is no way out: it stands on the half-landing over him")


## The two holes in the repair bay's corner (owner, 23 Dec 2026: "it does not crawl if
## i crawl through the wrong vent make it crawl"). Into the store's duct, a dead end: it
## goes down on its hands and comes in after him. Down the shaft: it drops in behind.
## Lying still in either, it has him, and he starts again from where he can choose.
func _caught_in_a_duct(flight: Flight) -> void:
	var wrong := _level.get_node("Building/Vents/BayGrille") as Vent
	var deaths := flight.deaths
	flight._stop()
	flight.stage = Flight.Stage.BAY
	flight._done_here[&"bay"] = true
	wrong.open(true)
	teleport(_player, Vector3(12.0, 6.02, -3.9), -PI / 2.0)
	await frames(3)
	teleport(_player, Vector3(15.2, 6.02, -3.9), -PI / 2.0)
	await frames(3)
	flight._run_after(Vector3(12.0, 6.0, -3.9))
	wrong.enter()
	await _until(func() -> bool: return _player.is_crawling and not _player.is_input_locked(), 4.0)
	var crawled_in := [false, false]
	# On round its corners, as he would, and out into the store: there is no way on.
	var way: Array[Vector2] = [Vector2(17.2, -3.9), Vector2(17.2, -2.4), Vector2(17.95, -2.4)]
	Input.action_press(&"move_forward")
	await _until(func() -> bool:
		if not way.is_empty() and not _player.is_input_locked():
			var to := way[0] - Vector2(_player.global_position.x, _player.global_position.z)
			_player.rotation.y = atan2(-to.x, -to.y)
			if to.length() < 0.12:
				way.pop_front()
				if way.is_empty():
					Input.action_release(&"move_forward")
		var inside := _occupant.visible and _occupant.global_position.x > 16.3 and _occupant.global_position.x < 18.2
		crawled_in[0] = crawled_in[0] or inside and _occupant.is_crawling()
		crawled_in[1] = crawled_in[1] or inside and not _occupant.is_crawling()
		return flight.deaths > deaths, 16.0)
	Input.action_release(&"move_forward")
	check(way.is_empty(), "he crawls the wrong duct to its end", "still to go %s, he is at %s" % [way, _player.global_position])
	check(crawled_in[0] and not crawled_in[1] and flight.deaths == deaths + 1,
		"it crawls in after him on its hands, the whole way, and has him in the dead end", "crawled %s, upright in there %s, deaths %d" % [crawled_in[0], crawled_in[1], flight.deaths])
	await _until(func() -> bool: return not _player.is_input_locked(), 8.0)
	check(flight.stage == Flight.Stage.BAY and not _player.is_crawling and _player.global_position.y > 5.9 and _occupant.is_crawling()
		and _occupant.crawler.figure.is_visible_in_tree() and not _occupant.get_node("Figure").visible
		and _occupant.face_at().y < 6.75,
		"he is on his feet again on 3F, pursued by Maya on all fours")
	deaths = flight.deaths
	var cuts := flight.cuts
	flight._stop()
	teleport(_player, (Flight.AGAIN[Flight.Stage.DUCT] as Array)[0] as Vector3, PI / 2.0)
	_player.crawl(true, 0.0)
	flight.stage = Flight.Stage.DUCT
	flight._in_the_duct()
	await seconds(0.5)
	teleport(_player, Vector3(13.55, 3.14, -4.9), PI / 2.0)
	await _until(func() -> bool: return flight.cuts > cuts and _occupant.visible, 6.0)
	await _until(func() -> bool: return not _player.is_input_locked(), 5.0)
	check(flight.cuts == cuts + 1 and _occupant.is_crawling() and _occupant.global_position.distance_to(_player.global_position) > 1.0,
		"down the shaft: he looks back, and it is in the duct behind him, down on its hands", "it is at %s" % _occupant.global_position)
	await _until(func() -> bool: return flight.deaths > deaths, 9.0)
	await _until(func() -> bool: return not _player.is_input_locked(), 8.0)
	check(flight.deaths == deaths + 1 and flight.stage == Flight.Stage.DUCT and _player.is_crawling
		and _player.global_position.distance_to((Flight.AGAIN[Flight.Stage.DUCT] as Array)[0] as Vector3) < 0.5,
		"lying still there it has him: back at the foot of the shaft", "stage %d at %s" % [flight.stage, _player.global_position])
	_player.crawl(false, 0.0)


func _the_hunt() -> void:
	# Where the story stands when he comes down into the basement hall: the
	# power out after 407 (the stage is set by hand: no stairs to walk here).
	GameState.set_flag(StoryFlags.POWER_OUT)
	_hunt.stage = Descent.Stage.HUNT

	section("Caught in the open")
	_player.global_position = HALF_LANDING
	await frames(3)
	_hunt.hunt()
	await _until(func() -> bool: return _occupant.visible, 5.0)
	check(_occupant.visible and _occupant.seen == Occupant.Seen.EVERYONE, "a dark shape at the hall's stairs end, there for his eyes")
	await _until(func() -> bool: return _chase.state != Chase.State.IDLE, 20.0)
	check(_occupant.seen == Occupant.Seen.EVERYONE and GameState.has_flag(&"sprint_unlocked") and _occupant.global_position.y > -0.5,
		"the pursuit starts on the stairs")
	var door := _chase.basement_door
	door.stand_open()
	_player.global_position = Vector3(4.45, -3.0, -0.8)
	await frames(2)
	var slam := InputEventAction.new()
	slam.action = &"interact"
	slam.pressed = true
	_chase._unhandled_input(slam)
	check(_chase.barricaded and not door.is_open and door.locked, "he can slam the door without turning")
	_player.global_position = Vector3(8.0, -3.0, -0.8)
	await _until(func() -> bool: return _chase.blows >= 1, 10.0)
	await seconds(2.0)
	check(_chase.barricaded and _occupant.global_position.x < 3.1 and door.locked, "the blows buy time to hide")
	await _until(func() -> bool: return door.broken, 5.0)
	check(door.broken and door.is_open and _chase.blows == 4, "the fourth impact bursts the panel and opens the way")
	await _until(func() -> bool: return _basement_lamps_lit() == 0, 5.0)
	check(GameState.objective == "Hide" and _basement_lamps_lit() == 0, "only in the hall the lights die and he must hide")
	await _until(func() -> bool: return _hunt.deaths == 1, 40.0)
	check(_hunt.deaths == 1, "standing still in the hall, it catches him")
	await _until(_back_at_the_start, 15.0)
	await _check_restart("after being caught in the open")
	check(not door.broken and door.interactable.enabled and not door.locked, "the next attempt has a working door")

	section("Found in the almirah it opens")
	_chase.forced_search = [2, 0]
	var almirah := _level.get_node("Building/Almirahs/Almirah2") as Almirah
	await _hide_in(almirah, almirah.global_position + almirah.global_basis.z * 0.8)
	check(almirah.occupant == _player, "he hides in the almirah it will open first")
	await _until(func() -> bool: return _hunt.deaths == 2, 60.0)
	check(_hunt.deaths == 2 and _chase.opened.size() >= 1 and _chase.opened[0] == 2,
		"it comes, opens his almirah first: he dies (opened %s)" % [_chase.opened])
	await _until(_back_at_the_start, 15.0)
	await _check_restart("after dying in the almirah")
	check(almirah.occupant == null and not almirah.is_open
		and not (_player.get_node("CollisionShape3D") as CollisionShape3D).disabled and _player.is_physics_processing(),
		"the almirah is shut and empty again, and he has his body back")

	section("Found in the garbage drum it opens")
	var drum := _level.get_node("Building/Drums/Drum0") as GarbageDrum
	_chase.forced_search = [5, 0]
	await _hide_in(drum, drum.global_position + drum.global_basis.z * 0.75)
	check(drum.occupant == _player, "he hides in the garbage drum")
	await _until(func() -> bool: return _hunt.deaths == 3, 60.0)
	check(_hunt.deaths == 3 and _chase.opened.size() >= 1 and _chase.opened[0] == 5, "it lifts the drum's lid first: he dies")
	await _until(_back_at_the_start, 15.0)
	await _check_restart("after dying in the drum")
	check(drum.occupant == null and is_zero_approx(drum.get_node("LidHinge").rotation.x), "the drum is empty, its lid back on")

	section("It sees him get in")
	_chase.forced_search = []
	var fear := _level.get_node("FearAudio") as FearAudio
	await _until(func() -> bool: return fear.intensity > 0.95 and fear.steps.chase_gain_db < -7.0, 3.0)
	check(fear.score.playing and fear.score.stream.loop and fear.score.bus == &"Music", "the pursuit score loops on Music")
	check(fear.rate > 115.0 and fear.beats > 3 and fear.pant.playing and fear.intensity > 0.9 and fear.steps.chase_gain_db < -6.0,
		"chased: his heart races (%.0f a minute) and his breath, his own steps under them" % fear.rate,
		"intensity %.2f, %d beats, steps %.1f dB" % [fear.intensity, fear.beats, fear.steps.chase_gain_db])
	var before_him := almirah.global_position + almirah.global_basis.z * 0.85
	_occupant.global_position = before_him + Vector3(-3.5, 0.0, almirah.global_basis.z.z * 0.4)
	await _hide_in(almirah, before_him)
	await _until(func() -> bool: return _hunt.deaths == 4, 40.0)
	check(_chase.saw_him_hide and _hunt.deaths == 4 and _chase.opened.size() == 1 and _chase.opened[0] == 2,
		"close behind him it saw which one: it opens that one, no other (opened %s)" % [_chase.opened])
	await _until(_back_at_the_start, 15.0)
	await _check_restart("after it saw him hide")

	section("Safe in the drum")
	door.stand_open()
	_player.global_position = Vector3(4.45, -3.0, -0.8)
	await frames(2)
	_chase._unhandled_input(slam)
	check(_chase.barricaded, "he can slam it again on a retry")
	_chase.forced_search = [0, 1]
	await _hide_in(drum, drum.global_position + drum.global_basis.z * 0.75)
	await _until(func() -> bool: return _chase.state == Chase.State.SEARCH, 10.0)
	await seconds(1.5)
	check(_chase.barricaded, "he is already hidden when she reaches the door")
	await _until(func() -> bool: return door.broken, 14.0)
	check(door.broken and _chase.state == Chase.State.SEARCH, "even searching, she breaks through")
	check(not fear.score.playing, "the pursuit score falls silent in hiding")
	check(not _chase.saw_him_hide and fear.is_hiding() and fear.is_near() and fear.rate > 90.0
		and fear.breath.volume_db < -10.0 and fear.pant.volume_db < -10.0,
		"a flight behind, it did not see: in there he holds his breath, his heart goes on")
	# The search can now start a whole staircase farther away.
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED), 90.0)
	check(GameState.has_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED) and _hunt.deaths == 4 and drum.occupant == _player
		and not _chase.opened.has(5), "it opens two almirahs, not the drum, and goes: he lives (opened %s)" % [_chase.opened])
	check(_basement_lamps_lit() > 0, "the lamps come back")
	var out := InputEventAction.new()
	out.action = &"interact"
	out.pressed = true
	Input.parse_input_event(out)
	await _until(func() -> bool: return drum.occupant == null and not _player.is_input_locked(), 5.0)
	out.pressed = false
	Input.parse_input_event(out)
	check(drum.occupant == null and not _player.is_input_locked(), "he climbs out")
	await _until(func() -> bool: return GameState.objective == "Get the power back", 10.0)
	check(GameState.objective == "Get the power back", "then: the power")


## The flooded room's mannequins (owner, 21 Dec 2026: it kills; a restart at
## the room's door): walking at the one that wakes, heard all the way, it has
## him: black, and he is on the landing, every mannequin on its stand again.
func _caught_by_a_mannequin() -> void:
	section("Caught by a mannequin in the flooded room")
	var hunt := _level.get_node("MannequinHunt") as MannequinHunt
	_player.global_position = Vector3(26.8, -3.98, -2.0)
	_player.rotation.y = -PI / 2.0                             # down the room, toward the generator
	_player.velocity = Vector3.ZERO
	await frames(3)
	Input.action_press(&"move_forward")
	var steer := func() -> void:
		if hunt.awake and not _player.is_input_locked():
			var to := hunt.awake.figure.global_position - _player.global_position
			_player.rotation.y = atan2(-to.x, -to.z)
	get_tree().physics_frame.connect(steer)
	await _until(func() -> bool: return hunt.deaths == 1, 40.0)
	get_tree().physics_frame.disconnect(steer)
	Input.action_release(&"move_forward")
	check(hunt.deaths == 1 and hunt.woken >= 1, "walking (heard) at the one that woke, it reaches him")
	var back := (_level.get_node("Building/Investigation/Marks/FloodCheckpoint") as Node3D).global_position
	await _until(func() -> bool: return not _player.is_input_locked() and _player.global_position.distance_to(back) < 0.6, 10.0)
	var all_back := true
	for node in hunt.mannequins.get_children():
		var m := node as Mannequin
		all_back = all_back and not m.awake and m.blackened == 0.0 and m.figure.position.length() < 0.01
	check(_player.global_position.distance_to(back) < 0.6 and not _player.is_input_locked() and all_back and hunt.awake == null,
		"black; he is on the landing at the room's door, every mannequin on its stand again")


## 305 (S7): with the key taken the steps begin; standing in the bedroom he
## is caught and put back by the almirah; hidden in it, it comes to its doors
## and goes.
func _hide_in_305() -> void:
	var chain := _level.get_node("FlatsChain") as FlatsChain
	var almirah := _level.get_node("Building/Flats/Flat305/Almirah") as Almirah
	var back := _level.get_node("Building/Investigation/Marks/Checkpoint305") as Node3D
	section("305: caught in the open")
	teleport(_player, back.global_position + Vector3.UP * 0.02, back.global_rotation.y)
	await frames(3)
	GameState.set_flag(StoryFlags.HAS_KEY_307)
	await _until(func() -> bool: return GameState.objective == "Hide", 10.0)
	var shrieks := _occupant.shrieks
	await _until(func() -> bool: return chain.deaths_305 == 1, 40.0)
	check(chain.deaths_305 == 1 and _occupant.shrieks > shrieks,
		"not hidden when it comes in at 305's door: it shrieks and has him")
	await _until(func() -> bool: return not _player.is_input_locked() and _occupant.visible, 15.0)
	check(_player.global_position.distance_to(back.global_position) < 0.6 and almirah.occupant == null and not almirah.is_open,
		"he is back in the bedroom by the almirah, the steps begin again", "at %s" % _player.global_position)
	section("305: hidden in the almirah")
	await _hide_in(almirah, almirah.global_position + almirah.global_basis.z * 0.8)
	check(almirah.occupant == _player, "he shuts himself in the almirah")
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.CHASE_305_SURVIVED), 100.0)   # its limp is slow (21 Dec 2026)
	check(GameState.has_flag(StoryFlags.CHASE_305_SURVIVED) and chain.deaths_305 == 1 and chain.stood_at_almirah
		and not _occupant.visible, "it comes to the almirah's doors, tries them, and goes back down the stairs: he lives")
	almirah.let_out()
	await _until(func() -> bool: return almirah.occupant == null and not _player.is_input_locked(), 5.0)
	await _until(func() -> bool: return GameState.objective == "Room 407", 6.0)
	check(GameState.objective == "Room 407", "out of it: room 407")


## Walks up to `spot`'s front and uses it before the hunt comes (it searches
## at once: chase.start() with him already hidden).
func _hide_in(spot: Node3D, front: Vector3) -> void:
	teleport(_player, front + Vector3.UP * 0.02, spot.global_rotation.y)
	await frames(2)
	var aim := (spot.get_node("Interactable") as Node3D).global_position - _player.head.global_position
	_player.rotation.y = atan2(-aim.x, -aim.z)
	_player.head.rotation.x = atan2(aim.y, Vector2(aim.x, aim.z).length())
	await frames(4)
	_player.interactor.try_interact(_player)
	await _until(func() -> bool: return (spot as HidingSpot).occupant == _player, 5.0)


func _check_restart(when: String) -> void:
	var mark := Checkpoints.TABLE[Checkpoints.index_of(&"occupant_seen")]
	check(_player.global_position.distance_to(mark.at as Vector3) < 0.6, "%s he is back at the checkpoint" % when,
		"at %s" % _player.global_position)
	check(_basement_lamps_lit() > 0, "%s the lamps are back" % when)
	var open := 0
	for spot: Node in (_level.get_node("Building/Almirahs").get_children() + _level.get_node("Building/Drums").get_children()):
		if spot is HidingSpot and ((spot as HidingSpot).is_open or (spot as HidingSpot).occupant):
			open += 1
	check(open == 0, "%s every hiding place is shut and empty" % when)
	check(not _occupant.visible, "%s the stairs start clear" % when)
	_player.global_position = HALF_LANDING
	await _until(func() -> bool: return _chase.state == Chase.State.CHASE, 6.0)
	check(_occupant.is_crawling() and _occupant.crawler.figure.is_visible_in_tree(),
		"on the basement stairs the same double comes on all fours")


func _back_at_the_start() -> bool:
	return _hunt.stage == Descent.Stage.HALL and not _player.is_input_locked()


func _basement_lamps_lit() -> int:
	var lit := 0
	for group: String in ["Building/Lights", "Building/Emergency"]:
		for node: Node in _level.get_node(group).find_children("*", "Light3D", true, false):
			if node is PoweredLight and (node as PoweredLight).global_position.y < -0.5 and (node as PoweredLight).is_powered:
				lit += 1
	return lit


func _until(test: Callable, game_seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(game_seconds * 1000.0 / Engine.time_scale)
	while not test.call() and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	return test.call()


## The cold (owner, 21 Dec 2026: "a limited time, but not exactly a timer"):
## standing still in the water he gets colder until he shivers, and the
## shivers are heard: one wakes.
func _the_cold() -> void:
	section("The cold water: standing still, he starts to shiver, and is heard")
	var hunt := _level.get_node("MannequinHunt") as MannequinHunt
	_player.global_position = Vector3(26.8, -3.98, -2.0)
	_player.rotation.y = -PI / 2.0
	_player.velocity = Vector3.ZERO
	await frames(3)
	var woken := hunt.woken
	await _until(func() -> bool: return hunt.woken > woken, 130.0)
	check(hunt.woken > woken and hunt.shivers >= 1 and hunt.cold > MannequinHunt.SHIVER_FROM,
		"standing still in the cold water he shivers (%d times, %.0f%% cold), and a shiver wakes one" % [hunt.shivers, hunt.cold * 100.0])


func _vent_return() -> void:
	section("Returning with the stair fuse")
	var stairs := _level.get_node("StairsUp") as StairsUp
	GameState.add_item(&"stair_fuse")
	GameState.set_flag(StoryFlags.HAS_STAIR_FUSE)
	teleport(_player, Vector3(17.45, 6.13, -2.4), PI)
	_player.crawl(true, 0.0)
	await _until(func() -> bool: return stairs._patrol == StairsUp.Patrol.CROSS, 14.0)
	check(stairs._patrol == StairsUp.Patrol.CROSS and not stairs._sees_returning_player(), "safe inside the duct")
	_player.crawl(false, 0.0)
	teleport(_player, Vector3(15.45, 6.02, -3.9), 0.0)
	await frames(3)
	check(not stairs._caught and not stairs._sees_returning_player(), "the bay wall hides the player")
	teleport(_player, Vector3(15.1, 6.02, -1.0), 0.0)
	check(await _until(func() -> bool: return stairs._caught, 4.0), "rushing out in sight triggers a knockout")
	await _until(func() -> bool: return not stairs._caught, 4.0)
	check(not stairs.legs_passed and not _occupant.visible and not _player.is_input_locked()
		and _player.global_position.distance_to(StairsUp.STORE_RETRY) < 0.2
		and GameState.has_item(&"stair_fuse"), "back in the store with the fuse and the encounter reset")
	teleport(_player, Vector3(17.45, 6.13, -2.4), PI)
	_player.crawl(true, 0.0)
	check(await _until(func() -> bool: return stairs._patrol == StairsUp.Patrol.CHECK, 18.0),
		"on retry it stops to check the doorway")
	await _until(func() -> bool: return not _occupant.visible, 9.0)
	_player.crawl(false, 0.0)
	teleport(_player, Vector3(15.1, 6.02, -1.0), 0.0)
	await frames(4)
	check(stairs.legs_seen and not stairs._caught and not _occupant.visible, "waiting until it leaves is safe")
