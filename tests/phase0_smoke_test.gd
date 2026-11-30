extends Node
## Plays through the Phase 0 sandbox beats automatically and reports PASS/FAIL.
##
## Run headless from the project folder:
##   Godot_console.exe --headless --path . res://tests/phase0_smoke_test.tscn
## Exit code = number of failed checks (0 = all good).

const SANDBOX := preload("res://levels/sandbox/phase0_sandbox.tscn")

var _failures: int = 0
var _level: Node3D
var _player: Player


func _ready() -> void:
	Engine.time_scale = 3.0
	_level = SANDBOX.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	await _frames(5)

	await _test_movement()
	await _test_power_cut()
	await _test_scream_and_sprint()
	await _test_interactor_ray()
	await _test_door_breach()
	await _test_radio_restarts()
	await _test_necklace_pickup()

	print("\n%s - %d failure(s)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(_failures)


func _test_movement() -> void:
	var start := _player.global_position
	Input.action_press(&"move_forward")
	await _seconds(1.0)
	Input.action_release(&"move_forward")
	_check(_player.global_position.z < start.z - 1.0, "player walks forward (-Z)")
	_check(not _player.is_sprinting, "sprint is locked before the scream")


func _test_power_cut() -> void:
	var lobby_light: PoweredLight = _level.get_node("Lights/LobbyLight")
	_check(lobby_light.is_powered, "lobby light starts powered")
	await _teleport(Vector3(0, 0.05, -8.6))
	_check(GameState.has_flag(StoryFlags.POWER_OUT), "power cut trigger sets power_out")
	_check(not lobby_light.is_powered, "lobby light turns off with the power")


func _test_scream_and_sprint() -> void:
	await _teleport(Vector3(0, 1.3, -12.0))
	await _seconds(0.5)
	_check(GameState.has_flag(StoryFlags.SPRINT_UNLOCKED), "scream unlocks sprint")
	_check(GameState.objective == "Get to apartment 307", "scream updates the objective")
	_check(_player.is_input_locked(), "player is held during the scream lines")
	await Voice.sequence_finished
	await _frames(2)
	_check(not _player.is_input_locked(), "player is released after the lines")


func _test_interactor_ray() -> void:
	# Stand in the hall facing the door of 307 (+X).
	await _teleport(Vector3(0.1, 3.05, -20.5), -PI / 2.0)
	await _frames(4)
	var door: Door = _level.get_node("Door307")
	_check(_player.interactor.current == door.interactable, "interactor ray finds the 307 door")


func _test_door_breach() -> void:
	var door: Door = _level.get_node("Door307")
	door.interactable.interact(_player)
	_check(door.locked and not door.is_open, "first try finds 307 locked")
	_check(door.interactable.prompt == door.breach_prompt, "prompt switches to the breach prompt")
	# Progress drains between taps, so allow a few more than hits_to_breach.
	var taps := 0
	while door.locked and taps < door.hits_to_breach * 2:
		door.interactable.interact(_player)
		taps += 1
		await _frames(6)  # ~10 taps per second
	_check(taps >= door.hits_to_breach, "breach needs at least hits_to_breach taps (took %d)" % taps)
	_check(not door.locked and door.is_open, "rapid tapping breaches the door")
	_check(GameState.has_flag(StoryFlags.DOOR_307_BREACHED), "breach sets door_307_breached")


func _test_radio_restarts() -> void:
	var radio: HauntedRadio = _level.get_node("Radio")
	_check(radio.is_on, "radio starts on")
	radio.get_node("Interactable").interact(_player)
	_check(not radio.is_on, "player can switch the radio off")
	_check(GameState.has_flag(StoryFlags.RADIO_SWITCHED_OFF), "switching off sets radio_switched_off")
	await _seconds(radio.restart_delay.y + 0.5)
	_check(radio.is_on, "radio switches itself back on")


func _test_necklace_pickup() -> void:
	var pickup: PickupItem = _level.get_node("Necklace")
	pickup.get_node("Interactable").interact(_player)
	await _frames(2)
	_check(_player.inspector.is_active(), "picking up the necklace opens the inspector")
	_check(_player.is_input_locked(), "player is locked while inspecting")
	_check(GameState.has_item(&"necklace"), "necklace is in the inventory")
	_player.inspector.close()
	await _frames(2)
	_check(not _player.is_input_locked(), "closing the inspector unlocks the player")
	_check(GameState.has_flag(StoryFlags.HAS_NECKLACE), "has_necklace is set after inspecting")
	_check(GameState.objective == "Find a way to restore the power", "objective moves on to the generator")


# --- Helpers ---------------------------------------------------------------

func _teleport(position: Vector3, yaw: float = 0.0) -> void:
	_player.global_position = position
	_player.rotation.y = yaw
	_player.velocity = Vector3.ZERO
	await _frames(3)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _seconds(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
