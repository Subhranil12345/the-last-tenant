extends TestSuite
## The Occupant's hunt in the basement (The Investigation, Scene 9:
## levels/part1/investigation/basement.gd driving levels/part1/chase.gd):
## dying and the restart, and the hiding places. building_playthrough_test
## walks the way he lives through it; this has him caught in the open, found
## in the almirah it opens, found in the garbage drum, and safe in the drum,
## and checks what each restart puts back.
##
##   Godot_console.exe --headless --path . res://tests/chase_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const BY_THE_CRATE := Vector3(12.8, -2.98, 0.75)

var _level: Node3D
var _player: Player
var _chase: Chase
var _hunt: BasementHunt
var _occupant: Occupant


func _ready() -> void:
	Engine.time_scale = 2.0
	_level = LEVEL.instantiate() as Node3D
	(_level.get_node("Arrival") as Arrival).autostart = false
	add_child(_level)
	_player = _level.get_node("Player") as Player
	_chase = _level.get_node("Chase") as Chase
	_hunt = _level.get_node("Basement") as BasementHunt
	_occupant = _level.get_node("Occupant") as Occupant
	_hunt.approach_patience = 3.0
	await frames(5)
	# Where the story stands when he has watched Maya's card in the basement.
	for flag: StringName in [StoryFlags.POWER_OUT, StoryFlags.FOOTAGE_REVIEWED_307, StoryFlags.MAYA_APPARITION_SEEN,
			StoryFlags.BASEMENT_KEYS_TAKEN, &"maya_archive_found", &"maya_card_played"]:
		GameState.set_flag(flag)
	_player.camcorder.available = true

	section("Caught in the open")
	_player.global_position = BY_THE_CRATE
	await frames(3)
	_hunt.call(&"_hunt", true)
	await _until(func() -> bool: return GameState.has_flag(&"occupant_seen"), 5.0)
	check(_occupant.visible and _occupant.seen == Occupant.Seen.LENS, "a dark shape at the hall's stairs end, for the camera only")
	await _until(func() -> bool: return _chase.state != Chase.State.IDLE, 20.0)
	check(_occupant.seen == Occupant.Seen.EVERYONE and GameState.has_flag(&"sprint_unlocked") and GameState.objective == "Hide",
		"the lamps die and it comes; he can run now: hide")
	check(_basement_lamps_lit() == 0, "every basement lamp is dark")
	await _until(func() -> bool: return _hunt.deaths == 1, 40.0)
	check(_hunt.deaths == 1, "standing still in the hall, it catches him")
	await _until(func() -> bool: return GameState.has_flag(&"occupant_seen") and _occupant.seen == Occupant.Seen.LENS and not _player.is_input_locked(), 15.0)
	_check_restart("after being caught in the open")

	section("Found in the almirah it opens")
	_chase.forced_search = [2, 0]
	var almirah := _level.get_node("Building/Almirahs/Almirah2") as Almirah
	await _hide_in(almirah, almirah.global_position + almirah.global_basis.z * 0.8)
	check(almirah.occupant == _player, "he hides in the almirah it will open first")
	await _until(func() -> bool: return _hunt.deaths == 2, 60.0)
	check(_hunt.deaths == 2 and _chase.opened.size() >= 1 and _chase.opened[0] == 2,
		"it comes, opens his almirah first: he dies (opened %s)" % [_chase.opened])
	await _until(func() -> bool: return _occupant.seen == Occupant.Seen.LENS and not _player.is_input_locked(), 15.0)
	_check_restart("after dying in the almirah")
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
	await _until(func() -> bool: return _occupant.seen == Occupant.Seen.LENS and not _player.is_input_locked(), 15.0)
	_check_restart("after dying in the drum")
	check(drum.occupant == null and is_zero_approx(drum.get_node("LidHinge").rotation.x), "the drum is empty, its lid back on")

	section("Safe in the drum")
	_chase.forced_search = [0, 1]
	await _hide_in(drum, drum.global_position + drum.global_basis.z * 0.75)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED), 60.0)
	check(GameState.has_flag(StoryFlags.OCCUPANT_HUNT_SURVIVED) and _hunt.deaths == 3 and drum.occupant == _player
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
	await _until(func() -> bool: return GameState.objective == "Find the generator", 10.0)
	check(GameState.objective == "Find the generator", "then: find the generator")
	finish()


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
	var mark := _level.get_node("Building/Investigation/Marks/Checkpoint") as Node3D
	check(_player.global_position.distance_to(mark.global_position) < 0.6, "%s he is back by Maya's crate" % when,
		"at %s" % _player.global_position)
	check(_basement_lamps_lit() > 0, "%s the lamps are back" % when)
	var open := 0
	for spot: Node in (_level.get_node("Building/Almirahs").get_children() + _level.get_node("Building/Drums").get_children()):
		if spot is HidingSpot and ((spot as HidingSpot).is_open or (spot as HidingSpot).occupant):
			open += 1
	check(open == 0, "%s every hiding place is shut and empty" % when)
	check(_occupant.global_position.distance_to((_level.get_node("Building/Investigation/Marks/OccupantFar") as Node3D).global_position) < 0.5,
		"%s it stands at the far end again, for the camera" % when)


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
