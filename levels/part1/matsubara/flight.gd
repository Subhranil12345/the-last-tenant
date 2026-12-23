class_name Flight
extends InvestigationBeat
## S8b: out of 407 and down (owner, 23 Dec 2026: "while running down the stairs
## from 407 we can introduce a cutscene of one of them chasing with menacing
## sounds and sometimes teleporting in directions blocking one and thus telling
## us to run to thee other alternate direction").
##
##   4F      a few metres down the corridor something makes him look back (a
##           cut): against the end window it comes out of 407, straightens, and
##           screams. It runs after him, over his own footsteps. The fire door
##           slams across the corridor in front of him, and it is already
##           behind the glass, beating on it: round by the open flat instead.
##   stairs  half way down he looks back (a cut): it comes over the edge of the
##           landing above; the light fails; it is not there. It is standing on
##           the next flight, below him: along the corridor instead.
##   3F      the repair bay. Maya, pale and still, by a grating in the floor;
##           gone, and the grating has been thrown open. It stands in the only
##           other way out. Down.
##   duct    it beats on the metal over his head, and drops in behind him.
##   2F      out through the laundry's wall. It is in the nearer lane: the
##           other one, the corridor, the stairs. In the lobby the steps stop.
##
## It follows the very way he went (his trail), quicker the further behind it
## is, so it is always near and never on him while he runs. Within CATCH of him,
## or if he runs into it where it blocks the way: black, and he is back at the
## start of that stretch.

enum Stage { WAITING, CORRIDOR, STAIRS, BAY, DUCT, LAUNDRY, DONE }

@export var occupant: Occupant
@export var maya: MayaGhost
@export var fire_door: SlidingDoor
@export var hatch: Vent
@export var laundry_grille: Vent
@export var drone: AudioStream
@export var appears: AudioStream
@export var scare_hit: AudioStream
@export var glass_bang: AudioStream
@export var beaten: AudioStream
@export var duct_land: AudioStream
@export var steps: Array[AudioStream] = []

const HELD := &"flight"
const CATCH := 0.95
## Its pace: at NEAR behind him SLOW, at FAR behind him FAST (his run is 3.3).
const NEAR := 2.2
const FAR := 6.0
const SLOW := 2.35
const FAST := 3.5
const STEP_EVERY := 0.3
const TRAIL := 0.25
## Where he starts a stretch again, his yaw (degrees), and where it is then.
const AGAIN := {
	Stage.CORRIDOR: [Vector3(21.6, 9.0, -0.8), 90.0, Vector3(25.4, 9.0, -0.8)],
	Stage.BAY: [Vector3(4.6, 6.0, -0.8), -90.0, Vector3(0.9, 6.0, -0.9)],
	Stage.LAUNDRY: [Vector3(11.5, 3.0, -3.7), 90.0, Vector3(10.2, 3.0, -4.87)],
}
const FIRE_DOOR_X := 5.25
const BLOCKS_STAIRS := Vector3(2.3, 5.4, -2.6)
const BLOCKS_BAY := Vector3(15.1, 6.0, -0.95)
const BLOCKS_LANE := Vector3(10.2, 3.0, -4.87)
const BY_THE_HATCH := Vector3(14.22, 6.0, -4.45)

var stage: Stage = Stage.WAITING
var deaths: int = 0
## Where it has been in his way (tests).
var blocked: Array[StringName] = []
var cuts: int = 0
## Every way he has gone since it came out, and what is left of it to run.
var _went: Array[Vector3] = []
var _trail: Array[Vector3] = []
var _running := false           # it is after him, along his trail
var _standing := false          # it is in his way
var _stood: float = 0.0
var _step_wait := 0.0
var _busy := false
var _turn_wait: float = 0.0
var _feet: AudioStreamPlayer3D
var _bed: AudioStreamPlayer
var _done_here: Dictionary[StringName, bool] = {}


func _ready() -> void:
	_feet = AudioStreamPlayer3D.new()
	_feet.bus = &"SFX"
	_feet.unit_size = 9.0
	_feet.max_distance = 45.0
	add_child(_feet)
	_bed = AudioStreamPlayer.new()
	_bed.bus = &"SFX"
	_bed.stream = drone
	_bed.volume_db = -60.0
	add_child(_bed)


func resume() -> void:
	if has(StoryFlags.ESCAPED_307):
		stage = Stage.DONE


func _physics_process(delta: float) -> void:
	if stage == Stage.DONE or not has(StoryFlags.MAYA_WARNING_HEARD) or _busy:
		return
	var at := player.global_position
	if stage == Stage.WAITING:
		if at.z < -0.15 and at.y > 8.5 and at.x < 23.2:
			_comes_out()
		return
	if _went.is_empty() or _went.back().distance_to(at) > TRAIL:
		_went.append(at)
		_trail.append(at)
	_follow(delta)
	_turned_back(delta)
	if _caught():
		_catch()
		return
	match stage:
		Stage.CORRIDOR:
			if at.x < 9.4 and at.z < 0.0 and not _done_here.has(&"fire_door"):
				_blocks_the_corridor()
			elif at.y < 7.75 and at.x > 1.5:
				_on_the_stairs()
		Stage.STAIRS:
			if at.y < 6.95 and not _done_here.has(&"stairs"):
				_blocks_the_stairs()
			elif at.x > 3.4 and at.y < 6.4:
				stage = Stage.BAY
				if _standing:
					_run_after(occupant.global_position)
		Stage.BAY:
			if at.x > 9.3 and at.z < -2.4 and not _done_here.has(&"bay"):
				_blocks_the_bay()
			elif player.is_crawling and at.y < 5.0:
				stage = Stage.DUCT
				_in_the_duct()
		Stage.DUCT:
			if at.x < 12.0 and not player.is_crawling:
				stage = Stage.LAUNDRY
				_blocks_the_lane()
		Stage.LAUNDRY:
			if at.y < 1.0:
				_gets_away()


# --- What it does -----------------------------------------------------------------------

## 4F: he looks back, and it comes out after him.
func _comes_out() -> void:
	_busy = true
	cuts += 1
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(Vector3(25.5, 9.0, 0.45), Vector3(25.5, 9.0, -1.5))
	occupant.act(Occupant.State.MANIFEST, &"flight")
	cutscene(true, HELD, 0.4)
	sound(duct_land, Vector3(25.5, 9.6, 0.4), -2.0, false, 7.0)
	_music(-14.0, 0.8)
	await player.look_toward(Vector3(25.3, 10.35, -0.75), 0.55)
	await occupant.limp_to(Vector3(25.5, 9.0, -0.75))
	occupant.face(player.global_position)
	occupant.play(&"Idle")
	await wait(0.55)
	occupant.act(Occupant.State.PURSUE)
	occupant.shriek()
	sound(scare_hit, occupant.global_position + Vector3.UP, 0.0, false, 9.0)
	Events.camera_shake_requested.emit(0.35)
	await wait(0.6)
	_music(-5.0, 0.4)
	await player.look_toward(player.camera.global_position + Vector3(-5.0, 0.0, 0.0), 0.32)
	cutscene(false, HELD, 0.3)
	objective("Run")
	hint("Hold {sprint}", 4.0)
	stage = Stage.CORRIDOR
	_run_after(occupant.global_position)
	_busy = false


## The fire door, across his way; and it is on the other side of the glass.
func _blocks_the_corridor() -> void:
	_done_here[&"fire_door"] = true
	_stop()
	occupant.vanish()
	fire_door.slide(false, 0.2, true)
	Events.camera_shake_requested.emit(0.4)
	await wait(0.3)
	_blink(Vector3(FIRE_DOOR_X - 0.55, 9.0, -0.8), &"fire_door")
	_standing = false                                    # behind glass: it cannot have him
	occupant.play(&"Pounce", 0.0, MayaGhost.POUNCE_LUNGE)
	for i in 3:
		sound(glass_bang, Vector3(FIRE_DOOR_X, 10.3, -0.8), 1.0, false, 8.0)
		Events.camera_shake_requested.emit(0.3)
		await wait(0.42)
	occupant.shriek()
	await wait(0.5)
	if stage != Stage.CORRIDOR or not _done_here.has(&"fire_door"):
		return
	# The glass is empty; and there it is in the corridor he came along.
	occupant.vanish()
	await wait(0.35)
	if stage == Stage.CORRIDOR:
		_run_after(Vector3(10.6, 9.0, -0.8))


## Half way down he looks back up at it; the light fails, and it is gone.
func _on_the_stairs() -> void:
	_busy = true
	stage = Stage.STAIRS
	cuts += 1
	_stop()
	cutscene(true, HELD, 0.25)
	var top := Vector3(2.3, 9.0, -1.35)
	occupant.appear(top + Vector3(0.0, 0.0, 0.5), top + Vector3(0.0, 0.0, -3.0))
	occupant.act(Occupant.State.PURSUE, &"flight")
	occupant.play(&"Run")
	sound(steps[0], top, 2.0, false, 9.0)
	player.look_toward(top + Vector3.UP * 0.9, 0.45)
	var over := create_tween()
	over.tween_property(occupant, "global_position", top, 0.5)
	over.tween_callback(occupant.shriek)
	over.tween_property(occupant, "global_position", Vector3(2.3, 8.4, -2.6), 0.75)
	await over.finished
	Events.flashlight_flicker_requested.emit(0.5)
	sound(appears, occupant.global_position + Vector3.UP, 0.0, false, 6.0)
	await wait(0.12)
	occupant.vanish()
	await wait(0.4)
	await player.look_toward(Vector3(0.7, 7.4, -2.4), 0.45)
	cutscene(false, HELD, 0.25)
	_busy = false


## On the flight below him, coming up.
func _blocks_the_stairs() -> void:
	_done_here[&"stairs"] = true
	_blink(BLOCKS_STAIRS, &"stairs")
	occupant.shriek()
	sound(glass_bang, Vector3(9.8, 6.4, -2.6), -8.0, false, 12.0)     # and from the bay, something metal


## Maya by the grating; then the grating thrown open, and it in the way out.
func _blocks_the_bay() -> void:
	_done_here[&"bay"] = true
	if hatch.is_open:                                  # he has been here before
		_stop()
		_blink(BLOCKS_BAY, &"bay")
		occupant.shriek()
		return
	maya.appear(BY_THE_HATCH, player.global_position)
	maya.play(&"Idle")
	await until(func() -> bool:
		return stage != Stage.BAY or _busy or player.global_position.x > 13.4 \
				or looking_at(BY_THE_HATCH + Vector3.UP * 1.3) > 0.8 and in_sight(BY_THE_HATCH + Vector3.UP * 1.3))
	maya.face(player.global_position)
	await wait(0.45)
	Events.flashlight_flicker_requested.emit(0.35)
	await wait(0.1)
	maya.vanish()
	if stage != Stage.BAY or _busy:
		return
	hatch.open()
	_stop()
	_blink(BLOCKS_BAY, &"bay")
	occupant.shriek()


## Over his head on hands and knees; then behind him.
func _in_the_duct() -> void:
	_stop()
	occupant.vanish()
	_music(-16.0, 1.0)
	await wait(0.9)
	for i in 3:
		if stage != Stage.DUCT:
			return
		sound(beaten, player.camera.global_position + Vector3.UP * 0.7, -2.0 + 2.0 * i, false, 5.0)
		Events.camera_shake_requested.emit(0.25 + 0.1 * i)
		DustPuff.burst(player.get_parent() as Node3D, player.camera.global_position + Vector3.UP * 0.2 - player.global_basis.z * 0.4, 0.5, 18)
		await wait(1.15 - 0.2 * i)
	await until(func() -> bool: return stage != Stage.DUCT or player.global_position.x < 13.9, 14.0)
	if stage != Stage.DUCT:
		return
	var foot := Vector3(14.9, 3.3, -4.9)
	sound(duct_land, foot, 4.0, false, 8.0)
	Events.camera_shake_requested.emit(0.5)
	_music(-5.0, 0.5)
	await wait(0.7)
	sound(occupant.rattle_sound, foot, 4.0, false, 6.0)


## Out in the laundry: it is in the lane by the machines already.
func _blocks_the_lane() -> void:
	_blink(BLOCKS_LANE, &"lane")
	occupant.shriek()


## There is no going back past it on the stairs: wherever he tries, it is on
## that flight already.
func _turned_back(delta: float) -> void:
	_turn_wait = maxf(_turn_wait - delta, 0.0)
	var at := player.global_position
	if _turn_wait > 0.0 or _standing or at.x > 3.2:
		return
	var way := Vector3.INF
	match stage:
		Stage.STAIRS:
			if at.y > 8.2:
				way = Vector3(2.3, 9.0, -0.6)
		Stage.BAY:
			if at.y < 5.7:
				way = Vector3(2.3, 4.6, -4.2)
			elif at.y > 6.3:
				way = Vector3(0.7, 7.6, -4.2)
		Stage.LAUNDRY:
			if at.y > 3.3:
				way = Vector3(0.7, 4.6, -4.2)
	if way.is_finite():
		_turn_wait = 5.0
		_stop()
		_blink(way, &"turned_back")
		occupant.shriek()


func _gets_away() -> void:
	stage = Stage.DONE
	_stop()
	gone(occupant, 0.2)
	_music(-60.0, 2.5)
	fire_door.stand_open()
	flag(StoryFlags.ESCAPED_307)
	await wait(1.2)
	caption("[The steps stop at the head of the stairs]", 3.0)


# --- After him, and in his way ------------------------------------------------------------

## From `from`, along the way he went.
func _run_after(from: Vector3) -> void:
	var nearest := 0
	for i in _went.size():
		if _went[i].distance_to(from) <= _went[nearest].distance_to(from):
			nearest = i
	_trail.assign(_went.slice(nearest))
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(from, player.global_position)
	occupant.act(Occupant.State.PURSUE, &"flight")
	occupant.play(&"Run")
	_running = true
	_standing = false


## There, all at once, in front of him; after a breath it comes on.
func _blink(at: Vector3, way: StringName) -> void:
	_running = false
	_standing = true
	_stood = 0.0
	blocked.append(way)
	Events.flashlight_flicker_requested.emit(0.25)
	sound(appears, at + Vector3.UP * 1.2, 2.0, false, 7.0)
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(at, player.global_position)
	occupant.act(Occupant.State.MANIFEST, &"flight")
	occupant.play(&"Idle")


func _stop() -> void:
	_running = false
	_standing = false


func _follow(delta: float) -> void:
	var at := player.global_position
	if _standing:
		occupant.face(Vector3(at.x, occupant.global_position.y, at.z))
		_stood += delta
		if _stood > 2.6:                                  # he has had his moment to choose
			_run_after(occupant.global_position)
		return
	if not _running:
		return
	if _trail.is_empty():
		_trail.append(at)
	var from := occupant.global_position
	var gap := from.distance_to(_trail[0])
	for i in range(1, _trail.size()):
		gap += _trail[i - 1].distance_to(_trail[i])
	var pace := lerpf(SLOW, FAST, clampf(inverse_lerp(NEAR, FAR, gap), 0.0, 1.0))
	var left := pace * delta
	while left > 0.0 and not _trail.is_empty():
		var next := _trail[0]
		var leg := from.distance_to(next)
		if leg <= left:
			from = next
			left -= leg
			_trail.pop_front()
		else:
			from = from.move_toward(next, left)
			left = 0.0
	var way := from - occupant.global_position
	if Vector2(way.x, way.z).length() > 0.001:
		occupant.face(occupant.global_position + Vector3(way.x, 0.0, way.z))
	occupant.global_position = from
	_step_wait -= delta * pace / 2.9
	if _step_wait <= 0.0 and not steps.is_empty():
		_step_wait = STEP_EVERY
		_feet.global_position = from + Vector3.UP * 0.1
		_feet.stream = steps.pick_random()
		_feet.pitch_scale = randf_range(0.86, 0.98)
		_feet.volume_db = 3.0
		_feet.play()


func _caught() -> bool:
	if not (_running or _standing) or not occupant.visible or player.is_crawling or player.is_input_locked():
		return false
	var to := player.global_position - occupant.global_position
	return absf(to.y) < 1.2 and Vector2(to.x, to.z).length() < CATCH


func _catch() -> void:
	_busy = true
	deaths += 1
	_stop()
	player.lock_input(HELD)
	player.velocity = Vector3.ZERO
	occupant.shriek()
	sound(scare_hit, player.camera.global_position, 2.0, false, 6.0)
	var eyes := occupant.global_position + Vector3.UP * 1.5
	player.look_toward(eyes, 0.12)
	occupant.pounce(occupant.global_position, player.camera, 0.25)
	await occupant.reached
	Events.camera_shake_requested.emit(0.9)
	Events.screen_fade_requested.emit(true, 0.05)
	await wait(1.3)
	occupant.vanish()
	maya.vanish()
	# The stretch he was on, from its beginning.
	var back := stage
	if stage == Stage.STAIRS:
		back = Stage.BAY
	elif stage == Stage.DUCT:
		back = Stage.LAUNDRY
	stage = back
	var again: Array = AGAIN[back]
	if back == Stage.CORRIDOR:
		_done_here.erase(&"fire_door")
		fire_door.stand_open()
	elif back == Stage.BAY:
		_done_here.erase(&"bay")
	player.global_position = (again[0] as Vector3) + Vector3.UP * 0.02
	player.rotation.y = deg_to_rad(again[1] as float)
	player.head.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	_went.assign([player.global_position])
	Events.screen_fade_requested.emit(false, 0.5)
	player.unlock_input(HELD)
	if back == Stage.LAUNDRY:
		_blink(again[2] as Vector3, &"lane")
	else:
		_run_after(again[2] as Vector3)
	_busy = false


func _music(volume_db: float, seconds: float) -> void:
	if not _bed.playing and volume_db > -50.0:
		_bed.volume_db = -40.0
		_bed.play()
	var swell := create_tween()
	swell.tween_property(_bed, "volume_db", volume_db, seconds)
	if volume_db <= -50.0:
		swell.tween_callback(_bed.stop)
