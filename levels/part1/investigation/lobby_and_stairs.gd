class_name LobbyAndStairs
extends InvestigationBeat
## Scenes 1 and 2 (docs/investigation/02 v2). The 5 Dec lure and silhouette
## are levels/part1/stairs_sighting.gd (the Occupant imitating the last tenant).
##
##   knocks       three slow knocks from upstairs, when he reaches the far end
##                of the corridor (where the lure drew him) or first stands at
##                the foot of the stairs;
##                "Probably a loose door."; the playback hint
##   103's TV     on the 1st floor a television murmurs inside 103 (which has
##                none), and stops as he comes near: the Occupant at home
##   stair knocks on the way up to the 2nd floor, knocks from above; played
##                back they come from below
##   the shadow   on the 2nd floor's landing, through the camera only, a dark
##                shape crosses the far end of the corridor
##   3rd floor    "Find where the knocking came from" is done on the 3rd
##                floor's landing (not at the stairs, nor by the power cut)

@export var sighting: StairsSighting
## The Occupant figure for camera-only moments (lens / tape).
@export var apparition: Occupant
@export var knocks: AudioStream
@export var tv_murmur: AudioStream
@export var lines_after_knocks: Array[DialogueLine] = []
@export var lines_after_stairs_power_cut: Array[DialogueLine] = []

var _knocked: bool = false
var _lobby_called_at_msec: int = -1

const MIN_KNOCK_DELAY_AFTER_HELLO := 9.0


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(name: StringName, value: bool) -> void:
	if not value:
		return
	match name:
		StoryFlags.LOBBY_CALLED_OUT:
			if _lobby_called_at_msec < 0:
				_lobby_called_at_msec = Time.get_ticks_msec()
		StoryFlags.CORRIDOR_END_REACHED, &"at_stairs_foot":
			_knocks_upstairs()
		StoryFlags.STAIRS_POWER_CUT_PENDING:
			_stairs_power_cut()
		StoryFlags.POWER_OUT:
			_objective_after_power_cut()
		&"tv_103_heard":
			_tv_in_103()
		&"knocks_on_stairs":
			_knocks_on_the_stairs()
		&"second_floor_reached":
			_shadow()
		StoryFlags.THIRD_FLOOR_REACHED:
			_on_third_floor()


func _knocks_upstairs() -> void:
	if _knocked:
		return
	_knocked = true
	if _lobby_called_at_msec >= 0:
		var elapsed := float(Time.get_ticks_msec() - _lobby_called_at_msec) / 1000.0
		var remaining := MIN_KNOCK_DELAY_AFTER_HELLO - elapsed
		if remaining > 0.0:
			await wait(remaining)
	await wait(0.6)
	sound(knocks, Vector3(1.5, 9.0 + 1.3, -0.8), 2.0, false, 14.0)
	flag(&"knocks_heard")
	await wait(3.6)
	await say(lines_after_knocks)
	flag(StoryFlags.GROUND_KNOCK_RESPONSE_FINISHED)
	# Done where the knocks came from: up on the 3rd floor (THIRD_FLOOR_REACHED).
	if not has(StoryFlags.THIRD_FLOOR_REACHED):
		objective("Find where the knocking came from")
	if camcorder().is_recording:
		hint("{playback}: play back what you recorded.", 6.0)
	else:
		hint("{camera_raise} and {record}: record.   {playback}: play it back.", 6.0)


func _stairs_power_cut() -> void:
	if has(StoryFlags.POWER_OUT):
		return
	await until_flag(StoryFlags.GROUND_KNOCK_RESPONSE_FINISHED)
	await wait(0.45)
	if has(StoryFlags.POWER_OUT):
		return  # The lift was called while the stair beat was playing.
	if Voice.is_playing:
		await Voice.sequence_finished
	flag(StoryFlags.POWER_OUT)
	Voice.play(lines_after_stairs_power_cut)
	if not lines_after_stairs_power_cut.is_empty():
		await Voice.sequence_finished
	Events.tutorial_prompt_shown.emit("Press {flashlight} for the camcorder's night vision", 5.0)


## The power cut keeps the knocking objective (owner's playtest list, point 3:
## it ticked itself at the foot of the stairs, before he had gone anywhere):
## only a cut before he has heard any knocks gives him the photo's flat to find.
func _objective_after_power_cut() -> void:
	await get_tree().process_frame
	if Voice.is_playing:
		await Voice.sequence_finished
	if not has(&"knocks_heard"):
		objective("Find the flat from the photo")


## Up on the 3rd floor, where the knocks came from: the flat in the photo is
## on this floor (his opening line: "a light on the third floor").
func _on_third_floor() -> void:
	if GameState.objective == "Find where the knocking came from":
		objective("Find the flat from the photo")


func _tv_in_103() -> void:
	var at := Vector3(13.5, 3.0 + 1.2, 1.2)                    # inside 103, past its door
	var audio := sound(tv_murmur, at, -4.0, false, 5.0)
	if audio == null:
		return
	# It stops as he comes near the door.
	await until(func() -> bool: return player.global_position.distance_to(at) < 4.0 or not is_instance_valid(audio) or not audio.playing, 12.0)
	if is_instance_valid(audio):
		audio.stop()
		audio.queue_free()


func _knocks_on_the_stairs() -> void:
	# Heard from above; the camcorder's microphone has them from below.
	var above := Vector3(1.5, 9.0 + 1.3, -3.0)
	var below := Vector3(1.5, 0.0 + 1.3, -3.0)
	if knocks:
		var audio := AudioStreamPlayer3D.new()
		audio.bus = &"SFX"
		audio.stream = knocks
		audio.unit_size = 12.0
		add_child(audio)
		audio.global_position = above
		audio.play()
		audio.finished.connect(audio.queue_free)
		camcorder().hear(knocks, below)
	caption("[Three knocks, from above]", 2.5)


func _shadow() -> void:
	var from := mark(&"ShadowFrom").global_position
	var to := mark(&"ShadowTo").global_position
	apparition.seen_by(Occupant.Seen.LENS)
	apparition.appear(from, to)
	apparition.play(&"Walk")
	var tween := create_tween()
	tween.tween_property(apparition, "global_position", to, 1.8)
	await tween.finished
	apparition.vanish()
	apparition.seen_by(Occupant.Seen.EVERYONE)
