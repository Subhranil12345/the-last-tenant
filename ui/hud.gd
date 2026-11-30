extends Control
## In-game HUD. Purely reactive: it listens to Events and GameState and never
## reaches into gameplay nodes, so any level works with it.

const FADE_SECONDS := 0.35
const OBJECTIVE_VISIBLE_SECONDS := 5.0
const SPEAKER_COLOR := "#e8b25a"

var _tutorial_token: int = 0
var _subtitle_token: int = 0
var _objective_token: int = 0

@onready var _crosshair: Control = $Crosshair
@onready var _interaction_prompt: Label = $InteractionPrompt
@onready var _subtitles: RichTextLabel = $Subtitles
@onready var _tutorial: Label = $Tutorial
@onready var _objective: Label = $Objective
@onready var _inspect_info: Control = $InspectInfo
@onready var _inspect_name: Label = $InspectInfo/Name
@onready var _inspect_description: Label = $InspectInfo/Description
@onready var _inspect_hint: Label = $InspectInfo/Hint


func _ready() -> void:
	for node: CanvasItem in [_interaction_prompt, _subtitles, _tutorial, _objective, _inspect_info]:
		node.modulate.a = 0.0
	Events.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	Events.subtitle_shown.connect(_on_subtitle_shown)
	Events.subtitles_cleared.connect(_on_subtitles_cleared)
	Events.tutorial_prompt_shown.connect(_on_tutorial_prompt_shown)
	Events.tutorial_prompt_hidden.connect(_fade.bind(_tutorial, false))
	Events.inspect_started.connect(_on_inspect_started)
	Events.inspect_ended.connect(_on_inspect_ended)
	GameState.objective_changed.connect(_on_objective_changed)


func _on_interaction_prompt_changed(text: String) -> void:
	if text.is_empty():
		_fade(_interaction_prompt, false)
		_crosshair.scale = Vector2.ONE
		return
	_interaction_prompt.text = "%s  %s" % [InputHints.format("{interact}"), text]
	_fade(_interaction_prompt, true)
	_crosshair.scale = Vector2.ONE * 1.8


func _on_subtitle_shown(speaker: String, text: String, duration: float) -> void:
	var line := text if speaker.is_empty() else "[color=%s]%s:[/color] %s" % [SPEAKER_COLOR, speaker, text]
	_subtitles.text = "[center]%s[/center]" % line
	_fade(_subtitles, true)
	_subtitle_token += 1
	if duration > 0.0:
		var token := _subtitle_token
		await get_tree().create_timer(duration, false).timeout
		if token == _subtitle_token:
			_fade(_subtitles, false)


func _on_subtitles_cleared() -> void:
	_subtitle_token += 1
	_fade(_subtitles, false)


func _on_tutorial_prompt_shown(text: String, duration: float) -> void:
	_tutorial.text = InputHints.format(text)
	_fade(_tutorial, true)
	_tutorial_token += 1
	var token := _tutorial_token
	if duration > 0.0:
		await get_tree().create_timer(duration, false).timeout
		if token == _tutorial_token:
			_fade(_tutorial, false)


func _on_objective_changed(text: String) -> void:
	if text.is_empty():
		_fade(_objective, false)
		return
	_objective.text = text
	_fade(_objective, true)
	_objective_token += 1
	var token := _objective_token
	await get_tree().create_timer(OBJECTIVE_VISIBLE_SECONDS, false).timeout
	if token == _objective_token:
		_fade(_objective, false)


func _on_inspect_started(item: ItemData) -> void:
	_inspect_name.text = item.display_name
	_inspect_description.text = item.description
	_inspect_hint.text = "Move mouse to rotate    %s  Put away" % InputHints.format("{interact}")
	_fade(_inspect_info, true)
	_crosshair.visible = false
	_fade(_interaction_prompt, false)


func _on_inspect_ended(_item: ItemData) -> void:
	_fade(_inspect_info, false)
	_crosshair.visible = true


func _fade(node: CanvasItem, fade_in: bool) -> void:
	create_tween().tween_property(node, "modulate:a", 1.0 if fade_in else 0.0, FADE_SECONDS)
