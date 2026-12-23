extends Control
## In-game HUD. Purely reactive: it listens to Events and GameState and never
## reaches into gameplay nodes, so any level works with it.

const FADE_SECONDS := 0.35
const OBJECTIVE_VISIBLE_SECONDS := 5.0
const SPEAKER_COLOR := "#d9b27a"
## A key, drawn as a small keycap among the words (owner, 18 Dec 2026: the
## tutorial's lettering looked amateurish): its letters in Noto Sans JP on a
## faint plate. The plate is the label's highlight, padded round the letters
## (KEYCAP_PADDING) and kept off the words beside it by an en space each
## side (owner, 18 Dec 2026: the letters ran past their plates).
const KEYCAP := "\u2002[font=res://ui/theme/key_font.tres][font_size=18][bgcolor=#e9e2cf4a][color=#f6f1e4]%s[/color][/bgcolor][/font_size][/font]\u2002"
## The keycap plate's margin round its letters (pixels: across, up and down).
const KEYCAP_PADDING := Vector2i(6, 3)
static var _key := RegEx.create_from_string("\\[([^\\[\\]]+)\\]")

var _fades: Dictionary[CanvasItem, Tween] = {}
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
@onready var _interaction_prompt: RichTextLabel = $InteractionPrompt
@onready var _subtitles: RichTextLabel = $Subtitles
@onready var _tutorial: RichTextLabel = $Tutorial
@onready var _objective: Label = $Objective
## The objectives as a checklist, top right (ui/objective_list.gd).
var objectives: ObjectiveList
@onready var _inspect_info: Control = $InspectInfo
@onready var _inspect_name: Label = $InspectInfo/Name
@onready var _inspect_description: Label = $InspectInfo/Description
@onready var _inspect_hint: Label = $InspectInfo/Hint
## Soft plates behind the subtitles, the prompt and an inspected item's words
## (TextPlate: a cold playtest, 18 Dec 2026, could not read them over bright
## walls or in the dark).
var plates: Array[TextPlate] = []
## What a sign or graffiti he looks at says, in Japanese and English (owner, 18
## Dec 2026: "give subtitles for the japanese texts"): under the prompt, on
## its own plate (player/sign_reader.gd sends it).
var sign_reading: RichTextLabel
const SIGN_JA_FONT := "res://ui/theme/key_font.tres"
const SIGN_COLOR := "#e8dcc0"
## The lens over the 3D view (ui/lens.gdshader: grain and vignette), under the
## HUD's words; off while the camcorder's viewfinder is up (it has its own).
var lens: ColorRect
const LENS := preload("res://ui/lens.gdshader")
## Its vignette at rest (the shader's own), and how much further a hard heartbeat brings it.
const LENS_VIGNETTE := 0.3
const PULSE := 0.34
var _pulse: Tween
## "Saved", low on the right, for a moment after a checkpoint (Events.game_saved).
var saved_notice: Label
const SAVED_SECONDS := 2.2
var _saved_tween: Tween
## A cutscene's bars, over and under the picture (Events.letterbox_requested):
## under the words. The checklist and the crosshair go while they are there.
var letterbox: Array[ColorRect] = []
const LETTERBOX_HEIGHT := 0.115
var _letterbox_tween: Tween
var _cutscene: bool = false


func _ready() -> void:
	# The flooded room's noise meter, low on the left (ui/noise_meter.gd).
	var meter := NoiseMeter.new()
	meter.name = "NoiseMeter"
	add_child(meter)
	meter.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	meter.offset_left = 48.0
	meter.offset_top = -96.0
	meter.offset_right = 48.0 + meter.custom_minimum_size.x
	meter.offset_bottom = -96.0 + meter.custom_minimum_size.y
	meter.z_index = 1                          # over the lens's vignette
	for node: CanvasItem in [_interaction_prompt, _subtitles, _tutorial, _objective, _inspect_info]:
		node.modulate.a = 0.0
	_blackout.modulate.a = 0.0
	lens = ColorRect.new()
	lens.name = "Lens"
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lens_material := ShaderMaterial.new()
	lens_material.shader = LENS
	lens.material = lens_material
	add_child(lens)
	move_child(lens, _blur.get_index() + 1)                # over the fear blur, under the black and the words
	sign_reading = _make_sign_reading()
	for text: Control in [_subtitles, _interaction_prompt, _inspect_info, sign_reading]:
		plates.append(TextPlate.behind(text))
	for keyed: RichTextLabel in [_interaction_prompt, _tutorial]:
		keyed.add_theme_constant_override(&"text_highlight_h_padding", KEYCAP_PADDING.x)
		keyed.add_theme_constant_override(&"text_highlight_v_padding", KEYCAP_PADDING.y)
	Events.screen_fade_requested.connect(_on_screen_fade_requested)
	Events.screen_blur_requested.connect(_on_screen_blur_requested)
	for low in [false, true]:
		var bar := ColorRect.new()
		bar.name = "LetterboxLow" if low else "LetterboxHigh"
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		move_child(bar, _blackout.get_index())
		letterbox.append(bar)
	_set_letterbox(0.0)
	Events.letterbox_requested.connect(_on_letterbox_requested)
	Events.heart_beat.connect(_on_heart_beat)
	Events.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	Events.subtitle_shown.connect(_on_subtitle_shown)
	Events.subtitles_cleared.connect(_on_subtitles_cleared)
	Events.tutorial_prompt_shown.connect(_on_tutorial_prompt_shown)
	Events.tutorial_prompt_hidden.connect(_fade.bind(_tutorial, false))
	Events.inspect_started.connect(_on_inspect_started)
	Events.inspect_ended.connect(_on_inspect_ended)
	Events.sign_read.connect(_on_sign_read)
	saved_notice = _make_saved_notice()
	Events.game_saved.connect(_on_game_saved)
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


## Nothing left of the last level's words, black or blur (leaving for the menu).
func clear() -> void:
	_tutorial_token += 1
	_subtitle_token += 1
	_objective_token += 1
	for tween: Tween in _fades.values():
		tween.kill()
	_fades.clear()
	for node: CanvasItem in [_interaction_prompt, _subtitles, _tutorial, _objective, _inspect_info, sign_reading,
			_blackout, saved_notice]:
		node.modulate.a = 0.0
	if _blur_tween:
		_blur_tween.kill()
	_blur.visible = false
	_cutscene = false
	if _letterbox_tween:
		_letterbox_tween.kill()
	_set_letterbox(0.0)
	objectives.modulate.a = 1.0
	(_blur.material as ShaderMaterial).set_shader_parameter(&"amount", 0.0)
	Events.noise_meter_changed.emit(0.0, 0.0, false)
	objectives.clear()
	_inspecting = false
	_camcorder_up = false
	_playback = false
	_crosshair.scale = Vector2.ONE
	_show_crosshair()


func _make_saved_notice() -> Label:
	var label := Label.new()
	label.name = "SavedNotice"
	label.text = "Saved"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", 20)
	label.add_theme_color_override(&"font_color", Color(0.82, 0.79, 0.71))
	label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	label.offset_left = -256.0
	label.offset_right = -56.0
	label.offset_top = -84.0
	label.offset_bottom = -52.0
	label.modulate.a = 0.0
	add_child(label)
	return label


func _on_game_saved() -> void:
	if _saved_tween:
		_saved_tween.kill()
	_saved_tween = create_tween()
	_saved_tween.tween_property(saved_notice, "modulate:a", 1.0, FADE_SECONDS)
	_saved_tween.tween_interval(SAVED_SECONDS)
	_saved_tween.tween_property(saved_notice, "modulate:a", 0.0, 0.8)


func _on_interaction_prompt_changed(text: String) -> void:
	if text.is_empty():
		_fade(_interaction_prompt, false)
		_crosshair.scale = Vector2.ONE
		return
	_interaction_prompt.text = "[center]%s[/center]" % rich("%s   %s" % [InputHints.format("{interact}"), text])
	_fade(_interaction_prompt, true)
	_crosshair.scale = Vector2.ONE * 1.8


func _on_subtitle_shown(speaker: String, text: String, duration: float) -> void:
	# A caption is written in square brackets: shown as itself, never read as
	# markup (it showed a stray "[/center]").
	var words := text.replace("[", "[lb]")
	var line := words if speaker.is_empty() else "[color=%s]%s:[/color] %s" % [SPEAKER_COLOR, speaker.replace("[", "[lb]"), words]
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
	_tutorial.text = "[center]%s[/center]" % rich(InputHints.format(text))
	_fade(_tutorial, true)
	_tutorial_token += 1
	var token := _tutorial_token
	if duration > 0.0:
		await get_tree().create_timer(duration, false).timeout
		if token == _tutorial_token:
			_fade(_tutorial, false)


## `text` for a RichTextLabel: every "[key]" InputHints made drawn as a
## keycap, any other bracket shown as itself.
static func rich(text: String) -> String:
	var out := ""
	var at := 0
	for found in _key.search_all(text):
		out += text.substr(at, found.get_start() - at).replace("[", "[lb]")
		out += KEYCAP % found.get_string(1).replace("[", "[lb]")
		at = found.get_end()
	return out + text.substr(at).replace("[", "[lb]")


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


func _make_sign_reading() -> RichTextLabel:
	var label := RichTextLabel.new()
	label.name = "SignReading"
	label.bbcode_enabled = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.offset_left = -560.0
	label.offset_right = 560.0
	label.offset_top = 86.0
	label.offset_bottom = 128.0
	label.add_theme_font_override(&"normal_font", _interaction_prompt.get_theme_font(&"normal_font"))
	label.add_theme_font_size_override(&"normal_font_size", 21)
	label.add_theme_color_override(&"default_color", Color(SIGN_COLOR))
	label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override(&"shadow_offset_y", 2)
	label.add_theme_constant_override(&"shadow_outline_size", 8)
	label.modulate.a = 0.0
	add_child(label)
	move_child(label, _subtitles.get_index())
	return label


## A sign's words, Japanese then English ("": he looked away).
func _on_sign_read(japanese: String, english: String) -> void:
	if english.is_empty() or not Settings.subtitles_enabled:
		_fade(sign_reading, false)
		return
	sign_reading.text = "[center][font=%s][color=#b9ae96]%s[/color][/font]   %s[/center]" % [SIGN_JA_FONT,
		japanese.replace("\n", " ").replace("[", "[lb]"), english.replace("\n", " ").replace("[", "[lb]")]
	_fade(sign_reading, true)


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


## The dark comes in from the edges of his sight with each beat, and lets go.
func _on_heart_beat(strength: float) -> void:
	if _pulse and _pulse.is_valid():
		_pulse.kill()
	var glass := lens.material as ShaderMaterial
	var rest := LENS_VIGNETTE + 0.16 * strength
	_pulse = create_tween()
	var close := func(amount: float) -> void: glass.set_shader_parameter(&"vignette", amount)
	_pulse.tween_method(close, rest, rest + PULSE * strength, 0.07)
	_pulse.tween_method(close, rest + PULSE * strength, rest, 0.28)
	_pulse.tween_method(close, rest, LENS_VIGNETTE, 1.6)


## The viewfinder has its own centre mark.
func _on_camcorder_raised(raised: bool) -> void:
	_camcorder_up = raised
	_show_crosshair()


func _on_camcorder_playback(open: bool) -> void:
	_playback = open
	_show_crosshair()


func _show_crosshair() -> void:
	_crosshair.visible = not _inspecting and not _camcorder_up and not _playback
	if lens:
		lens.visible = not _camcorder_up and not _playback


func _fade(node: CanvasItem, fade_in: bool) -> void:
	_fade_to(node, 1.0 if fade_in else 0.0, FADE_SECONDS)


## One fade at a time on each: a new one takes over from the last.
func _fade_to(node: CanvasItem, alpha: float, seconds: float) -> void:
	if _fades.has(node):
		_fades[node].kill()
	var tween := create_tween()
	tween.tween_property(node, "modulate:a", alpha, seconds)
	_fades[node] = tween


## Story fades: to black (a faint, a cut) and back (coming to).
func _on_screen_fade_requested(to_black: bool, seconds: float) -> void:
	var target := 1.0 if to_black else 0.0
	if seconds <= 0.0:
		if _fades.has(_blackout):
			_fades[_blackout].kill()
		_blackout.modulate.a = target
		return
	_fade_to(_blackout, target, seconds)


func _on_letterbox_requested(shown: bool, seconds: float) -> void:
	_cutscene = shown
	_fade(objectives, not shown)
	if _letterbox_tween and _letterbox_tween.is_valid():
		_letterbox_tween.kill()
	_letterbox_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_letterbox_tween.tween_method(_set_letterbox, letterbox[0].anchor_bottom / LETTERBOX_HEIGHT, 1.0 if shown else 0.0,
			maxf(seconds, 0.01))


## How far the bars are in (0 out of the picture, 1 all the way).
func _set_letterbox(amount: float) -> void:
	for i in letterbox.size():
		var bar := letterbox[i]
		bar.set_anchors_preset(Control.PRESET_FULL_RECT)
		if i == 0:
			bar.anchor_bottom = LETTERBOX_HEIGHT * amount
		else:
			bar.anchor_top = 1.0 - LETTERBOX_HEIGHT * amount
		bar.offset_left = 0.0
		bar.offset_right = 0.0
		bar.offset_top = 0.0
		bar.offset_bottom = 0.0
		bar.visible = amount > 0.0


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
