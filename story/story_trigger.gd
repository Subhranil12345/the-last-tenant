class_name StoryTrigger
extends Area3D
## A volume that fires a story beat when the player walks in.
##
## Most Part I beats are one of these: check flags, set flags, play self-talk,
## update the objective, show a tutorial prompt. For anything bespoke, connect
## to `fired` from the level script.

signal fired

const LAYER_TRIGGER := 1 << 3
const LAYER_PLAYER := 1 << 1

@export var one_shot: bool = true
## Seconds between the player entering and the effects running.
@export var delay: float = 0.0

@export_group("Conditions")
## All of these flags must be set.
@export var required_flags: Array[StringName] = []
## None of these flags may be set.
@export var blocking_flags: Array[StringName] = []

@export_group("Effects")
@export var set_flags: Array[StringName] = []
@export var objective: String = ""
@export var lines: Array[DialogueLine] = []
@export var interrupt_dialogue: bool = false
## Freeze the player until these lines finish (e.g. "He freezes." at the scream).
@export var hold_player_during_lines: bool = false
## Alternative: freeze for a fixed time instead. 0 = off. Ignored when
## hold_player_during_lines is on.
@export_range(0.0, 5.0, 0.1) var hold_player_seconds: float = 0.0
## Supports {action} placeholders, e.g. "Hold {sprint} to sprint".
@export_multiline var tutorial_prompt: String = ""
@export var tutorial_duration: float = 4.0

var has_fired: bool = false


func _ready() -> void:
	collision_layer = LAYER_TRIGGER
	collision_mask = LAYER_PLAYER
	monitorable = false
	body_entered.connect(_on_body_entered)
	# A saved game: what it sets is set already, so it fired before.
	has_fired = one_shot and not set_flags.is_empty() and GameState.has_all_flags(set_flags)
	# Re-check when flags change, in case the player is already standing inside.
	GameState.flag_changed.connect(_on_flag_changed)


func can_fire() -> bool:
	if one_shot and has_fired:
		return false
	return GameState.has_all_flags(required_flags) and not GameState.has_any_flag(blocking_flags)


## Fires if conditions are met. Returns true if it fired.
func try_fire(player: Player = null) -> bool:
	if not can_fire():
		return false
	has_fired = true
	_fire(player)
	return true


func _fire(player: Player) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	for flag in set_flags:
		GameState.set_flag(flag)
	if not objective.is_empty():
		GameState.set_objective(objective)
	fired.emit()
	if not lines.is_empty():
		Voice.play(lines, interrupt_dialogue)
	if player and (hold_player_during_lines and not lines.is_empty() or hold_player_seconds > 0.0):
		var lock_reason := StringName("story_trigger_%d" % get_instance_id())
		player.lock_input(lock_reason)
		if hold_player_during_lines and not lines.is_empty():
			await Voice.sequence_finished
		else:
			await get_tree().create_timer(hold_player_seconds, false).timeout
		player.unlock_input(lock_reason)
	# Show the tutorial once the player can actually act on it.
	if not tutorial_prompt.is_empty():
		Events.tutorial_prompt_shown.emit(tutorial_prompt, tutorial_duration)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		try_fire(body as Player)


func _on_flag_changed(_flag: StringName, _value: bool) -> void:
	if not monitoring:
		return                      # switched off (fired, or not live yet): nothing can be inside
	for body in get_overlapping_bodies():
		if body is Player:
			try_fire(body as Player)
