extends TestSuite
## Scene 0 of The Investigation, the arrival (levels/part1/investigation/
## arrival.gd; docs/investigation/02 v2), and the phone it uses: a cold open
## records the street and building, introduces the channel, cuts to the gate,
## then the anonymous tip comes up on his
## phone (typed in as it arrives, the knocks playing on its audio, a shared
## location that opens a map); put away: "Let's see if there's anything here
## besides a good thumbnail."
##
##   Godot_console.exe --headless --path . res://tests/prologue_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const TIP_TEXT := "Nobody lives there anymore. Then who keeps knocking?\n\n[Photo: Shanti Niwas at night. Every window dark but one, on the third floor.]\n\n[Audio, 0:09: three slow knocks. Then something like breathing.]"
const LINES: Array[String] = [
	"All right. Shanti Niwas. I've had a few people send this place in. Apparently it's been empty for years, but someone keeps seeing a light on the third floor.",
	"Let's see if there's anything here besides a good thumbnail.",
]

var _level: Node3D
var _player: Player
var _phone: Phone
var _arrival: Arrival
var _lines: Array[String] = []
var _arrivals: Array[Array] = []


func _ready() -> void:
	Engine.time_scale = 3.0
	Voice.line_started.connect(func(line: DialogueLine) -> void: _lines.append(line.text))
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	_phone = _level.get_node("Phone")
	_arrival = _level.get_node("Arrival")
	_phone.item_arrived.connect(func(_m: PhoneMessage, index: int) -> void:
		_arrivals.append([index, _phone.displayed_text().split("\n\n", false).size()]))
	await frames(4)

	section("Channel cold open")
	await _wait_until(func() -> bool: return _player.camcorder.is_recording, 5.0)
	var cam := _player.camcorder
	check(cam.available and cam.is_raised and cam.is_recording, "the camcorder is in his hands, at his eye, recording")
	await _wait_until(func() -> bool: return _arrival.cold_open_done, 20.0)
	check(GameState.objective == "Investigate Shanti Niwas", "objective: investigate Shanti Niwas")
	check(not GameState.has_flag(&"submission_shown") and _lines == [LINES[0]]
		and _player.global_position.distance_to(_level.get_node("Building/Doors/Gate_Compound").global_position) < 3.0,
		"he introduces the building in the cold open, then gets control at its gate")

	section("The anonymous tip")
	await _wait_until(func() -> bool: return _phone.is_open, 30.0)
	check(_lines.size() >= 1 and _lines[0] == LINES[0], "he introduces it to the camera")
	check(not cam.is_raised and cam.is_recording, "he lowers the camera, still recording")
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
	check(_phone.displayed_location() == "Shanti Niwas Apartments", "with the building's location")
	check(_arrival.knocks_played, "the knock recording played when its bubble came")

	section("The location opens a map")
	await _press(&"interact")
	check(_phone.is_map_open and _phone.map_title() == "Shanti Niwas Apartments", "the interact key opens the map")
	var route := _phone.map_route()
	check(route.size() >= 2 and route[route.size() - 1].distance_to(Vector2(4.0, 9.0)) < 0.5,
		"the route ends at the building (%d points)" % route.size())
	await _press(&"interact")
	check(_phone.is_open and not _phone.is_map_open, "and back to the tip")

	section("Put away")
	await _press(&"phone")
	check(not _phone.is_open and not _player.is_input_locked(), "the phone key puts it away and gives control back")
	await _wait_until(func() -> bool: return _lines.size() >= 2 and not Voice.is_playing, 20.0)
	check(_lines == LINES, "then: \"Let's see if there's anything here besides a good thumbnail.\"",
		"expected %s\n        actual   %s" % [LINES, _lines])
	await _press(&"phone")
	check(_phone.is_open and _phone.displayed_text() == TIP_TEXT and not _phone.displays_typing(),
		"the phone key takes it out again: the same tip, all of it")
	await _press(&"phone")
	check(not _phone.is_open, "and puts it away")
	Voice.stop()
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
