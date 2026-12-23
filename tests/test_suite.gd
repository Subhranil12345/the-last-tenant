class_name TestSuite
extends Node
## Base for every headless test scene. Output format is parsed by
## tools/run_tests.py for the consolidated report, so keep it stable:
##   "  ok    <description>"
##   "  FAIL  <description>"   (+ indented detail lines starting with 8 spaces)
##   "  SKIP  <description>"   (not implemented yet - never counted as a pass)
##   "PASS - 0 failure(s)" / "FAIL - n failure(s)"   (last line)
## Exit code = number of failures.

var failures: int = 0
var passes: int = 0


func check(condition: bool, description: String, detail: String = "") -> bool:
	if condition:
		passes += 1
		print("  ok    ", description)
	else:
		failures += 1
		print("  FAIL  ", description)
		if not detail.is_empty():
			print("        ", detail)
	return condition


## For requirements whose feature doesn't exist yet. Reported, never passed.
func skip(description: String, reason: String) -> void:
	print("  SKIP  ", description, " (", reason, ")")


func section(title: String) -> void:
	print("\n[", title, "]")


func finish() -> void:
	print("\n%s - %d failure(s)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(failures)


## A slow suite is made of parts that do not need one another: `-- --part=<name>`
## runs one of them, and tools/run_tests.py lists each, so they can run side by
## side. Without it the suite does them all.
func wanted(part: String) -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			return arg.trim_prefix("--part=") == part
	return true


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func seconds(duration: float) -> void:
	await get_tree().create_timer(duration).timeout


## Walks like a player: real move_forward input, steering toward `target`
## every physics frame. Story freezes don't count as stuck; no progress for
## `stuck_seconds` while in control does. Records ok/FAIL with the exact spot.
func walk_to(player: Player, target: Vector3, label: String, reached: float = 0.35,
		stuck_seconds: float = 2.0) -> bool:
	var best := INF
	var last_progress := Time.get_ticks_msec()
	var deadline := Time.get_ticks_msec() + 30000
	Input.action_press(&"move_forward")
	while Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
		var to_target := target - player.global_position
		var flat := Vector2(to_target.x, to_target.z)
		if flat.length() < reached and absf(to_target.y) < 0.6:
			Input.action_release(&"move_forward")
			return check(true, label)
		player.rotation.y = atan2(-flat.x, -flat.y)
		if player.is_input_locked():
			last_progress = Time.get_ticks_msec()
			continue
		if flat.length() < best - 0.02:
			best = flat.length()
			last_progress = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - last_progress > stuck_seconds * 1000.0 / Engine.time_scale:
			break
	Input.action_release(&"move_forward")
	var p := player.global_position
	return check(false, "%s - STUCK at (%.2f, %.2f, %.2f), %.2f m short of %s" % [label, p.x, p.y, p.z, best, target])


static func teleport(player: Player, position: Vector3, yaw: float = 0.0) -> void:
	player.global_position = position
	player.rotation.y = yaw
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
