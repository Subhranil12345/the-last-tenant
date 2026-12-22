extends Node
## The main menu, its settings and the pause menu, and the game as Continue
## brings it back at four checkpoints, as he sees them:
##
##   Godot_console.exe --path . res://tests/menu_captures.tscn -- --stage=<name>
##
## Writes docs/snapshots/menu/<stage>/. It renders, so it needs a window.

const MENU := preload("res://ui/main_menu.tscn")
const LEVEL := preload("res://levels/part1/part1.tscn")
const CONTINUED: Array[StringName] = [&"corridor_2_clear", &"water_from_above", &"stairs_freed", &"occupant_hunt_survived"]

var _out := "res://docs/snapshots/menu/latest/"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_out = "res://docs/snapshots/menu/%s/" % arg.trim_prefix("--stage=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var menu := MENU.instantiate()
	add_child(menu)
	await _take("menu_no_save", 2.5)
	menu.free()
	SaveGame.path = "user://test_menu_captures.json"
	SaveGame.enabled = true
	SaveGame.write(&"stairs_freed", "3F, the stair breaker")
	menu = MENU.instantiate()
	add_child(menu)
	await _take("menu_continue", 2.5)
	(menu.get_node("%NewGameButton") as Button).grab_focus()
	(menu.get_node("%NewGameButton") as Button).pressed.emit()
	await _take("menu_start_over", 0.5)
	(menu.get_node("%SettingsButton") as Button).pressed.emit()
	await _take("menu_settings", 0.5)
	(menu.get_node("Picture/Dark") as Control).show()
	await _take("menu_dark", 0.1)
	menu.free()
	var pause := UI.get_node("PauseMenu")
	pause.open()
	await _take("pause", 0.5)
	pause.close()
	UI.in_game(true)
	for flag in CONTINUED:
		SavedGames.go_on_from(flag)
		var level := LEVEL.instantiate()
		add_child(level)
		await _take("continued_" + flag, 2.6)
		level.free()
	SaveGame.clear()
	get_tree().quit()


func _take(file: String, after: float) -> void:
	await get_tree().create_timer(after).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out + file + ".png")
	print("  wrote ", file)
