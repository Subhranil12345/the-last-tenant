class_name GeneratorAndDouble
extends InvestigationBeat
## Scenes 10 and 11 (docs/investigation/02 v2).
##
##   generator  he opens the fuel valve and turns the switch: it runs
##              (props/generator/generator_set.gd); the stair and corridor
##              tubes and the basement come back. Maya's camcorder on its
##              charger chirps and wakes (props/decor/charging_camcorder.gd).
##   her clip   watching it plays her last recording: her face, clear for the
##              first time, alive (props/people/maya_recorded.gd; owner,
##              6 Dec 2026: not her ghost), talking to her camera; her lines;
##              a knock at her door, she turns; back to the lens: "Don't let
##              it-", and it cuts off.
##   his double his footsteps go on two steps after he stops. Through the
##              camera, at the hall's far end, a man in his clothes with his
##              back to him; played back, it raises its head before he does.
##   the clips  two clips on the card he never shot, stamped before he
##              arrived: A, him walking in through the gate, filmed from
##              inside the lobby; B, him on 307's cot, head down.
##   behind him his own words from the stairwell; then, through the camera, a
##              figure in his clothes behind him. He turns: nobody. Closer.
##              GET OUT.

@export var generator: GeneratorSet
@export var maya_camcorder: ChargingCamcorder
## Maya alive, on her own tape (owner, 6 Dec 2026: not her ghost).
@export var maya_recorded: MayaRecorded
## His double: standing (the hall, behind him), the clip-A walker, and seated (clip B).
@export var double: StandInMan
@export var walker: StandInMan
@export var seated: StandInMan
@export var steps: Array[AudioStream] = []
@export var knock: AudioStream
@export var lines_maya: Array[DialogueLine] = []
## His opening line, played back by the Occupant (no recording yet: caption).
@export var his_line_audio: AudioStream
@export_multiline var his_line_caption: String = "[From the stairwell, his own voice: “Let's see if there's anything here...”]"

## Her last recording: where her camera stood, where she stood, her door.
const MAYA_LENS := Vector3(23.25, 10.42, 1.3)
const MAYA_AT := Vector3(22.2, 9.0, 1.25)
const MAYA_DOOR := Vector3(25.5, 10.2, 0.4)

var maya_clip: CamcorderClip
var _maya_speech: Array[Vector2] = []    # [start, end] of each of her lines on the tape
var _maya_knock_at: float = 0.0
var clip_a: CamcorderClip
var clip_b: CamcorderClip
var _maya_watched: float = 0.0
var _false_clip_progress: Dictionary = {}
var _double_stage: int = 0          # 0 none, 1 waiting in the hall, 2 seen, 3 behind him, 4 done
var _clip_light: OmniLight3D
var _walked: float = 0.0
var _last_at: Vector3


func _ready() -> void:
	generator.started.connect(_on_generator)
	maya_camcorder.watch_requested.connect(_watch_maya)
	camcorder().playback.shown.connect(_on_shown)
	camcorder().playback.opened.connect(_on_playback_opened)
	camcorder().playback.closed.connect(_on_playback_closed)
	camcorder().raised_changed.connect(_on_raised)
	for figure in [double, walker, seated]:
		(figure as StandInMan).visible = false
	set_physics_process(false)


# --- Scene 10 ------------------------------------------------------------------------

func _on_generator() -> void:
	objective("")
	await wait(3.0)
	maya_camcorder.wake()
	await wait(1.2)
	caption("[A beep from the hall. On its charger, a camcorder has come on.]", 3.5)
	objective("See what is on it")
	maya_clip = _maya_clip()


func _maya_clip() -> CamcorderClip:
	var clip := CamcorderClip.new()
	clip.label = "MAYA'S CAMERA: LAST CLIP"
	# Her lines on the tape (the voice starts with it), the knock in the pause
	# before her last words, and the cut on them.
	_maya_speech.clear()
	var t := 0.0
	for line in lines_maya:
		t += line.delay_before
		_maya_speech.append(Vector2(t, t + line.get_duration()))
		t += line.get_duration()
	var last: Vector2 = _maya_speech.back()
	_maya_knock_at = last.x - 1.7
	var seconds := last.y + 0.15
	for i in int(seconds * 12.0) + 1:
		var at := i / 12.0
		var drift := Vector3(sin(at * 0.7) * 0.01, sin(at * 1.3) * 0.008, 0)
		clip.times.append(at)
		clip.poses.append(Transform3D(Basis.IDENTITY, MAYA_LENS + drift).looking_at(Vector3(22.2, 10.47, 1.25)))
		clip.fovs.append(50.0)
		clip.night.append(0)
	clip.start_clock = 0.0
	clip.length = seconds
	clip.cues.append({"t": _maya_knock_at, "stream": knock, "position": MAYA_DOOR, "volume_db": 2.0})
	clip.tags.append(&"maya_last")
	clip.on_play = func() -> void:
		maya_recorded.appear(MAYA_AT, MAYA_LENS)
		InvestigationBeat.show_to(maya_recorded, CameraLayers.bit(CameraLayers.TAPE))
		_stage_maya(0.0)
		_light(Vector3(23.1, 10.6, 1.35), 0.9)
		Voice.play(lines_maya, true)
	clip.on_stop = func() -> void:
		Voice.stop()
		maya_recorded.vanish()
		InvestigationBeat.show_to(maya_recorded, 1)
		_light(Vector3.ZERO, 0.0)
	return clip


## Maya on her tape at `t`: alive, talking to her camera (her mouth moves while
## a line of hers is spoken); at the knock she turns to the door, and back to
## the lens for her last words.
func _stage_maya(t: float) -> void:
	maya_recorded.hold(&"Talk", t)
	var open := 0.0
	for span in _maya_speech:
		# Eased in and out of each line, a syllable about twice a second.
		var on := smoothstep(span.x - 0.08, span.x + 0.08, t) * (1.0 - smoothstep(span.y - 0.08, span.y + 0.08, t))
		var syllable := 0.5 + 0.5 * sin(t * 13.0) * (0.75 + 0.25 * sin(t * 4.3))
		open = maxf(open, on * (0.12 + 0.3 * syllable))
	maya_recorded.set_mouth(open)
	var last: Vector2 = _maya_speech.back()
	var turned := smoothstep(_maya_knock_at + 0.3, _maya_knock_at + 0.7, t) 			* (1.0 - smoothstep(last.x - 0.5, last.x - 0.15, t))
	var to_lens := MAYA_LENS - MAYA_AT
	var to_door := MAYA_DOOR - MAYA_AT
	maya_recorded.rotation.y = lerp_angle(atan2(-to_lens.x, -to_lens.z), atan2(-to_door.x, -to_door.z), turned)


func _watch_maya() -> void:
	if maya_clip:
		if not camcorder().clips.has(maya_clip):
			camcorder().add_clip(maya_clip)
		camcorder().open_playback(maya_clip)


func _light(at: Vector3, energy: float) -> void:
	if energy <= 0.0:
		if _clip_light:
			_clip_light.queue_free()
			_clip_light = null
		return
	if _clip_light == null:
		_clip_light = OmniLight3D.new()
		_clip_light.omni_range = 4.0
		_clip_light.light_cull_mask = CameraLayers.tape_mask(0xFFFFF)
		add_child(_clip_light)
	_clip_light.global_position = at
	_clip_light.light_energy = energy


# --- playback -----------------------------------------------------------------------

func _on_playback_opened(clip: CamcorderClip) -> void:
	# Played back, the double raises its head before he does.
	if _double_stage == 2 and clip.has_tag(&"double"):
		double.visible = true
		double.head_down = true
		double.raise_head(1.2)


func _on_shown(clip: CamcorderClip, t: float) -> void:
	var dt := get_process_delta_time()
	if clip == maya_clip:
		_maya_watched += dt
		_stage_maya(t)
	elif clip == clip_a or clip == clip_b:
		if camcorder().playback.playing:
			var played := maxf(t - clip.first_time(), 0.0)
			_false_clip_progress[clip] = maxf(float(_false_clip_progress.get(clip, 0.0)), played)
		if clip == clip_a:
			var w := clampf((t - clip.first_time()) / maxf(clip.last_time() - clip.first_time(), 0.01), 0.0, 1.0)
			var from := mark(&"ClipAFrom").global_position
			var to := mark(&"ClipATo").global_position
			walker.global_position = from.lerp(to, w)
			walker.rotation.y = atan2(-(to - from).x, -(to - from).z)
			# His stride held to the tape's time, at the pace he crosses the frame
			# (the model's walk covers StandInMan.WALK_SPEED metres a second).
			var pace := from.distance_to(to) / maxf(clip.last_time() - clip.first_time(), 0.01)
			walker.hold_walk(t - clip.first_time(), pace / StandInMan.WALK_SPEED)


func _on_playback_closed(clip: CamcorderClip) -> void:
	if clip == maya_clip and _maya_watched > maya_clip.length - 3.0 and not has(StoryFlags.MAYA_FINAL_RECORDING_HEARD):
		flag(StoryFlags.MAYA_FINAL_RECORDING_HEARD)
		objective("")
		_last_at = player.global_position
		_walked = 0.0
		set_physics_process(true)
	elif (clip == clip_a or clip == clip_b) and not has(&"false_footage_seen"):
		var saw_a := float(_false_clip_progress.get(clip_a, 0.0)) >= 3.0
		var saw_b := float(_false_clip_progress.get(clip_b, 0.0)) >= 3.0
		if not saw_a or not saw_b:
			# Owner's playtest list, point 16: one clip watched and the
			# playback shut, he was stuck. The other one comes up first
			# next time, and he is told so.
			if saw_a or saw_b:
				camcorder().open_on = clip_b if saw_a else clip_a
				hint("One more clip on the card. {playback}: watch it.", 5.0)
			return
		flag(&"false_footage_seen")
		objective("")
		_double_stage = 3
		await wait(2.0)
		var stair := Vector3(1.5, -1.0, -2.5)
		if his_line_audio:
			sound(his_line_audio, stair, -2.0, false, 9.0)
		caption(his_line_caption, 4.0)
		await wait(3.0)
		if _double_stage == 3 and not camcorder().is_raised:
			hint("Raise the camcorder ({camera_raise}).", 4.0)


# --- Scene 11 -----------------------------------------------------------------------

## His footsteps go on after he stops: once he has walked a little, then
## stands still.
func _physics_process(delta: float) -> void:
	var at := player.global_position
	_walked += Vector2(at.x - _last_at.x, at.z - _last_at.z).length()
	_last_at = at
	if _walked > 1.5 and player.velocity.length() < 0.05:
		set_physics_process(false)
		_steps_go_on()


func _steps_go_on() -> void:
	for i in 2:
		await wait(0.45)
		var behind := player.global_position + player.global_basis.z * 1.2 + Vector3.UP * 0.05   # behind him
		if not steps.is_empty():
			sound(steps[i % steps.size()], behind, -3.0, false, 4.0)
	await wait(1.0)
	_double_stage = 1
	var stand := mark(&"DoubleHall")
	double.global_transform = stand.global_transform
	double.head_down = true
	double.seen_by(CameraLayers.bit(CameraLayers.LENS))
	double.visible = true
	hint("Raise the camcorder ({camera_raise}).", 4.0)


func _on_raised(raised: bool) -> void:
	var recording := camcorder().recording_clip
	if _double_stage == 1 and raised:
		camcorder().start_recording()
		camcorder().tag(&"double")
	elif _double_stage == 1 and not raised and recording and recording.has_tag(&"double"):
		_double_stage = 2
		double.seen_by(CameraLayers.bit(CameraLayers.TAPE))   # gone for his eyes; on the tape
		await wait(1.5)
		_add_false_clips()
	elif _double_stage == 3 and raised:
		_double_stage = 4
		_behind_him(3.4)


func _add_false_clips() -> void:
	if clip_a:
		return
	var arrived := camcorder().start_clock
	clip_a = _static_clip(mark(&"ClipACamera").global_position, mark(&"ClipATo").global_position + Vector3.UP * 1.1,
						  arrived - 26.0 * 60.0, 9.0)
	clip_a.on_play = func() -> void:
		walker.seen_by(CameraLayers.bit(CameraLayers.TAPE))
		walker.visible = true
	clip_a.on_stop = func() -> void: walker.visible = false
	var cot := mark(&"CotSeat")
	clip_b = _static_clip(mark(&"ClipBCamera").global_position, cot.global_position + Vector3.UP * 0.8,
						  arrived - 8.5 * 60.0, 7.0)
	clip_b.on_play = func() -> void:
		seated.global_transform = cot.global_transform
		seated.pose = StandInMan.Pose.SITTING
		seated.head_down = true
		seated.seen_by(CameraLayers.bit(CameraLayers.TAPE))
		seated.visible = true
		_light(cot.global_position + Vector3(-1.5, 2.0, -1.0), 0.6)
	clip_b.on_stop = func() -> void:
		seated.visible = false
		_light(Vector3.ZERO, 0.0)
	camcorder().stop_recording()
	camcorder().add_clip(clip_a)
	camcorder().add_clip(clip_b)
	caption("[Two more clips on the card. He didn't record them.]", 3.5)
	objective("Look at the clips")
	camcorder().open_on = clip_a
	hint("{playback}: the clips. Up and down to change clip.", 6.0)


## A clip that never moves, filmed from `eye` toward `target`, its clock
## starting at `clock`.
func _static_clip(eye: Vector3, target: Vector3, clock: float, seconds: float) -> CamcorderClip:
	var clip := CamcorderClip.new()
	clip.label = ""
	for i in int(seconds * 12.0):
		var t := clock + i / 12.0
		clip.times.append(t)
		clip.poses.append(Transform3D(Basis.IDENTITY, eye).looking_at(target))
		clip.fovs.append(58.0)
		clip.night.append(1)
	clip.start_clock = clock
	clip.length = seconds
	clip.tags.append(&"never_shot")
	return clip


func _behind_him(distance: float) -> void:
	var eye := player.camera.global_transform
	var back := Vector3(eye.basis.z.x, 0, eye.basis.z.z).normalized()
	double.global_position = Vector3(eye.origin.x, player.global_position.y, eye.origin.z) + back * distance
	double.rotation.y = atan2(back.x, back.z)
	double.head_down = false
	double.seen_by(CameraLayers.bit(CameraLayers.LENS))
	double.visible = true
	# He turns: nobody. Back to the camera: closer.
	await until(func() -> bool: return looking_at(double.global_position + Vector3.UP * 1.4) > 0.3, 8.0)
	double.visible = false
	if distance > 2.0:
		await until(func() -> bool: return camcorder().is_raised, 8.0)
		await _behind_him(1.6)
		return
	await wait(1.2)
	double.visible = false
	flag(StoryFlags.ESCAPE_STARTED)
	objective("GET OUT")
