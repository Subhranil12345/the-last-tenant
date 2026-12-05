class_name Prologue
extends Node
## Scene 0 prologue: the protagonist strolls through his neighbourhood
## talking to himself, Puja's message arrives, he reads it and heads for
## Maya's building.
##
##   stroll_lines (self-talk while walking)
##   -> message: after the stroll lines, or straight away if the player walks
##      into a trigger in group "prologue_message_now" (heading for the main
##      road early). Sets message_received; the phone buzzes.
##   -> notification_lines, then he takes the phone out (reading pauses him)
##   -> the rest of her message arrives as he reads (Phone: typing, bubbles,
##      the shared location, which opens a map)
##   -> first time it's put away with all of it there: message_read,
##      objective, after_reading_lines
##   -> arrival at the building: Street/Triggers/Arrival (requires message_read)

const EARLY_TRIGGER_GROUP := &"prologue_message_now"

@export var phone: Phone
@export var message: PhoneMessage
## part1.gd starts the prologue on load. Tests of other areas turn it off.
@export var autostart: bool = true
@export var objective_after_reading: String = "Go to Shanti Niwas Apartments"

@export_group("Lines")
@export var stroll_lines: Array[DialogueLine] = []
## Between the buzz and taking the phone out.
@export var notification_lines: Array[DialogueLine] = []
## The script's lines on the way to Maya's building.
@export var after_reading_lines: Array[DialogueLine] = []

@export_group("Timing")
## Quiet walking between the last stroll line and the buzz (owner, 5 Dec
## 2026: "it should take more time ... bring it up like 10 seconds after the
## dialogue"; it was 3 s).
@export var message_delay: float = 10.0
## From the buzz to taking the phone out.
@export var take_out_delay: float = 2.2

var has_started: bool = false
var has_delivered: bool = false


func start() -> void:
	if has_started:
		return
	has_started = true
	for trigger: StoryTrigger in get_tree().get_nodes_in_group(EARLY_TRIGGER_GROUP):
		trigger.fired.connect(deliver_message)
	if not stroll_lines.is_empty():
		Voice.play(stroll_lines)
		await Voice.sequence_finished
	if has_delivered:
		return  # the player got there first
	await get_tree().create_timer(message_delay, false).timeout
	deliver_message()


func deliver_message() -> void:
	if has_delivered:
		return
	has_delivered = true
	Voice.stop()  # cuts the stroll short if the player got ahead of it
	phone.closed.connect(_on_closed)
	GameState.set_flag(StoryFlags.MESSAGE_RECEIVED)
	phone.receive(message)
	Voice.play(notification_lines)
	await get_tree().create_timer(take_out_delay, false).timeout
	# Anyone would look straight away. If something else has his controls
	# right now, the banner stays up and {phone} opens it later.
	if not phone.is_open:
		phone.open()


## Read means read to the end: put away while she is still typing, it waits
## for the next time he puts the phone away.
func _on_closed() -> void:
	if phone.is_delivering():
		return
	phone.closed.disconnect(_on_closed)
	GameState.set_flag(StoryFlags.MESSAGE_READ)
	GameState.set_objective(objective_after_reading)
	Voice.play(after_reading_lines)
