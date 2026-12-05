class_name LobbyAndStairs
extends InvestigationBeat
## Scenes 1 and 2 (docs/investigation/02 v2). The 5 Dec lure and silhouette
## are levels/part1/stairs_sighting.gd (the Occupant imitating the last tenant).
##
##   knocks       three slow knocks from upstairs, as the silhouette goes out
##                of sight, or when he first stands at the foot of the stairs;
##                "Probably a loose door."; the playback hint
##   103's TV     on the 1st floor a television murmurs inside 103 (which has
##                none), and stops as he comes near: the Occupant at home
##   stair knocks on the way up to the 2nd floor, knocks from above; played
##                back they come from below
##   the shadow   on the 2nd floor's landing, through the camera only, a dark
##                shape crosses the far end of the corridor

@export var sighting: StairsSighting
## The Occupant figure for camera-only moments (lens / tape).
@export var apparition: Occupant
@export var knocks: AudioStream
@export var tv_murmur: AudioStream
@export var lines_after_knocks: Array[DialogueLine] = []

var _knocked: bool = false


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(name: StringName, value: bool) -> void:
	if not value:
		return
	match name:
		StoryFlags.FIGURE_ON_STAIRS:
			await until(func() -> bool: return not sighting.is_walking, 30.0)
			_knocks_upstairs()
		&"at_stairs_foot":
			if not has(StoryFlags.FIGURE_ON_STAIRS) or not sighting.is_walking:
				_knocks_upstairs()
		StoryFlags.POWER_OUT:
			objective("Find the flat from the photo")
		&"tv_103_heard":
			_tv_in_103()
		&"knocks_on_stairs":
			_knocks_on_the_stairs()
		&"second_floor_reached":
			_shadow()


func _knocks_upstairs() -> void:
	if _knocked:
		return
	_knocked = true
	await wait(0.6)
	sound(knocks, Vector3(1.5, 9.0 + 1.3, -0.8), 2.0, false, 14.0)
	flag(&"knocks_heard")
	await wait(3.6)
	await say(lines_after_knocks)
	objective("Find where the knocking came from")
	if camcorder().is_recording:
		hint("{playback}: play back what you recorded.", 6.0)
	else:
		hint("{camera_raise} and {record}: record.   {playback}: play it back.", 6.0)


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
