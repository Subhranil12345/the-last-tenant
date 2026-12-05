class_name GeneratorAndDouble
extends InvestigationBeat
## Scenes 10 and 11 (docs/investigation/02 v2).
##
##   generator  he opens the fuel valve and turns the switch: it runs
##              (props/generator/generator_set.gd); the stair and corridor
##              tubes and the basement come back. Maya's camcorder on its
##              charger chirps and wakes (props/decor/charging_camcorder.gd).
##   her clip   watching it plays her last recording: her face, clear for the
##              first time; her lines; a knock at her door; "Don't let it-".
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
@export var maya: MayaGhost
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

var maya_clip: CamcorderClip
var clip_a: CamcorderClip
var clip_b: CamcorderClip
var _maya_watched: float = 0.0
var _false_watched: float = 0.0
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
	var seconds := 4.0
	for line in lines_maya:
		seconds += line.delay_before + line.get_duration()
	seconds += 2.0
	var eye := Vector3(23.25, 10.42, 1.3)
	for i in int(seconds * 12.0):
		var t := i / 12.0
		var drift := Vector3(sin(t * 0.7) * 0.01, sin(t * 1.3) * 0.008, 0)
		clip.times.append(t)
		clip.poses.append(Transform3D(Basis.IDENTITY, eye + drift).looking_at(Vector3(22.2, 10.47, 1.25)))
		clip.fovs.append(50.0)
		clip.night.append(0)
	clip.start_clock = 0.0
	clip.length = seconds
	clip.cues.append({"t": seconds - 2.6, "stream": knock, "position": Vector3(25.5, 10.2, 0.4), "volume_db": 2.0})
	clip.tags.append(&"maya_last")
	clip.on_play = func() -> void:
		maya.appear(Vector3(22.2, 9.0, 1.25), eye)
		InvestigationBeat.show_to(maya, CameraLayers.bit(CameraLayers.TAPE))
		_light(Vector3(23.1, 10.6, 1.35), 0.9)
		Voice.play(lines_maya, true)
	clip.on_stop = func() -> void:
		Voice.stop()
		maya.vanish()
		InvestigationBeat.show_to(maya, 1)
		_light(Vector3.ZERO, 0.0)
	return clip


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
	elif clip == clip_a or clip == clip_b:
		_false_watched += dt
		if clip == clip_a:
			var w := clampf((t - clip.first_time()) / maxf(clip.last_time() - clip.first_time(), 0.01), 0.0, 1.0)
			var from := mark(&"ClipAFrom").global_position
			var to := mark(&"ClipATo").global_position
			walker.global_position = from.lerp(to, w)
			walker.rotation.y = atan2(-(to - from).x, -(to - from).z)


func _on_playback_closed(clip: CamcorderClip) -> void:
	if clip == maya_clip and _maya_watched > maya_clip.length - 3.0 and not has(StoryFlags.MAYA_FINAL_RECORDING_HEARD):
		flag(StoryFlags.MAYA_FINAL_RECORDING_HEARD)
		objective("")
		_last_at = player.global_position
		_walked = 0.0
		set_physics_process(true)
	elif (clip == clip_a or clip == clip_b) and _false_watched > 3.0 and not has(&"false_footage_seen"):
		flag(&"false_footage_seen")
		await wait(2.0)
		var stair := Vector3(1.5, -1.0, -2.5)
		if his_line_audio:
			sound(his_line_audio, stair, -2.0, false, 9.0)
		caption(his_line_caption, 4.0)
		await wait(3.0)
		_double_stage = 3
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
