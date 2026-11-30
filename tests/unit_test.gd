extends TestSuite
## Gameplay unit tests (testing spec C): each system on its own, in a fresh
## copy of the Phase 0 sandbox for every section so results don't leak.
##
##   Godot_console.exe --headless --path . res://tests/unit_test.tscn

const FIXTURE := preload("res://levels/sandbox/phase0_sandbox.tscn")
const DOOR := preload("res://props/door/door.tscn")

var _level: Node3D
var _player: Player


func _ready() -> void:
	Engine.time_scale = 3.0
	await _player_tests()
	await _interaction_tests()
	await _story_tests()
	await _prop_tests()
	await _door_tests()
	finish()


# --- Fixture -----------------------------------------------------------------

func _fresh_level() -> void:
	if _level:
		_level.free()
	Voice.stop()
	_level = FIXTURE.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	await frames(5)
	GameState.reset()
	# Park the player in the lobby, away from every story trigger.
	await _place(Vector3(-2.5, 0.02, -3.0), 0.0)


func _place(position: Vector3, yaw: float) -> void:
	teleport(_player, position, yaw)
	await frames(4)


func _speed_over(duration: float, actions: Array[StringName]) -> float:
	var start := _player.global_position
	for a in actions:
		Input.action_press(a)
	await frames(10)  # accelerate first
	start = _player.global_position
	await seconds(duration)
	var travelled := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	for a in actions:
		Input.action_release(a)
	await frames(10)
	return travelled / duration


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await frames(1)
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await frames(1)


# --- Player ------------------------------------------------------------------

func _player_tests() -> void:
	section("Player")
	await _fresh_level()
	var walk := await _speed_over(1.0, [&"move_forward"])
	check(absf(walk - _player.walk_speed) < 0.25, "walks at walk speed (%.2f m/s, expected %.2f)" % [walk, _player.walk_speed])

	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)  # 9 m of clear lobby ahead
	var locked := await _speed_over(1.0, [&"move_forward", &"sprint"])
	check(absf(locked - _player.walk_speed) < 0.25, "sprint is locked before the scream (%.2f m/s)" % locked)

	GameState.set_flag(StoryFlags.SPRINT_UNLOCKED)
	await _place(Vector3(-2.5, 0.02, -0.6), 0.0)
	var sprint := await _speed_over(1.0, [&"move_forward", &"sprint"])
	check(absf(sprint - _player.sprint_speed) < 0.35, "sprint works after the scream unlocks it (%.2f m/s)" % sprint)

	var light := _player.flashlight
	var was_on := light.is_on
	await _press(&"flashlight")
	check(light.is_on != was_on and light.visible == light.is_on, "flashlight key toggles the light")
	if not light.is_on:
		await _press(&"flashlight")
	var held := _player.get_node("Head/Camera3D/HeldPhone") as HeldPhone
	await seconds(0.6)
	check(held.visible and held.pose == HeldPhone.Pose.TORCH and held.is_settled(),
		"flashlight on: the 3D phone is out, held low on the right (torch pose)")
	check(light.global_position.distance_to(held.led.global_position) < 0.001
		and light.global_basis.z.dot(held.led.global_basis.z) > 0.9999,
		"the light comes from the LED on the phone's back, pointing where the phone points")
	var reach := 0.0
	for mesh: MeshInstance3D in held.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		for i in 8:
			var corner := box.get_endpoint(i) - _player.camera.global_position
			reach = maxf(reach, Vector2(corner.x, corner.z).length())
	check(reach < 0.29, "the held phone stays inside the player's 0.3 m capsule (farthest corner %.3f m), so it never pokes into walls" % reach)
	var energies: Array[float] = []
	light.flicker(0.6)
	for i in 20:
		await frames(2)
		energies.append(light.light_energy)
	await seconds(0.8)
	check(energies.min() < light.on_energy * 0.5 and is_equal_approx(light.light_energy, light.on_energy) and light.is_on,
		"flicker dips the light, then restores it (min %.2f of %.2f)" % [energies.min(), light.on_energy])
	light.player_can_toggle = false
	await _press(&"flashlight")
	check(light.is_on, "story can stop the player toggling the flashlight")
	light.player_can_toggle = true
	await _press(&"flashlight")
	await seconds(0.8)
	check(not light.is_on and held.pose == HeldPhone.Pose.POCKET and not held.visible,
		"flashlight off: the phone goes back in the pocket (out of view)")


# --- Interaction -------------------------------------------------------------

func _interaction_tests() -> void:
	section("Interaction")
	await _fresh_level()
	var door := _level.get_node("Door307") as Door
	await _place(Vector3(0.1, 3.05, -20.5), -PI / 2.0)   # 1 m from the door, facing it
	check(_player.interactor.current == door.interactable, "door is interactable within range")

	await _place(Vector3(0.1, 3.05, -18.0), PI)          # same spot, looking away
	var before := GameState.snapshot()
	check(_player.interactor.current == null, "looking away: nothing to interact with")
	check(not _player.interactor.try_interact(_player) and GameState.snapshot() == before,
		"interacting with nothing changes no story state")

	await _place(Vector3(-0.6, 3.05, -20.5), -PI / 2.0)  # 1.7 m + reach limit
	_player.interactor.target_position = Vector3(0, 0, -1.0)
	await frames(3)
	check(_player.interactor.current == null, "door is out of reach beyond the interaction range")
	_player.interactor.target_position = Vector3(0, 0, -2.2)

	var pickup := _level.get_node("Necklace") as PickupItem
	var interactable := pickup.get_node("Interactable") as Interactable
	interactable.interact(_player)
	await frames(2)
	_player.inspector.close()
	await frames(2)
	var after_first := GameState.snapshot()
	await frames(2)
	check(not is_instance_valid(pickup), "a picked-up necklace is removed from the world")
	await _place(Vector3(4.0, 3.05, -21.6), PI * 0.8)   # stand where it was, look at the spot
	_player.head.rotation.x = -0.9
	await frames(3)
	check(not _player.interactor.try_interact(_player) and GameState.snapshot() == after_first,
		"the necklace can't be picked up twice")


# --- Story -------------------------------------------------------------------

func _story_tests() -> void:
	section("Story")
	await _fresh_level()
	var changes: Array[StringName] = []
	var record := func(flag: StringName, _value: bool) -> void: changes.append(flag)
	GameState.flag_changed.connect(record)
	GameState.set_flag(&"test_flag")
	GameState.set_flag(&"test_flag")
	check(GameState.has_flag(&"test_flag") and changes.count(&"test_flag") == 1,
		"setting a flag works and signals once, not on repeats")
	GameState.flag_changed.disconnect(record)

	GameState.reset()
	var scream := _level.get_node("Triggers/Scream") as StoryTrigger
	await _place(Vector3(0, 1.3, -12.0), 0.0)
	await seconds(0.4)
	check(not scream.has_fired, "a trigger doesn't fire while its required flag is missing")
	GameState.set_flag(StoryFlags.POWER_OUT)
	await seconds(0.5)
	check(scream.has_fired and GameState.has_flag(StoryFlags.SPRINT_UNLOCKED),
		"the same trigger fires once its flag is set, even with the player already inside")
	await Voice.sequence_finished

	var objectives: Array[String] = []
	GameState.objective_changed.connect(func(text: String) -> void: objectives.append(text))
	GameState.reset()
	GameState.set_objective("A")
	GameState.set_objective("A")
	GameState.set_objective("B")
	check(objectives == ["", "A", "B"], "objectives update in order, without duplicates (%s)" % [objectives])
	skip("optional encounters don't block progression", "Scene 5 optional scare not built yet")


# --- Props -------------------------------------------------------------------

func _prop_tests() -> void:
	section("Props")
	await _fresh_level()
	var radio := _level.get_node("Radio") as HauntedRadio
	radio.get_node("Interactable").interact(_player)
	check(not radio.is_on, "radio switches off")
	await seconds(radio.restart_delay.y + 0.3)
	check(radio.is_on, "radio turns itself back on")

	var pickup := _level.get_node("Necklace") as PickupItem
	pickup.get_node("Interactable").interact(_player)
	await frames(2)
	check(_player.inspector.is_active() and _player.inspector.current_item.id == &"necklace",
		"necklace opens in the inspector")
	_player.inspector.close()
	await frames(2)
	check(GameState.has_item(&"necklace") and GameState.has_flag(StoryFlags.HAS_NECKLACE),
		"necklace is collected after inspecting")
	skip("generator key unlocks the generator-room door", "Scene 6-11 key/generator not built yet")


# --- Doors -------------------------------------------------------------------

func _door_tests() -> void:
	section("Doors")
	await _fresh_level()
	var door := _level.get_node("Door307") as Door
	door.interactable.interact(_player)          # first try: "it's locked"
	for i in door.hits_to_breach + 6:            # slow, half-hearted taps
		door.interactable.interact(_player)
		await seconds(1.5)
	check(door.locked, "slow tapping does NOT break the door (needs a real burst)")
	var taps := 0
	while door.locked and taps < door.hits_to_breach * 2:
		door.interactable.interact(_player)
		taps += 1
		await frames(6)
	check(not door.locked and door.is_open, "rapid tapping breaks it (%d taps)" % taps)
	await frames(30)
	var problems := CollisionAudit.run(door)
	check(problems.is_empty(), "an opened door's collision moves with it", "; ".join(problems))

	# An ajar door must never block the way.
	var gate := DOOR.instantiate() as Door
	gate.start_angle_degrees = 35.0
	gate.push_open_on_contact = true
	gate.position = Vector3(-3.0, 0.0, -6.0)
	_level.add_child(gate)
	await frames(3)
	check(gate.interactable.prompt == gate.push_prompt, "ajar door offers 'Push open'")
	gate.interactable.interact(_player)
	await seconds(1.2)
	check(gate.is_open and not gate.is_ajar and is_equal_approx(rad_to_deg(gate.hinge.rotation.y), gate.open_angle_degrees),
		"interacting with an ajar door opens it fully (not closed)")

	# The audit must catch the bug that hid the gate's collision.
	check(not _solid_at(gate, 0.0) and _solid_at(gate, gate.open_angle_degrees),
		"pushed-open door: doorway is physically clear, collision is where the door is drawn")

	# Reproduce the gate bug (ajar at creation + sync_to_physics) and prove the
	# audit and the probe both catch it.
	var bad := DOOR.instantiate() as Door
	(bad.get_node("Hinge/Panel") as AnimatableBody3D).sync_to_physics = true
	bad.start_angle_degrees = 35.0
	bad.position = Vector3(-3.0, 0.0, -2.0)  # placed before entering the scene, like level doors
	_level.add_child(bad)
	await frames(3)
	bad.open()
	await seconds(1.2)
	check(not CollisionAudit.run(bad).is_empty(), "audit catches collision left behind by an opened door")
	check(_solid_at(bad, 0.0), "doorway probe catches the same bug (closed-position collision still solid)")


## Is there solid collision where the middle of the door panel would be at
## this hinge angle?
func _solid_at(door: Door, degrees: float) -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = door.global_transform * (Basis(Vector3.UP, deg_to_rad(degrees)) * Vector3(0, 1.0, -0.5))
	return not door.get_world_3d().direct_space_state.intersect_point(query, 4).is_empty()
