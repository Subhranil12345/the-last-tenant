class_name PhoneMessage
extends Resource
## A text message as it appears on the protagonist's phone: one contact, a
## timestamp and one or more chat bubbles.

## Contact name as saved on his phone.
@export var sender: String = ""
## Shown under the thread and on the lock-screen banner, e.g. "11:47 PM".
@export var time_text: String = ""
## One entry per chat bubble, in order.
@export var bubbles: PackedStringArray = []


## First bubble, for the notification banner.
func preview() -> String:
	return bubbles[0] if not bubbles.is_empty() else ""


## The whole message as plain text (tests compare it with the approved text).
func full_text() -> String:
	return "\n\n".join(bubbles)
