extends SceneTree
## Loads a scene, lets it run for a moment and quits with code 0: does the
## process get out cleanly? Run it under tools/debug/dbg_run.py (also with
## --debug-heap, which turns a use-after-free on the way out into a fault or
## a hang on every run).
##   <godot> --headless --path . -s tools/debug/exit_probe.gd -- <scene path> [physics frames]
## Without a scene it measures the bare engine.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else ""
	var frame_count: int = int(args[1]) if args.size() > 1 else 30
	if not scene_path.is_empty():
		var scene: Node = (load(scene_path) as PackedScene).instantiate()
		var prologue: Node = scene.get_node_or_null("Prologue")
		if prologue:
			prologue.set("autostart", false)       # no story of its own here
		root.add_child(scene)
	for i in frame_count:
		await physics_frame
	print("PROBE DONE ", scene_path)
	quit(0)
