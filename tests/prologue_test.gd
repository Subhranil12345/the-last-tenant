extends TestSuite
## S0 of Matsubara Heights, the arrival (levels/part1/investigation/
## arrival.gd; the Japanese conversion, approved 13 Dec 2026), and the phone
## it uses: the cold open looks along the street and up at the one lit window,
## gives his channel intro, and returns control at the street start. He walks
## to the gate; then the anonymous tip comes up on his phone (typed as it
## arrives, with the knocks playing on its audio and a shared location).
##
##   Godot_console.exe --headless --path . res://tests/prologue_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const TIP_TEXT := "松原ハイツ407号室。夜になると、ノックが三回。\n(Matsubara Heights, room 407. At night, three knocks.)\n\n[Photo: the building at night. Every window dark but one, on the fourth floor.]\n\n[Audio, 0:09: three slow knocks. Then something like breathing.]"
const LOCATION := "松原ハイツ  Matsubara Heights"
const LINES: Array[String] = [
	"Hi, everyone. Tonight I'm checking out a tip a viewer sent in.",
]

var _level: Node3D
var _player: Player
var _phone: Phone
var _arrival: Arrival
var _lines: Array[String] = []
var _arrivals: Array[Array] = []
var _hints: Array[String] = []


func _ready() -> void:
	Engine.time_scale = 3.0
	Voice.line_started.connect(func(line: DialogueLine) -> void: _lines.append(line.text))
	Events.tutorial_prompt_shown.connect(func(text: String, _duration: float) -> void: _hints.append(text))
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	_phone = _level.get_node("Phone")
	_arrival = _level.get_node("Arrival")
	_phone.item_arrived.connect(func(_m: PhoneMessage, index: int) -> void:
		_arrivals.append([index, _phone.displayed_text().split("\n\n", false).size()]))
	await frames(4)

	section("Street cold open")
	var cam := _player.camcorder
	var way_in := _level.get_node("WayIn") as WayIn
	var glow := _level.get_node("Flat307LensGlow") as Node3D
	# Watched while the cold open runs (it is over by the time it is checked).
	var window := (_level.get_node("Building/Investigation/Marks/WindowFigure") as Node3D).global_position
	var looked := [false]
	var watch_look := func() -> void:
		var eye := _player.camera.global_transform
		looked[0] = looked[0] or (-eye.basis.z).dot((window + Vector3.UP * 1.2 - eye.origin).normalized()) > 0.97
	get_tree().physics_frame.connect(watch_look)
	# (The cold open runs about 10 s of game time: his intro is said at its own length.)
	await _wait_until(func() -> bool: return _arrival.cold_open_done, 30.0)
	get_tree().physics_frame.disconnect(watch_look)
	var body := _level.get_node("Player/Body") as StandInMan
	check(not cam.available and not cam.is_raised and not cam.is_recording
		and not (cam.get_node("Model") as Node3D).visible and not body.holds_camcorder,
		"there is no camcorder in his hand or on his body")
	var panes := glow.find_children("*", "MeshInstance3D", false, false)
	var to_eye := panes.size() >= 3
	for pane: MeshInstance3D in panes:
		to_eye = to_eye and pane.layers == 1
	check(glow.visible and way_in.window_lit and to_eye,
		"the one lit window, and a figure's shape behind its curtain, are there for his eyes (%d panes)" % panes.size())
	check(looked[0], "the cold open looks up at it")
	check(GameState.objective == "Read the caretaker's log", "objective: read the caretaker's log")
	var street_start := (_level.get_node("Street/PlayerStart") as Marker3D).global_position
	var gate_position := (_level.get_node("Building/Doors/Gate_Compound") as Node3D).global_position
	check(not GameState.has_flag(&"submission_shown") and _lines == [LINES[0]]
		and _player.global_position.distance_to(street_start) < 0.05
		and _player.global_position.distance_to(gate_position) > _arrival.view_distance,
		"he gets control at the street start and must walk to the gate")
	var controls_explained := false
	for prompt in _hints:
		var lower := prompt.to_lower()
		controls_explained = controls_explained or (lower.contains("move") and lower.contains("look")
			and lower.contains("interact") and lower.contains("phone") and lower.contains("light"))
	check(controls_explained, "the opening explains movement, looking, interaction, the phone and light")

	# Walk into the street's approach range to continue with the phone tip.
	_player.global_position = gate_position + Vector3(0.0, 0.0, _arrival.view_distance - 1.0)
	await frames(3)

	section("The anonymous tip")
	await _wait_until(func() -> bool: return _phone.is_open, 30.0)
	check(_lines.size() >= 1 and _lines[0] == LINES[0], "he has given his intro")
	check(not cam.is_raised and not cam.is_recording, "nothing is filming")
	check(_phone.is_open and _phone.messages.size() == 1 and _phone.messages[0].sender == "Anonymous viewer",
		"the tip comes up on his phone: from an anonymous viewer")
	check(GameState.has_flag(&"submission_shown") and _player.is_input_locked(), "reading pauses him")

	section("The tip, as it arrives")
	var tip := _phone.messages[0]
	await _wait_until(func() -> bool: return not _phone.is_delivering(), 40.0)
	check(not _phone.is_delivering() and _phone.delivered == tip.bubbles.size() + 1,
		"all of it arrives: three bubbles and the location (%d items)" % _phone.delivered)
	var order_ok := _arrivals.size() == tip.bubbles.size()
	for k in _arrivals.size():
		order_ok = order_ok and int(_arrivals[k][0]) == k + 1
	check(order_ok, "one at a time, in order (%s)" % [_arrivals])
	check(_phone.displayed_text() == TIP_TEXT, "the screen shows the approved tip text, exactly",
		"shown: %s" % _phone.displayed_text().c_escape())
	check(_phone.displayed_location() == LOCATION, "with the building's location")
	check(_arrival.knocks_played, "the knock recording played when its bubble came")

	section("The location opens a map")
	await _press(&"interact")
	check(_phone.is_map_open and _phone.map_title() == LOCATION, "the interact key opens the map")
	var route := _phone.map_route()
	check(route.size() >= 2 and route[route.size() - 1].distance_to(Vector2(4.0, 9.0)) < 0.5,
		"the route ends at the building (%d points)" % route.size())
	await _press(&"interact")
	check(_phone.is_open and not _phone.is_map_open, "and back to the tip")

	section("Put away")
	await _press(&"phone")
	check(not _phone.is_open and not _player.is_input_locked(), "the phone key puts it away and gives control back")
	await seconds(3.0)
	check(_lines == LINES, "no line after it: his lines stay sparse",
		"expected %s\n        actual   %s" % [LINES, _lines])
	await _press(&"phone")
	check(_phone.is_open and _phone.displayed_text() == TIP_TEXT and not _phone.displays_typing(),
		"the phone key takes it out again: the same tip, all of it")
	await _press(&"phone")
	check(not _phone.is_open, "and puts it away")
	Voice.stop()
	var held := _player.get_node("Head/Camera3D/HeldPhone") as HeldPhone
	GameState.night_seconds = 60.0
	await frames(2)
	check(held._clock.text == "23:09", "lock screen advances after a minute")
	GameState.night_seconds = 52.0 * 60.0
	await frames(2)
	check(held._clock.text == "00:00", "the clock rolls over at midnight")
	finish()


## Presses and releases an input action through the real input pipeline.
func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		for i in 3:
			await get_tree().process_frame


## Polls until cond() is true or `game_seconds` of game time pass.
func _wait_until(cond: Callable, game_seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + game_seconds * 1000.0 / Engine.time_scale
	while not cond.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return cond.call()
