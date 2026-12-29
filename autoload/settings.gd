extends Node
## Player-facing options, persisted to user://settings.cfg.

signal changed
signal graphics_changed

enum Quality { LOW, MEDIUM, HIGH, ULTRA }
const PRESETS := ["Low", "Medium", "High", "Ultra"]
const SCALES := [50, 67, 75, 85, 100]
const LIMITS := [30, 45, 60, 90, 120, 144, 0]
var quality := Quality.HIGH
var resolution_percent := 100
var fps_limit := 0
var vsync := true

const SAVE_PATH := "user://settings.cfg"

## Multiplier on Player.base_look_sensitivity.
var mouse_sensitivity: float = 1.0
var invert_y: bool = false
## Linear 0..1 volume for the Master bus.
var master_volume: float = 0.8
## Linear 0..1 volume for the spoken lines (the Voice bus; VoiceDistant sends into it).
var voice_volume: float = 1.0
var subtitles_enabled: bool = true
## The game fills the screen (owner, 11 Dec 2026: "make this full screen
## mode"); F11 or Alt+Enter (toggle_fullscreen) switches, and it is saved.
## Test scenes (res://tests/) stay in their window, at the size they are given.
var fullscreen: bool = true


func _ready() -> void:
	load_settings()
	apply_graphics()
	apply()
	_apply_window()                     # now, before the level loads (it takes seconds)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()


## Switches between full screen and a window, and saves it.
func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	save_settings()
	_apply_window()


## Full screen (borderless) or a window. The window is made full screen
## (project.godot display/window/size/mode), so the game never shows a window
## first; a player who chose a window gets it once the level has loaded. A
## test scene always runs in a window at the size it was given (--resolution,
## the captures are compared at it). Run from the editor with the game
## embedded, the editor decides (the Game tab's menu: untick "Embed Game on
## Next Play" to get a window of its own).
func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var test := is_test_scene()
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen and not test else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() == mode:
		return
	DisplayServer.window_set_mode(mode)
	if mode == DisplayServer.WINDOW_MODE_WINDOWED:
		var size := _asked_size()
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


## The window size asked for on the command line (--resolution WxH), or the
## project's windowed size.
func _asked_size() -> Vector2i:
	var args := OS.get_cmdline_args()
	var at := args.find("--resolution")
	if at >= 0 and at + 1 < args.size():
		var parts := args[at + 1].split("x")
		if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			return Vector2i(parts[0].to_int(), parts[1].to_int())
	return Vector2i(ProjectSettings.get_setting("display/window/size/window_width_override", 1600),
		ProjectSettings.get_setting("display/window/size/window_height_override", 900))


## A scene under res://tests/ is being run: named on the command line (as
## run_tests.py, the capture commands and the editor's Run Current Scene do),
## or already current.
func is_test_scene() -> bool:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			return true
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path.begins_with("res://tests/")


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
	invert_y = bool(cfg.get_value("controls", "invert_y", invert_y))
	master_volume = float(cfg.get_value("audio", "master_volume", master_volume))
	voice_volume = float(cfg.get_value("audio", "voice_volume", voice_volume))
	subtitles_enabled = bool(cfg.get_value("accessibility", "subtitles", subtitles_enabled))
	fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))

	quality = clampi(int(cfg.get_value("display", "quality", quality)), 0, Quality.ULTRA) as Quality
	var scale := int(cfg.get_value("display", "scale", 100))
	resolution_percent = scale if scale in SCALES else 100
	var cap := int(cfg.get_value("display", "fps_limit", 0))
	fps_limit = cap if cap in LIMITS else 0
	vsync = bool(cfg.get_value("display", "vsync", true))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "voice_volume", voice_volume)
	cfg.set_value("accessibility", "subtitles", subtitles_enabled)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "quality", quality)
	cfg.set_value("display", "scale", resolution_percent)
	cfg.set_value("display", "fps_limit", fps_limit)
	cfg.set_value("display", "vsync", vsync)
	cfg.save(SAVE_PATH)


## Pushes the current values to the engine and notifies listeners.
func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(master_volume))
	var voice_bus := AudioServer.get_bus_index(&"Voice")
	if voice_bus >= 0:
		AudioServer.set_bus_volume_db(voice_bus, linear_to_db(voice_volume))
	changed.emit()


func set_quality(index: int) -> void:
	quality = index as Quality
	resolution_percent = [67, 85, 100, 100][quality]
	apply_graphics()


func apply_frame_limit() -> void:
	Engine.max_fps = 30 if get_tree().paused else fps_limit


func apply_graphics() -> void:
	var view := get_viewport()
	view.scaling_3d_scale = resolution_percent / 100.0
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality < Quality.HIGH else Viewport.SCREEN_SPACE_AA_DISABLED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	apply_frame_limit()
	graphics_changed.emit()
