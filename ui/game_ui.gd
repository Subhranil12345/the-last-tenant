extends CanvasLayer
## The game's UI over every level (autoload UI): the HUD and the pause menu.
## The main menu has neither: it says so, and leaves a clean HUD for the level
## that comes next.

@onready var hud: Control = $HUD
@onready var pause_menu: Control = $PauseMenu


## In a level (true), or in the main menu.
func in_game(playing: bool) -> void:
	hud.visible = playing
	pause_menu.set_process_unhandled_input(playing)
	if not playing:
		pause_menu.hide()
		hud.call(&"clear")
