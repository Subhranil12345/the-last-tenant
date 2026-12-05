extends TestSuite
## Scene 0 prologue + phone: the stroll, Puja's message (trigger, banner,
## reading pauses the player, put away / take out again), her bubbles
## arriving one by one after "typing", the shared location opening a map
## with the route to the building, story flags and the order of every line.
## Real input events for the phone.
##
##   Godot_console.exe --headless --path . res://tests/prologue_test.tscn

const LEVEL := preload("res://levels/part1/part1.tscn")
const ROAD_Y := -0.15
## Approved message text (docs/scene0_street_plan.md). Canon: must not drift.
const APPROVED_MESSAGE := "Hey. I've been staying at Maya's place for a while.\n\nThings haven't been easy and I didn't know who else to reach out to. I know we're both still angry, but I thought I could at least talk to you.\n\nI'm okay. Or trying to be.\n\nPlease don't come looking for me."
## Story script, Prologue: after reading the message (exact wording). The
## other four lines were cut (owner, 5 Dec 2026: "we have way too many dialogues we should reduce it" (chose "Heavy: cut 25")).
const SCRIPT_AFTER_READING: Array[String] = [
	"Seriously... Maya's place? After a whole fucking month?",
]

var _level: Node3D
var _player: Player
var _phone: Phone
var _prologue: Prologue
var _lines: Array[String] = []
var _flags: Array[StringName] = []
## (item index, bubbles on screen, game seconds since the phone came out) per arrival.
var _arrivals: Array[Array] = []
var _opened_at: float = 0.0


func _ready() -> void:
	Engine.time_scale = 3.0
	Voice.line_started.connect(func(line: DialogueLine) -> void: _lines.append(line.text))
	GameState.flag_changed.connect(func(flag: StringName, value: bool) -> void:
		if value:
			_flags.append(flag))

	await _load_level()
	section("Before the message: the stroll")
	await _test_stroll()
	section("Message arrives")
	await _test_message_arrives()
	section("Her message arrives as she writes it")
	await _test_typing()
	section("Reading pauses the player")
	await _test_reading()
	section("The shared location opens a map")
	await _test_map()
	section("Putting the phone away")
	await _test_put_away()
	section("Taking it out again")
	await _test_reread()

	await _load_level()
	section("Heading for the main road before the stroll ends")
	await _test_early_trigger()
	finish()


func _load_level() -> void:
	if _level:
		Voice.stop()
		_level.queue_free()
		await frames(2)
	_lines.clear()
	_flags.clear()
	_level = LEVEL.instantiate()
	add_child(_level)
	_player = _level.get_node("Player")
	_phone = _level.get_node("Phone")
	_prologue = _level.get_node("Prologue")
	_arrivals.clear()
	_phone.opened.connect(func() -> void:
		if _opened_at == 0.0:
			_opened_at = _game_seconds())
	_phone.item_arrived.connect(func(_m: PhoneMessage, index: int) -> void:
		_arrivals.append([index, _phone.displayed_text().split("\n\n", false).size(), _game_seconds()]))
	_opened_at = 0.0
	await frames(4)


func _test_stroll() -> void:
	check(_prologue.has_started, "the prologue starts on load")
	await _press(&"phone")
	check(not _phone.is_open, "the phone can't be taken out before any message")
	check(GameState.objective.is_empty(), "no objective while strolling (he's just walking)")
	var stroll := _texts(_prologue.stroll_lines)
	await _wait_until(func() -> bool: return _lines.size() >= 1, 10.0)
	check(_lines.size() == 1 and _lines[0] == stroll[0], "he starts talking to himself as he walks (%s)" % [_lines])
	Input.action_press(&"move_forward")
	await seconds(1.0)
	Input.action_release(&"move_forward")
	check(_player.global_position.distance_to((_level.get_node("Street/PlayerStart") as Node3D).global_position) > 1.0,
		"the player can walk while he talks")
	if Voice.is_playing:
		await Voice.sequence_finished
	var stroll_ended := _game_seconds()
	await _wait_until(func() -> bool: return GameState.has_flag(StoryFlags.MESSAGE_RECEIVED), 60.0)
	check(GameState.has_flag(StoryFlags.MESSAGE_RECEIVED), "the message arrives after the stroll (no input needed)")
	# Owner, 5 Dec 2026: "bring it up like 10 seconds after the dialogue" (it was 3 s).
	var quiet := _game_seconds() - stroll_ended
	check(_prologue.message_delay >= 10.0 and quiet >= 9.5 and quiet < 12.0,
		"about 10 s of quiet walking after his line before the phone buzzes (%.1f s)" % quiet)
	check(_lines.slice(0, stroll.size()) == stroll, "every stroll line plays, in order, before the message",
		"expected %s, actual %s" % [stroll, _lines])


func _test_message_arrives() -> void:
	check(_flags.size() == 1 and _flags[0] == StoryFlags.MESSAGE_RECEIVED and not GameState.has_flag(StoryFlags.MESSAGE_READ),
		"flag message_received is set (and message_read is not yet)")
	check(_phone.messages.size() == 1 and _phone.messages[0].sender == "Puja" and _phone.has_unread,
		"the phone has one unread message from Puja")
	check((_phone.get_node("Banner") as Control).visible, "a notification banner shows")
	check((_phone.get_node("Buzz") as AudioStreamPlayer).playing, "the phone buzzes")
	check((_phone.get_node("%BannerPreview") as Label).text == _phone.messages[0].bubbles[0],
		"the banner shows her first bubble")
	await _wait_until(func() -> bool: return _phone.is_open, _prologue.take_out_delay + 2.0)
	check(_phone.is_open, "he takes the phone out to read it")
	check(_lines.has("[Phone buzzes]"), "the buzz is captioned for subtitles")
	await frames(2)
	check(_phone.displayed_text() == _phone.messages[0].bubbles[0] and _phone.displays_typing()
		and _phone.displayed_location().is_empty(),
		"only her first bubble is there yet, and she is typing ('Puja is typing...')")


func _test_typing() -> void:
	var message := _phone.messages[0]
	var items := message.bubbles.size() + 1
	await _wait_until(func() -> bool: return not _phone.is_delivering(), 60.0)
	check(not _phone.is_delivering() and _phone.delivered == items, "the rest of her message arrives while he reads (%d items)" % _phone.delivered)
	var order_ok := _arrivals.size() == items - 1
	for k in _arrivals.size():
		var arrival: Array = _arrivals[k]
		var bubbles_shown := mini(int(arrival[0]) + 1, message.bubbles.size())
		order_ok = order_ok and int(arrival[0]) == k + 1 and int(arrival[1]) == bubbles_shown
	check(order_ok, "one at a time, in order: each bubble joins the thread on its own, then the location (%s)" % [_arrivals])
	var waits: Array[float] = []
	var last := _opened_at
	for arrival: Array in _arrivals:
		waits.append(float(arrival[2]) - last)
		last = float(arrival[2])
	# Bubble 2 (the long one) takes longest to type; each wait is at least the typing time.
	var typed := waits.size() == items - 1 and waits[0] >= _phone.typing_seconds(message, 1) - 0.15
	for k in range(1, waits.size()):
		typed = typed and waits[k] >= _phone.typing_seconds(message, k + 1) + _phone.gap_after_item - 0.15
	check(typed and waits[0] > waits[1], "each one waits for her to type it, longer for a longer text (%s s)"
		% [waits.map(func(w: float) -> String: return "%.1f" % w)])
	check(not _phone.displays_typing(), "the typing bubble is gone once she has sent everything")


func _test_reading() -> void:
	check(_phone.displayed_text() == APPROVED_MESSAGE, "the screen shows the approved message text, exactly",
		"shown: %s" % _phone.displayed_text().c_escape())
	check((_phone.get_node("%Contact") as Label).text == "Puja" and (_phone.get_node("%Clock") as Label).text == "11:47 PM",
		"the thread is from Puja, 11:47 PM")
	var display := _phone.get_node("ScreenViewport/Display") as Control
	var screen_px := (_phone.get_node("ScreenViewport") as SubViewport).size
	check(display.get_combined_minimum_size().y <= screen_px.y,
		"the whole thread fits on the phone screen (%d of %d px)" % [display.get_combined_minimum_size().y, screen_px.y])
	check(_phone.displayed_location() == "Shanti Niwas Apartments",
		"her message comes with a shared location: Shanti Niwas Apartments (%s)" % _phone.displayed_location())
	check(_player.is_input_locked(), "the player is paused while reading")
	var held := _player.get_node("Head/Camera3D/HeldPhone") as HeldPhone
	await _wait_until(held.is_settled, 2.0)
	check(held.visible and held.pose == HeldPhone.Pose.READING and held.is_settled(),
		"he raises the 3D phone in front of his eyes")
	var screen := held.find_child("Phone_Smartphone_Screen", true, false) as MeshInstance3D
	var screen_mat := screen.material_override as StandardMaterial3D
	check(screen_mat != null and screen_mat.albedo_texture is ViewportTexture,
		"the message is rendered onto the 3D phone's screen")
	var box := screen.global_transform * screen.get_aabb()
	var cam := _player.camera
	var top := cam.unproject_position(box.get_center() + Vector3(0, box.size.y / 2.0, 0))
	var bottom := cam.unproject_position(box.get_center() - Vector3(0, box.size.y / 2.0, 0))
	var view := get_viewport().get_visible_rect().size
	var share := (bottom.y - top.y) / view.y
	check(share > 0.55 and top.y > 0.0 and bottom.y < view.y,
		"the screen fills %d%% of the view height and is fully in view (readable)" % roundi(share * 100.0))
	var before := _player.global_position
	var yaw := _player.rotation.y
	Input.action_press(&"move_forward")
	await seconds(1.0)
	Input.action_release(&"move_forward")
	check(_player.global_position.distance_to(before) < 0.02 and is_equal_approx(_player.rotation.y, yaw),
		"movement input does nothing while reading")
	check(not GameState.has_flag(StoryFlags.MESSAGE_READ), "message_read waits until he puts the phone away")


func _test_map() -> void:
	var hint := (_phone.get_node("%ReadHint") as Label).text
	check(_phone.get_node("ScreenViewport").find_child("OpenInMaps", true, false) != null and hint.contains("Open map"),
		"the location card says it opens in Maps, and the hint names the key (%s)" % hint)
	await _press(&"interact")
	check(_phone.is_open and _phone.is_map_open and _phone.map_title() == "Shanti Niwas Apartments",
		"the interact key opens the map on Shanti Niwas Apartments")
	var route := _phone.map_route()
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	var through_gate := false
	for p in route:
		through_gate = through_gate or p.distance_to(Vector2(3.5, 14.1)) < 0.5
	check(route.size() >= 4 and route[0].distance_to(at) < 0.01 and route[route.size() - 1].distance_to(Vector2(4.0, 9.0)) < 0.5
		and through_gate, "the route runs from where he stands, by the roads, through the compound gate to the building (%d points, %.0f m)"
		% [route.size(), PhoneMapData.path_length(route)])
	var on_roads := true
	for k in range(1, route.size() - 2):
		var p := route[k]
		var on_any := false
		for r: Rect2 in _phone.map_data.roads:
			on_any = on_any or r.grow(0.1).has_point(p)
		on_roads = on_roads and on_any
	check(on_roads, "every turn of the route is on a road")
	var display := _phone.get_node("ScreenViewport/Display") as Control
	check(not display.visible and (_phone.get_node("%ReadHint") as Label).text.contains("Back to chat"),
		"the map takes the whole screen; the hint says how to go back")
	await _press(&"interact")
	check(_phone.is_open and not _phone.is_map_open and display.visible and _phone.displayed_text() == APPROVED_MESSAGE,
		"the interact key goes back to the chat")
	await _click()
	check(_phone.is_map_open, "a left click on the location card opens the map too")
	await _click()
	check(_phone.is_open and not _phone.is_map_open, "and another click goes back")
	check(not GameState.has_flag(StoryFlags.MESSAGE_READ), "looking at the map changes no story state")


func _test_put_away() -> void:
	var lines_before := _lines.size()
	await _press(&"phone")
	check(not _phone.is_open and not _player.is_input_locked(), "the phone key puts it away and gives control back")
	var held := _player.get_node("Head/Camera3D/HeldPhone") as HeldPhone
	await _wait_until(func() -> bool: return not held.visible, 2.0)
	check(held.pose == HeldPhone.Pose.POCKET and not held.visible, "the phone goes back in his pocket")
	check(GameState.has_flag(StoryFlags.MESSAGE_READ), "flag message_read is set")
	check(GameState.objective == "Go to Shanti Niwas Apartments", "objective names Maya's building from the pin (%s)" % GameState.objective)
	await _wait_until(func() -> bool: return not Voice.is_playing and _lines.size() > lines_before, 60.0)
	if Voice.is_playing:
		await Voice.sequence_finished
	var after := _lines.slice(lines_before)
	check(after == SCRIPT_AFTER_READING, "the script's lines play on the way, in order",
		"expected %s\n        actual   %s" % [SCRIPT_AFTER_READING, after])
	var stroll := _texts(_prologue.stroll_lines)
	var everything: Array[String] = []
	everything.append_array(stroll)
	everything.append_array(_texts(_prologue.notification_lines))
	everything.append_array(SCRIPT_AFTER_READING)
	check(_lines == everything, "whole prologue: stroll -> buzz -> reading -> the script's lines (%d lines)" % _lines.size(),
		"expected %s\n        actual   %s" % [everything, _lines])
	check(_flags.size() == 2 and _flags[0] == StoryFlags.MESSAGE_RECEIVED and _flags[1] == StoryFlags.MESSAGE_READ, "flags set in order: received, read (%s)" % [_flags])


func _test_reread() -> void:
	await _press(&"phone")
	check(_phone.is_open and _player.is_input_locked(), "the phone key takes it out again to re-read")
	check(_phone.displayed_text() == APPROVED_MESSAGE and _phone.displayed_location() == "Shanti Niwas Apartments"
		and not _phone.displays_typing(), "the same message is still there, all of it, no typing again")
	await _press(&"interact")
	check(_phone.is_map_open, "the map opens again from the card")
	await _press(&"phone")
	check(not _phone.is_open and not _phone.is_map_open and not _player.is_input_locked(),
		"the phone key puts it away from the map too")
	check(_flags.count(StoryFlags.MESSAGE_READ) == 1 and GameState.objective == "Go to Shanti Niwas Apartments",
		"re-reading changes no flags or objective")
	var before := _player.global_position
	Input.action_press(&"move_forward")
	await seconds(0.8)
	Input.action_release(&"move_forward")
	check(_player.global_position.distance_to(before) > 0.5, "the player can walk again")


func _test_early_trigger() -> void:
	# The stroll is one line now (the owner's cut): hold the prologue's own
	# timer back, so only the lane trigger can bring the message on this walk.
	_prologue.message_delay = 60.0
	teleport(_player, Vector3(11, ROAD_Y + 0.02, 36.0), 0.0)
	await frames(3)
	check(not GameState.has_flag(StoryFlags.MESSAGE_RECEIVED), "no message yet, part way up the east lane")
	await walk_to(_player, Vector3(11, ROAD_Y, 29.0), "walk up the lane toward the main road")
	await frames(2)
	check(GameState.has_flag(StoryFlags.MESSAGE_RECEIVED),
		"heading for the main road brings the message on (the lane's trigger), without waiting for the stroll's timer")
	await _wait_until(func() -> bool: return _phone.is_open, _prologue.take_out_delay + 2.0)
	check(_phone.is_open, "he takes the phone out")
	await _press(&"phone")
	check(not _phone.is_open and _phone.is_delivering() and not GameState.has_flag(StoryFlags.MESSAGE_READ),
		"put away while she is still typing: not read yet")
	var buzzes := [0]
	_phone.item_arrived.connect(func(_m: PhoneMessage, _i: int) -> void:
		if (_phone.get_node("Buzz") as AudioStreamPlayer).playing and (_phone.get_node("Banner") as Control).visible:
			buzzes[0] += 1)
	await _wait_until(func() -> bool: return not _phone.is_delivering(), 60.0)
	check(not _phone.is_delivering() and buzzes[0] == _arrivals.size() and _phone.has_unread
		and (_phone.get_node("%BannerPreview") as Label).text == "Shared a location: Shanti Niwas Apartments",
		"the rest still arrives in his pocket, each with a buzz and the banner (%d)" % buzzes[0])
	await _press(&"phone")
	check(_phone.is_open and _phone.displayed_text() == APPROVED_MESSAGE, "taken out again, it is all there")
	await _press(&"phone")
	check(GameState.has_flag(StoryFlags.MESSAGE_READ) and not _player.is_input_locked(), "put away now, it is read")
	var west := _level.get_node("Street/Triggers/MessageWestLane") as StoryTrigger
	check(not west.can_fire(), "the other lane's trigger can't deliver it a second time")
	check(_phone.messages.size() == 1, "exactly one message received")
	Voice.stop()


## Presses and releases an input action through the real input pipeline.
func _press(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)


## A left mouse click through the real input pipeline.
func _click() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)


func _game_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0 * Engine.time_scale


## Polls until cond() is true or `game_seconds` of game time pass.
func _wait_until(cond: Callable, game_seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + game_seconds * 1000.0 / Engine.time_scale
	while not cond.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return cond.call()


static func _texts(lines: Array[DialogueLine]) -> Array[String]:
	var texts: Array[String] = []
	for line in lines:
		texts.append(line.text)
	return texts
