extends TestSuite
## The chase's deaths and the checkpoint (owner, 3 Dec 2026: "if the player
## luckily hides in the correct wardrobe he survives or he dies and the game
## restarts from the guard again which is the checkpoint"; levels/part1/
## chase.gd, scene6_sequence.gd). building_playthrough_test walks the way he
## lives through it; this has him die both ways and checks what the restart
## puts back, and has him hide in the garbage drum (owner, 5 Dec 2026): found
## in it once, safe in it once.
##
##   Godot_console.exe --headless --path . res://tests/chase_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")

var _level: Node3D
var _player: Player
var _chase: Chase
var _scene6: Scene6Sequence
var _guard: DeadGuard
var _checkpoint := Vector3.ZERO


func _ready() -> void:
	Engine.time_scale = 2.0
	_level = LEVEL.instantiate() as Node3D
	(_level.get_node("Prologue") as Prologue).autostart = false
	add_child(_level)
	_player = _level.get_node("Player") as Player
	_chase = _level.get_node("Chase") as Chase
	_scene6 = _level.get_node("Scene6") as Scene6Sequence
	_guard = _level.get_node("Building/GuardBody/DeadGuard") as DeadGuard
	await frames(5)

	section("At the guard (the checkpoint)")
	# Where the story stands when he finds the guard. Not left_307 or
	# ghost_pounced: those play Scene 4's beats.
	for flag: StringName in [StoryFlags.MESSAGE_READ, StoryFlags.POWER_OUT, StoryFlags.SPRINT_UNLOCKED,
			StoryFlags.DOOR_307_BREACHED, StoryFlags.HAS_NECKLACE, StoryFlags.BLOOD_TRAIL_REVEALED,
			StoryFlags.LIFT_DEAD_SEEN, StoryFlags.WOKE_IN_103, StoryFlags.GENERATOR_CLUE_READ,
			StoryFlags.GENERATOR_DOOR_TRIED, StoryFlags.KEY_NOTE_READ]:
		GameState.set_flag(flag)
	_player.global_position = Vector3(5.0, 0.02, 4.6)
	await frames(3)
	GameState.set_flag(StoryFlags.GUARD_FOUND)
	await _until(func() -> bool: return GameState.objective == "Take the guard's keys" and not _player.is_input_locked(), 15.0)
	_checkpoint = _player.global_position
	check(GameState.objective == "Take the guard's keys", "the guard found: the checkpoint is where he stands")

	section("Caught in the open")
	await _take_keys()
	check(GameState.has_flag(StoryFlags.CHASE_STARTED), "the keys taken, she comes")
	_check_red("the keys taken")
	await _until(func() -> bool: return _scene6.deaths == 1, 40.0)
	check(_scene6.deaths == 1, "standing still in the lobby, she catches him: he dies")
	await _until(func() -> bool: return GameState.objective == "Take the guard's keys" and not _player.is_input_locked(), 15.0)
	_check_restart("after dying in the open")

	section("Found in the almirah she opens")
	_chase.forced_search = [2, 0]
	await _take_keys()
	var almirah := _level.get_node("Building/Almirahs/Almirah2") as Almirah
	_player.global_position = almirah.global_position + almirah.global_basis.z * 0.8 + Vector3.UP * 0.02
	_player.rotation.y = almirah.global_rotation.y           # facing it
	_player.head.rotation.x = deg_to_rad(-15.0)
	await frames(4)
	_player.interactor.try_interact(_player)
	await _until(func() -> bool: return almirah.occupant == _player, 5.0)
	check(almirah.occupant == _player, "he hides in the almirah she will open first")
	await _until(func() -> bool: return _scene6.deaths == 2, 60.0)
	check(_scene6.deaths == 2 and _chase.opened.size() >= 1 and _chase.opened[0] == 2,
		"she comes down, opens his almirah first: he dies (opened %s)" % [_chase.opened])
	await _until(func() -> bool: return GameState.objective == "Take the guard's keys" and not _player.is_input_locked(), 15.0)
	_check_restart("after dying in the almirah")
	check(almirah.occupant == null and not almirah.is_open
		and not (_player.get_node("CollisionShape3D") as CollisionShape3D).disabled and _player.is_physics_processing(),
		"the almirah is shut and empty again, and he has his body back")

	# Owner, 5 Dec 2026: "a drum for garbage where i should be able to hide".
	# It is one more place she searches: the almirahs are 0..4, the drum 5.
	section("Found in the garbage drum she opens")
	var drum := _level.get_node("Building/Drums/Drum0") as GarbageDrum
	var head_y := _player.head.position.y
	_chase.forced_search = [5, 0]
	await _take_keys()
	await _hide_in(drum)
	check(drum.occupant == _player and not drum.is_open and _player.is_input_locked()
		and (_player.get_node("CollisionShape3D") as CollisionShape3D).disabled,
		"he crouches in the drum and pulls the lid down over him")
	var eyes := (drum.get_node("Model") as Node3D).find_child("EyeSocket", true, false) as Node3D
	var view := -_player.camera.global_basis.z
	check(_player.head.global_position.distance_to(eyes.global_position) < 0.02 and view.dot(drum.global_basis.z) > 0.95,
		"his eyes are at the crack under the lid, looking out of the drum's front (%.2f m off)" % _player.head.global_position.distance_to(eyes.global_position))
	await _until(func() -> bool: return _scene6.deaths == 3, 60.0)
	check(_scene6.deaths == 3 and _chase.opened.size() >= 1 and _chase.opened[0] == 5,
		"she comes down to the drum and tips its lid up first: he dies (opened %s)" % [_chase.opened])
	await _until(func() -> bool: return GameState.objective == "Take the guard's keys" and not _player.is_input_locked(), 15.0)
	_check_restart("after dying in the drum")
	check(drum.occupant == null and not drum.is_open and is_zero_approx((drum.get_node("LidHinge") as Node3D).rotation.x)
		and is_equal_approx(_player.head.position.y, head_y)
		and not (_player.get_node("CollisionShape3D") as CollisionShape3D).disabled and _player.is_physics_processing(),
		"the drum is shut and empty again, and he stands at his full height with his body back")

	section("Safe in the drum")
	_chase.forced_search = [0, 1]
	await _take_keys()
	await _hide_in(drum)
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.CHASE_SURVIVED), 90.0)
	check(GameState.has_flag(StoryFlags.CHASE_SURVIVED) and _scene6.deaths == 3 and drum.occupant == _player
		and not _chase.opened.has(5), "she searches two almirahs, not the drum, and goes: he lives (opened %s)" % [_chase.opened])
	_player.interactor.enabled = true
	var out := InputEventAction.new()
	out.action = &"interact"
	out.pressed = true
	Input.parse_input_event(out)
	await _until(func() -> bool: return drum.occupant == null and not _player.is_input_locked(), 5.0)
	out.pressed = false
	Input.parse_input_event(out)
	var stood := _player.global_position - drum.global_position
	check(drum.occupant == null and is_equal_approx(_player.head.position.y, head_y)
		and stood.dot(drum.global_basis.z) > 0.6 and absf(stood.y) < 0.05,
		"pressing interact, he climbs out in front of the drum and stands up (%.2f m out)" % stood.dot(drum.global_basis.z))
	var lid := drum.get_node("LidHinge") as Node3D
	await _until(func() -> bool: return is_zero_approx(lid.rotation.x), 3.0)
	check(not drum.is_open and is_zero_approx(lid.rotation.x), "and puts the lid back on")
	finish()


## Runs to the drum from the guard and gets in, the way a player would: in
## front of it, looking at it, interact.
func _hide_in(drum: GarbageDrum) -> void:
	_player.global_position = drum.global_position + drum.global_basis.z * 0.9 + Vector3.UP * 0.02
	var look := drum.global_position + Vector3.UP * 0.6 - (_player.global_position + Vector3.UP * 1.62)
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	_player.interactor.try_interact(_player)
	await _until(func() -> bool: return drum.occupant == _player and not drum.is_open, 5.0)


## What the restart puts back: the keys on the guard's belt, the lamps as they
## were, the chase over, him where the checkpoint was.
func _check_restart(when: String) -> void:
	var lamp := _level.get_node("Building/Lights/LobbyLight") as PoweredLight
	var ghost := _level.get_node("MayaGhost") as MayaGhost
	check(not GameState.has_flag(StoryFlags.HAS_GENERATOR_KEY) and not GameState.has_item(&"generator_key")
		and _guard.has_node(^"Keys"), "%s: the keys are back on the guard's belt" % when)
	check(not GameState.has_flag(StoryFlags.LIGHTS_RED) and not lamp.is_red and not lamp.visible,
		"%s: the lamps are as they were (out, with the power)" % when)
	check(not GameState.has_flag(StoryFlags.CHASE_STARTED) and not ghost.visible and _chase.state == Chase.State.IDLE,
		"%s: the chase is over, she is gone" % when)
	check(_player.global_position.distance_to(_checkpoint) < 0.05 and GameState.has_flag(StoryFlags.GATE_LOCKED)
		and (_level.get_node("Building/GateChain") as FlagReveal).visible,
		"%s: he is back at the guard (the gate still locked, its chain on)" % when)
	var wrong: PackedStringArray = []
	for fitting: Node in _level.get_node("Building/Emergency").get_children():
		var light := fitting.get_node("Light") as PoweredLight
		if light.is_red or light.visible == light.dead:
			wrong.append("%s (%s, %s)" % [fitting.name, "red" if light.is_red else ("lit" if light.visible else "dark"),
				"dead" if light.dead else "working"])
	check(wrong.is_empty(), "%s: the emergency lamps are back as the power cut left them (working ones lit white, flat ones dark)" % when,
		", ".join(wrong))


## Owner, 4 Dec 2026: the keys taken, every emergency lamp is red within the
## sweep (0.7 s), the flat ones too; no mains lamp is.
func _check_red(when: String) -> void:
	var not_red: PackedStringArray = []
	for fitting: Node in _level.get_node("Building/Emergency").get_children():
		var light := fitting.get_node("Light") as PoweredLight
		if not (light.is_red and light.visible and light.light_color.g < 0.2):
			not_red.append(String(fitting.name))
	var mains_red := _level.get_node("Building/Lights").get_children().filter(
		func(l: Node) -> bool: return (l as PoweredLight).is_red or (l as PoweredLight).visible)
	check(not_red.is_empty() and mains_red.is_empty(),
		"%s: every emergency lamp burns red, the flat ones too; the mains lamps stay dark" % when,
		"not red: %s; mains lit: %s" % [", ".join(not_red), mains_red.map(func(l: Node) -> String: return String(l.name))])


func _take_keys() -> void:
	var keys := _guard.get_node("Keys") as Node3D
	var stand := keys.global_position - _guard.global_basis.x * 0.75
	_player.global_position = Vector3(stand.x, _guard.global_position.y + 0.02, stand.z)
	await frames(3)
	var look := keys.global_position + Vector3.DOWN * 0.03 - _player.head.global_position
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.head.rotation.x = atan2(look.y, Vector2(look.x, look.z).length())
	await frames(4)
	if _player.interactor.try_interact(_player):
		await frames(4)
		_player.inspector.close()
	_player.head.rotation.x = 0.0
	await _until(func() -> bool: return GameState.objective == "Run! Hide somewhere!", 10.0)


func _until(condition: Callable, timeout: float) -> void:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0 / Engine.time_scale)
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await frames(1)
