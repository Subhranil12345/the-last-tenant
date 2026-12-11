class_name Arrival
extends InvestigationBeat
## Scene 0, the arrival (docs/investigation/02 v2). He walks through the
## colony in the rain with the camcorder at his eye, already recording. When
## Shanti Niwas comes into view he introduces it; he lowers the camera and his
## phone shows the anonymous tip (the message, the photo, the knocks); then
## "Let's see if there's anything here besides a good thumbnail." The compound
## gate stands open. Through the camera 307's window is lit; to his eyes it
## is dark (part1.tscn: Flat307LensGlow).

@export var phone: Phone
@export var submission: PhoneMessage
## Which of the message's bubbles is the knock recording.
@export var knocks_bubble: int = 2
@export var knocks: AudioStream
## The building is "in view" this close to its gate.
@export var gate: Node3D
@export var view_distance: float = 30.0
@export_group("Lines")
@export var lines_in_view: Array[DialogueLine] = []
@export var lines_after_tip: Array[DialogueLine] = []
## part1.gd starts it on load. Tests of other areas turn it off.
@export var autostart: bool = true
## The chosen channel cold open: he records the street, introduces the place,
## then the cut lands at the compound gate before control is returned.
@export var cold_open_intro: bool = true

var has_started: bool = false
## The tip's knock recording has played (its bubble arrived).
var knocks_played: bool = false
var cold_open_done: bool = false

const INTRO_LOCK := &"arrival_cold_open"


func start() -> void:
	if has_started:
		return
	has_started = true
	var cam := camcorder()
	cam.available = true
	if cold_open_intro:
		await _cold_open(cam)
	else:
		await wait(0.4)
		cam.raise()
		cam.start_recording()
	objective("Investigate Shanti Niwas")
	if not cam.is_raised:
		hint("{camera_raise}: hold to look through the camcorder, let go to lower it.   {record}: record (while raised).", 7.0)
	await until(func() -> bool: return player.global_position.distance_to(gate.global_position) < view_distance)
	if not cold_open_intro:
		await say(lines_in_view)
		cam.lower()
	phone.item_arrived.connect(_on_tip_item)
	phone.receive(submission)
	await wait(1.2)
	if not phone.is_open:
		phone.open()
	flag(&"submission_shown")
	await until(func() -> bool: return not phone.is_open and not phone.is_delivering())
	await say(lines_after_tip)


func _cold_open(cam: Camcorder) -> void:
	player.lock_input(INTRO_LOCK)
	await wait(0.4)
	cam.raise()
	cam.start_recording()
	# A held first-person take: a sweep along the rain-dark road, then the
	# apartment facade, while he gives the channel introduction.
	var street_target := player.global_position + Vector3(-18.0, 1.5, 5.0)
	await player.look_toward(street_target, 1.0)
	await wait(0.35)
	await player.look_toward(gate.global_position + Vector3.UP * 2.2, 1.35)
	await say(lines_in_view)
	var title := _show_cold_open_title()
	Events.screen_fade_requested.emit(true, 0.24)
	await wait(0.28)
	player.global_position = gate.global_position + Vector3(0.0, 0.02, 2.0)
	player.velocity = Vector3.ZERO
	player.look_toward(gate.global_position + Vector3.UP * 1.8, 0.0)
	Events.screen_fade_requested.emit(false, 0.28)
	await wait(1.5)
	if is_instance_valid(title):
		var title_root := title.get_child(0) as Control
		var fade := title_root.create_tween()
		fade.tween_property(title_root, "modulate:a", 0.0, 0.35)
		await fade.finished
		title.queue_free()
	cam.lower()
	player.unlock_input(INTRO_LOCK)
	cold_open_done = true


func _show_cold_open_title() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "ColdOpenTitle"
	layer.layer = 20
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.modulate.a = 0.0
	layer.add_child(root)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.008, 0.012, 0.018, 0.78)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)
	var title := Label.new()
	title.text = "THE LAST TENANT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 44)
	title.add_theme_color_override(&"font_color", Color(0.92, 0.91, 0.86))
	title.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override(&"outline_size", 7)
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	title.position = Vector2(-470.0, -48.0)
	title.size = Vector2(940.0, 72.0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "SHANTI NIWAS  •  THE INVESTIGATION"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override(&"font_size", 18)
	subtitle.add_theme_color_override(&"font_color", Color(0.66, 0.69, 0.68))
	subtitle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	subtitle.position = Vector2(-470.0, 28.0)
	subtitle.size = Vector2(940.0, 36.0)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(subtitle)
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.35)
	return layer


func _on_tip_item(message: PhoneMessage, index: int) -> void:
	if message == submission and index == knocks_bubble:
		knocks_played = true
		sound(knocks, player.camera.global_position + player.camera.global_basis.x * 0.3, -6.0, false, 3.0)
