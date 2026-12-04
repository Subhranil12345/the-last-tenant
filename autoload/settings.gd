extends Node
## Player-facing options, persisted to user://settings.cfg.

signal changed

const SAVE_PATH := "user://settings.cfg"

## Multiplier on Player.base_look_sensitivity.
var mouse_sensitivity: float = 1.0
var invert_y: bool = false
## Linear 0..1 volume for the Master bus.
var master_volume: float = 0.8
## Linear 0..1 volume for the spoken lines (the Voice bus; VoiceDistant sends into it).
var voice_volume: float = 1.0
var subtitles_enabled: bool = true


func _ready() -> void:
	load_settings()
	apply()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
	invert_y = bool(cfg.get_value("controls", "invert_y", invert_y))
	master_volume = float(cfg.get_value("audio", "master_volume", master_volume))
	voice_volume = float(cfg.get_value("audio", "voice_volume", voice_volume))
	subtitles_enabled = bool(cfg.get_value("accessibility", "subtitles", subtitles_enabled))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "voice_volume", voice_volume)
	cfg.set_value("accessibility", "subtitles", subtitles_enabled)
	cfg.save(SAVE_PATH)


## Pushes the current values to the engine and notifies listeners.
func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(master_volume))
	var voice_bus := AudioServer.get_bus_index(&"Voice")
	if voice_bus >= 0:
		AudioServer.set_bus_volume_db(voice_bus, linear_to_db(voice_volume))
	changed.emit()
