extends Control
## Esc menu. Runs while the tree is paused (process_mode = ALWAYS in the scene).

const MAIN_MENU := "res://ui/main_menu.tscn"

@onready var _saved_label: Label = %SavedLabel
@onready var _resume_button: Button = %ResumeButton
@onready var _menu_button: Button = %MenuButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	hide()
	_resume_button.pressed.connect(close)
	_menu_button.pressed.connect(_to_main_menu)
	_quit_button.pressed.connect(func() -> void:
		Settings.save_settings()
		get_tree().quit())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	# Leaving costs him what he did since: he sees from where he would go on.
	var saved := SaveGame.read()
	_saved_label.text = "Not saved yet" if saved.is_empty() else "Last saved: %s" % saved.place
	show()
	get_tree().paused = true
	Settings.apply_frame_limit()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false
	Settings.apply_frame_limit()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Settings.save_settings()


func _to_main_menu() -> void:
	close()
	get_tree().change_scene_to_file(MAIN_MENU)
