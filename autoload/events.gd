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
## He is reading a sign or graffiti: its words in Japanese and English (both
## empty: he has looked away). player/sign_reader.gd.
signal sign_read(japanese: String, english: String)
## A checkpoint was saved (SaveGame): the HUD says so, briefly.
signal game_saved

# --- Player feedback ---
signal camera_shake_requested(trauma: float)
## Stutter the phone torch for `duration` seconds (only if it is on).
signal flashlight_flicker_requested(duration: float)
## Fade the whole screen to black (true) or back (false) over `seconds` (0 = cut).
signal screen_fade_requested(to_black: bool, seconds: float)
## Blur the view (fear, panic: it swims, doubles and darkens at the edges with
## the heartbeat) to `amount` (0 = clear, 1 = barely see) over `seconds`.
signal screen_blur_requested(amount: float, seconds: float)
## Bars over and under the picture while the game shows him something (InvestigationBeat.cutscene()).
signal letterbox_requested(shown: bool, seconds: float)
## His heart beats, this hard (0..1): the dark closes in round his sight with it.
signal heart_beat(strength: float)
## The camcorder came up to his eye (true) or down (false): the HUD suspends
## its lens effect under the viewfinder (player/camcorder/camcorder.gd).
signal camcorder_raised(raised: bool)
## The camcorder's playback opened (true) or closed: the HUD suspends its lens effect.
signal camcorder_playback(open: bool)
## The flooded room's noise meter (levels/part1/matsubara/mannequin_hunt.gd):
## how near his noise is to waking a mannequin (0..1, 1 wakes one), how cold
## he is (0..1: shivering is heard), and whether it shows at all.
signal noise_meter_changed(level: float, cold: float, shown: bool)
