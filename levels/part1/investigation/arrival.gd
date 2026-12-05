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

var has_started: bool = false
## The tip's knock recording has played (its bubble arrived).
var knocks_played: bool = false


func start() -> void:
	if has_started:
		return
	has_started = true
	var cam := camcorder()
	cam.available = true
	await wait(0.4)
	cam.raise()
	cam.start_recording()
	objective("Investigate Shanti Niwas")
	hint("{camera_raise}: hold to look through the camcorder, let go to lower it.   {record}: record (while raised).", 7.0)
	await until(func() -> bool: return player.global_position.distance_to(gate.global_position) < view_distance)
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


func _on_tip_item(message: PhoneMessage, index: int) -> void:
	if message == submission and index == knocks_bubble:
		knocks_played = true
		sound(knocks, player.camera.global_position + player.camera.global_basis.x * 0.3, -6.0, false, 3.0)
