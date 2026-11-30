class_name LiftCallButton
extends Node3D
## Scene 2: "He presses the button. Nothing happens. He tries again. The lift
## is not working. Then the building lights click off."
##
## Each press plays the matching line from `press_lines`; the press that
## reaches `presses_before_power_cut` cuts the building's power after a beat.
## A StoryTrigger on the stairs does the same power cut if the player never
## tries the lift, so the story can't stall here.

signal pressed(count: int)

@export var press_lines: Array[DialogueLine] = []
@export var presses_before_power_cut: int = 2
@export var power_cut_delay: float = 1.2
@export var power_out_flag: StringName = StoryFlags.POWER_OUT
@export var lines_after_power_cut: Array[DialogueLine] = []
## Supports {action} placeholders.
@export_multiline var tutorial_after_power_cut: String = ""

var presses: int = 0

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)


func _on_interacted(_by: Node3D) -> void:
	if GameState.has_flag(power_out_flag):
		return
	presses += 1
	pressed.emit(presses)
	if presses <= press_lines.size():
		Voice.play([press_lines[presses - 1]], true)
	if presses == presses_before_power_cut:
		_interactable.enabled = false
		await get_tree().create_timer(power_cut_delay, false).timeout
		if GameState.has_flag(power_out_flag):
			return  # The stairs trigger got there first.
		GameState.set_flag(power_out_flag)
		Voice.play(lines_after_power_cut, true)
		if not tutorial_after_power_cut.is_empty():
			Events.tutorial_prompt_shown.emit(tutorial_after_power_cut, 5.0)
