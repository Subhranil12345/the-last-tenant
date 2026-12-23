extends TestSuite
## Saved progress. SaveGame on its own (written, read back, spoiled, cleared),
## then the level gone on from at every checkpoint, with the flags and items the
## playthrough really had there (tests/data/checkpoint_saves.json): he stands on
## the floor, free to move, with that objective; doors, lamps and props are as
## the story had left them; and nothing that already happened happens again.
##
##   Godot_console.exe --headless --path . res://tests/save_test.tscn [-- --only=stairs_freed,power_out]
##
## Walking on from each save to the end is building_playthrough_test --from-save.

const LEVEL := preload("res://levels/part1/part1.tscn")
## How long each one is watched for anything setting off by itself (s).
const WATCH := 2.5
## Flags that a checkpoint may set by itself as he stands there: he comes into
## the lobby and calls out; the Occupant is waiting where the hunt starts.
const STARTS: Dictionary[StringName, Array] = {
	StoryFlags.LOBBY_ENTERED: [&"lobby_called_out"],
}

var _level: Node3D
var _player: Player
var _set: Array[StringName] = []


func _ready() -> void:
	SaveGame.path = "user://test_saves_%d.json" % OS.get_process_id()
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	GameState.flag_changed.connect(func(flag: StringName, value: bool) -> void:
		if value:
			_set.append(flag))
	if only.is_empty():
		_test_the_file()
	SaveGame.enabled = true
	for i in Checkpoints.TABLE.size():
		if only.is_empty() or only.has(String(Checkpoints.TABLE[i].flag as StringName)):
			await _test_checkpoint(i)
	SaveGame.clear()
	finish()


func _test_the_file() -> void:
	section("The saved game")
	check(not SaveGame.enabled and SaveGame.read().is_empty() and not SaveGame.write(&"x", "X"),
		"under tests nothing is saved or read unless the test asks (his own save is never touched)")
	SaveGame.enabled = true
	SaveGame.clear()
	check(not SaveGame.has_save() and not SaveGame.continue_game() and SaveGame.take_pending().is_empty(),
		"no save: nothing to go on from")
	GameState.reset()
	GameState.set_flag(StoryFlags.STAIRS_FREED)
	GameState.set_flag(StoryFlags.POWER_OUT)
	GameState.set_flag(StoryFlags.POWER_OUT, false)
	GameState.add_item(&"stair_fuse")
	var told := [0]
	var count := func() -> void: told[0] += 1
	Events.game_saved.connect(count)
	check(SaveGame.write(&"stairs_freed", "3F") and told[0] == 1, "a checkpoint is written, and the HUD is told")
	Events.game_saved.disconnect(count)
	var saved := SaveGame.read()
	check(saved.checkpoint == &"stairs_freed" and saved.place == "3F" and saved.flags == [StoryFlags.STAIRS_FREED]
		and saved.items == [&"stair_fuse"] and (saved.saved_at as String).length() == 19,
		"read back: the checkpoint, the place, when, the flags that are set, the items", str(saved))
	GameState.reset()
	var signals := [0]
	var heard := func(_f: StringName, _v: bool) -> void: signals[0] += 1
	GameState.flag_changed.connect(heard)
	GameState.restore(saved.flags as Array[StringName], saved.items as Array[StringName])
	GameState.flag_changed.disconnect(heard)
	check(GameState.has_flag(StoryFlags.STAIRS_FREED) and not GameState.has_flag(StoryFlags.POWER_OUT)
		and GameState.has_item(&"stair_fuse") and signals[0] == 0, "put back into GameState without a signal")
	check(SaveGame.continue_game() and SaveGame.take_pending() == saved and SaveGame.take_pending().is_empty(),
		"Continue hands it to one level, once")
	SaveGame.continue_game()
	SaveGame.new_game()
	check(SaveGame.take_pending().is_empty() and SaveGame.has_save(), "New game starts from the beginning; the save stays until a checkpoint replaces it")
	var good := FileAccess.get_file_as_string(SaveGame.path)
	for spoiled: Array in [["cut short", good.left(good.length() / 2)], ["empty", ""], ["not a save", "[1, 2]"],
			["another version", good.replace("\"version\": %d" % SaveGame.VERSION, "\"version\": 99")]]:
		_put(SaveGame.path, spoiled[1])
		check(not SaveGame.has_save(), "a file that is %s counts as no save, and does no harm" % spoiled[0])
	_put(SaveGame.path + ".new", good)
	check(SaveGame.read() == saved, "stopped between writing and replacing: the new file is read")
	SaveGame.clear()
	check(not SaveGame.has_save() and not FileAccess.file_exists(SaveGame.path + ".new"), "cleared, both are gone")
	var known: Array[String] = []
	var repeated := false
	for point in Checkpoints.TABLE:
		repeated = repeated or known.has(String(point.flag as StringName))
		known.append(String(point.flag as StringName))
	var saves := SavedGames.all().keys()
	check(not repeated and known.all(func(id: String) -> bool: return saves.has(id)) and saves.size() == known.size()
		and SavedGames.AFTER.keys().map(func(f: StringName) -> String: return String(f)) == known,
		"every checkpoint has the playthrough's save, and its step in the playthrough")
	_test_old_saves()


## A game saved before 407 was rebuilt (at power_out, as the owner's was on 23
## Dec 2026) goes on from 407's door, just as one saved there does.
func _test_old_saves() -> void:
	var at_the_door: Dictionary = SavedGames.all()[String(StoryFlags.CORRIDOR_4_CLEAR)]
	var flags: Array[StringName] = []
	for flag: String in at_the_door.flags:
		flags.append(StringName(flag))
	var before := flags.duplicate()
	flags.append_array([&"entered_307", StoryFlags.TV_307_SEEN, StoryFlags.MAYA_WARNING_HEARD, StoryFlags.ESCAPED_307,
		StoryFlags.POWER_OUT])
	var items: Array[StringName] = [&"key_307"]
	var old := {"checkpoint": StoryFlags.POWER_OUT, "place": "4F, the head of the stairs", "saved_at": "", "flags": flags, "items": items}
	var now := Checkpoints.brought_up_to_date(old)
	check(now.checkpoint == StoryFlags.CORRIDOR_4_CLEAR and now.flags == before and now.items == items
		and old.checkpoint == StoryFlags.POWER_OUT and Checkpoints.brought_up_to_date(now) == now,
		"a save from before 407 was rebuilt goes on from its door", str(now.checkpoint))
	var missing: Array[StringName] = []
	for gone: StringName in Checkpoints.RETIRED:
		if Checkpoints.index_of(gone) >= 0 or Checkpoints.index_of(Checkpoints.RETIRED[gone].to as StringName) < 0:
			missing.append(gone)
	check(missing.is_empty(), "every retired checkpoint leads to one that is there", str(missing))


func _put(file: String, text: String) -> void:
	var out := FileAccess.open(file, FileAccess.WRITE)
	out.store_string(text)
	out.close()


# --- Each checkpoint -------------------------------------------------------------------

func _test_checkpoint(index: int) -> void:
	var point := Checkpoints.TABLE[index]
	var id := point.flag as StringName
	section("Going on from %s (%s)" % [id, point.place])
	if not check(SavedGames.go_on_from(id), "its save is read"):
		return
	_set.clear()
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player") as Player
	check(_set.is_empty(), "putting it back sets no flag", str(_set))
	await seconds(WATCH)
	var at := _player.global_position
	var want := point.at as Vector3
	check(_player.is_on_floor() and absf(at.y - want.y) < 0.06 and Vector2(at.x - want.x, at.z - want.z).length() < 0.05,
		"he stands on the floor where he was put", "at %s, put at %s, on floor %s" % [at, want, _player.is_on_floor()])
	check(not _player.is_input_locked() and _player.flashlight.is_on, "free to move, his torch on")
	var objectives := (get_node("/root/UI/HUD").get(&"objectives") as ObjectiveList)
	var shown: String = objectives.current
	check(GameState.objective == shown and not shown.is_empty()
		and (shown == point.objective or id == StoryFlags.LOOPED_TO_THIRD), "his objective: %s" % shown)
	var allowed: Array = STARTS.get(id, [])
	var again := _set.filter(func(flag: StringName) -> bool: return not allowed.has(flag))
	check(again.is_empty(), "nothing that happened before happens again", "set %s" % [again])
	if id != StoryFlags.LOOPED_TO_THIRD:
		var seen: Array[String] = []
		for figure: String in ["Occupant", "Apparition", "MayaGhost"]:
			if (_level.get_node(figure) as Node3D).visible:
				seen.append(figure)
		check(seen == STANDING.get(id, [] as Array[String]), "no figure stands about but who should (%s)" % ", ".join(seen))
	await _can_walk()
	_the_building(index)
	check(SaveGame.read().checkpoint == id, "and the save is still that one")
	_level.free()
	Voice.stop()
	await frames(2)


## Two steps forward or, if the wall is there, one of the other ways.
func _can_walk() -> void:
	var start := _player.global_position
	var far := 0.0
	for key: StringName in [&"move_forward", &"move_back", &"move_left"]:
		Input.action_press(key)
		await seconds(0.35)
		Input.action_release(key)
		far = maxf(far, start.distance_to(_player.global_position))
	check(far > 0.25, "he can walk (%.2f m)" % far)


## Who is there as he goes on: Maya, already looking round the wall over the stairs.
const STANDING: Dictionary[StringName, Array] = {StoryFlags.RISER_KNOCKS_HEARD: ["MayaGhost"]}

## The checkpoints after which a sound of the building's leads him on, if he is lost (Nudges).
const LED_ON: Array[StringName] = [StoryFlags.LOBBY_ENTERED, StoryFlags.LIFT_FIGURE_SEEN, StoryFlags.CORRIDOR_2_CLEAR,
	StoryFlags.WATER_FROM_ABOVE, StoryFlags.CORRIDOR_3_CLEAR, StoryFlags.RISER_KNOCKS_HEARD, StoryFlags.MAYA_LUNGED,
	StoryFlags.STAIRS_FREED, StoryFlags.FOOTPRINTS_FOLLOWED, StoryFlags.ESCAPED_307, &"occupant_seen", StoryFlags.OCCUPANT_HUNT_SURVIVED]


## What the story had changed by then, and not what it had yet to change.
func _the_building(index: int) -> void:
	var done := func(flag: StringName) -> bool: return index >= Checkpoints.index_of(flag)
	var wrong: Array[String] = []
	var expect := func(what: String, is_so: bool) -> void:
		if not is_so:
			wrong.append(what)
	var chain := {"Door_103": StoryFlags.CORRIDOR_2_CLEAR, "Door_203": StoryFlags.CORRIDOR_3_CLEAR,
		"Door_303": StoryFlags.RISER_KNOCKS_HEARD, "Door_305": StoryFlags.FOOTPRINTS_FOLLOWED,
		"Door_307": StoryFlags.CORRIDOR_4_CLEAR, "Door_Basement": StoryFlags.MAYA_WARNING_HEARD}
	if done.call(StoryFlags.LOOPED_TO_THIRD):
		chain.erase("Door_307")
		var door := _level.get_node("Building/Doors/Door_307") as Door
		var register := _level.get_node("Building/Investigation/TenantRegister") as ExamineItem
		expect.call("the register lies open on the floor", register.held_visual is OpenRegister and register.held_visual.is_visible_in_tree())
		expect.call("trapped beside the register", door.locked and not door.is_open and (_level.get_node("WayOut") as WayOut).stage == WayOut.Stage.ROOM)
	for door_name: String in chain:
		expect.call("%s locked is not %s" % [door_name, not done.call(chain[door_name])],
			(_level.get_node("Building/Doors/" + door_name) as Door).locked != done.call(chain[door_name]))
	for flag in Checkpoints.PASSED:
		if flag == &"entered_307" and done.call(StoryFlags.LOOPED_TO_THIRD):
			continue
		var passed := _level.get_node("Building/Doors/" + Checkpoints.PASSED[flag]) as Door
		expect.call("%s, which he went through, stands open" % passed.name,
			not GameState.has_flag(flag) or passed.is_open and not passed.is_ajar)
	var way_in := _level.get_node("WayIn") as WayIn
	expect.call("407's window is dark", not way_in.window_lit and not way_in.window_glow.visible)
	expect.call("the bicycle lies in the yard", way_in.bicycle.fallen and absf(way_in.bicycle.rotation.x) > 1.0)
	expect.call("the compound gate is shut, not locked", not way_in.compound_gate.is_open and not way_in.compound_gate.locked)
	expect.call("the lift is where it went", absf(way_in.shaft.car_y - (9.0 if done.call(StoryFlags.LIFT_FIGURE_SEEN) else way_in.shaft.car_y)) < 0.01)
	var corridors := _level.get_node("CorridorPuzzles") as CorridorPuzzles
	expect.call("the family portrait hangs as it should", (absf(corridors.portrait.rotation.z) < 0.1) \
		== (done.call(StoryFlags.CORRIDOR_2_CLEAR) or not done.call(StoryFlags.LIFT_FIGURE_SEEN)))
	expect.call("the relay's lamps", (corridors.relay.phase == RelayBank.Phase.SOLVED) == done.call(StoryFlags.CORRIDOR_3_CLEAR))
	var chain_node := _level.get_node("FlatsChain") as FlatsChain
	expect.call("203's drip", (chain_node.drip != null and chain_node.drip.running) == done.call(StoryFlags.WATER_FROM_ABOVE))
	var leaf := chain_node.puzzles.get_node("Screens0/Leaf1") as SlidingPanel
	expect.call("203's screens", ((leaf.get_node("Use") as Interactable).enabled) != done.call(StoryFlags.WATER_FROM_ABOVE)
		and (leaf.position.x < 12.8) == done.call(StoryFlags.WATER_FROM_ABOVE))
	for gate: StairGate in _level.get_node("Building/StairGates").get_children():
		expect.call("%s across the stairs" % gate.name, gate.is_open == done.call(gate.open_flag) and gate.use.enabled != gate.is_open)
	expect.call("303's water on the riser", (chain_node.creep != null) == done.call(StoryFlags.RISER_KNOCKS_HEARD))
	expect.call("the footprints", (chain_node.prints != null) == done.call(StoryFlags.FOOTPRINTS_FOLLOWED))
	var lone := chain_node.picture_303.get_parent().get_node("PortraitLone") as Node3D
	expect.call("403's portraits", (absf(lone.rotation.z) < 0.01) == done.call(StoryFlags.FOOTPRINTS_FOLLOWED))
	var stairs := _level.get_node("StairsUp") as StairsUp
	var tripped: bool = done.call(StoryFlags.MAYA_LUNGED) and not done.call(StoryFlags.STAIRS_FREED)
	expect.call("the breaker", stairs.breaker.tripped == tripped and stairs.solved == done.call(StoryFlags.STAIRS_FREED)
		and stairs.breaker.fuse.visible == done.call(StoryFlags.STAIRS_FREED))
	var stair_lamp := _level.get_node("Building/Lights/Half2") as PoweredLight
	expect.call("the stairs' lamp by the breaker and the power", stair_lamp.is_powered == (stair_lamp.should_be_lit() and not tripped))
	var key := _level.get_node("Building").find_child("SpareKey307", true, false)
	expect.call("407's key in the drawer", (key != null) != done.call(StoryFlags.CHASE_305_SURVIVED))
	expect.call("the 4F fire door", (_level.get_node("Building/FireDoor") as SlidingDoor).is_open() == done.call(StoryFlags.MAYA_WARNING_HEARD))
	var world := (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	var out: bool = done.call(StoryFlags.MAYA_WARNING_HEARD) and not done.call(StoryFlags.GENERATOR_RUNNING)
	expect.call("the dark of the power cut", (world.ambient_light_energy < 0.05) == out)
	var entrance := _level.get_node("Building/Investigation/EntranceDoors") as AutoLockDoor
	expect.call("the entrance", entrance.is_locked == out)
	var generator := _level.find_children("*", "GeneratorSet", true, false)[0] as GeneratorSet
	expect.call("the generator", generator.running == done.call(StoryFlags.GENERATOR_RUNNING)
		and (generator.get_node("Hum") as AudioStreamPlayer3D).playing == generator.running
		and (generator.get_node("Valve") as Interactable).enabled != generator.running)
	var maya := _level.get_node("MayaGhost") as MayaGhost
	expect.call("Maya past the wall's end by the stairs", maya.visible == (done.call(StoryFlags.RISER_KNOCKS_HEARD) and not done.call(StoryFlags.MAYA_LANDING_SEEN)))
	expect.call("what comes after him out of 407", ((_level.get_node("Flight") as Flight).stage == Flight.Stage.DONE) == done.call(StoryFlags.ESCAPED_307)
		and not (_level.get_node("Occupant") as Occupant).visible)
	var nudges := _level.get_node("Nudges") as Nudges
	var lost := nudges.looking_for()
	expect.call("the sound that leads him on", (lost >= 0 and nudges.place(lost).y > -4.0) == (Checkpoints.TABLE[index].flag in LED_ON))
	var hunt := _level.get_node("MannequinHunt") as MannequinHunt
	expect.call("the mannequins", hunt.armed == done.call(StoryFlags.OCCUPANT_HUNT_SURVIVED) and hunt.done == done.call(StoryFlags.GENERATOR_RUNNING))
	expect.call("his phone keeps the tip, read", (_level.get_node("Phone") as Phone).messages.size() == 1
		and not (_level.get_node("Phone") as Phone).has_unread and not (_level.get_node("Phone") as Phone).is_delivering())
	check(wrong.is_empty(), "the building is as the story had left it", "wrong: " + "; ".join(wrong))
