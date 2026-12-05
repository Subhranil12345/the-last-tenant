"""Owner, 5 Dec 2026 (night): F is the camcorder's night vision (no phone torch;
the phone on Tab for messages); the stairs walk leaves the opening for Scene 12,
with a tall, weird, separate ghost. Applied to the repo in one go."""
from pathlib import Path

ROOT = Path("C:/Dev/TheLastTenant")


def edit(path, pairs, count=1):
    p = ROOT / path
    s = p.read_text(encoding="utf-8")
    for a, b in pairs:
        assert s.count(a) == count, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    p.write_bytes(s.encode("utf-8"))


# --- 1. The camcorder: F (and N) is night vision ------------------------------------
edit("player/camcorder/camcorder.gd", [
    ("""##   night     [night_mode] while raised: green-grey mono, the gain up, and an
##             infrared lamp that lights a few metres ahead.""",
     """##   night     [flashlight] (F; owner, 5 Dec 2026: "when we click F we should
##             rather have nightvision mode in the camcorder") or [night_mode]:
##             night vision. Lowered, it comes up in night mode and stays up
##             until F again; raised, F turns night mode on and off. Green-grey
##             mono, the gain up, an infrared lamp that lights a few metres. (He
##             has no torch: the phone is for messages, on Tab.)"""),
    ("var _viewfinder_forced: bool = false\n", "var _viewfinder_forced: bool = false\n## Raised by F for night vision: stays up until F again.\nvar _night_view: bool = false\n"),
    ("""	# Letting go always lowers it, even if control was taken meanwhile.
	if hold_to_raise and event.is_action_released(&"camera_raise"):
		lower()
		return""",
     """	# Letting go always lowers it, even if control was taken meanwhile (but
	# not when F holds it up for night vision).
	if hold_to_raise and event.is_action_released(&"camera_raise"):
		if not _night_view:
			lower()
		return"""),
    ("""	if event.is_action_pressed(&"playback"):
		open_playback()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"camera_raise"):""",
     """	if event.is_action_pressed(&"playback"):
		open_playback()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"flashlight") or event.is_action_pressed(&"night_mode"):
		toggle_night_view()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"camera_raise"):"""),
    ("""	elif event.is_action_pressed(&"night_mode"):
		set_night_mode(not is_night)
		get_viewport().set_input_as_handled()
""", ""),
    ("""## Takes it from his eye. A recording runs on.
func lower() -> void:
	if not is_raised:
		return
	is_raised = false""",
     """## F: night vision. Lowered, it comes up in night mode (and stays up);
## raised in night mode, night mode goes off (and if F brought it up, it
## comes down); raised without it, night mode comes on.
func toggle_night_view() -> void:
	if is_raised and is_night:
		var brought_up := _night_view
		set_night_mode(false)
		if brought_up:
			lower()
		return
	set_night_mode(true)
	if not is_raised:
		raise()
		_night_view = is_raised


## Takes it from his eye. A recording runs on.
func lower() -> void:
	_night_view = false
	if not is_raised:
		return
	is_raised = false"""),
    ("""	_model.visible = available and not is_raised
""", """	_model.visible = available and not is_raised and not _phone_out()
"""),
    ("""func _rate() -> float:""", """## His phone is in his hands (reading): the camcorder goes down out of view.
func _phone_out() -> bool:
	var held := get_parent().get_node_or_null("HeldPhone") as Node3D
	return held != null and held.visible


func _rate() -> float:"""),
])

# The model hides while the phone is out: check every frame (the phone moves itself).
edit("player/camcorder/camcorder.gd", [
    ("""func _process(delta: float) -> void:
	clock += delta
	if not available:
		return""", """func _process(delta: float) -> void:
	clock += delta
	if not available:
		return
	_model.visible = not is_raised and not _phone_out()"""),
])

# --- 2. The sandbox keeps the phone torch (its tests); the camcorder tests enable it ---
edit("levels/sandbox/sandbox.gd", [
    ("	player.camcorder.available = true          # the camera core is tried out here first (docs/investigation/04)\n", ""),
])

# --- 3. The power cut's prompt: night vision, not a torch ----------------------------
edit("tools/greybox/gen_building.py", [
    ('''    'tutorial_after_power_cut = "Press {flashlight} for your phone flashlight"', "",''',
     '''    'tutorial_after_power_cut = "Press {flashlight} for the camcorder\\'s night vision"', "",'''),
    ('''    'tutorial_prompt = "Press {flashlight} for your phone flashlight"', "tutorial_duration = 5.0"])''',
     '''    'tutorial_prompt = "Press {flashlight} for the camcorder\\'s night vision"', "tutorial_duration = 5.0"])'''),
])

# --- 4. The stairs walk: armed by a flag of the story's choosing ---------------------
edit("levels/part1/stairs_sighting.gd", [
    ("""@export var turn_seconds: float = 1.8
""", """@export var turn_seconds: float = 1.8

@export_group("When")
## The flag that arms it: from then on, looking back along the ground floor's
## corridor sets it walking. (Owner, 5 Dec 2026: "remove the walking scene in
## the beginning try and put it somewhere else in the story": The
## Investigation arms it in Scene 12, when the gate puts him back inside at
## the corridor's far end: back_inside.)
@export var arm_flag: StringName = StoryFlags.CORRIDOR_END_REACHED
## The flag that cancels it (empty: nothing does).
@export var cancel_flag: StringName = StoryFlags.POWER_OUT
"""),
    ("""	elif flag == StoryFlags.CORRIDOR_END_REACHED and not GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS):
		_armed = true
		set_process(true)
	elif flag == StoryFlags.POWER_OUT:""", """	elif flag == arm_flag and not GameState.has_flag(StoryFlags.FIGURE_ON_STAIRS):
		_armed = true
		set_process(true)
	elif flag == cancel_flag and not cancel_flag.is_empty():"""),
])

# --- 5. The Occupant's tall form: no hair, no brows, no lashes ------------------------
edit("props/occupant/occupant.gd", [
    ("""var seen: Seen = Seen.EVERYONE
""", """## Its tall form (owner, 5 Dec 2026: "some tall weird looking separate ghost"):
## the hair, brows and lashes left off, so nothing of a woman's head is left;
## the node is scaled long and thin where it stands (part1.tscn TallFigure).
@export var hairless: bool = false

var seen: Seen = Seen.EVERYONE
"""),
    ("""func _ready() -> void:
	super._ready()
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):""", """func _ready() -> void:
	super._ready()
	if hairless:
		for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			for i in mesh.get_surface_override_material_count():
				var own := mesh.get_active_material(i)
				var path := own.resource_path if own else ""
				if path.contains("maya_hair") or path.contains("maya_brows") or path.contains("maya_lashes"):
					mesh.visible = false
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):"""),
])

# --- 6. Scene 1: the knocks come at the corridor's end -------------------------------
edit("levels/part1/investigation/lobby_and_stairs.gd", [
    ("""		StoryFlags.FIGURE_ON_STAIRS:
			await until(func() -> bool: return not sighting.is_walking, 30.0)
			_knocks_upstairs()
		&"at_stairs_foot":
			if not has(StoryFlags.FIGURE_ON_STAIRS) or not sighting.is_walking:
				_knocks_upstairs()""", """		StoryFlags.CORRIDOR_END_REACHED, &"at_stairs_foot":
			_knocks_upstairs()"""),
    ("""##   knocks       three slow knocks from upstairs, as the silhouette goes out
##                of sight, or when he first stands at the foot of the stairs;""",
     """##   knocks       three slow knocks from upstairs, when he reaches the far end
##                of the corridor (where the lure drew him) or first stands at
##                the foot of the stairs;"""),
])

# --- 7. Scene 12: back inside, the tall figure goes up ahead of him -------------------
edit("levels/part1/investigation/ending.gd", [
    ("""			if at.z > 14.3 and at.y > -0.5:                 # out through the compound gate
				_arrive(&"CorridorEndArrive")
				stage = Stage.LOBBY_EXIT""", """			if at.z > 14.3 and at.y > -0.5:                 # out through the compound gate
				_arrive(&"CorridorEndArrive")
				flag(&"back_inside")                        # the tall figure, on the stairs (stairs_sighting.gd)
				stage = Stage.LOBBY_EXIT"""),
    ("""##             no stairs between; the register lies open with his name in it
##             ([name TBD] — FLAT 307, no date); three knocks upstairs. Out of
##             the compound gate: he is back inside, at the far end of the
##             ground floor's corridor. Out of the lobby's way out: the 3rd""",
     """##             no stairs between; the register lies open with his name in it
##             ([name TBD] — FLAT 307, no date); three knocks upstairs. Out of
##             the compound gate: he is back inside, at the far end of the
##             ground floor's corridor; turning back, a tall thin dark figure
##             crosses the lit landing, stops, and goes slowly up the stairs
##             (levels/part1/stairs_sighting.gd, armed by back_inside). Out of
##             the lobby's way out: the 3rd"""),
])
print("patched")
