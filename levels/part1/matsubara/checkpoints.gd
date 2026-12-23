class_name Checkpoints
extends RefCounted
## Where Part I saves itself, in the order he comes to them (part1.gd writes
## the save when one of these flags is set; autoload/save_game.gd keeps it).
## Continue puts him at `at`, facing `yaw`, with that `objective`; each beat
## rebuilds what its scenes had changed from the flags (InvestigationBeat.resume).
##
## `also`: what counts as done with it, though it may still have been playing
## (he can run from the gate into the lobby before the bicycle's bell rings).
## tests/data/checkpoint_saves.json holds the flags the playthrough really had
## at each one; save_test loads them all.

const TABLE: Array[Dictionary] = [
	{flag = StoryFlags.LOBBY_ENTERED, at = Vector3(4.0, 0.0, 6.2), yaw = 0.0,
		objective = "Look for the caretaker", place = "The lobby",
		also = [&"submission_shown", StoryFlags.GATE_ENTERED, StoryFlags.WINDOW_FIGURE_SEEN,
			StoryFlags.YARD_RUNNER_SEEN, StoryFlags.YARD_GATE_SLAMMED]},
	{flag = StoryFlags.LIFT_FIGURE_SEEN, at = Vector3(2.4, 0.0, -0.7), yaw = 90.0,
		objective = "Find a way up to 407", place = "1F, by the lift"},
	{flag = StoryFlags.CORRIDOR_2_CLEAR, at = Vector3(11.2, 3.0, -0.8), yaw = -90.0,
		objective = "Find what unlocked", place = "2F corridor"},
	{flag = StoryFlags.WATER_FROM_ABOVE, at = Vector3(13.5, 3.0, 1.35), yaw = 180.0,
		objective = "Find where the water comes from", place = "Room 203"},
	{flag = StoryFlags.CORRIDOR_3_CLEAR, at = Vector3(9.75, 6.0, -2.6), yaw = 180.0,
		objective = "Find where the water comes from", place = "3F repair bay"},
	{flag = StoryFlags.RISER_KNOCKS_HEARD, at = Vector3(13.5, 6.0, -0.8), yaw = 90.0,
		objective = "Follow the knocking", place = "3F corridor"},
	{flag = StoryFlags.MAYA_LANDING_SEEN, at = Vector3(0.75, 6.0, -0.95), yaw = 0.0,
		objective = "Follow the knocking", place = "The stairs to 4F"},
	{flag = StoryFlags.MAYA_LUNGED, at = Vector3(18.05, 6.0, -0.8), yaw = 90.0,
		objective = "The breaker needs a fuse", place = "3F, the stair breaker"},
	{flag = StoryFlags.STAIRS_FREED, at = Vector3(18.05, 6.0, -0.8), yaw = 90.0,
		objective = "Go up", place = "3F, the stair breaker"},
	{flag = StoryFlags.FOOTPRINTS_FOLLOWED, at = Vector3(13.5, 9.0, 1.7), yaw = 0.0,
		objective = "Follow the footprints", place = "Room 403"},
	{flag = StoryFlags.CHASE_305_SURVIVED, at = Vector3(16.9, 9.0, 5.2), yaw = 0.0,
		objective = "Room 407", place = "Room 405"},
	{flag = StoryFlags.CORRIDOR_4_CLEAR, at = Vector3(24.7, 9.0, -0.8), yaw = -90.0,
		objective = "Room 407", place = "4F, outside room 407"},
	{flag = StoryFlags.MAYA_WARNING_HEARD, at = Vector3(22.8, 9.0, 2.2), yaw = -90.0,
		objective = "Get out", place = "Room 407"},
	{flag = StoryFlags.ESCAPED_307, at = Vector3(0.75, 0.0, -0.95), yaw = 180.0,
		objective = "Get the power back", place = "1F, the foot of the stairs"},
	{flag = &"occupant_seen", at = Vector3(7.4, -3.0, -0.8), yaw = -90.0,
		objective = "Get the power back", place = "The basement"},
	{flag = StoryFlags.OCCUPANT_HUNT_SURVIVED, at = Vector3(18.6, -3.0, -1.6), yaw = -90.0,
		objective = "Get the power back", place = "The basement"},
	{flag = StoryFlags.GENERATOR_RUNNING, at = Vector3(40.75, -3.6, -2.1), yaw = 90.0,
		objective = "Get out", place = "The generator room"},
	{flag = StoryFlags.LOOPED_TO_THIRD, at = Vector3(4.4, 9.0, -0.8), yaw = -90.0,
		objective = "Get out", place = "4F again"},
]


## The doors (Building/Doors) he has gone through once each flag is set: they
## stand open in a saved game, as he had pushed them, not ajar in his way (from
## inside, a leaf left ajar is pulled, not pushed). 203's slammed after him.
const PASSED: Dictionary[StringName, String] = {
	StoryFlags.ENTERED_103: "Door_103", StoryFlags.ENTERED_303: "Door_303", StoryFlags.ENTERED_305: "Door_305",
	&"entered_307": "Door_307", &"in_basement_hall": "Door_Basement", &"in_generator_room": "Door_GeneratorRoom",
}

## Checkpoints that are gone, because the scene they stood in was rebuilt: a
## save made there goes on from `to`, with what came after it undone.
const RETIRED: Dictionary[StringName, Dictionary] = {
	# 407 and the way down from it (23 Dec 2026): back to its door.
	StoryFlags.POWER_OUT: {to = StoryFlags.CORRIDOR_4_CLEAR, undone = [&"entered_307", StoryFlags.TV_307_SEEN,
		StoryFlags.MAYA_WARNING_HEARD, StoryFlags.ESCAPED_307, StoryFlags.POWER_OUT]},
}


## A saved game (SaveGame.read()) as this version of the story has it.
static func brought_up_to_date(saved: Dictionary) -> Dictionary:
	var gone: Dictionary = RETIRED.get(saved.checkpoint, {})
	if gone.is_empty():
		return saved
	var now := saved.duplicate(true)
	now.checkpoint = gone.to
	now.place = TABLE[index_of(gone.to as StringName)].place
	for flag: StringName in gone.undone:
		(now.flags as Array[StringName]).erase(flag)
	return now


## Which one `flag` is (0 the first), or -1.
static func index_of(flag: StringName) -> int:
	for i in TABLE.size():
		if TABLE[i].flag == flag:
			return i
	return -1


## A saved game's flags, with what its checkpoint counts as done.
static func flags_for(index: int, saved: Array[StringName]) -> Array[StringName]:
	var flags := saved.duplicate()
	for done: StringName in TABLE[index].get("also", []):
		if not flags.has(done):
			flags.append(done)
	return flags
