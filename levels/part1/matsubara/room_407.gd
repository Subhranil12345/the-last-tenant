class_name Room407
extends InvestigationBeat
## S8 of Matsubara Heights: 407 (the building's flat 307), opened with the
## spare key from 405. Remade 23 Dec 2026 (owner: "in 407 the black ghost
## arrives for no reason and starts running which is weird and Maya comes in too
## looks awkward I want a jumpscare instead after the television malfunctions
## and then a cutscene that tells us what to do next"). Nobody walks in.
##
##   the TV      near it, something knocks inside the set and it switches
##               itself on: this room, from a corner where nothing stands; him,
##               and by the door behind him a dark figure. The picture tears,
##               and each time it holds again the figure is nearer; at his
##               back, the set howls and dies, and his torch with it.
##   the scare   the dark. A wet breath. The set slams back on, white, and it is
##               standing between him and the light; dark; then it is at his
##               face, screaming. Black.
##   the cut     he is on the floor. The power has gone, and the dead set comes
##               on by itself and shows him what there is to do: the entrance
##               doors locking; the basement door, open; the generator; then a
##               pale face: "You can't stay here." "Get out!"; then this room
##               again, and what stands in it. It dies; there is nothing there.
##
## Then he has to get out: Flight.

@export var tv: HauntedTV
@export var maya: MayaGhost
@export var entrance: AutoLockDoor
## At his face.
@export var occupant: Occupant
## On the TV's picture only (his body's layer).
@export var apparition: Occupant
@export var knocks: AudioStream
## His own weight, on the floor.
@export var fall_sound: AudioStream
@export var breaks_up: AudioStream
@export var scare_hit: AudioStream
@export var power_dies: AudioStream
@export var lock_sound: AudioStream
## "You can't stay here." and "Get out!" (subtitles and spatial Japanese takes).
@export var lines_maya: Array[DialogueLine] = []
@export var maya_cant_stay: AudioStream
@export var maya_get_out: AudioStream
@export var tv_near: float = 2.4
@export var tv_wait: float = 8.0

const HELD := &"room_407"
## The feed's corner, and how far behind him the figure stands each time the
## picture holds (m), and for how long (s).
const CORNER := Vector3(21.7, 11.25, 3.95)
const NEARER: Array[float] = [2.7, 1.6, 0.75]
const HOLDS: Array[float] = [1.9, 1.3, 1.0]
## The scare: where he stands (x, z), how far off it is when the set comes on,
## how much light the set throws, and how long its leap takes.
const STOOD := Vector3(23.15, 0.0, 1.65)
const STANDS_OFF := 1.0
const GLARE := 5.0
const LEAP := 0.4
const LEAPS_FROM := 0.72
## MayaGhost.pounce hides it twice before it moves (s).
const STUTTER := 0.21
## Where its Pounce begins (s): arms already coming down on him, not held out.
const REACHING := 15.0 / 30.0
## It is at his face this long before the black (s).
const HOLD := 0.5
## Where he comes to (on the floor before the set).
const FALLEN := Vector3(22.8, 9.0, 2.2)

## What the dead set shows him: [from, at, field of view, the lamp's energy].
const PICTURES: Dictionary[StringName, Array] = {
	&"entrance": [Vector3(4.0, 1.75, 5.1), Vector3(4.0, 1.2, 8.3), 58.0, 1.1],
	&"basement": [Vector3(0.5, -1.1, -0.55), Vector3(3.1, -2.0, -0.8), 66.0, 3.0],
	&"generator": [Vector3(38.9, -2.1, -0.3), Vector3(42.8, -2.9, -2.0), 58.0, 5.0],
	&"her": [Vector3(40.72, -2.17, -0.7), Vector3(41.6, -2.19, -0.7), 36.0, 0.9],
	&"room": [Vector3(21.45, 10.75, 1.65), Vector3(23.4, 10.2, 2.0), 58.0, 2.2],
}
const SHE_STANDS := Vector3(41.6, -3.6, -0.7)
const IT_STANDS := Vector3(23.35, 9.0, 2.05)

var tv_done: bool = false
## It came at his face (tests); how many pictures the set has shown him.
var leapt: bool = false
var shown: int = 0
var _surge: AudioStreamPlayer3D
var _eye: Camera3D
var _lamp: SpotLight3D


func _ready() -> void:
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == &"entered_307" and not tv_done:
			_room())


func resume() -> void:
	tv_done = has(&"entered_307")


func _screen() -> Vector3:
	return tv.screen_middle()


func _room() -> void:
	tv_done = true
	await until(func() -> bool:
		return player.global_position.distance_to(tv.global_position) < tv_near and looking_at(tv.global_position) > 0.6, tv_wait)
	sound(knocks, tv.global_position + tv.global_basis * Vector3(0, 0.5, -0.35), 0.0, false, 5.0)
	await wait(2.2)
	tv.set_on(true, false)
	await wait(1.1)
	await _malfunction()
	await _at_his_face()
	await _shows_him()


## The picture: this room, him, and what is behind him, nearer each time.
func _malfunction() -> void:
	_surge = sound(breaks_up, _screen(), -40.0, false, 4.0)
	_surge.finished.disconnect(_surge.queue_free)
	_surge.finished.connect(_surge.play)
	apparition.act(Occupant.State.MANIFEST, &"407")
	InvestigationBeat.show_to(apparition, CameraLayers.bit(CameraLayers.BODY))
	var feed := tv.feed_camera()
	feed.fov = 78.0
	tv.show_feed(60.0, 0.75)
	flag(StoryFlags.TV_307_SEEN)
	var door := mark(&"Genkan307").global_position
	for i in NEARER.size():
		var him := player.global_position
		var back := ((door - him) * Vector3(1, 0, 1)).normalized()
		apparition.appear(him + back * minf(NEARER[i], him.distance_to(door)), him)
		feed.global_position = CORNER
		feed.look_at(him + Vector3.UP * 1.2 + back * NEARER[i] * 0.4)
		_howl(false)
		await wait(HOLDS[i])
		_howl(true)
		Events.flashlight_flicker_requested.emit(0.3)
		await wait(0.5 if i < NEARER.size() - 1 else 1.2)
	apparition.vanish()
	apparition.seen_by(Occupant.Seen.EVERYONE)
	_surge.queue_free()
	tv.trouble = 0.0
	tv.set_on(false, false)
	player.flashlight.set_on(false, false)
	sound(power_dies, _screen(), -8.0, false, 3.0)


## The set's trouble, up or down: the picture, its light and its noise together.
func _howl(up: bool) -> void:
	tv.trouble = 1.0 if up else 0.12
	var swell := create_tween()
	swell.tween_property(_surge, "volume_db", 1.0 if up else -26.0, 0.06 if up else 0.3)


## Dark, and a breath behind him. Then the set slams back on, white, and it is
## standing between him and the light: a shape, no face, since it has none.
## Dark. And it is on him.
func _at_his_face() -> void:
	await wait(1.5)
	var behind := player.camera.global_position + player.global_basis.z * 0.9
	sound(occupant.rattle_sound, behind, 2.0, false, 2.0)
	await wait(1.9)
	# He is turned to the set in the dark, a step back from it: he cannot tell.
	player.lock_input(HELD)
	player.velocity = Vector3.ZERO
	var feet := Vector3(STOOD.x, player.global_position.y, STOOD.z)
	player.global_position = feet
	player.look_toward(Vector3(_screen().x, feet.y + 1.42, _screen().z), 0.0)
	var ahead := -player.global_basis.z
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(feet + ahead * STANDS_OFF, feet)
	occupant.act(Occupant.State.PURSUE, &"407")
	var smoke: float = occupant.smoke.get_shader_parameter(&"density")
	occupant.smoke.set_shader_parameter(&"density", 0.0)     # a clean edge against the light
	tv.glare = GLARE
	tv.trouble = 0.8
	tv.slam(true)
	sound(breaks_up, _screen(), 2.0, false, 5.0)
	await wait(0.42)
	tv.slam(false)
	await wait(0.1)
	occupant.pounce(feet + ahead * LEAPS_FROM, player.camera, LEAP, REACHING)
	await wait(STUTTER)                                # its stutter is in the dark; the light finds it on him
	tv.slam(true)
	occupant.shriek()
	sound(scare_hit, player.camera.global_position + ahead * 0.4, 3.0, false, 6.0)
	await occupant.reached
	leapt = true
	Events.camera_shake_requested.emit(0.8)
	var there := occupant.global_position
	var left := HOLD
	while left > 0.0:                                  # it cannot keep still
		await get_tree().process_frame
		left -= get_process_delta_time()
		occupant.global_position = there + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.012
	player.add_trauma(0.9)
	Events.screen_fade_requested.emit(true, 0.04)
	await wait(0.4)
	occupant.vanish()
	occupant.smoke.set_shader_parameter(&"density", smoke)
	tv.slam(false)
	tv.glare = 0.0
	tv.trouble = 0.0


## On the floor, in the dark, the dead set tells him what to do.
func _shows_him() -> void:
	sound(fall_sound, FALLEN, 0.0, false, 4.0)
	cutscene(true, HELD, 0.0)
	player.flashlight.set_on(false, false)
	player.global_position = FALLEN
	var to := tv.global_position - FALLEN
	player.rotation.y = atan2(-to.x, -to.z)
	player.lie_down()
	var body := player.get_node_or_null(^"Body") as Node3D
	if body:
		body.visible = false                           # the set's pictures of this room are empty of him
	await wait(1.1)
	flag(StoryFlags.POWER_OUT)
	sound(power_dies, FALLEN + Vector3(3.0, 2.2, -2.5), 2.0, false, 9.0)
	_eye = Camera3D.new()
	_eye.name = "Cut"
	add_child(_eye)
	_eye.cull_mask = player.camera.cull_mask
	_eye.attributes = player.camera.attributes
	_eye.near = player.camera.near
	_eye.fov = 62.0
	_eye.global_position = FALLEN + Vector3(-0.1, 0.24, -0.1)
	_eye.look_at(_screen())
	_eye.rotate_object_local(Vector3.BACK, 0.42)       # his cheek on the floor
	_eye.make_current()
	Events.screen_blur_requested.emit(1.0, 0.0)
	await wait(1.0)
	Events.screen_fade_requested.emit(false, 1.6)
	Events.screen_blur_requested.emit(0.0, 3.0)
	await wait(1.5)
	tv.set_on(true, false)                              # on nothing: the mains is dead
	tv.trouble = 0.25
	var near := _screen() + tv.global_basis.z * 0.5
	var ease_in := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ease_in.tween_property(_eye, "global_transform", Transform3D(Basis.looking_at(_screen() - near), near), 3.2)
	ease_in.tween_property(_eye, "fov", 41.0, 3.2)
	await wait(2.4)
	_lamp = make_lamp()
	tv.feed_camera().add_child(_lamp)
	tv.show_feed(60.0, 1.0)
	# The way out, shutting as he looks.
	entrance.openness = 1.0
	await _picture(&"entrance", 0.7)
	sound(lock_sound, _screen(), 2.0, false, 3.0)
	await wait(1.6)
	# The way down, open.
	await _picture(&"basement", 2.3)
	# What is at the bottom of it.
	await _picture(&"generator", 2.5)
	# Her.
	maya.appear(SHE_STANDS, SHE_STANDS + Vector3.LEFT)
	maya.play(&"Talk")
	await _picture(&"her", 0.8)
	sound(maya_cant_stay, _screen(), 0.0, false, 4.0)
	var stay: Array[DialogueLine] = [lines_maya[0]]
	await say(stay)
	tv.trouble = 0.35
	maya.play(&"Warn")
	var close := create_tween()
	close.tween_property(tv.feed_camera(), "fov", 25.0, 0.4)
	sound(maya_get_out, _screen(), 3.0, false, 5.0)
	Events.camera_shake_requested.emit(0.35)
	var out: Array[DialogueLine] = [lines_maya[1]]
	await say(out)
	maya.vanish()
	# And this room, as the set sees it from where it stands.
	apparition.appear(IT_STANDS, tv.global_position)
	apparition.act(Occupant.State.MANIFEST, &"407")
	InvestigationBeat.show_to(apparition, CameraLayers.bit(CameraLayers.BODY))
	await _picture(&"room", 1.6)
	apparition.vanish()
	apparition.seen_by(Occupant.Seen.EVERYONE)
	tv.trouble = 0.0
	tv.set_on(false, false)
	_lamp.queue_free()
	Events.screen_fade_requested.emit(true, 0.03)
	await wait(0.5)
	player.camera.make_current()
	_eye.queue_free()
	if body:
		body.visible = true
	Events.screen_fade_requested.emit(false, 0.7)
	player.flashlight.set_on(true, false)
	player.flashlight.flicker(0.9)
	await player.get_up(1.7)
	cutscene(false, HELD)
	objective("Get out")
	flag(StoryFlags.MAYA_WARNING_HEARD)


## The set tears, and holds on another place for `seconds`.
func _picture(which: StringName, seconds: float) -> void:
	var before := tv.trouble
	tv.trouble = 1.0
	var tear := sound(breaks_up, _screen(), -10.0, false, 2.5)
	if tear:
		var fade := create_tween()
		fade.tween_interval(0.35)
		fade.tween_property(tear, "volume_db", -50.0, 0.25)
		fade.tween_callback(tear.queue_free)
	await wait(0.22)
	point(tv.feed_camera(), _lamp, which)
	shown += 1
	await wait(0.2)
	tv.trouble = minf(before, 0.12)
	await wait(seconds)


## The camera that is not there: its lamp, and where it looks from.
static func make_lamp() -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(0.86, 0.92, 1.0)
	lamp.spot_range = 16.0
	lamp.spot_angle = 58.0
	lamp.spot_attenuation = 0.6
	lamp.light_volumetric_fog_energy = 0.0
	return lamp


static func point(feed: Camera3D, lamp: SpotLight3D, which: StringName) -> void:
	var shot := PICTURES[which]
	feed.fov = shot[2]
	feed.global_position = shot[0]
	feed.look_at(shot[1] as Vector3)
	lamp.light_energy = shot[3]
