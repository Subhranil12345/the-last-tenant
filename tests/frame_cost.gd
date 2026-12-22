extends "res://tests/frame_time_check.gd"
## What the frame is spent on: in the heaviest spaces, each part of the
## picture turned off (or down) in turn and the frame timed again, so a saving
## is chosen by measurement and not by guess. The untouched picture is timed
## before every change and the two are compared, because a laptop's GPU slows
## as it warms and two runs minutes apart do not agree (18.0 and 14.8 ms for
## the same room on 22 and 23 Dec 2026).
##
##   Godot_console.exe --path . res://tests/frame_cost.tscn -- --stage=<name> --size=1920x1080 [--only=flat203_front]
##
## Writes docs/snapshots/frame_time/cost_<stage>_<width>x<height>.md. Like the
## frame time check it needs a window and nothing else running.

const HEAVY: Array[String] = ["lobby", "corridor_3", "flat203_front", "flat303", "flat307_front", "flood_room"]
const EACH := 0.9
const LET_SETTLE := 0.35

var _env: Environment
var _table: PackedStringArray = []


func _default_out() -> String:
	var out := super._default_out()
	if _spots.size() == SPOTS.size():
		_spots.assign(SPOTS.filter(func(s: Dictionary) -> bool: return String(s["name"]) in HEAVY))
	return out


func _tour() -> void:
	await _window_as_asked()
	_env = (_level.get_node("WorldEnvironment") as WorldEnvironment).environment
	_player.set_physics_process(false)
	_player.collision_layer = 0
	_player.camera.current = true
	_open_doors()
	for spot in _spots:
		if spot.get("mains", false):
			await _stand(spot["feet"], spot["look"])
			await _each_part(String(spot["name"]) + ", power on")
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _seconds(0.5)
	_player.flashlight.set_on(true, false)
	for spot in _spots:
		if not spot.get("mains", false):
			await _stand(spot["feet"], spot["look"])
			await _each_part(String(spot["name"]) + ", by torch")


## Name, what turns it off, what puts it back.
func _parts() -> Array[Array]:
	var viewport := get_viewport()
	var lit: Array[Light3D] = []
	for node: Node in _level.find_children("*", "Light3D", true, false):
		if (node as Light3D).shadow_enabled and node != _player.flashlight.get("_light"):
			lit.append(node as Light3D)
	var motes := _level.find_children("*", "GPUParticles3D", true, false)
	var decals := _level.find_children("*", "Decal", true, false)
	var decals_on := decals.filter(func(d: Node) -> bool: return (d as Node3D).visible)
	return [
		["no reflections (SSR)", func() -> void: _env.ssr_enabled = false, func() -> void: _env.ssr_enabled = true],
		["no contact shade (SSAO)", func() -> void: _env.ssao_enabled = false, func() -> void: _env.ssao_enabled = true],
		["no haze (volumetric fog)", func() -> void: _env.volumetric_fog_enabled = false,
			func() -> void: _env.volumetric_fog_enabled = true],
		["no glow", func() -> void: _env.glow_enabled = false, func() -> void: _env.glow_enabled = true],
		["edges 2x (MSAA)", func() -> void: viewport.msaa_3d = Viewport.MSAA_2X, func() -> void: viewport.msaa_3d = Viewport.MSAA_4X],
		["edges raw (no MSAA)", func() -> void: viewport.msaa_3d = Viewport.MSAA_DISABLED,
			func() -> void: viewport.msaa_3d = Viewport.MSAA_4X],
		["no lamp shadows", func() -> void:
			for l in lit:
				l.shadow_enabled = false,
			func() -> void:
			for l in lit:
				l.shadow_enabled = true],
		["no particles", func() -> void:
			for p: Node3D in motes:
				p.visible = false,
			func() -> void:
			for p: Node3D in motes:
				p.visible = true],
		["no decals", func() -> void:
			for d: Node3D in decals_on:
				d.visible = false,
			func() -> void:
			for d: Node3D in decals_on:
				d.visible = true],
		["3D at 77 %", func() -> void: viewport.scaling_3d_scale = 0.77, func() -> void: viewport.scaling_3d_scale = 1.0],
	]


func _each_part(space: String) -> void:
	var cells: PackedStringArray = []
	var whole := 0.0
	var count := 0
	for part: Array in _parts():
		var before := await _timed()
		(part[1] as Callable).call()
		var without := await _timed()
		(part[2] as Callable).call()
		whole += before
		count += 1
		cells.append("%s %.2f" % [part[0], before - without])
		_table.append("| %s | %s | %.2f | %.2f | %.2f |" % [space, part[0], before, without, before - without])
	print("%-32s %.2f ms; saved: %s" % [space, whole / count, ", ".join(cells)])


## Mean GPU ms of the main view.
func _timed() -> float:
	await _seconds(LET_SETTLE)
	var rid := get_viewport().get_viewport_rid()
	var total := 0.0
	var frames := 0
	var end := Time.get_ticks_usec() + int(EACH * 1000000.0)
	while Time.get_ticks_usec() < end:
		await get_tree().process_frame
		total += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		frames += 1
	return total / maxi(frames, 1)


func _write_index() -> void:
	var size := DisplayServer.window_get_size()
	var f := FileAccess.open(_out + "cost_%s_%dx%d.md" % [_stage, size.x, size.y], FileAccess.WRITE)
	f.store_string("# What the frame is spent on: %s, %d x %d (%s)\n\n" % [_stage, size.x, size.y, Time.get_datetime_string_from_system()]
		+ "GPU: %s. Vsync off. GPU ms of the main view, tests/frame_cost.tscn.\n\n" % RenderingServer.get_video_adapter_name()
		+ "| Space | Changed | As it is | Without | Saved |\n|---|---|---|---|---|\n" + "\n".join(_table) + "\n")
	f.close()
