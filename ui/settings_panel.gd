class_name SettingsPanel
extends VBoxContainer
## The options, in the pause menu and the main menu alike: each control sets
## Settings at once; whoever shows the panel saves them when it closes.

@onready var _sensitivity: HSlider = %SensitivitySlider
@onready var _invert_y: CheckBox = %InvertYCheck
@onready var _volume: HSlider = %VolumeSlider
@onready var _voice_volume: HSlider = %VoiceVolumeSlider
@onready var _subtitles: CheckBox = %SubtitlesCheck
@onready var _fullscreen: CheckBox = %FullscreenCheck
@onready var _quality: OptionButton = %Quality
@onready var _resolution: OptionButton = %Resolution
@onready var _limit: OptionButton = %Limit
@onready var _vsync: CheckBox = %VSync


func _ready() -> void:
	for title: String in Settings.PRESETS:
		_quality.add_item(title)
	for percent: int in Settings.SCALES:
		_resolution.add_item("%d%%" % percent)
	for cap: int in Settings.LIMITS:
		_limit.add_item(str(cap) if cap else "Unlimited")
	_quality.item_selected.connect(func(index: int) -> void:
		Settings.set_quality(index)
		refresh())
	_resolution.item_selected.connect(func(index: int) -> void:
		Settings.resolution_percent = Settings.SCALES[index]
		Settings.apply_graphics())
	_limit.item_selected.connect(func(index: int) -> void:
		Settings.fps_limit = Settings.LIMITS[index]
		Settings.apply_frame_limit())
	_vsync.toggled.connect(func(on: bool) -> void:
		Settings.vsync = on
		Settings.apply_graphics())
	refresh()
	_sensitivity.value_changed.connect(func(v: float) -> void: Settings.mouse_sensitivity = v)
	_invert_y.toggled.connect(func(on: bool) -> void: Settings.invert_y = on)
	_volume.value_changed.connect(func(v: float) -> void:
		Settings.master_volume = v
		Settings.apply())
	_voice_volume.value_changed.connect(func(v: float) -> void:
		Settings.voice_volume = v
		Settings.apply())
	_subtitles.toggled.connect(func(on: bool) -> void: Settings.subtitles_enabled = on)
	_fullscreen.toggled.connect(func(on: bool) -> void:
		if on != Settings.fullscreen:
			Settings.toggle_fullscreen())
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			refresh())


## The controls as Settings has them now (F11 may have changed one).
func refresh() -> void:
	_sensitivity.set_value_no_signal(Settings.mouse_sensitivity)
	_invert_y.set_pressed_no_signal(Settings.invert_y)
	_volume.set_value_no_signal(Settings.master_volume)
	_voice_volume.set_value_no_signal(Settings.voice_volume)
	_subtitles.set_pressed_no_signal(Settings.subtitles_enabled)
	_fullscreen.set_pressed_no_signal(Settings.fullscreen)
	_quality.select(Settings.quality)
	_resolution.select(Settings.SCALES.find(Settings.resolution_percent))
	_limit.select(Settings.LIMITS.find(Settings.fps_limit))
	_vsync.set_pressed_no_signal(Settings.vsync)
