class_name PaperNote
extends ExamineItem
## A note somebody left on a wall: the clues that are found, not given (owner,
## 23 Dec 2026: "just let the player know that we need this next and leave some
## clues here and there in the building"). Read where it hangs (SignReader puts
## its words on the HUD while he looks at it) or taken down and looked at.
## Set `item`: its text key is what is written. No collider: it is paper.


func _ready() -> void:
	super()
	(held_visual as NotePaper).write(item)
