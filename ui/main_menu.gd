extends Control
## The main menu: Matsubara Heights at night from the road, 407's window lit.
## Now and then its light stutters out, and when it is back, whoever stood
## behind the curtain may not be there (tests/menu_pictures.tscn takes the
## three pictures from the level itself).
##
## Continue goes on from the last checkpoint (SaveGame); New game asks once
## more when that would cost him a save.

const LEVEL := "res://levels/part1/part1.tscn"
## How long the light holds between its stutters (s, from and to).
const HOLDS := Vector2(5.0, 13.0)
const FIGURE_CHANCE := 0.6
## The picture drifts closer by this much and back, once in DRIFT_SECONDS.
const DRIFT := 0.035
const DRIFT_SECONDS := 80.0

var starting := false
var _sure := false
var _time := 0.0

@onready var _picture: Control = $Picture
@onready var _figure: TextureRect = $Picture/Figure
@onready var _dark: TextureRect = $Picture/Dark
@onready var _continue: Button = %ContinueButton
@onready var _continue_from: Label = %ContinueFrom
@onready var _new_game: Button = %NewGameButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit: Button = %QuitButton
@onready var _settings: Control = %Settings
@onready var _black: ColorRect = $Black
@onready var _loading: Label = $Black/Loading
var _theme := AudioStreamPlayer.new()
@onready var _rain_sound: AudioStreamPlayer = $RainSound


func _enter_tree() -> void:
	get_tree().paused = false
	GameState.reset()


func _ready() -> void:
	UI.in_game(false)
	Voice.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(%Place as Label).text = "%s   %s" % [TextTable.ja(&"sign.building"), TextTable.en(&"sign.building")]
	var saved := SaveGame.read()
	_continue.visible = not saved.is_empty()
	_continue_from.visible = _continue.visible
	if _continue.visible:
		_continue_from.text = "%s,  %s" % [saved.place, (saved.saved_at as String).left(16)]
	_continue.pressed.connect(_go_on)
	_new_game.pressed.connect(_start_new)
	_new_game.focus_exited.connect(_unsure)
	_settings_button.pressed.connect(_show_settings.bind(true))
	(%SettingsBack as Button).pressed.connect(_show_settings.bind(false))
	_quit.pressed.connect(get_tree().quit)
	_settings.hide()
	_loading.hide()
	(_continue if _continue.visible else _new_game).grab_focus()
	create_tween().tween_property(_black, "modulate:a", 0.0, 1.2)
	_rain_sound.volume_db = -40.0
	_rain_sound.play()
	_theme.name = "MenuTheme"
	_theme.stream = preload("res://assets/audio/music/menu.ogg")
	_theme.bus = &"Music"
	_theme.volume_linear = 0.0
	add_child(_theme)
	_theme.play()
	create_tween().tween_property(_theme, "volume_linear", 0.42, 2.5)
	create_tween().tween_property(_rain_sound, "volume_db", -9.0, 2.5)
	_stutter()


func _exit_tree() -> void:
	UI.in_game(true)


func _process(delta: float) -> void:
	_time += delta
	_picture.pivot_offset = _picture.size * Vector2(0.65, 0.38)               # toward the lit window
	_picture.scale = Vector2.ONE * (1.0 + DRIFT * (0.5 - 0.5 * cos(TAU * _time / DRIFT_SECONDS)))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and _settings.visible:
		_show_settings(false)
		get_viewport().set_input_as_handled()


## 407's light: it holds, stutters, once in a while stays out for a breath.
func _stutter() -> void:
	while is_inside_tree():
		await _wait(randf_range(HOLDS.x, HOLDS.y))
		for blink in randi_range(2, 4):
			_dark.show()
			await _wait(randf_range(0.04, 0.13))
			_dark.hide()
			await _wait(randf_range(0.03, 0.2))
		_dark.show()
		_figure.visible = randf() < FIGURE_CHANCE
		await _wait(randf_range(0.1, 2.2))
		_dark.hide()


func _wait(seconds: float) -> void:
	var timer := Timer.new()                                # its own: it goes with the menu
	timer.one_shot = true
	add_child(timer)
	timer.start(seconds)
	await timer.timeout
	timer.queue_free()


func _show_settings(on: bool) -> void:
	_settings.visible = on
	_unsure()
	if on:
		(%SettingsBack as Button).grab_focus()
	else:
		Settings.save_settings()
		_settings_button.grab_focus()


func _go_on() -> void:
	if SaveGame.continue_game():
		_start()


func _start_new() -> void:
	if _continue.visible and not _sure:
		_sure = true
		_new_game.text = "Start over? This replaces your saved game"
		return
	SaveGame.new_game()
	_start()


## He looked at something else: the question is asked afresh next time.
func _unsure() -> void:
	_sure = false
	_new_game.text = "New game"


func _start() -> void:
	if starting:
		return
	starting = true
	_settings.hide()
	for button: Button in [_continue, _new_game, _settings_button, _quit]:
		button.disabled = true
	_black.mouse_filter = Control.MOUSE_FILTER_STOP
	ResourceLoader.load_threaded_request(LEVEL)
	create_tween().tween_property(_theme, "volume_linear", 0.0, 0.55)
	create_tween().tween_property(_rain_sound, "volume_db", -40.0, 0.8)
	var fade := create_tween()
	fade.tween_property(_black, "modulate:a", 1.0, 0.6)
	await fade.finished
	_loading.show()
	var progress := []
	while ResourceLoader.load_threaded_get_status(LEVEL, progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			_loading.text = "Loading  %d%%" % int(progress[0] * 100)
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(LEVEL) != ResourceLoader.THREAD_LOAD_LOADED:
		_loading.text = "Could not load game"
		await _wait(2.0)
		get_tree().reload_current_scene()
		return
	_loading.text = "Preparing scene…"
	await get_tree().process_frame
	get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(LEVEL) as PackedScene)
