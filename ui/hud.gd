extends Control
## In-game HUD. Purely reactive: it listens to Events and GameState and never
## reaches into gameplay nodes, so any level works with it.

const FADE_SECONDS := 0.35
const OBJECTIVE_VISIBLE_SECONDS := 5.0
const SPEAKER_COLOR := "#e8b25a"

var _tutorial_token: int = 0
var _subtitle_token: int = 0
var _objective_token: int = 0

@onready var _blackout: ColorRect = $Blackout
@onready var _blur: ColorRect = $ScreenBlur
var _blur_tween: Tween
@onready var _crosshair: Control = $Crosshair
var _inspecting: bool = false
var _camcorder_up: bool = false
var _playback: bool = false
@onready var _interaction_prompt: Label = $InteractionPrompt
@onready var _subtitles: RichTextLabel = $Subtitles
@onready var _tutorial: Label = $Tutorial
@onready var _objective: Label = $Objective
## The objectives as a checklist, top right (ui/objective_list.gd).
var objectives: ObjectiveList
@onready var _inspect_info: Control = $InspectInfo
@onready var _inspect_name: Label = $InspectInfo/Name
@onready var _inspect_description: Label = $InspectInfo/Description
@onready var _inspect_hint: Label = $InspectInfo/Hint


func _ready() -> void:
	for node: CanvasItem in [_interaction_prompt, _subtitles, _tutorial, _objective, _inspect_info]:
		node.modulate.a = 0.0
	_blackout.modulate.a = 0.0
	Events.screen_fade_requested.connect(_on_screen_fade_requested)
	Events.screen_blur_requested.connect(_on_screen_blur_requested)
	Events.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	Events.subtitle_shown.connect(_on_subtitle_shown)
	Events.subtitles_cleared.connect(_on_subtitles_cleared)
	Events.tutorial_prompt_shown.connect(_on_tutorial_prompt_shown)
	Events.tutorial_prompt_hidden.connect(_fade.bind(_tutorial, false))
	Events.inspect_started.connect(_on_inspect_started)
	Events.inspect_ended.connect(_on_inspect_ended)
	Events.camcorder_raised.connect(_on_camcorder_raised)
	Events.camcorder_playback.connect(_on_camcorder_playback)
	objectives = ObjectiveList.new()
	objectives.name = "ObjectiveList"
	objectives.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	objectives.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	objectives.offset_right = -56.0
	objectives.offset_left = -56.0
	objectives.offset_top = 112.0
	objectives.offset_bottom = 112.0
	add_child(objectives)
	_objective.visible = false              # the checklist says it now
	GameState.objective_changed.connect(_on_objective_changed)
	GameState.objective_failed.connect(objectives.fail_objective)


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
	objectives.set_objective(text)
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
	_inspect_description.text = item.full_description()
	_inspect_hint.text = "Move mouse to rotate    %s  Put away" % InputHints.format("{interact}")
	_fade(_inspect_info, true)
	_inspecting = true
	_show_crosshair()
	_fade(_interaction_prompt, false)


func _on_inspect_ended(_item: ItemData) -> void:
	_fade(_inspect_info, false)
	_inspecting = false
	_show_crosshair()


## The viewfinder has its own centre mark.
func _on_camcorder_raised(raised: bool) -> void:
	_camcorder_up = raised
	_show_crosshair()


func _on_camcorder_playback(open: bool) -> void:
	_playback = open
	_show_crosshair()


func _show_crosshair() -> void:
	_crosshair.visible = not _inspecting and not _camcorder_up and not _playback


func _fade(node: CanvasItem, fade_in: bool) -> void:
	create_tween().tween_property(node, "modulate:a", 1.0 if fade_in else 0.0, FADE_SECONDS)


## Story fades: to black (a faint, a cut) and back (coming to).
func _on_screen_fade_requested(to_black: bool, seconds: float) -> void:
	var target := 1.0 if to_black else 0.0
	if seconds <= 0.0:
		_blackout.modulate.a = target
		return
	create_tween().tween_property(_blackout, "modulate:a", target, seconds)


## Blurs the view (the rect over the 3D view, under the HUD's text) to
## `amount` over `seconds`; hidden while clear, so it costs nothing then.
func _on_screen_blur_requested(amount: float, seconds: float) -> void:
	var material := _blur.material as ShaderMaterial
	if _blur_tween and _blur_tween.is_valid():
		_blur_tween.kill()
	_blur.visible = true
	if seconds <= 0.0:
		material.set_shader_parameter(&"amount", amount)
		_blur.visible = amount > 0.0
		return
	var from: float = material.get_shader_parameter(&"amount")
	_blur_tween = create_tween()
	_blur_tween.tween_method(func(a: float) -> void: material.set_shader_parameter(&"amount", a), from, amount, seconds)
	if amount <= 0.0:
		_blur_tween.tween_callback(_blur.hide)
