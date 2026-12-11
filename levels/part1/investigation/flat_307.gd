class_name Flat307
extends InvestigationBeat
## Scenes 3 and 4, apartment 307 (docs/investigation/02 v2).
##
##   in         307's door is the only one open. As he steps in the camcorder
##              is recording (if it was not, it starts: "the camera keeps
##              rolling"); the clip is tagged in_307, and six frames there
##              carry a timecode three minutes early (Type C). A dark figure
##              stands in the bedroom doorway for the tape only.
##   the TV     off, dusty. When he is near it and facing it (or after a
##              while): three knocks from behind it; it switches itself on,
##              static; its picture clears onto the room from the corner,
##              him at the TV and a pale woman by the door behind him (Maya,
##              for screens and the tape only). Static again, then off.
##              "That was not normal."
##   playback   once he has watched his 307 clip: "I didn't see anyone
##              standing there." footage_reviewed_307 opens 303 and 305.
##              The woman and the figure leave the tape.

@export var tv: HauntedTV
@export var maya: MayaGhost
@export var apparition: Occupant
## His body, for the TV's picture (CameraLayers.BODY).
@export var body: StandInMan
@export var knocks: AudioStream
@export var tv_near: float = 2.4
@export var tv_wait: float = 9.0
@export_group("Lines")
@export var lines_on_entering: Array[DialogueLine] = []
@export var lines_after_tv: Array[DialogueLine] = []
@export var lines_after_review: Array[DialogueLine] = []

var tv_done: bool = false
var _watched: float = 0.0
var _figure_tape_transform: Transform3D
var _maya_tape_transform: Transform3D
var _maya_in_tape: bool = false


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)
	camcorder().playback.shown.connect(_on_shown)
	camcorder().playback.closed.connect(_on_playback_closed)


func _on_flag_changed(name: StringName, value: bool) -> void:
	if value and name == &"entered_307" and not tv_done:
		_enter()


func _enter() -> void:
	var cam := camcorder()
	if cam.is_recording:
		cam.stop_recording()            # 307 on a clip of its own: playback opens on it
	else:
		caption("[The camcorder is recording]", 2.0)
	cam.start_recording()
	cam.tag(&"in_307")
	cam.splice(-180.0, 6)
	apparition.seen_by(Occupant.Seen.TAPE)
	apparition.appear(mark(&"BedroomFigure").global_position, mark(&"BedroomFigure").global_position + Vector3(0, 0, -1))
	_figure_tape_transform = apparition.global_transform
	var clip := cam.recording_clip
	if clip:
		clip.on_play = _show_tape_figures
		clip.on_stop = _hide_tape_figures
	say(lines_on_entering)
	await until(func() -> bool:
		return player.global_position.distance_to(tv.global_position) < tv_near and looking_at(tv.global_position) > 0.6, tv_wait)
	await _tv()


func _tv() -> void:
	tv_done = true
	camcorder().tag(&"in_307")
	sound(knocks, tv.global_position + tv.global_basis * Vector3(0, 0.5, -0.35), 0.0, false, 5.0)
	await wait(2.6)
	tv.set_on(true, false)
	await wait(1.0)
	# The woman by the door, behind him: on screens and on tape only.
	maya.appear(mark(&"TVWoman").global_position, player.global_position)
	InvestigationBeat.show_to(maya, CameraLayers.bit(CameraLayers.TAPE))
	_maya_tape_transform = maya.global_transform
	_maya_in_tape = true
	var feed := tv.feed_camera()
	feed.global_position = Vector3(21.7, 11.25, 3.95)
	feed.look_at(Vector3(24.6, 9.9, 0.7))
	feed.fov = 82.0
	tv.show_feed(3.6)
	flag(&"tv_woman_seen")
	await wait(4.4)
	tv.set_on(false, false)
	await wait(0.8)
	await say(lines_after_tv)
	objective("Review the footage")
	hint("{playback}: play back what you recorded. Look for what you did not see.", 7.0)


func _on_shown(clip: CamcorderClip, _t: float) -> void:
	if clip.has_tag(&"in_307") and not has(&"footage_reviewed_307"):
		_watched += get_process_delta_time()


func _on_playback_closed(_clip: CamcorderClip) -> void:
	if _watched < 2.0 or has(&"footage_reviewed_307"):
		return
	flag(&"footage_reviewed_307")
	_hide_tape_figures()
	await wait(0.6)
	await say(lines_after_review)
	objective("Search the other flats")


func _show_tape_figures() -> void:
	apparition.global_transform = _figure_tape_transform
	apparition.seen_by(Occupant.Seen.TAPE)
	apparition.visible = true
	# vanish() stops the model's AnimationPlayer; restore its idle pose on every
	# replay, not only its visibility and tape layer.
	apparition.play(&"Idle")
	if _maya_in_tape:
		maya.global_transform = _maya_tape_transform
		InvestigationBeat.show_to(maya, CameraLayers.bit(CameraLayers.TAPE))
		maya.visible = true
		maya.play(&"Idle")


func _hide_tape_figures() -> void:
	apparition.vanish()
	if _maya_in_tape:
		maya.vanish()
