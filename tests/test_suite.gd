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


func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func seconds(duration: float) -> void:
	await get_tree().create_timer(duration).timeout


static func teleport(player: Player, position: Vector3, yaw: float = 0.0) -> void:
	player.global_position = position
	player.rotation.y = yaw
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
