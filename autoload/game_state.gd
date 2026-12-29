extends Node
## Story progress for the current playthrough: flags, objective and items.
##
## Anything that decides "what happens next" reads from here, so a saved game
## (SaveGame) is this node's flags and items. Use StoryFlags constants for flag
## names in code.

signal flag_changed(flag: StringName, value: bool)
signal objective_changed(text: String)
signal objective_failed(text: String)
signal item_added(item_id: StringName)

var night_seconds := 0.0
var objective: String = ""

var _flags: Dictionary[StringName, bool] = {}
var _items: Array[StringName] = []


func set_flag(flag: StringName, value: bool = true) -> void:
	if has_flag(flag) == value:
		return
	_flags[flag] = value
	flag_changed.emit(flag, value)


func has_flag(flag: StringName) -> bool:
	return _flags.get(flag, false)


func has_all_flags(flags: Array[StringName]) -> bool:
	for flag in flags:
		if not has_flag(flag):
			return false
	return true


func has_any_flag(flags: Array[StringName]) -> bool:
	for flag in flags:
		if has_flag(flag):
			return true
	return false


func set_objective(text: String) -> void:
	if text == objective:
		return
	objective = text
	objective_changed.emit(text)


## Marks the active objective as failed instead of completing it.
func fail_objective(text: String) -> void:
	if objective != text:
		return
	objective = ""
	objective_failed.emit(text)
	objective_changed.emit("")


func add_item(item_id: StringName) -> void:
	if item_id in _items:
		return
	_items.append(item_id)
	item_added.emit(item_id)


## Takes an item away again (a checkpoint restart puts it back where it was).
func remove_item(item_id: StringName) -> void:
	_items.erase(item_id)


func has_item(item_id: StringName) -> bool:
	return item_id in _items


## Read-only copy of all progress (tests compare these; SaveGame writes it).
func snapshot() -> Dictionary:
	return {"flags": _flags.duplicate(), "items": _items.duplicate(), "objective": objective}


## Puts saved progress back, without a signal: nothing is happening now, it
## happened before. The level does this before its nodes are ready, so that they
## find the flags set.
func restore(flags: Array[StringName], items: Array[StringName]) -> void:
	_flags.clear()
	for flag in flags:
		_flags[flag] = true
	_items.assign(items)


## Clears all progress. Called when a level/chapter starts fresh.
func reset() -> void:
	night_seconds = 0.0
	_flags.clear()
	_items.clear()
	set_objective("")
