class_name Phone
extends CanvasLayer
## The protagonist's phone: message notifications and the message thread.
##
## Story-agnostic: the story side (levels/part1/investigation/arrival.gd) decides when a
## message arrives (receive()) and what reading it means (`closed`). While the
## phone is up the player can't move or look: he's reading. {phone} takes it
## out (once there is a message) and puts it away; {interact} also puts it away.
##
## The thread is a UI rendered offscreen (ScreenViewport) onto the screen of
## the 3D phone in his hand (HeldPhone), raised in front of his eyes. The
## notification banner and the key hint stay flat on the HUD.
##
## A message arrives as it is written (owner, 3 Dec 2026): the first bubble
## comes with the notification; the rest, and a shared location, follow one
## by one once he looks, each after a "typing" bubble as long as the text.
## If he puts the phone away first they keep coming, each with a buzz and
## the banner. A shared location can be tapped ({interact} or a click): the
## maps view shows where he stands, the place, and the walk there (map_data).

signal message_received(message: PhoneMessage)
signal opened
signal closed
## One more bubble (or the location card, the last item) of the latest message arrived.
signal item_arrived(message: PhoneMessage, index: int)
## Everything in the latest message has arrived.
signal delivery_finished(message: PhoneMessage)
signal map_opened
signal map_closed

const LOCK_REASON := &"phone"
const FADE_SECONDS := 0.25
const BUBBLE_COLOR := Color(0.17, 0.18, 0.2, 1.0)
const BUBBLE_FONT_SIZE := 28
const DOTS: Array[String] = ["●  ·  ·", "·  ●  ·", "·  ·  ●"]

## Whose controls the phone takes while it's up.
@export var player: Player
## The 3D phone in his hand that shows the screen.
@export var held_phone: HeldPhone
## Vibration. Empty = a placeholder buzz generated in code (no recording yet).
@export var buzz_sound: AudioStream
## The tick of a message arriving while the thread is open. Empty = generated.
@export var tick_sound: AudioStream
## The streets for the maps view (a shared location opens it). Empty = no map.
@export var map_data: PhoneMapData

@export_group("Typing")
## Seconds of "typing" before a bubble: base plus per character, at most max.
@export var typing_base: float = 1.1
@export var typing_per_char: float = 0.03
@export var typing_max: float = 4.0
## Before the location card.
@export var typing_location: float = 1.4
## A pause after each item before the next "typing".
@export var gap_after_item: float = 0.8

var is_open: bool = false
var powered: bool = true
## Received messages, oldest first. The screen shows the latest one.
var messages: Array[PhoneMessage] = []
var has_unread: bool = false
## Items of the latest message delivered so far (bubbles, then the location card).
var delivered: int = 0
var is_typing: bool = false
var is_map_open: bool = false

var _delivering: bool = false
var _typing_time: float = 0.0
var _tweens: Dictionary[Control, Tween] = {}
var _tick: AudioStreamPlayer
var _map_view: PanelContainer
var _map: PhoneMap
var _map_title: Label
var _map_distance: Label
var _map_shared: Label

@onready var _buzz: AudioStreamPlayer = $Buzz
@onready var _banner: Control = $Banner
@onready var _banner_sender: Label = %BannerSender
@onready var _banner_preview: Label = %BannerPreview
@onready var _banner_hint: Label = %BannerHint
@onready var _viewport: SubViewport = $ScreenViewport
@onready var _display: Control = $ScreenViewport/Display
@onready var _read_hint: Label = %ReadHint
@onready var _clock: Label = %Clock
@onready var _contact: Label = %Contact
@onready var _thread: VBoxContainer = %Thread


func _ready() -> void:
	_buzz.stream = buzz_sound if buzz_sound else _make_buzz()
	for control: Control in [_banner, _read_hint]:
		control.visible = false
		control.modulate.a = 0.0
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_tick = AudioStreamPlayer.new()
	_tick.name = "Tick"
	_tick.stream = tick_sound if tick_sound else _make_tick()
	_tick.volume_db = -6.0
	add_child(_tick)
	_build_map_view()
	set_process(false)


func _process(delta: float) -> void:
	# The "typing" bubble's dots, while it shows.
	_typing_time += delta
	var label := _thread.find_child("TypingDots", true, false) as Label
	if label:
		label.text = DOTS[int(_typing_time / 0.3) % DOTS.size()]


## A new message: vibrate and show the banner until it's read. Its first
## bubble has arrived; the rest come once he looks (open()).
func receive(message: PhoneMessage) -> void:
	if not powered:
		return
	messages.append(message)
	delivered = 1
	has_unread = true
	_buzz.play()
	_show_banner(message, message.preview())
	message_received.emit(message)


## A message he has already read, all of it (a saved game).
func keep(message: PhoneMessage) -> void:
	messages.append(message)
	delivered = _item_count(message)


## Is the latest message still being written?
func is_delivering() -> bool:
	return not messages.is_empty() and delivered < _item_count(messages.back())


## Can the phone come out right now? Not while something else (a story
## freeze, the item inspector) has the player's controls.
func can_open() -> bool:
	return powered and not is_open and not messages.is_empty() and player != null and not player.is_input_locked()


## Takes the phone out on the latest message. Returns false if it can't.
func open() -> bool:
	if not can_open():
		return false
	is_open = true
	has_unread = false
	player.lock_input(LOCK_REASON)
	_show_thread(messages.back())
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	held_phone.set_reading(true, _viewport.get_texture())
	_refresh_hint()
	_fade(_banner, false)
	_fade(_read_hint, true)
	opened.emit()
	if is_delivering() and not _delivering:
		_deliver(messages.back())
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	if is_map_open:
		_set_map_open(false)
	player.unlock_input(LOCK_REASON)
	held_phone.set_reading(false)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_fade(_read_hint, false)
	closed.emit()


## The mains outage kills the phone completely; the player switches to his
## separately carried spare torch.
func power_down() -> void:
	powered = false
	if is_open:
		close()
	has_unread = false
	_buzz.stop()
	if _tick and _tick.playing:
		_tick.stop()
	_fade(_banner, false)
	if held_phone:
		held_phone.power_down()


## Opens the maps view on the shared location, or goes back to the chat.
## Returns false if there is no location on screen to open.
func toggle_map() -> bool:
	if not is_open:
		return false
	if is_map_open:
		_set_map_open(false)
		return true
	if displayed_location().is_empty() or map_data == null:
		return false
	_set_map_open(true)
	return true


## The text on screen, bubbles separated by blank lines (for tests).
func displayed_text() -> String:
	var parts := PackedStringArray()
	for bubble in _thread.get_children():
		var label := bubble.get_node_or_null(^"Text") as Label
		if label:
			parts.append(label.text)
	return "\n\n".join(parts)


## The shared location on screen, if any (for tests).
func displayed_location() -> String:
	var title := _thread.find_child("LocationName", true, false) as Label
	return title.text if title else ""


## Is the "typing" bubble on screen (for tests)?
func displays_typing() -> bool:
	return _thread.find_child("Typing", true, false) != null


## The maps view's route, world (x, z) (for tests; empty when it is not open).
func map_route() -> PackedVector2Array:
	return _map.route if is_map_open else PackedVector2Array()


## The maps view's title (for tests).
func map_title() -> String:
	return _map_title.text if is_map_open else ""


## Seconds she spends typing item `index` (a bubble, or the location card).
func typing_seconds(message: PhoneMessage, index: int) -> float:
	if index >= message.bubbles.size():
		return typing_location
	return minf(typing_base + typing_per_char * message.bubbles[index].length(), typing_max)


func _unhandled_input(event: InputEvent) -> void:
	if not powered:
		return
	if is_open:
		var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		if event.is_action_pressed(&"phone"):
			close()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"interact") or click:
			# A tap opens the map (or goes back); with nothing to tap,
			# {interact} puts the phone away, as it always did.
			if not toggle_map() and not click:
				close()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"phone") and can_open():
		open()
		get_viewport().set_input_as_handled()


func _show_banner(message: PhoneMessage, preview: String) -> void:
	_banner_sender.text = message.sender
	_banner_preview.text = preview
	_banner_hint.text = InputHints.format("{phone}  Read")
	_fade(_banner, true)


# --- Delivery ----------------------------------------------------------------

func _item_count(message: PhoneMessage) -> int:
	return message.bubbles.size() + (0 if message.location_name.is_empty() else 1)


## The rest of the latest message, one item at a time.
func _deliver(message: PhoneMessage) -> void:
	_delivering = true
	while delivered < _item_count(message):
		_set_typing(message, true)
		await get_tree().create_timer(typing_seconds(message, delivered), false).timeout
		if not powered:
			_set_typing(message, false)
			_delivering = false
			return
		_set_typing(message, false)
		delivered += 1
		if is_open:
			_tick.play()
		else:
			has_unread = true
			_buzz.play()
			_show_banner(message, message.bubbles[delivered - 1] if delivered <= message.bubbles.size()
				else "Shared a location: %s" % message.location_name)
		if is_open and not is_map_open:
			_show_thread(message)
			_refresh_hint()
		item_arrived.emit(message, delivered - 1)
		if delivered < _item_count(message):
			await get_tree().create_timer(gap_after_item, false).timeout
	_delivering = false
	delivery_finished.emit(message)


func _set_typing(message: PhoneMessage, typing: bool) -> void:
	is_typing = typing
	_typing_time = 0.0
	set_process(typing)
	if is_open and not is_map_open:
		_show_thread(message)


func _refresh_hint() -> void:
	if is_map_open:
		_read_hint.text = InputHints.format("{interact}  Back to chat     {phone}  Put away")
	elif not displayed_location().is_empty() and map_data:
		_read_hint.text = InputHints.format("{interact}  Open map     {phone}  Put away")
	else:
		_read_hint.text = InputHints.format("{phone}  Put away")


# --- The thread ----------------------------------------------------------------

func _show_thread(message: PhoneMessage) -> void:
	_contact.text = message.sender
	_clock.text = message.time_text
	for child in _thread.get_children():
		_thread.remove_child(child)
		child.queue_free()
	var style := _bubble_style()
	for i in mini(delivered, message.bubbles.size()):
		var bubble := PanelContainer.new()
		bubble.add_theme_stylebox_override(&"panel", style)
		var label := Label.new()
		label.name = "Text"
		label.text = message.bubbles[i]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", BUBBLE_FONT_SIZE)
		bubble.add_child(label)
		_thread.add_child(bubble)
	if not message.location_name.is_empty() and delivered > message.bubbles.size():
		_thread.add_child(_location_card(message))
	if is_typing:
		var typing := PanelContainer.new()
		typing.name = "Typing"
		typing.add_theme_stylebox_override(&"panel", style)
		typing.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var dots := Label.new()
		dots.name = "TypingDots"
		dots.text = DOTS[0]
		dots.add_theme_font_size_override(&"font_size", BUBBLE_FONT_SIZE)
		dots.add_theme_color_override(&"font_color", Color(0.7, 0.72, 0.76))
		typing.add_child(dots)
		_thread.add_child(typing)
		var who := Label.new()
		who.name = "TypingWho"
		who.text = "%s is typing..." % message.sender
		who.add_theme_font_size_override(&"font_size", 22)
		who.add_theme_color_override(&"font_color", Color(0.55, 0.56, 0.6))
		_thread.add_child(who)
		return
	var time := Label.new()
	time.text = message.time_text
	time.add_theme_font_size_override(&"font_size", 24)
	time.add_theme_color_override(&"font_color", Color(0.55, 0.56, 0.6))
	_thread.add_child(time)


func _bubble_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BUBBLE_COLOR
	style.set_corner_radius_all(26)
	style.set_content_margin_all(20)
	style.content_margin_left = 24
	style.content_margin_right = 24
	return style


## A shared-location card: a little map with a pin, the place's name below,
## and (with map_data) the line that says it opens in Maps.
func _location_card(message: PhoneMessage) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "LocationCard"
	var style := StyleBoxFlat.new()
	style.bg_color = BUBBLE_COLOR
	style.set_corner_radius_all(26)
	style.set_content_margin_all(14)
	card.add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	card.add_child(box)
	var map := ColorRect.new()                     # stylised map: blocks, roads, the pin
	map.custom_minimum_size = Vector2(0, 130)
	map.color = Color(0.2, 0.23, 0.21)
	map.clip_contents = true
	box.add_child(map)
	for road: Rect2 in [Rect2(0, 52, 600, 22), Rect2(0, 108, 600, 14), Rect2(120, 0, 14, 130), Rect2(300, 0, 20, 130)]:
		var strip := ColorRect.new()
		strip.color = Color(0.42, 0.44, 0.46)
		strip.position = road.position
		strip.size = road.size
		map.add_child(strip)
	var pin := Panel.new()
	var pin_style := StyleBoxFlat.new()
	pin_style.bg_color = Color(0.86, 0.22, 0.2)
	pin_style.set_corner_radius_all(18)
	pin_style.border_color = Color(1, 1, 1)
	pin_style.set_border_width_all(4)
	pin.add_theme_stylebox_override(&"panel", pin_style)
	pin.position = Vector2(196, 20)
	pin.size = Vector2(36, 36)
	map.add_child(pin)
	var title := Label.new()
	title.name = "LocationName"
	title.text = message.location_name
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override(&"font_size", BUBBLE_FONT_SIZE)
	box.add_child(title)
	var detail := Label.new()
	detail.text = message.location_detail
	detail.add_theme_font_size_override(&"font_size", 24)
	detail.add_theme_color_override(&"font_color", Color(0.6, 0.62, 0.66))
	box.add_child(detail)
	if map_data:
		var open_maps := Label.new()
		open_maps.name = "OpenInMaps"
		open_maps.text = "Tap to open in Maps"
		open_maps.add_theme_font_size_override(&"font_size", 24)
		open_maps.add_theme_color_override(&"font_color", Color(0.4, 0.66, 1.0))
		box.add_child(open_maps)
	return card


# --- Maps view -----------------------------------------------------------------

func _build_map_view() -> void:
	_map_view = PanelContainer.new()
	_map_view.name = "MapView"
	_map_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.07, 0.075, 0.08)
	bg.set_content_margin_all(22)
	_map_view.add_theme_stylebox_override(&"panel", bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	_map_view.add_child(box)
	_map_title = Label.new()
	_map_title.add_theme_font_size_override(&"font_size", 34)
	_map_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_map_title)
	_map_distance = Label.new()
	_map_distance.add_theme_font_size_override(&"font_size", 24)
	_map_distance.add_theme_color_override(&"font_color", Color(0.4, 0.66, 1.0))
	box.add_child(_map_distance)
	_map = PhoneMap.new()
	_map.name = "Map"
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.clip_contents = true
	box.add_child(_map)
	_map_shared = Label.new()
	_map_shared.add_theme_font_size_override(&"font_size", 22)
	_map_shared.add_theme_color_override(&"font_color", Color(0.55, 0.56, 0.6))
	box.add_child(_map_shared)
	_map_view.visible = false
	_viewport.add_child(_map_view)


func _set_map_open(value: bool) -> void:
	is_map_open = value
	if value:
		var message: PhoneMessage = messages.back()
		_map.data = map_data
		var at := player.global_position
		_map.show_position(Vector2(at.x, at.z), player.rotation.y)
		_map_title.text = map_data.destination_name
		_map_shared.text = "Shared by %s, %s" % [message.sender, message.time_text]
		var metres := _map.route_length()
		_map_distance.text = "%d m, %d min walk" % [roundi(metres / 10.0) * 10, maxi(1, roundi(metres / 1.3 / 60.0))]
	_map_view.visible = value
	_display.visible = not value
	_refresh_hint()
	if value:
		map_opened.emit()
	else:
		map_closed.emit()


func _fade(control: Control, fade_in: bool) -> void:
	if _tweens.has(control):
		_tweens[control].kill()
	if fade_in:
		control.visible = true
	var tween := create_tween()
	tween.tween_property(control, "modulate:a", 1.0 if fade_in else 0.0, FADE_SECONDS)
	if not fade_in:
		tween.tween_callback(control.hide)
	_tweens[control] = tween


## Placeholder message tick: one soft click (replace with a recording).
static func _make_tick() -> AudioStreamWAV:
	const RATE := 22050
	var samples := int(RATE * 0.09)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / RATE
		var sample := sin(TAU * 1250.0 * t) * exp(-t * 55.0) * 0.5 + sin(TAU * 1870.0 * t) * exp(-t * 80.0) * 0.25
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## Placeholder vibration: two short buzzes (replace with a recording).
static func _make_buzz() -> AudioStreamWAV:
	const RATE := 22050
	const PULSE := 0.32
	const PERIOD := 0.5
	var samples := int(RATE * PERIOD * 2.0)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / RATE
		var in_pulse := fmod(t, PERIOD)
		var envelope := 0.0
		if in_pulse < PULSE:
			envelope = minf(1.0, in_pulse / 0.02) * minf(1.0, (PULSE - in_pulse) / 0.04)
		var sample := (sin(TAU * 160.0 * t) + 0.45 * sin(TAU * 320.0 * t)) * 0.4 * envelope
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
