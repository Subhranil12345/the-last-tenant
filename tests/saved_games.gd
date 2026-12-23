class_name SavedGames
extends RefCounted
## The saves the playthrough made at each checkpoint (tests/data/
## checkpoint_saves.json), for the tests that go on from one.

const FILE := "res://tests/data/checkpoint_saves.json"

## The playthrough's step at whose end each one is saved: from that save he
## goes on with the next (building_playthrough_test --from-save).
const AFTER: Dictionary[StringName, String] = {
	&"lobby_entered": "inside the lobby",
	&"lift_figure_seen": "S2: a figure waiting at the lift",
	&"corridor_2_clear": "2F: put the family upright",
	&"water_from_above": "S3: water from above",
	&"corridor_3_clear": "3F: echo the three contacts",
	&"riser_knocks_heard": "S4: the door shuts on it; knocks climb the riser",
	&"maya_landing_seen": "S5: Maya is there already, past the end of the wall",
	&"maya_lunged": "S5: Maya strikes at the tripped breaker",
	&"stairs_freed": "S5: restore the stair lights",
	&"footprints_followed": "back to 303's door",
	&"chase_305_survived": "S7: he hides in the almirah; it comes in, stands at its doors, and goes",
	&"corridor_4_clear": "4F: learn to move quietly",
	&"maya_warning_heard": "S8: the TV fails; it is at his face; what the dead set shows him",
	&"escaped_307": "S8b: down the building, it after him and in his way",
	&"occupant_seen": "through the basement door (open since the power cut)",
	&"occupant_hunt_survived": "S10: the Occupant at the stairs end; the lamps die; he hides",
	&"generator_running": "S10: the valve, the switch: it runs",
	&"looped_to_third": "S11: out through the doors... the 3rd floor's corridor",
}


static func all() -> Dictionary:
	if not FileAccess.file_exists(FILE):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(FILE)) as Dictionary


static func write_all(saves: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FILE.get_base_dir()))
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify(saves, "\t") + "\n")
	file.close()


## What SaveGame.read() gave, as the file keeps it: no date, the flags sorted.
static func plain(saved: Dictionary) -> Dictionary:
	var flags: Array = (saved.flags as Array).map(func(f: StringName) -> String: return String(f))
	flags.sort()
	return {"place": saved.place, "flags": flags,
		"items": (saved.items as Array).map(func(i: StringName) -> String: return String(i))}


## Puts that checkpoint's save where SaveGame looks (the test has given it a
## path of its own) and asks to go on from it: the next level loaded does.
static func go_on_from(flag: StringName) -> bool:
	var save: Dictionary = all().get(String(flag), {})
	if save.is_empty():
		return false
	var file := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": SaveGame.VERSION, "checkpoint": String(flag), "place": save.place,
		"saved_at": "2026-12-23 21:40:05", "flags": save.flags, "items": save.items}))
	file.close()
	return SaveGame.continue_game()
