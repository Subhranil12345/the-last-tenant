extends TestSuite
## The main menu and the way round: menu, a game, the pause menu, the menu
## again, Continue; with the real scenes, changed as the game changes them.
##
##   Godot_console.exe --headless --path . res://tests/menu_test.tscn

const MENU := "res://ui/main_menu.tscn"

@onready var _hud := get_node("/root/UI/HUD") as Control
@onready var _pause := get_node("/root/UI/PauseMenu") as Control


func _ready() -> void:
	SaveGame.path = "user://test_menu_%d.json" % OS.get_process_id()
	SaveGame.enabled = true
	SaveGame.clear()
	check(ProjectSettings.get_setting("application/run/main_scene") == MENU, "the game opens on the main menu")
	# The scenes change under it: this suite stays, another node is the "current" one.
	var stage := Node.new()
	get_tree().root.add_child.call_deferred(stage)
	await get_tree().process_frame
	get_tree().current_scene = stage
	get_tree().change_scene_to_file(MENU)
	await _changed("MainMenu")
	await _without_a_save()
	await _into_the_game()
	await _pause_and_leave()
	await _with_a_save()
	SaveGame.clear()
	finish()


func _changed(scene: String, limit: float = 60.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if get_tree().current_scene and get_tree().current_scene.name == scene:
			await frames(3)
			return true
	return check(false, "%s opened" % scene)


func _menu_button(button: String) -> Button:
	return get_tree().current_scene.get_node("%" + button) as Button


func _without_a_save() -> void:
	section("The main menu, no save")
	var menu := get_tree().current_scene
	check(not _hud.visible and not _pause.visible and not _pause.is_processing_unhandled_input(), "no HUD, and Esc opens no pause menu")
	check(not _menu_button("ContinueButton").visible and _menu_button("NewGameButton").has_focus(),
		"nothing to go on from: no Continue, New game is picked")
	check((menu.get_node("%Place") as Label).text.begins_with("松原ハイツ"), "the building's name, in Japanese")
	var theme := menu.get_node("MenuTheme") as AudioStreamPlayer
	check(theme.playing and theme.bus == &"Music" and theme.stream.loop, "the menu theme loops on Music")
	var settings := menu.get_node("%Settings") as Control
	_menu_button("SettingsButton").pressed.emit()
	var had := Settings.mouse_sensitivity
	var slider := settings.find_child("SensitivitySlider", true, false) as HSlider
	check(settings.visible and is_equal_approx(slider.value, had), "Settings opens, as they are")
	slider.value = 1.7
	check(is_equal_approx(Settings.mouse_sensitivity, 1.7), "a control sets the option at once")
	slider.value = had
	var quality := settings.find_child("Quality", true, false) as OptionButton
	var previous := Settings.quality
	var scale := Settings.resolution_percent
	quality.item_selected.emit(Settings.Quality.LOW)
	check(Settings.resolution_percent == 67 and get_viewport().msaa_3d == Viewport.MSAA_DISABLED, "Low reduces resolution and MSAA")
	quality.item_selected.emit(previous)
	Settings.resolution_percent = scale
	Settings.apply_graphics()
	await frames(2)
	check(settings.size.y <= get_viewport().get_visible_rect().size.y, "the settings fit on screen")
	_menu_button("SettingsBack").pressed.emit()
	check(not settings.visible and _menu_button("SettingsButton").has_focus(), "Back closes it")
	var bright := (menu.get_node("Picture/Dark") as Control)
	check(bright.texture != null and not bright.visible and (menu.get_node("Picture/Figure") as TextureRect).texture != null,
		"407's window is lit, someone at the curtain")


func _into_the_game() -> void:
	section("New game")
	_menu_button("NewGameButton").pressed.emit()
	if not await _changed("Part1"):
		return
	var level := get_tree().current_scene
	GameState.night_seconds = 310.0
	var start := (level.get_node("Street/PlayerStart") as Node3D).global_position
	check((level.get_node("Player") as Node3D).global_position.distance_to(start) < 0.3 and (level.get_node("Arrival") as Arrival).has_started,
		"he starts on the street, the arrival playing")
	check(_hud.visible and _pause.is_processing_unhandled_input(), "the HUD is back, and Esc pauses")
	check(not SaveGame.has_save(), "nothing is saved before the first checkpoint")
	GameState.set_flag(StoryFlags.GATE_ENTERED)
	GameState.set_flag(StoryFlags.LOBBY_ENTERED)
	await frames(3)
	var notice := _hud.get_node("SavedNotice") as Label
	await seconds(0.5)
	check(SaveGame.read().get("checkpoint") == StoryFlags.LOBBY_ENTERED and notice.modulate.a > 0.9, "in the lobby it saves, and says so")
	await seconds(3.5)
	check(notice.modulate.a < 0.01, "\"Saved\" goes again")


func _pause_and_leave() -> void:
	section("The pause menu")
	_pause.call(&"open")
	check(Engine.max_fps == 30, "pause limits rendering")
	var menu_quality := _pause.find_child("Quality", true, false) as OptionButton
	var menu_scale := _pause.find_child("Resolution", true, false) as OptionButton
	var menu_cap := _pause.find_child("Limit", true, false) as OptionButton
	var env := (get_tree().current_scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	var quality := Settings.quality
	var scale := Settings.resolution_percent
	var cap := Settings.fps_limit
	menu_quality.item_selected.emit(Settings.Quality.LOW)
	check(not env.ssr_enabled and not env.ssao_enabled and env.volumetric_fog_enabled, "Low keeps the story fog")
	menu_quality.item_selected.emit(Settings.Quality.ULTRA)
	check(env.ssr_enabled and env.ssao_enabled and get_viewport().msaa_3d == Viewport.MSAA_4X, "Ultra restores full effects")
	menu_scale.item_selected.emit(Settings.SCALES.find(75))
	menu_cap.item_selected.emit(Settings.LIMITS.find(60))
	check(is_equal_approx(get_viewport().scaling_3d_scale, 0.75) and Engine.max_fps == 30, "custom scaling and pause cap")
	Settings.save_settings()
	Settings.fps_limit = 0
	Settings.resolution_percent = 100
	Settings.load_settings()
	check(Settings.fps_limit == 60 and Settings.resolution_percent == 75, "custom graphics choices survive reload")
	menu_quality.item_selected.emit(quality)
	menu_scale.item_selected.emit(Settings.SCALES.find(scale))
	menu_cap.item_selected.emit(Settings.LIMITS.find(cap))
	check(get_tree().paused and (_pause.get_node("%SavedLabel") as Label).text == "Last saved: The lobby",
		"it says where he would go on from")
	Events.subtitle_shown.emit("", "[left over]", 0.0)
	Events.screen_fade_requested.emit(true, 0.0)
	(_pause.get_node("%MenuButton") as Button).pressed.emit()
	if not await _changed("MainMenu"):
		return
	await seconds(0.6)
	check(Engine.max_fps == Settings.fps_limit, "leaving pause restores frame rate")
	check(not get_tree().paused and not _hud.visible and not _pause.visible, "Quit to main menu: the menu, not paused")
	check((_hud.get_node("Subtitles") as CanvasItem).modulate.a == 0.0 and (_hud.get_node("Blackout") as CanvasItem).modulate.a == 0.0
		and (_hud.get(&"objectives") as ObjectiveList).rows().is_empty() and GameState.snapshot().flags.is_empty(),
		"nothing of that game is left on the HUD or in the story's flags")


func _with_a_save() -> void:
	section("The main menu, with a save")
	var from := get_tree().current_scene.get_node("%ContinueFrom") as Label
	check(_menu_button("ContinueButton").visible and _menu_button("ContinueButton").has_focus() and from.text.begins_with("The lobby,"),
		"Continue is picked, and says from where: %s" % from.text)
	var new_game := _menu_button("NewGameButton")
	new_game.grab_focus()
	new_game.pressed.emit()
	await frames(2)
	check(new_game.text.contains("replaces your saved game") and get_tree().current_scene.name == "MainMenu" and SaveGame.has_save(),
		"New game asks first: %s" % new_game.text)
	_menu_button("ContinueButton").grab_focus()
	check(new_game.text == "New game", "looking away takes the question back")
	new_game.pressed.emit()
	_menu_button("SettingsButton").pressed.emit()
	check(new_game.text == "New game", "so does opening Settings")
	var box := get_tree().current_scene.find_child("InvertYCheck", true, false) as CheckBox
	check(box.get_theme_icon("unchecked").resource_path.ends_with("box_empty.svg"), "an empty tick box can be seen (its own icon)")
	_menu_button("SettingsBack").pressed.emit()
	_menu_button("ContinueButton").pressed.emit()
	if not await _changed("Part1"):
		return
	var level := get_tree().current_scene
	check(GameState.night_seconds >= 310.0, "Continue restores the time on the phone")
	check((level.get_node("Player") as Node3D).global_position.distance_to(Checkpoints.TABLE[0].at as Vector3) < 0.3
		and GameState.objective == Checkpoints.TABLE[0].objective, "Continue: he is in the lobby, with its objective")
	get_tree().change_scene_to_file(MENU)
	await _changed("MainMenu")
