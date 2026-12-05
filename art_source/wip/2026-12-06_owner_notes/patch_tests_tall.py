"""The scene file and the tests for F = night vision and the tall figure in Scene 12."""
from pathlib import Path

ROOT = Path("C:/Dev/TheLastTenant")


def edit(path, pairs):
    p = ROOT / path
    s = p.read_text(encoding="utf-8")
    for a, b in pairs:
        assert s.count(a) == 1, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    p.write_bytes(s.encode("utf-8"))


# --- part1.tscn: the tall figure walks Scene 2's way, in Scene 12 --------------------
edit("levels/part1/part1.tscn", [
    ('''[node name="Apparition" parent="." instance=ExtResource("i1_occupant")]''',
     '''[node name="TallFigure" parent="." instance=ExtResource("i1_occupant")]
transform = Transform3D(0.82, 0, 0, 0, 1.38, 0, 0, 0, 0.82, 0, 0, 0)
hairless = true
metadata/_doc = "The tall one (owner, 5 Dec 2026: 'some tall weird looking separate ghost ... that would make things more mysterious'): the Occupant drawn long and thin (about 2.2 m), no hair; in Scene 12 it walks slowly up the stairs ahead of him (Scene2, levels/part1/stairs_sighting.gd). [PLACEHOLDER: its own figure to come.]"

[node name="Apparition" parent="." instance=ExtResource("i1_occupant")]'''),
    ('''script = ExtResource("51_sighting")
ghost = NodePath("../Occupant")''', '''script = ExtResource("51_sighting")
ghost = NodePath("../TallFigure")
walk_speed = 0.42
walk_animation_speed = 0.45
turn_seconds = 2.4
arm_flag = &"back_inside"
cancel_flag = &""'''),
])

# --- unit_test: F is night vision once he has the camcorder ---------------------------
edit("tests/unit_test.gd", [
    ('''	section("Camcorder: lowered, raised, recording")
	check(cam != null and cam.available, "the sandbox hands him the camcorder")''',
     '''	section("Camcorder: lowered, raised, recording")
	check(cam != null and not cam.available, "the sandbox has no camcorder of its own (its F is the phone torch)")
	cam.available = true'''),
    ('''	section("Camcorder: sprinting lowers it")''', '''	section("Camcorder: F is night vision (owner, 5 Dec 2026)")
	var torch := _player.flashlight
	torch.set_on(false, false)
	_action(&"flashlight", true)
	await _settle()
	_action(&"flashlight", false)
	await _settle()
	check(cam.is_raised and cam.is_night and ir.visible and not torch.is_on,
		"lowered, F brings the camcorder up in night vision; the phone torch stays off")
	await seconds(0.5)
	check(cam.is_raised, "and it stays up without the right mouse button held")
	_action(&"flashlight", true)
	await _settle()
	_action(&"flashlight", false)
	await _settle()
	check(not cam.is_raised and not cam.is_night and not ir.visible and not torch.is_on, "F again: night vision off, the camcorder down")
	var model := cam.get_node("Model") as Node3D
	torch.set_on(true, false)                       # brings the phone out (the torch pose)
	await seconds(0.6)
	check(not model.visible, "with the phone out in his hands, the camcorder goes down out of view")
	torch.set_on(false, false)
	await seconds(1.2)
	check(model.visible, "and comes back when the phone goes away")

	section("Camcorder: sprinting lowers it")'''),
])

# --- playthrough: knocks at the corridor's end; the tall figure in Scene 12 ----------
edit("tests/building_playthrough_test.gd", [
    ('''		["turn round: a dark figure goes up the stairs, then knocks above", _see_it_on_the_stairs],''',
     '''		["at the corridor's end: knocks from upstairs", _knocks_at_the_end],'''),
    ('''		["out of the gate: and he is back inside", _out_of_the_gate],''',
     '''		["out of the gate: and he is back inside", _out_of_the_gate],
		["turn round: a tall thin figure goes slowly up the stairs", _the_tall_figure],'''),
    ('''	&"figure_on_stairs", &"knocks_heard", &"lobby_desk_seen",''', '''	&"knocks_heard", &"lobby_desk_seen",'''),
    ('''	&"maya_final_recording_heard", &"false_footage_seen", &"escape_started", &"trapped_in_307",''',
     '''	&"maya_final_recording_heard", &"false_footage_seen", &"escape_started", &"back_inside", &"figure_on_stairs",
	&"trapped_in_307",'''),
    ('''## He turns round toward the stairs: the Occupant, a dark shape imitating the
## last tenant, crosses the landing and goes up; then three knocks above.
func _see_it_on_the_stairs() -> void:
	var sighting := _level.get_node("Scene2") as StairsSighting
	var figure := _level.get_node("Occupant") as Occupant
	_player.rotation.y = PI / 2.0                       # facing -X: back along the corridor
	_player.head.rotation.x = 0.0
	var shown := 0.0
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS), 12.0)
	while sighting.is_walking:
		await get_tree().physics_frame
		if figure.visible:
			shown += get_physics_process_delta_time()
	check(GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS) and shown > 4.0,
		"turning round, he sees a dark figure cross the landing and go up (%.1f s)" % shown)
	await _until(func() -> bool: return GameState.has_flag(&"knocks_heard"), 10.0)
	check(GameState.has_flag(&"knocks_heard"), "then three knocks from upstairs")
	await _wait_voice()''', '''## At the corridor's far end (where the lure drew him): three knocks from
## upstairs. Nothing on the stairs yet: that is Scene 12's.
func _knocks_at_the_end() -> void:
	_player.rotation.y = PI / 2.0                       # facing -X: back along the corridor
	await _until(func() -> bool: return GameState.has_flag(&"knocks_heard"), 10.0)
	check(GameState.has_flag(&"knocks_heard") and not GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS)
		and not (_level.get_node("TallFigure") as Node3D).visible,
		"three knocks from upstairs; nobody on the stairs")
	await _wait_voice()


## Scene 12: back inside at the corridor's end, he turns round: the tall,
## thin figure crosses the lit landing, stops facing him, goes slowly up.
func _the_tall_figure() -> void:
	var sighting := _level.get_node("Scene2") as StairsSighting
	var figure := _level.get_node("TallFigure") as Occupant
	_player.rotation.y = PI / 2.0
	_player.head.rotation.x = 0.0
	var shown := 0.0
	await _until(func() -> bool: return GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS), 12.0)
	while sighting.is_walking:
		await get_tree().physics_frame
		if figure.visible:
			shown += get_physics_process_delta_time()
	var tall := figure.global_transform.basis.get_scale().y
	check(GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS) and shown > 4.0 and tall > 1.3,
		"turning round, a tall thin figure (x%.2f) crosses the landing and goes slowly up (%.1f s)" % [tall, shown])'''),
])
print("tests patched")
