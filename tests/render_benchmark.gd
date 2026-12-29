extends Node3D
## Run windowed with a real GPU and no fixed timestep. No user settings saved.
## Godot --windowed --audio-driver Dummy res://tests/render_benchmark.tscn -- --bench=All --1080p
## Use a single preset name instead of All to measure its startup cost.
const LEVEL := "res://levels/part1/part1.tscn"


func _ready() -> void:
	var compare := "--bench=All" in OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless":
		push_error("Render benchmark needs a GPU and window.")
		get_tree().quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bench="):
			var index := Settings.PRESETS.find(arg.trim_prefix("--bench="))
			if index >= 0:
				Settings.set_quality(index)
	if "--1080p" in OS.get_cmdline_user_args():
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	Settings.fps_limit = 0
	Settings.vsync = false
	Settings.apply_graphics()
	print("BENCH quality=", Settings.PRESETS[Settings.quality], " scale=", Settings.resolution_percent)
	await get_tree().process_frame
	seed(407)
	var start := Time.get_ticks_msec()
	ResourceLoader.load_threaded_request(LEVEL)
	while ResourceLoader.load_threaded_get_status(LEVEL) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	if ResourceLoader.load_threaded_get_status(LEVEL) != ResourceLoader.THREAD_LOAD_LOADED:
		get_tree().quit(1)
		return
	var packed := ResourceLoader.load_threaded_get(LEVEL) as PackedScene
	var loaded := Time.get_ticks_msec()
	var level := packed.instantiate() as Node3D
	level.get_node("Arrival").autostart = false
	add_child(level)
	var player := level.get_node("Player") as Player
	player.set_physics_process(false)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	var ready_at := Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	print("BENCH window=", DisplayServer.window_get_size(), " load_ms=", loaded-start, " instantiate_ms=", ready_at-loaded, " first_draw_ms=", Time.get_ticks_msec()-ready_at)
	for shot: Array in [
		["street", Vector3(10,1.7,22.5), Vector3(4,4.5,8)],
		["flat", Vector3(13.42,10.42,1.85), Vector3(13.81,10.14,.12)],
		["flood", Vector3(36.3,-2.45,-.57), Vector3(41,-3.5,-2.2)]]:
		player.global_position = shot[1] - Vector3.UP * 1.55
		cam.global_position = shot[1]
		cam.look_at(shot[2])
		if shot[0] == "flood":
			level.get_node("Building/Investigation/Generator")._set_lamp(true)
		if compare:
			for quality in [Settings.Quality.ULTRA, Settings.Quality.HIGH, Settings.Quality.MEDIUM, Settings.Quality.LOW]:
				Settings.set_quality(quality)
				await _measure(shot[0])
		else:
			await _measure(shot[0])
	get_tree().quit()


func _measure(location: String) -> void:
	for i in 45:
		await RenderingServer.frame_post_draw
	var timings: Array[float] = []
	var before := Time.get_ticks_usec()
	var last := before
	for i in 120:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		timings.append((now-last)/1000.0)
		last = now
	timings.sort()
	print("BENCH ", Settings.PRESETS[Settings.quality], " ", location, " fps=", snappedf(120000000.0 / (last - before), 0.1),
		" p95_ms=", timings[113],
		" draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
