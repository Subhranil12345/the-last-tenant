extends Control
## Esc menu. Runs while the tree is paused (process_mode = ALWAYS in the scene).

@onready var _resume_button: Button = %ResumeButton
@onready var _quit_button: Button = %QuitButton
@onready var _sensitivity_slider: HSlider = %SensitivitySlider
@onready var _volume_slider: HSlider = %VolumeSlider
@onready var _voice_volume_slider: HSlider = %VoiceVolumeSlider
@onready var _subtitles_check: CheckBox = %SubtitlesCheck
@onready var _invert_y_check: CheckBox = %InvertYCheck


func _ready() -> void:
	hide()
	_sensitivity_slider.value = Settings.mouse_sensitivity
	_volume_slider.value = Settings.master_volume
	_voice_volume_slider.value = Settings.voice_volume
	_subtitles_check.button_pressed = Settings.subtitles_enabled
	_invert_y_check.button_pressed = Settings.invert_y

	_resume_button.pressed.connect(close)
	_quit_button.pressed.connect(get_tree().quit)
	_sensitivity_slider.value_changed.connect(func(v: float) -> void: Settings.mouse_sensitivity = v)
	_volume_slider.value_changed.connect(func(v: float) -> void:
		Settings.master_volume = v
		Settings.apply())
	_voice_volume_slider.value_changed.connect(func(v: float) -> void:
		Settings.voice_volume = v
		Settings.apply())
	_subtitles_check.toggled.connect(func(on: bool) -> void: Settings.subtitles_enabled = on)
	_invert_y_check.toggled.connect(func(on: bool) -> void: Settings.invert_y = on)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Settings.save_settings()
