extends "res://tests/snapshot_tour.gd"
## Every space the player walks through, as he sees it: by eye (the game's own
## lighting), through the camcorder's night vision, and in a few of them on
## the tape (a clip shot there, paused in playback). The baseline and the
## check for the room redesign (proposal "The Last Tenant: room redesign and
## the 307 word lock", phases R0 and R1; owner approved 12 Dec 2026). Through
## the player's own camera, so the viewfinder, its shader and the masks are
## the game's. It renders, so it needs a window:
##
##   Godot_console.exe --path . res://tests/room_captures.tscn -- --stage=before [--only=lobby,flat203_front]
##
## Writes docs/snapshots/rooms/<stage>/ (1600 x 900: Settings opens a scene
## under tests/ at the window override). --only takes the named spots.

## Each space: a name, what it shows, where he stands (his feet), where he
## looks, and what is taken there besides the night vision: "mains" (by eye
## with the power still on, as on arrival), "tape" (a clip shot there, in
## playback).
const SPOTS: Array[Dictionary] = [
	{"name": "lobby", "what": "The lobby from the entrance", "feet": Vector3(4.0, 0.0, 7.4),
		"look": Vector3(8.0, 1.0, 1.0), "mains": true},
	{"name": "corridor_g", "what": "Ground-floor corridor, east", "feet": Vector3(9.2, 0.0, -0.8),
		"look": Vector3(27.0, 1.2, -0.8), "mains": true},
	{"name": "stairs_1_2", "what": "The stairs from the 1st-floor landing, up toward the 2nd",
		"feet": Vector3(2.3, 3.0, -0.6), "look": Vector3(0.7, 4.6, -4.6)},
	{"name": "stairs_2_3", "what": "The stairs from the 2nd-floor landing, up toward the 3rd",
		"feet": Vector3(2.3, 6.0, -0.6), "look": Vector3(0.7, 7.6, -4.6)},
	{"name": "corridor_1", "what": "1st-floor corridor, east", "feet": Vector3(4.6, 3.0, -0.8),
		"look": Vector3(27.0, 4.2, -0.8)},
	{"name": "corridor_2", "what": "2nd-floor corridor, east", "feet": Vector3(4.6, 6.0, -0.8),
		"look": Vector3(27.0, 7.2, -0.8)},
	{"name": "corridor_3", "what": "3rd-floor corridor, east toward 307", "feet": Vector3(4.6, 9.0, -0.8),
		"look": Vector3(27.0, 10.2, -0.8), "tape": true},
	{"name": "flat103_front", "what": "103 from its door: the front room", "feet": Vector3(13.5, 3.0, 1.0),
		"look": Vector3(10.0, 3.6, 6.0), "tape": true},
	{"name": "flat103_bedroom", "what": "103's bedroom, by its photograph", "feet": Vector3(12.6, 3.0, 6.0),
		"look": Vector3(9.4, 3.8, 7.4)},
	{"name": "flat203_front", "what": "203 from its door", "feet": Vector3(13.5, 6.0, 1.0),
		"look": Vector3(10.0, 6.6, 6.0)},
	{"name": "flat203_kitchen", "what": "203's kitchen and its opened riser", "feet": Vector3(11.0, 6.0, 3.2),
		"look": Vector3(10.3, 6.6, 0.4)},
	{"name": "flat303", "what": "303 from its door: the ring of seats", "feet": Vector3(13.5, 9.0, 0.9),
		"look": Vector3(10.0, 9.6, 6.0)},
	{"name": "flat305_front", "what": "305 from its door", "feet": Vector3(19.0, 9.0, 1.0),
		"look": Vector3(16.0, 9.6, 6.0)},
	{"name": "flat305_bedroom", "what": "305's bedroom", "feet": Vector3(16.9, 9.0, 4.9),
		"look": Vector3(18.4, 9.8, 7.6)},
	{"name": "flat307_front", "what": "307's front room: the TV on its table", "feet": Vector3(24.6, 9.0, 2.53),
		"look": Vector3(21.25, 9.65, 1.65), "tape": true},
	{"name": "flat307_bedroom", "what": "307's bedroom", "feet": Vector3(22.6, 9.0, 5.0),
		"look": Vector3(26.2, 9.2, 7.0)},
	{"name": "basement_hall", "what": "The basement hall, east toward the generator room",
		"feet": Vector3(4.0, -3.0, -0.8), "look": Vector3(21.0, -2.0, -1.0)},
	{"name": "flood_room", "what": "The flooded generator room from its landing", "feet": Vector3(22.0, -3.0, -2.0),
		"look": Vector3(44.0, -3.6, -2.0)},
]

var _stage := "before"
## The spots taken (all of SPOTS unless --only names some).
var _spots: Array[Dictionary] = []


func _default_out() -> String:
	_spots.assign(SPOTS)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = arg.trim_prefix("--stage=")
		elif arg.begins_with("--only="):
			var names := arg.trim_prefix("--only=").split(",")
			_spots.assign(SPOTS.filter(func(s: Dictionary) -> bool: return String(s["name"]) in names))
	return "res://docs/snapshots/rooms/%s/" % _stage


func _index_heading() -> String:
	return ("# The rooms by eye, by night vision and on tape: %s (%s)\n\n" % [_stage, Time.get_date_string_from_system()]
		+ "Taken by tests/room_captures.tscn through the player's own camera, for the room redesign "
		+ "(phases R0 and R1). Everything after the first two shots is after the power cut.")


func _tour() -> void:
	var cam := _player.camcorder
	cam.available = true
	_player.set_physics_process(false)
	_player.collision_layer = 0                     # no story trigger sees him
	_player.camera.current = true
	_open_doors()
	# On arrival the mains is on downstairs.
	for spot in _spots:
		if spot.get("mains", false):
			await _stand(spot["feet"], spot["look"])
			await _take(String(spot["name"]) + "_eye_mains", "%s: by eye, the power on (arrival)" % spot["what"])
	GameState.set_flag(StoryFlags.POWER_OUT)
	await _seconds(0.5)
	for spot in _spots:
		await _stand(spot["feet"], spot["look"])
		await _take(String(spot["name"]) + "_eye", "%s: by eye, after the power cut" % spot["what"])
		cam.toggle_night_view()                     # F: raised in night mode
		await _seconds(0.4)
		await _take(String(spot["name"]) + "_night", "%s: night vision (live)" % spot["what"])
		if spot.get("tape", false):
			await _tape(String(spot["name"]), String(spot["what"]))
		cam.toggle_night_view()                     # F again: lowered, night off
		await _seconds(0.3)
	if _spots.size() == SPOTS.size() or _spots.any(func(s: Dictionary) -> bool: return s["name"] == "flat103_bedroom"):
		await _focus_shot()


## A second of night vision recorded where he stands, then paused in playback.
func _tape(file: String, what: String) -> void:
	var cam := _player.camcorder
	cam.start_recording()
	await _seconds(1.0)
	cam.stop_recording()
	cam.open_playback(cam.clips[cam.clips.size() - 1])
	cam.playback.step(4)                            # paused, a third of a second in
	await _frames(12)
	_save(file + "_tape", "%s: the same view on tape (playback, paused)" % what)
	cam.playback.close()
	await _frames(4)
	if not cam.is_raised:
		cam.toggle_night_view()


## 103's photograph from where he stands to pick it up: what the viewfinder
## makes of a thing he can look at.
func _focus_shot() -> void:
	var photo := _level.get_node_or_null("Building/Flats/Flat103/Photo") as Node3D
	if photo == null:
		return
	await _stand(Vector3(10.8, 3.0, 7.1), photo.global_position)
	_player.camcorder.toggle_night_view()
	await _seconds(0.8)
	await _take("flat103_photo_night", "103's photograph at arm's length, by night vision")
	_player.camcorder.toggle_night_view()


## Every door he could open stands open, so a shot from a doorway sees in.
func _open_doors() -> void:
	for path: String in ["Building/Doors/Door_307", "Building/Doors/Door_303", "Building/Doors/Door_305"]:
		var door := _level.get_node_or_null(path) as Door
		if door:
			door.locked = false
			door.open()


## Puts him at `feet`, looking at `look`.
func _stand(feet: Vector3, look: Vector3) -> void:
	_player.global_position = feet + Vector3.UP * 0.02
	var eye := _player.global_position + Vector3.UP * _player.head.position.y
	var flat := Vector3(look.x - eye.x, 0.0, look.z - eye.z)
	_player.rotation.y = atan2(-flat.x, -flat.z)
	_player.head.rotation.x = atan2(look.y - eye.y, flat.length())
	await _frames(20)


func _take(file: String, caption: String) -> void:
	await _frames(12)
	_save(file, caption)
