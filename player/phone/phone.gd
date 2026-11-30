class_name Phone
extends CanvasLayer
## The protagonist's phone: message notifications and the message thread.
##
## Story-agnostic: the story side (levels/part1/prologue.gd) decides when a
## message arrives (receive()) and what reading it means (`closed`). While the
## phone is up the player can't move or look: he's reading. {phone} takes it
## out (once there is a message) and puts it away; {interact} also puts it away.
##
## The thread is a UI rendered offscreen (ScreenViewport) onto the screen of
## the 3D phone in his hand (HeldPhone), raised in front of his eyes. The
## notification banner and the key hint stay flat on the HUD.

signal message_received(message: PhoneMessage)
signal opened
signal closed

const LOCK_REASON := &"phone"
const FADE_SECONDS := 0.25
const BUBBLE_COLOR := Color(0.17, 0.18, 0.2, 1.0)
const BUBBLE_FONT_SIZE := 28

## Whose controls the phone takes while it's up.
@export var player: Player
## The 3D phone in his hand that shows the screen.
@export var held_phone: HeldPhone
## Vibration. Empty = a placeholder buzz generated in code (no recording yet).
@export var buzz_sound: AudioStream

var is_open: bool = false
## Received messages, oldest first. The screen shows the latest one.
var messages: Array[PhoneMessage] = []
var has_unread: bool = false

var _tweens: Dictionary[Control, Tween] = {}

@onready var _buzz: AudioStreamPlayer = $Buzz
@onready var _banner: Control = $Banner
@onready var _banner_sender: Label = %BannerSender
@onready var _banner_preview: Label = %BannerPreview
@onready var _banner_hint: Label = %BannerHint
@onready var _viewport: SubViewport = $ScreenViewport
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


## A new message: vibrate and show the banner until it's read.
func receive(message: PhoneMessage) -> void:
	messages.append(message)
	has_unread = true
	_buzz.play()
	_banner_sender.text = message.sender
	_banner_preview.text = message.preview()
	_banner_hint.text = InputHints.format("{phone}  Read")
	_fade(_banner, true)
	message_received.emit(message)


## Can the phone come out right now? Not while something else (a story
## freeze, the item inspector) has the player's controls.
func can_open() -> bool:
	return not is_open and not messages.is_empty() and player != null and not player.is_input_locked()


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
	_read_hint.text = InputHints.format("{phone}  Put away")
	_fade(_banner, false)
	_fade(_read_hint, true)
	opened.emit()
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	player.unlock_input(LOCK_REASON)
	held_phone.set_reading(false)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_fade(_read_hint, false)
	closed.emit()


## The text on screen, bubbles separated by blank lines (for tests).
func displayed_text() -> String:
	var parts := PackedStringArray()
	for bubble in _thread.get_children():
		var label := bubble.get_node_or_null(^"Text") as Label
		if label:
			parts.append(label.text)
	return "\n\n".join(parts)


func _unhandled_input(event: InputEvent) -> void:
	if is_open:
		if event.is_action_pressed(&"phone") or event.is_action_pressed(&"interact"):
			close()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"phone") and can_open():
		open()
		get_viewport().set_input_as_handled()


func _show_thread(message: PhoneMessage) -> void:
	_contact.text = message.sender
	_clock.text = message.time_text
	for child in _thread.get_children():
		_thread.remove_child(child)
		child.queue_free()
	var style := StyleBoxFlat.new()
	style.bg_color = BUBBLE_COLOR
	style.set_corner_radius_all(26)
	style.set_content_margin_all(20)
	style.content_margin_left = 24
	style.content_margin_right = 24
	for text in message.bubbles:
		var bubble := PanelContainer.new()
		bubble.add_theme_stylebox_override(&"panel", style)
		var label := Label.new()
		label.name = "Text"
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", BUBBLE_FONT_SIZE)
		bubble.add_child(label)
		_thread.add_child(bubble)
	if not message.location_name.is_empty():
		_thread.add_child(_location_card(message))
	var time := Label.new()
	time.text = message.time_text
	time.add_theme_font_size_override(&"font_size", 24)
	time.add_theme_color_override(&"font_color", Color(0.55, 0.56, 0.6))
	_thread.add_child(time)


## A shared-location card: a little map with a pin, the place's name below.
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
	return card


## The shared location on screen, if any (for tests).
func displayed_location() -> String:
	var title := _thread.find_child("LocationName", true, false) as Label
	return title.text if title else ""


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
