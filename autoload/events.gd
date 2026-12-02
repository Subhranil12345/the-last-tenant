extends Node
## Global signal bus.
##
## Systems emit and listen here so they don't need direct references to each
## other (e.g. a Door asking for camera shake, or the Interactor updating the
## HUD prompt). Keep this list short: only events that genuinely cross system
## boundaries belong here. Story progress lives in GameState, not here.

@warning_ignore_start("unused_signal")

# --- Presentation / HUD ---
signal subtitle_shown(speaker: String, text: String, duration: float)
signal subtitles_cleared
signal tutorial_prompt_shown(text: String, duration: float)
signal tutorial_prompt_hidden
signal interaction_prompt_changed(text: String)
signal inspect_started(item: ItemData)
signal inspect_ended(item: ItemData)

# --- Player feedback ---
signal camera_shake_requested(trauma: float)
## Stutter the phone torch for `duration` seconds (only if it is on).
signal flashlight_flicker_requested(duration: float)
