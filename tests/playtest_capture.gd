extends "res://tests/building_playthrough_test.gd"
## A playtest record (owner, 18 Dec 2026: "can you play my game like without
## context and test ... how about you try it now?"): the playthrough's walk
## of Part I, rendered, with what a player would see and be told, so someone
## who knows nothing of the design can judge it as a first-time player. It
## saves a frame at every beat, at every figure that shows itself, at every
## subtitle, caption, objective and hint, and every PERIOD seconds of play,
## and a timeline (game time, what was on screen, what he was told).
## It renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/playtest_capture.tscn
##
## Writes docs/snapshots/playtest/ (frames, timeline.md; git-ignored).

const OUT := "res://docs/snapshots/playtest/"
const PERIOD := 20.0                       # game seconds between periodic frames
const FRAME_SIZE := Vector2i(800, 450)

var _clock: float = 0.0
var _next_periodic: float = PERIOD
var _shots: int = 0
var _timeline: PackedStringArray = []
var _prompt: String = ""
var _visible_figures: Dictionary = {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for old in DirAccess.get_files_at(OUT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + old))
	Events.subtitle_shown.connect(func(speaker: String, text: String, _seconds: float) -> void:
		_note("%s %s" % ["SUBTITLE" if speaker.is_empty() else "SAYS (%s)" % speaker, text], true))
	Events.tutorial_prompt_shown.connect(func(text: String, _seconds: float) -> void:
		_note("HINT %s" % InputHints.format(text).replace("\n", " / "), true))
	Events.interaction_prompt_changed.connect(func(text: String) -> void:
		if text != _prompt and not text.is_empty():
			_note("PROMPT [E] %s" % text, false)
		_prompt = text)
	GameState.objective_changed.connect(func(text: String) -> void:
		if not text.is_empty():
			_note("OBJECTIVE %s" % text, true))
	Events.screen_fade_requested.connect(func(to_black: bool, _seconds: float) -> void:
		_note("SCREEN %s" % ("goes black" if to_black else "comes back"), false))
	Events.camera_shake_requested.connect(func(amount: float) -> void:
		_note("CAMERA SHAKE %.2f" % amount, false))
	super._ready()


func _process(delta: float) -> void:
	_clock += delta
	if _level == null:
		return
	if _clock >= _next_periodic:
		_next_periodic += PERIOD
		_shot("periodic")
	for figure_name: String in ["Occupant", "Apparition", "MayaGhost", "TallFigure"]:
		var figure := _level.get_node_or_null(figure_name) as Node3D
		if figure == null:
			continue
		var was: bool = _visible_figures.get(figure_name, false)
		if figure.visible and not was:
			_note("FIGURE %s appears at %s" % [figure_name, _round(figure.global_position)], false)
			_shot("%s appears" % figure_name)
			_later_shot(0.4, "%s, a moment later" % figure_name)
		elif was and not figure.visible:
			_note("FIGURE %s gone" % figure_name, false)
		_visible_figures[figure_name] = figure.visible


func _build_route() -> void:
	super._build_route()
	var wrapped: Array = []
	for step: Array in _route:
		var label: String = step[0]
		if step[1] is Callable:
			var action: Callable = step[1]
			wrapped.append([label, func() -> void:
				_note("BEAT %s" % label, false)
				_shot("beat: " + label)
				await action.call()
				_shot("after: " + label)])
		else:
			wrapped.append(step)
			wrapped.back()[0] = label
	_route = wrapped


func _walk_to(target: Vector3, label: String, sprint := false) -> bool:
	_note("WALK %s%s" % [label, " (running)" if sprint else ""], false)
	return await super._walk_to(target, label, sprint)


func finish() -> void:
	_note("END (%s)" % ("all checks passed" if failures == 0 else "%d failed checks" % failures), true)
	var text := "# Playtest record: Part I walked start to finish\n\n" \
		+ "Game time (m:ss) | what happened. Frames are `NNN_*.png` in this folder; a line with a frame says which.\n" \
		+ "The walk is a bot that knows the way (it never gets lost or explores): times are a floor, not a player's.\n\n" \
		+ "\n".join(_timeline) + "\n"
	var file := FileAccess.open(OUT + "timeline.md", FileAccess.WRITE)
	file.store_string(text)
	file.close()
	super.finish()


func _stamp() -> String:
	return "%d:%02d" % [int(_clock) / 60, int(_clock) % 60]


func _note(what: String, with_frame: bool) -> void:
	var line := "- %s | %s" % [_stamp(), what]
	if with_frame:
		_later_shot(0.3, what)
	_timeline.append(line)


func _later_shot(game_seconds: float, why: String) -> void:
	await get_tree().create_timer(game_seconds).timeout
	_shot(why)


func _shot(why: String) -> void:
	if DisplayServer.get_name() == "headless" or _level == null:
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		return
	image.resize(FRAME_SIZE.x, FRAME_SIZE.y, Image.INTERPOLATE_BILINEAR)
	_shots += 1
	var name := "%03d_%s.png" % [_shots, _stamp().replace(":", "m")]
	image.save_png(OUT + name)
	_timeline.append("- %s | FRAME %s (%s)" % [_stamp(), name, why])
