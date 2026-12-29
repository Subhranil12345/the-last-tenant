extends Node
## One saved game: the last checkpoint, written as he reaches it.
##
## Knows nothing of the story: a level writes a checkpoint (its id, a name for
## the place, GameState's flags and items) and, when the menu's Continue has
## asked for the save (continue_game), takes it as it enters the tree.
## Under res://tests/ nothing is saved unless the test gives it a `path` of its
## own: the suites run side by side, and none may touch a real save.

const PATH := "user://saved_game.json"
const VERSION := 1

var path: String = PATH
var enabled: bool = true
var _pending: Dictionary = {}


func _ready() -> void:
	enabled = not Settings.is_test_scene()


func has_save() -> bool:
	return not read().is_empty()


## The save, or {} when there is none that can be used: checkpoint, place,
## saved_at (local time, "2026-12-23 21:40:05"), flags, items.
func read() -> Dictionary:
	if not enabled:
		return {}
	for file: String in [path, path + ".new"]:                 # .new: the game died between write and rename
		var saved := _parse(file)
		if not saved.is_empty():
			return saved
	return {}


## Replaces the save with this checkpoint. Written beside it first, so a crash
## half way through never costs him the old one.
func write(checkpoint: StringName, place: String) -> bool:
	if not enabled:
		return false
	var progress := GameState.snapshot()
	var flags: Array[String] = []
	for flag: StringName in progress.flags:
		if progress.flags[flag]:
			flags.append(String(flag))
	var items: Array[String] = []
	for item: StringName in progress.items:
		items.append(String(item))
	var text := JSON.stringify({"version": VERSION, "checkpoint": String(checkpoint), "place": place,
		"night_seconds": GameState.night_seconds, "saved_at": Time.get_datetime_string_from_system(false, true),
		"flags": flags, "items": items}, "\t")
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		push_warning("Could not write the saved game: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(text)
	file.close()
	var error := DirAccess.rename_absolute(path + ".new", path)
	if error != OK:
		push_warning("Could not replace the saved game: %s" % error_string(error))
		return false
	Events.game_saved.emit()
	return true


func clear() -> void:
	_pending = {}
	if not enabled:
		return
	for file: String in [path, path + ".new"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


## The next level to load starts from the save. False if there is none.
func continue_game() -> bool:
	_pending = read()
	return not _pending.is_empty()


## The next level to load starts from its beginning.
func new_game() -> void:
	_pending = {}


## The level asks, once, what it should start from ({}: its beginning).
func take_pending() -> Dictionary:
	var saved := _pending
	_pending = {}
	return saved


func _parse(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if data.get("version") != float(VERSION) or not data.get("checkpoint") is String \
			or not data.get("flags") is Array or not data.get("items") is Array:
		return {}
	return {"checkpoint": StringName(data.checkpoint as String), "place": str(data.get("place", "")),
		"night_seconds": maxf(float(data.get("night_seconds", 0.0)), 0.0),
		"saved_at": str(data.get("saved_at", "")), "flags": _names(data.flags as Array), "items": _names(data.items as Array)}


func _names(values: Array) -> Array[StringName]:
	var names: Array[StringName] = []
	for value: Variant in values:
		names.append(StringName(str(value)))
	return names
