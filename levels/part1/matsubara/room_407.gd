class_name Room407
extends InvestigationBeat
## S8 of Matsubara Heights: 407 (the building's flat 307), opened with the
## spare key from 305. Staged in M2; the Occupant says what it is doing
## (Occupant.act: 407 MANIFEST on the screen and at the window, then in the
## genkan MANIFEST and PURSUE, the lunge that misses).
##
##   the TV     near it, the CRT switches itself on and shows this room from a
##              corner where nothing stands: him at the TV, and someone right
##              behind him. He turns: nobody behind him, but at the bedroom's
##              window a figure is really there.
##   Maya       the figure at the window is gone in a stutter of his torch;
##              the TV clicks back on to snow by itself; a woman's laugh far
##              off by the window, nearer, nearer; she walks through the
##              bedroom door as the picture dies; the laugh
##              stops: "You can't stay here." She turns on him, her hand up,
##              and screams "Get out!" (re-planned 18 Dec 2026: the owner
##              wants her frightening). Gone.
##   the miss   the Occupant comes in through the genkan, shrieking, lunges,
##              misses, and is gone; out in the corridor its steps come after
##              him. On the
##              stairs the power dies (power_out: the entrance's auto-lock shuts, the
##              basement opens).

@export var tv: HauntedTV
@export var front_door: Door
@export var maya: MayaGhost
## The Occupant: in the genkan, the lunge.
@export var occupant: Occupant
## The Occupant on the TV's picture and at the window.
@export var apparition: Occupant
@export var knocks: AudioStream
@export var lunge_sound: AudioStream
## "You can't stay here." and "Get out!" (subtitles), and aloud (her
## placeholder voice, tools/audio/gen_ghost_voices.py).
@export var lines_maya: Array[DialogueLine] = []
@export var maya_cant_stay: AudioStream
@export var maya_get_out: AudioStream
@export var tv_near: float = 2.4
@export var tv_wait: float = 8.0

var tv_done: bool = false
var _escaping: bool = false
var _steps_behind: bool = false


func _ready() -> void:
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == &"entered_307" and not tv_done:
			_room())


func _room() -> void:
	tv_done = true
	await until(func() -> bool:
		return player.global_position.distance_to(tv.global_position) < tv_near and looking_at(tv.global_position) > 0.6, tv_wait)
	sound(knocks, tv.global_position + tv.global_basis * Vector3(0, 0.5, -0.35), 0.0, false, 5.0)
	await wait(2.2)
	tv.set_on(true, false)
	await wait(0.8)
	# On the screen only: someone right behind him (the TV's own camera sees
	# the BODY layer: his body, and this).
	var behind := player.global_position + player.global_basis.z * 0.8
	apparition.appear(Vector3(behind.x, player.global_position.y, behind.z), player.global_position)
	apparition.act(Occupant.State.MANIFEST, &"407")
	InvestigationBeat.show_to(apparition, CameraLayers.bit(CameraLayers.BODY))
	var feed := tv.feed_camera()
	feed.global_position = Vector3(21.7, 11.25, 3.95)
	feed.look_at(player.global_position + Vector3.UP * 1.3)
	feed.fov = 78.0
	tv.show_feed(3.2)
	flag(StoryFlags.TV_307_SEEN)
	await wait(3.4)
	tv.set_on(false, false)
	# He turns: nobody. At the window, a figure, really there.
	apparition.vanish()
	apparition.seen_by(Occupant.Seen.EVERYONE)
	var window := mark(&"Window307").global_position
	apparition.appear(window, player.global_position)
	apparition.act(Occupant.State.MANIFEST, &"407")
	await until(func() -> bool: return looking_at(window + Vector3.UP * 1.2) > 0.75, 6.0)
	await wait(1.2)
	# Not out of nowhere (owner, 21 Dec 2026: "she just pops out of nowhere
	# ... more build up"): his torch stutters and the figure at the window is
	# gone. Behind him the TV clicks back on by itself: snow, hissing. A
	# woman's laugh, far off by the bedroom's window; nearer; nearer, the snow
	# swelling; his torch falters; the TV dies, and she is there.
	Events.flashlight_flicker_requested.emit(0.4)
	await wait(0.2)
	apparition.vanish()
	await wait(1.0)
	tv.set_on(true, false)
	var near := mark(&"Maya307").global_position
	maya.global_position = window
	maya.laugh(0.4, 0.0, -6.0)
	await wait(1.2)
	var behind_door := Vector3(22.5, near.y, 5.65)
	var approach := create_tween()
	approach.tween_property(maya, "global_position", behind_door, 2.1)
	await approach.finished
	maya.laugh(1.6, 0.0, 0.0)
	Events.flashlight_flicker_requested.emit(0.6)
	await maya.walk_in(behind_door, near, 2.6)
	tv.set_on(false, false)
	await maya.turn_to(mark(&"Genkan307").global_position, 0.65)
	maya.hush()
	maya.play(&"Talk")
	maya.cry(maya_cant_stay, 0.0)
	var stay: Array[DialogueLine] = [lines_maya[0]]
	await say(stay)
	# She turns on him: "Get out!"
	maya.face(player.global_position)
	maya.play(&"Warn")
	maya.cry(maya_get_out, 5.0)
	Events.camera_shake_requested.emit(0.35)
	var out: Array[DialogueLine] = [lines_maya[1]]
	await say(out)
	flag(StoryFlags.MAYA_WARNING_HEARD)
	Events.flashlight_flicker_requested.emit(0.5)
	await gone(maya, 0.4)
	await _the_miss()


func _the_miss() -> void:
	var genkan := mark(&"Genkan307").global_position
	var corridor := genkan + Vector3(0.0, 0.0, -1.4)
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(corridor, player.global_position)
	occupant.act(Occupant.State.MANIFEST, &"407")
	await occupant.limp_to(genkan)                     # its limp, the stiff leg dragging
	# It lunges for him, and misses: stops a metre short.
	var to := player.global_position - genkan
	to.y = 0.0
	var short := genkan + to.normalized() * maxf(to.length() - 1.0, 0.3)
	occupant.face(player.global_position)
	occupant.act(Occupant.State.PURSUE)
	occupant.play(&"Run")
	occupant.shriek()
	sound(lunge_sound, genkan + Vector3.UP * 1.2, 2.0, false, 5.0)
	Events.camera_shake_requested.emit(0.4)
	var lunge := create_tween()
	lunge.tween_property(occupant, "global_position", short, 0.45)
	await lunge.finished
	# Stay clear of the swing if he has already reached the exit.
	await wait(0.25)
	await gone(occupant, 0.5)
	if player.global_position.z > 1.5 and player.global_position.x > 21.0:
		objective("Free the door of 407")
		await front_door.jam_shut()
	objective("Get out")
	_escaping = true


func _physics_process(_delta: float) -> void:
	if not _escaping:
		return
	var at := player.global_position
	if at.z < -0.1 and not _steps_behind:
		_steps_behind = true
		_footsteps_behind()
	# At the head of the stairs, the power dies.
	if at.x < 4.4 and at.y > 8.5:
		_escaping = false
		flag(StoryFlags.ESCAPED_307)
		flag(StoryFlags.POWER_OUT)
		objective("Go down")


## Heavy steps behind him in the corridor, twice, and then nothing.
func _footsteps_behind() -> void:
	for i in 2:
		await wait(0.5)
		var behind := player.global_position + player.global_basis.z * 2.5 + Vector3.UP * 0.1
		sound(lunge_sound, behind, -2.0, false, 6.0)
