class_name Camcorder
extends Node3D
## The investigator's consumer camcorder, the game's main tool (story bible
## v1.0 section 6; docs/investigation/04_camera_spec.md; owner approved
## 5 Dec 2026). It sits under the player's camera, in his right hand.
##
##   lowered   the normal view. A recording started while raised runs on.
##   raised    hold [camera_raise]: the view becomes the viewfinder (REC or
##             STBY, timecode, battery, card time, zoom, NIGHT), and the
##             player's camera draws the `lens` layer instead of `eye_only`
##             (CameraLayers). Sprinting lowers it.
##   record    [record] while raised starts or stops a clip. (It shares the
##             left mouse button with interact: raised, the click records; E
##             still interacts.)
##   zoom      [zoom_in] / [zoom_out] while raised: 70 down to 7 degrees, at
##             the speed of a small zoom motor. Mouse look slows with it.
##   night     only with `night_vision` (off since the Japanese conversion,
##             decision D4, approved 13 Dec 2026: the phone torch is his light,
##             on F, and the camcorder an optional recorder). With it,
##             [flashlight] (F) or [night_mode]: night vision. Lowered, it comes
##             up in night mode and stays up until F again; raised, F turns
##             night mode on and off. Green-grey mono, the gain up, an infrared
##             lamp that lights a few metres.
##   torch     without night vision, raising it puts the phone torch away (one
##             hand holds the camcorder) and lowering it brings the torch back.
##   playback  [playback]: the clips on its card (playback.gd). It stops a
##             recording and lowers the camera first.
##
## A clip (CamcorderClip) keeps the camera's path at 12 samples a second and
## what its microphone heard: the story calls hear() for its sounds, tag()
## to mark what a clip holds, splice() for a stretch whose timecode is wrong
## (Type C), and add_clip() for clips he never shot.
##
## In his hand (lowered) the model shows; recording, its flip screen shows
## the lens live (a small SubViewport at `lcd_rate` frames a second) and its
## REC lamp is lit. The model, like the phone, is drawn for his eyes only
## (`eye_only`), so the lens never sees the hand that holds it.
##
## Off (`available` false) until a level hands it to him: the Puja story has
## no camera. The battery drains only while it is on (raised or recording).
## Until `floor_until_flag` is set it never goes below `battery_floor`, so no
## required beat can be lost to it (spec section 4). The night's clock runs
## from `start_clock`. Recording keeps a list of clips; their frames and the
## playback are phase 2.

signal raised_changed(raised: bool)
signal recording_changed(recording: bool)
signal night_mode_changed(on: bool)
## A clip went onto the card.
signal clip_saved(clip: CamcorderClip)

## What the autofocus may settle on: the things he can look at or take
## (ExamineItem, PickupItem), never the clutter round them.
const FOCUS_GROUP := &"camera_focus"
## How often the autofocus looks for something (seconds).
const FOCUS_INTERVAL := 0.1

## Night vision on F / N (The Investigation). Off: F is the phone torch
## (decision D4 of the Japanese conversion, approved 13 Dec 2026).
@export var night_vision: bool = false
## Whether he has it. Taking it away stops a recording and lowers it.
@export var available: bool = false:
	set(value):
		available = value
		if is_node_ready():
			if not value:
				shut_down()
			_show_hand()
## Hold the key to keep it raised (true), or press once to raise and again to
## lower (false).
@export var hold_to_raise: bool = true

@export_group("Optics")
@export var wide_fov: float = 70.0
@export var tele_fov: float = 7.0
## Wheel steps from wide to tele.
@export var zoom_steps: int = 12
## How fast the zoom motor runs: the whole range in 1/zoom_rate seconds.
@export var zoom_rate: float = 0.6

@export_group("Power")
## Percent of the battery per minute: on, recording, and the extra in night mode.
@export var standby_drain: float = 0.8
@export var record_drain: float = 1.6
@export var night_drain: float = 0.6
## The level it stops at until `floor_until_flag` is set (empty: no floor).
@export var battery_floor: float = 8.0
@export var floor_until_flag: StringName = &"generator_running"

@export_group("Clock")
## The night's clock when the level starts, in seconds after midnight
## (83220 = 23:07:00, owner approved 5 Dec 2026).
@export var start_clock: float = 83220.0
## How many minutes the card holds.
@export var card_minutes: float = 120.0

@export_group("Night mode")
## How far the infrared lamp throws (owner, 11 Dec 2026: "it can only be
## thrown at a max distance of lets say 5m so that the player has to go
## forward to see what's in the dark"; the room redesign, approved 12 Dec
## 2026, takes it to 4.5 m: from a doorway he sees half a room). It falls off
## steeply toward it and casts shadows.
@export var ir_range: float = 4.5
## Brighter than before the redesign (3.0): the cone is narrower and its rim
## softer, and a corridor's walls must still show to about 3 m.
@export var ir_energy: float = 3.5
## The lamp's cone: degrees from its axis to its rim (SpotLight3D
## spot_angle; 56 degrees edge to edge, was 64): less of the room in each
## look, so he sweeps.
@export var ir_cone: float = 28.0
## How the light fades toward the cone's rim (SpotLight3D
## spot_angle_attenuation). Measured in this engine (12 Dec 2026, a wall lit
## at each value): under 1 the pool stays flat and stops at a hard circle;
## over 1 it fades from the middle out (at 90% of the radius 1 keeps a fifth
## of the middle's light, 2 a tenth). 1.2 softens the rim and still lights a
## 1.2 m corridor's walls, which stand at the cone's edges (at 1.5 and 2 the
## 3rd floor's grimy walls went black).
@export var ir_rim: float = 1.2
## Where the lamp sits while the camcorder is at his eye, from his eye: right
## of and below the eyepiece. Off his eye, so what it lights throws shadows he
## can see, and they move as he does. Only 4 cm ahead: further forward, the
## first hand's breadth of its beam, where it lights the haze hardest, came
## into the bottom of the picture as a bright blob.
@export var ir_mount := Vector3(0.10, -0.09, -0.04)
## Where its beam and the lens's view cross, ahead of the lens.
@export var ir_converge: float = 3.0
## How much of it the indoor haze scatters back into the lens.
@export var ir_fog_energy: float = 0.08

@export_group("Autofocus")
## How near a thing must be for the autofocus to settle on it (metres from
## the lens to its middle; room redesign, approved 12 Dec 2026). It is how a
## clue stands out from the clutter: no icon, no glow.
@export var focus_range: float = 2.5
## How near the middle of the picture: a share of half the picture's height.
@export var focus_cone: float = 0.6

@export_group("Flip screen")
## How often its picture updates while it is live (frames a second).
@export var lcd_rate: float = 15.0

var is_raised: bool = false
var is_recording: bool = false
var is_night: bool = false
## The lens: 0 wide .. 1 tele, moving toward zoom_target.
var zoom: float = 0.0
var zoom_target: float = 0.0
## Percent.
var battery: float = 100.0
## Seconds after midnight.
var clock: float = 0.0
## Seconds of card used.
var card_used: float = 0.0
## Pictures the flip screen has drawn (it draws at lcd_rate while live).
var lcd_frames: int = 0
## The clips on the card, in order.
var clips: Array[CamcorderClip] = []
## The clip the playback key opens on next (once; then the newest again).
## A story sets it to the clip it still wants him to watch.
var open_on: CamcorderClip
## The clip being recorded (null when not recording).
var recording_clip: CamcorderClip
## What the autofocus has settled on while raised, or null.
var focus_target: Node3D

var _player: Player
var _camera: Camera3D
var _eye_fov: float = 72.0
var _base_mask: int = 0
var _sample_wait: float = 0.0
var _viewfinder_forced: bool = false
## Raised by F for night vision: stays up until F again.
var _night_view: bool = false
## The phone torch was on when it came up (it comes back on when lowered).
var _torch_was_on: bool = false
var _ir: SpotLight3D
var _lcd_wait: float = 0.0
var _focus_wait: float = 0.0
var _lcd_material := ShaderMaterial.new()
var _rec_material := StandardMaterial3D.new()
## The hand's rest pose (camcorder.tscn), and what moves it: coming down from
## his eye or up from his side (0..1 done), the lag behind his looking round,
## the walk.
var _hold: Transform3D
var _entering: float = 1.0
var _enter_from: Transform3D
var _was_shown: bool = false
var _look_lag := Vector2.ZERO
var _last_look: Basis
var _step_phase: float = 0.0
var _came_from_eye: bool = false

## Where the hand starts when it comes down from his eye, and when it comes
## up from his side (relative to the camera, like the rest pose), and how long
## it takes to get to rest.
var _hand_from_eye := Transform3D(Basis.from_euler(Vector3(0.55, -0.35, 0.1)), Vector3(0.07, -0.05, -0.2))
var _hand_from_side := Transform3D(Basis.from_euler(Vector3(-0.6, 0.3, 0.0)), Vector3(0.26, -0.5, -0.22))
const HAND_ENTER_TIME := 0.32

@onready var _viewfinder: Viewfinder = $Viewfinder
## The card's clips, full screen.
@onready var playback: Playback = $Playback
@onready var _model: Node3D = $Model
@onready var _lcd: SubViewport = $LcdViewport
@onready var _lcd_camera: Camera3D = $LcdViewport/LcdCamera
@onready var _lcd_screen: MeshInstance3D = _model.find_child("Camcorder_Handheld_Screen", true, false)
@onready var _rec_lamp: MeshInstance3D = _model.find_child("Camcorder_Handheld_RecLamp", true, false)


func _ready() -> void:
	clock = start_clock
	_camera = get_parent() as Camera3D
	var node := get_parent()
	while node and not node is Player:
		node = node.get_parent()
	_player = node as Player
	_eye_fov = _camera.fov
	_base_mask = _camera.cull_mask
	# His eyes never see what is only for the lens or the tape, camera or not.
	_camera.cull_mask = CameraLayers.eye_mask(_base_mask)
	_ir = make_ir_lamp()
	_ir.name = "InfraredLamp"
	_ir.transform = ir_lamp_mount()
	_ir.visible = false
	add_child(_ir)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = CameraLayers.bit(CameraLayers.EYE_ONLY)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# In his hand the camcorder's own strap is hidden: his arm's strap
	# (Protagonist_Arm_Strap, in the Arm) runs over the back of his hand into
	# the same brackets (owner, 11 Dec 2026: the hand did not hold it).
	var own_strap := _model.find_child("Camcorder_Handheld_Strap", true, false) as Node3D
	if own_strap:
		own_strap.visible = false
	_hold = _model.transform
	_last_look = _camera.global_basis
	_lcd_camera.cull_mask = CameraLayers.lens_mask(_base_mask)
	_lcd.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_lcd_material.shader = preload("res://player/camcorder/lcd_screen.gdshader")
	_lcd_material.set_shader_parameter(&"picture", _lcd.get_texture())
	_lcd_screen.material_override = _lcd_material
	_rec_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rec_material.albedo_color = Color(1.0, 0.08, 0.05)
	_rec_material.emission_enabled = true
	_rec_material.emission = Color(1.0, 0.1, 0.05)
	_rec_material.emission_energy_multiplier = 3.0
	_show_hand()


func _unhandled_input(event: InputEvent) -> void:
	if not available or playback.is_open():
		return
	# Letting go always lowers it, even if control was taken meanwhile (but
	# not when F holds it up for night vision).
	if hold_to_raise and event.is_action_released(&"camera_raise"):
		if not _night_view:
			lower()
		return
	if _player.is_input_locked():
		return
	if event.is_action_pressed(&"playback"):
		open_playback()
		get_viewport().set_input_as_handled()
	elif night_vision and (event.is_action_pressed(&"flashlight") or event.is_action_pressed(&"night_mode")):
		toggle_night_view()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"camera_raise"):
		if is_raised and not hold_to_raise:
			lower()
		else:
			raise()
		get_viewport().set_input_as_handled()
	elif not is_raised:
		return
	elif event.is_action_pressed(&"record"):
		toggle_recording()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"zoom_in"):
		step_zoom(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"zoom_out"):
		step_zoom(-1)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	clock += delta
	if not available:
		return
	if is_on():
		_drain(delta)
	if is_recording:
		card_used += delta
		_sample_wait -= delta
		if _sample_wait <= 0.0:
			_sample_wait += 1.0 / 12.0
			_sample()
		if card_used >= card_minutes * 60.0:
			stop_recording()
	# Sprinting lowers it, except night vision brought up by F: in the dark it
	# is his only light (owner, 5 Dec 2026: no phone torch). The phone coming
	# out puts it away (the phone is drawn for his eyes, not the lens).
	if is_raised and ((_player.is_sprinting and not _night_view) or _phone_out()):
		lower()
	zoom = move_toward(zoom, zoom_target, zoom_rate * delta)
	if is_raised:
		_camera.fov = fov_at(zoom)
		_player.look_scale = _camera.fov / _eye_fov
		_focus_wait -= delta
		if _focus_wait <= 0.0:
			_focus_wait = FOCUS_INTERVAL
			focus_target = find_focus()
		_viewfinder.show_state(self)
	elif _viewfinder_forced:
		_viewfinder.show_state(self)
	elif is_lcd_live():
		_lcd_wait -= delta
		if _lcd_wait <= 0.0:
			_lcd_wait = maxf(_lcd_wait + 1.0 / lcd_rate, 0.0)   # keeps the rate, never catches up in a burst
			_lcd_camera.global_transform = _camera.global_transform
			_lcd_camera.fov = fov_at(zoom)
			_lcd.render_target_update_mode = SubViewport.UPDATE_ONCE
			lcd_frames += 1
	_show_hand()
	_move_hand(delta)


## On: raised, or recording.
func is_on() -> bool:
	return available and battery > 0.0 and (is_raised or is_recording)


## In his hand and recording: the flip screen shows the lens.
func is_lcd_live() -> bool:
	return available and is_recording and not is_raised


## Brings it up to his eye: the view becomes the viewfinder.
func raise() -> void:
	if not available or is_raised or battery <= 0.0 or (_player.is_sprinting and not _night_view):
		return
	is_raised = true
	# One hand holds the camcorder: the torch goes away while it is up.
	_torch_was_on = not night_vision and _player.flashlight.is_on
	if _torch_was_on:
		_player.flashlight.set_on(false, false)
	_camera.cull_mask = CameraLayers.lens_mask(_base_mask)
	_camera.fov = fov_at(zoom)
	_player.look_scale = _camera.fov / _eye_fov
	_ir.visible = is_night
	_viewfinder.set_active(true, self)
	_show_hand()
	Events.camcorder_raised.emit(true)
	raised_changed.emit(true)


## Shows the viewfinder's read-outs over whatever camera is drawing (the
## last shot: the camcorder left recording on the floor of 307).
func show_viewfinder(on: bool) -> void:
	_viewfinder_forced = on
	_viewfinder.set_active(on, self)


## Brief static across the viewfinder, even if he has lowered the camcorder.
func static_burst(seconds: float = 0.42) -> void:
	_viewfinder.burst_static(seconds, is_raised or _viewfinder_forced)


## F: night vision. Lowered, it comes up in night mode (and stays up);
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
		_night_view = true
		raise()
		_night_view = is_raised


## Takes it from his eye. A recording runs on.
func lower() -> void:
	_night_view = false
	if not is_raised:
		return
	is_raised = false
	if _torch_was_on:
		_torch_was_on = false
		_player.flashlight.set_on(true, false)
	_came_from_eye = true
	_camera.cull_mask = CameraLayers.eye_mask(_base_mask)
	_camera.fov = _eye_fov
	_player.look_scale = 1.0
	_ir.visible = false
	focus_target = null
	_focus_wait = 0.0
	_viewfinder.set_active(false, self)
	_show_hand()
	Events.camcorder_raised.emit(false)
	raised_changed.emit(false)


func toggle_recording() -> void:
	if is_recording:
		stop_recording()
	else:
		start_recording()


func start_recording() -> void:
	if is_recording or not available or battery <= 0.0 or card_used >= card_minutes * 60.0:
		return
	is_recording = true
	recording_clip = CamcorderClip.new()
	recording_clip.number = clips.size() + 1
	recording_clip.start_clock = clock
	_sample_wait = 1.0 / 12.0
	_sample()
	_show_hand()
	recording_changed.emit(true)


## Ends the clip and files it.
func stop_recording() -> void:
	if not is_recording:
		return
	is_recording = false
	_sample()
	var clip := recording_clip
	recording_clip = null
	clip.number = clips.size() + 1
	clip.length = clock - clip.start_clock
	clips.append(clip)
	_show_hand()
	recording_changed.emit(false)
	clip_saved.emit(clip)


## Its microphone hears `stream` at `position` (only while recording).
## `tape_only` sounds are not played here: the caller plays the live ones.
func hear(stream: AudioStream, position: Vector3, volume_db: float = 0.0) -> void:
	if is_recording and stream:
		recording_clip.cues.append({"t": clock, "stream": stream, "position": position, "volume_db": volume_db})


## Marks what the clip being recorded holds.
func tag(what: StringName) -> void:
	if is_recording and not recording_clip.tags.has(what):
		recording_clip.tags.append(what)


## The next `samples` of the clip being recorded carry a timecode `offset`
## seconds off (Type C: frames from another time).
func splice(offset: float, samples: int) -> void:
	if is_recording:
		recording_clip.splices.append({"from": recording_clip.sample_count(), "count": samples, "offset": offset})


## Puts a clip he never shot onto the card.
func add_clip(clip: CamcorderClip) -> void:
	clip.number = clips.size() + 1
	clips.append(clip)
	clip_saved.emit(clip)


## The newest clip with `what` in its tags, or null.
func find_clip(what: StringName) -> CamcorderClip:
	for i in range(clips.size() - 1, -1, -1):
		if clips[i].has_tag(what):
			return clips[i]
	return null


## Opens playback (on `which`, or the newest clip). False with an empty card.
func open_playback(which: CamcorderClip = null) -> bool:
	if not available or clips.is_empty() and not is_recording:
		return false
	stop_recording()
	lower()
	if which == null and open_on in clips:
		which = open_on
	open_on = null
	return playback.open(self, _player, _base_mask, which)


## Where the camera is filming from: his eye when raised, his hand when not.
func lens_transform() -> Transform3D:
	if is_raised:
		return _camera.global_transform
	return _camera.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.17, -0.2, -0.3))


func _sample() -> void:
	recording_clip.times.append(clock)
	recording_clip.poses.append(lens_transform())
	recording_clip.fovs.append(_camera.fov if is_raised else fov_at(zoom))
	# 2: night mode with the lamp lit (at his eye), 1: night mode without it
	# (in his hand), 0: day (CamcorderClip.night).
	recording_clip.night.append((2 if _ir.visible else 1) if is_night else 0)


## One wheel step toward tele (+1) or wide (-1).
func step_zoom(direction: int) -> void:
	var step := 1.0 / float(zoom_steps)
	zoom_target = clampf(snappedf(zoom_target + direction * step, step), 0.0, 1.0)


func set_night_mode(on: bool) -> void:
	if on == is_night:
		return
	is_night = on
	_ir.visible = on and is_raised
	_show_hand()
	night_mode_changed.emit(on)


## Charges the battery by `percent` (sockets work once the generator runs).
func charge(percent: float) -> void:
	battery = clampf(battery + percent, 0.0, 100.0)


## Out of battery, or taken away: stops and lowers.
func shut_down() -> void:
	stop_recording()
	lower()


## What the autofocus settles on now: the thing in FOCUS_GROUP nearest the
## middle of the picture, within `focus_range` and `focus_cone`, that the
## lens can see (no wall or furniture in between). Null if none.
func find_focus() -> Node3D:
	var eye := _camera.global_position
	var ahead := -_camera.global_basis.z
	var limit := deg_to_rad(_camera.fov * 0.5 * focus_cone)
	var best: Node3D = null
	for node in get_tree().get_nodes_in_group(FOCUS_GROUP):
		var item := node as Node3D
		if item == null or not item.is_visible_in_tree():
			continue
		var at := visual_bounds(item).get_center()
		var to := at - eye
		if to.length() > focus_range or to.length() < 0.01:
			continue
		var angle := ahead.angle_to(to)
		if angle < limit and _in_sight(eye, at, item):
			best = item
			limit = angle
	return best


## Where the focus target stands in the picture, in the viewfinder's
## coordinates (the canvas, 1920 x 1080), or an empty Rect2.
func focus_rect() -> Rect2:
	if focus_target == null or not is_instance_valid(focus_target):
		return Rect2()
	var box := visual_bounds(focus_target)
	var rect := Rect2()
	var found := false
	for i in 8:
		var corner := box.get_endpoint(i)
		if _camera.is_position_behind(corner):
			continue
		var at := _camera.unproject_position(corner)
		rect = rect.expand(at) if found else Rect2(at, Vector2.ZERO)
		found = true
	return rect if found else Rect2()


## The box round what `node` shows (its meshes), in the world.
static func visual_bounds(node: Node3D) -> AABB:
	var box := AABB()
	var found := false
	for child in node.find_children("*", "VisualInstance3D", true, false):
		var mesh := child as VisualInstance3D
		if not mesh.is_visible_in_tree():
			continue
		var world := mesh.global_transform * mesh.get_aabb()
		box = box.merge(world) if found else world
		found = true
	return box if found else AABB(node.global_position, Vector3.ZERO)


## Nothing solid between the lens and `at` but `item` itself.
func _in_sight(from: Vector3, at: Vector3, item: Node3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, at, 1)      # the world layer
	if _player:
		query.exclude = [_player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider := hit["collider"] as Node
	return collider != null and (collider == item or item.is_ancestor_of(collider))


## A lamp like his infrared one, unlit and unplaced (playback lights the
## tape with one).
func make_ir_lamp() -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(0.92, 0.95, 1.0)
	lamp.light_energy = ir_energy
	lamp.spot_range = ir_range
	lamp.spot_angle = ir_cone
	lamp.spot_attenuation = 2.0
	lamp.spot_angle_attenuation = ir_rim
	lamp.shadow_enabled = true
	lamp.light_volumetric_fog_energy = ir_fog_energy
	return lamp


## The lamp's place and aim relative to the lens's view at his eye: at
## `ir_mount`, aimed where the view's axis is `ir_converge` ahead.
func ir_lamp_mount() -> Transform3D:
	var mount := Transform3D(Basis.IDENTITY, ir_mount)
	return mount.looking_at(Vector3(0.0, 0.0, -ir_converge), Vector3.UP)


## The field of view at a zoom between 0 (wide) and 1 (tele), as a zoom lens
## moves: evenly in magnification, not in degrees.
func fov_at(z: float) -> float:
	return wide_fov * pow(tele_fov / wide_fov, z)


## Minutes the battery has left at the rate it is going now.
func minutes_left() -> float:
	return battery / maxf(_rate(), 0.01)


## "23:07:41".
static func timecode(seconds: float) -> String:
	var s := int(floor(fposmod(seconds, 86400.0)))
	return "%02d:%02d:%02d" % [floori(s / 3600.0), floori(s / 60.0) % 60, s % 60]


## The model in his hand (not while it is at his eye), its screen and its lamp.
func _show_hand() -> void:
	var shown := available and not is_raised and not _phone_out()
	if shown and not _was_shown:
		# Coming down from his eye, or up from his side (the phone put away,
		# the camcorder handed over).
		_entering = 0.0
		_enter_from = _hand_from_eye if _came_from_eye else _hand_from_side
	_was_shown = shown
	_came_from_eye = false
	_model.visible = shown
	_lcd_material.set_shader_parameter(&"on", 1.0 if is_lcd_live() else 0.0)
	_lcd_material.set_shader_parameter(&"night", 1.0 if is_night else 0.0)
	_rec_lamp.material_override = _rec_material if is_recording else null


## The hand that holds it: coming down from his eye (or up from his side),
## lagging a little behind his looking round, bobbing with his steps, and
## breathing. Seen only by his eyes (EYE_ONLY), so none of it is recorded.
func _move_hand(delta: float) -> void:
	var look := _camera.global_basis.orthonormalized()
	if not _model.visible:
		_last_look = look
		return
	var turned := (_last_look.inverse() * look).get_euler()
	_last_look = look
	_look_lag -= Vector2(turned.x, turned.y) * 0.55
	_look_lag = _look_lag.lerp(Vector2.ZERO, 1.0 - exp(-9.0 * delta)).clamp(Vector2(-0.14, -0.14), Vector2(0.14, 0.14))
	var pace := clampf(Vector2(_player.velocity.x, _player.velocity.z).length() / maxf(_player.walk_speed, 0.1), 0.0, 2.3)
	_step_phase = fposmod(_step_phase + delta * PI * 1.9 * pace, TAU)      # just under two steps a second walking
	var bob := Vector3(sin(_step_phase) * 0.007, -absf(cos(_step_phase)) * 0.009, 0.0) * minf(pace, 1.0)
	var breath := Vector3(0.0, sin(clock * 1.4) * 0.0018, 0.0)
	_entering = minf(_entering + delta / HAND_ENTER_TIME, 1.0)
	var k := 1.0 - pow(1.0 - _entering, 3.0)
	var at := _enter_from.interpolate_with(_hold, k) if _entering < 1.0 else _hold
	at.origin += bob + breath
	at.basis = Basis.from_euler(Vector3(_look_lag.x, _look_lag.y, -_look_lag.y * 0.4)) * at.basis
	_model.transform = at


## His phone is in his hands (reading): the camcorder goes down out of view.
## The phone is in his hand (reading, or the torch on): not while it is on
## its way back to his pocket (raising the camcorder puts the torch away).
func _phone_out() -> bool:
	var held := get_parent().get_node_or_null("HeldPhone") as HeldPhone
	return held != null and held.visible and held.pose != HeldPhone.Pose.POCKET


func _rate() -> float:
	var rate := record_drain if is_recording else standby_drain
	if is_night and is_raised:
		rate += night_drain
	return rate


func _drain(delta: float) -> void:
	var lowest := 0.0
	if not floor_until_flag.is_empty() and not GameState.has_flag(floor_until_flag):
		lowest = minf(battery_floor, battery)
	battery = maxf(battery - _rate() * delta / 60.0, lowest)
	if battery <= 0.0:
		shut_down()
