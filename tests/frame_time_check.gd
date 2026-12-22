extends "res://tests/room_captures.gd"
## Frame time on this machine's GPU, in the spaces of room_captures.gd, with
## the camcorder raised in night mode and recording (the gate of phase R1 of
## the room redesign: per-room haze, the infrared lamp's shadows). Vsync off,
## so a frame takes what it takes. It renders, so it needs a window; run it at
## each size the gate names:
##
##   Godot_console.exe --path . res://tests/frame_time_check.tscn -- --stage=before --size=1600x900
##   Godot_console.exe --path . res://tests/frame_time_check.tscn -- --stage=before --size=1920x1080
##
## (--size, not --resolution: Godot keeps --resolution to itself, and
## Settings opens every scene under tests/ at the 1600 x 900 override.)
##
## With -- --torch: by his phone's torch instead (the camcorder is optional
## since 13 Dec 2026; the graphics pass of 18 Dec 2026 is measured so).
##
## Writes docs/snapshots/frame_time/<stage>_<width>x<height>.md. Not part of
## the test runner: a frame time depends on the machine.

## Seconds measured in each space, after it has settled.
const MEASURE := 3.0
const SETTLE := 1.0

var _rows: PackedStringArray = []


func _default_out() -> String:
	super._default_out()
	return "res://docs/snapshots/frame_time/"


func _tour() -> void:
	await _window_as_asked()
	var cam := _player.camcorder
	cam.available = true
	_player.set_physics_process(false)
	_player.collision_layer = 0
	_player.camera.current = true
	_open_doors()
	for spot in _spots:
		if spot.get("mains", false):
			await _stand(spot["feet"], spot["look"])
			await _row(String(spot["name"]) + ", by eye, power on")
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _seconds(0.5)
	if OS.get_cmdline_user_args().has("--torch"):
		_player.flashlight.set_on(true, false)
		for spot in _spots:
			await _stand(spot["feet"], spot["look"])
			await _row(String(spot["name"]) + ", by torch")
		return
	for spot in _spots:
		await _stand(spot["feet"], spot["look"])
		cam.toggle_night_view()
		cam.start_recording()
		await _row(String(spot["name"]) + ", night vision, recording")
		cam.stop_recording()
		cam.toggle_night_view()
	# In his hand, recording: the flip screen draws the lens 15 times a second.
	var corridor: Dictionary = SPOTS.filter(func(s: Dictionary) -> bool: return s["name"] == "corridor_3")[0]
	await _stand(corridor["feet"], corridor["look"])
	cam.start_recording()
	await _row("corridor_3, in hand, recording (flip screen live)")
	cam.stop_recording()


## The window at --size, vsync off, the main view's GPU time measured.
func _window_as_asked() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var wh := arg.trim_prefix("--size=").split("x")
			var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			DisplayServer.window_set_size(Vector2i(wh[0].to_int(), wh[1].to_int()))
			DisplayServer.window_set_position(screen.position + (screen.size - DisplayServer.window_get_size()) / 2)
			await _frames(10)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)


## Measures the frames for MEASURE seconds and adds a row.
func _row(what: String) -> void:
	await _seconds(SETTLE)
	var rid := get_viewport().get_viewport_rid()
	var frame_ms: Array[float] = []
	var gpu_ms: Array[float] = []
	var last := Time.get_ticks_usec()
	var end := last + int(MEASURE * 1000000.0)
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frame_ms.append((now - last) / 1000.0)
		last = now
		gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	frame_ms.sort()
	var mean: float = frame_ms.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / frame_ms.size()
	var gpu: float = gpu_ms.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / gpu_ms.size()
	var p95 := frame_ms[mini(int(frame_ms.size() * 0.95), frame_ms.size() - 1)]
	var p99 := frame_ms[mini(int(frame_ms.size() * 0.99), frame_ms.size() - 1)]
	_rows.append("| %s | %.2f | %.2f | %.2f | %.2f | %.0f |" % [what, mean, p95, p99, gpu, 1000.0 / mean])
	print("%-48s mean %.2f ms  p95 %.2f  p99 %.2f  gpu %.2f" % [what, mean, p95, p99, gpu])


func _write_index() -> void:
	var size := Vector2(DisplayServer.window_get_size())       # the 3D is drawn at the window's size
	var name := "%s_%dx%d.md" % [_stage, int(size.x), int(size.y)]
	var f := FileAccess.open(_out + name, FileAccess.WRITE)
	f.store_string("# Frame time: %s, %d x %d (%s)\n\n" % [_stage, int(size.x), int(size.y), Time.get_datetime_string_from_system()]
		+ "GPU: %s. Vsync off. tests/frame_time_check.tscn, %.0f s per space after %.0f s to settle.\n\n" % [
			RenderingServer.get_video_adapter_name(), MEASURE, SETTLE]
		+ "| Space | Mean ms | p95 ms | p99 ms | GPU ms (main view) | FPS |\n|---|---|---|---|---|---|\n"
		+ "\n".join(_rows) + "\n")
	f.close()
