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
		objective = "Check the caretaker's log in the lobby", place = "The lobby",
		also = [&"submission_shown", StoryFlags.GATE_ENTERED, StoryFlags.WINDOW_FIGURE_SEEN,
			StoryFlags.YARD_RUNNER_SEEN, StoryFlags.YARD_GATE_SLAMMED]},
	{flag = StoryFlags.LIFT_FIGURE_SEEN, at = Vector3(2.4, 0.0, -0.7), yaw = 90.0,
		objective = "Straighten the family portrait on 2F", place = "1F, by the lift"},
	{flag = StoryFlags.CORRIDOR_2_CLEAR, at = Vector3(11.2, 3.0, -0.8), yaw = -90.0,
		objective = "Enter room 203", place = "2F corridor"},
	{flag = StoryFlags.WATER_FROM_ABOVE, at = Vector3(13.5, 3.0, 1.35), yaw = 180.0,
		objective = "Find where the water comes from", place = "Room 203"},
	{flag = StoryFlags.CORRIDOR_3_CLEAR, at = Vector3(9.75, 6.0, -2.6), yaw = 180.0,
		objective = "Trace the water in 303", place = "3F repair bay"},
	{flag = StoryFlags.RISER_KNOCKS_HEARD, at = Vector3(13.5, 6.0, -0.8), yaw = 90.0,
		objective = "Follow the knocks upstairs", place = "3F corridor"},
	{flag = StoryFlags.MAYA_LANDING_SEEN, at = Vector3(2.3, 7.6, -4.4), yaw = 180.0,
		objective = "Follow the knocks upstairs", place = "The stairs to 4F"},
	{flag = StoryFlags.MAYA_LUNGED, at = Vector3(18.05, 6.0, -0.8), yaw = 90.0,
		objective = "Find a spare fuse in 303", place = "3F, the stair breaker"},
	{flag = StoryFlags.STAIRS_FREED, at = Vector3(18.05, 6.0, -0.8), yaw = 90.0,
		objective = "Go upstairs", place = "3F, the stair breaker"},
	{flag = StoryFlags.FOOTPRINTS_FOLLOWED, at = Vector3(13.5, 9.0, 1.7), yaw = 0.0,
		objective = "Follow the footprints", place = "Room 403"},
	{flag = StoryFlags.CHASE_305_SURVIVED, at = Vector3(16.9, 9.0, 5.2), yaw = 0.0,
		objective = "Room 407", place = "Room 405"},
	{flag = StoryFlags.CORRIDOR_4_CLEAR, at = Vector3(24.7, 9.0, -0.8), yaw = -90.0,
		objective = "Room 407", place = "4F, outside room 407"},
	{flag = StoryFlags.POWER_OUT, at = Vector3(4.0, 9.0, -0.8), yaw = 90.0,
		objective = "Go down", place = "4F, the head of the stairs"},
	{flag = &"occupant_seen", at = Vector3(7.4, -3.0, -0.8), yaw = -90.0,
		objective = "Find the generator", place = "The basement"},
	{flag = StoryFlags.OCCUPANT_HUNT_SURVIVED, at = Vector3(18.6, -3.0, -1.6), yaw = -90.0,
		objective = "Start the generator", place = "The basement"},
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
