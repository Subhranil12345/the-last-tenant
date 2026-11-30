class_name InputHints
extends RefCounted
## Turns "{action}" placeholders into the key currently bound to that action,
## so prompts like "Hold {sprint} to sprint" stay correct if bindings change.

static var _placeholder := RegEx.create_from_string("\\{(\\w+)\\}")


## "Hold {sprint} to sprint" -> "Hold [Shift] to sprint"
static func format(text: String) -> String:
	var result := text
	for found in _placeholder.search_all(text):
		var action := StringName(found.get_string(1))
		if InputMap.has_action(action):
			result = result.replace(found.get_string(), "[%s]" % key_label(action))
	return result


## Human-readable label of the first keyboard/mouse binding for an action.
static func key_label(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			# Show the key as labelled on the player's layout (e.g. Z on AZERTY).
			# The headless server used by tests can't do that, so fall back.
			if DisplayServer.get_name() == "headless":
				return key_event.as_text_physical_keycode()
			var keycode := DisplayServer.keyboard_get_keycode_from_physical(key_event.physical_keycode)
			return OS.get_keycode_string(keycode)
		if event is InputEventMouseButton:
			return "Mouse %d" % (event as InputEventMouseButton).button_index
	return String(action)
