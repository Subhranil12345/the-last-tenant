class_name Flight
extends InvestigationBeat
## S8b: out of 407 and down (owner, 23 Dec 2026: "while running down the stairs
## from 407 we can introduce a cutscene of one of them chasing with menacing
## sounds and sometimes teleporting in directions blocking one and thus telling
## us to run to thee other alternate direction").
##
##   4F      Maya peeks out of 407. She ducks behind the jamb and crawls out.
##           The fire door slams in front of him and she is already
##           behind the glass, beating on it: round by the open flat instead.
##   stairs  half way down he looks back (a cut): it comes over the edge of the
##           landing above; the light fails; it is not there. It is standing on
##           the next flight, below him: along the corridor instead.
##   3F      the repair bay. Maya, pale and still, by a grating in the floor;
##           gone, and the grating has been thrown open. It stands in the only
##           other way out. Down.
##   duct    it beats on the metal over his head, and drops in behind him. He looks
##           back (a cut): it is down on its hands, folded into the duct, and it comes.
##           It has him by the ankle once; then the laundry's grille, it at his boots.
##   store   the other hole in the bay's wall is a dead end. It crawls in after him.
##   2F      out through the laundry's wall. It is in the nearer lane: the
##           other one, the corridor, the stairs. In the lobby the steps stop.
##
## It follows his trail on all fours. The duct changes the pace and gap
## independently of the pose, including the dead end in the store.
## It stays BEHIND him while he runs, and every few
## seconds it SURGES up to CLOSE behind: its breath at his neck, a swipe that just
## misses (AtHisBack), and it stumbles and falls back. Within CATCH of him, or if he
## runs into it where it blocks the way: black, and he is back at the start of that
## stretch.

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
@export var grabs: AudioStream = preload("res://assets/audio/sfx/ankle_grab.wav")

const HELD := &"flight"
const CATCH := 0.95
## Its pace is his own, and what closes the gap to BEHIND (in a surge, CLOSE) in about
## a second: never under SLOW, so to stand still is to be caught (his run is 3.3).
const BEHIND := 4.2
const CLOSE := 2.0
const CLOSES := 1.3
const SLOW := 2.35
const FAST := 4.5
const SURGES := Vector2(3.0, 4.6)       # seconds of running between one and the next
const SURGE := 2.2                      # how long one lasts, if it does not miss him first
const STUMBLE := 0.9                    # and how long it loses its feet when it does
const STUMBLES := 1.7
const TRAIL := 0.25
## In a duct (he crawls at 0.75): its hands are this far behind his boots; left
## standing still, it comes on at LOW_SLOW, or LOW_WAITS while he pushes the grille out.
const LOW_BEHIND := 1.6
const LOW_SLOW := 0.5
const LOW_WAITS := 0.12
const LOW_FAST := 1.15
const LOW_CATCH := 0.92
## It gets down this long before a duct's mouth, and is this far out before it stands.
const DOWN_BY := 0.6
const UP_BY := 0.5
## Where he starts a stretch again, his yaw (degrees), and where it is then.
const AGAIN := {
	Stage.CORRIDOR: [Vector3(21.6, 9.0, -0.8), 90.0, Vector3(25.4, 9.0, -0.8)],
	Stage.BAY: [Vector3(4.6, 6.0, -0.8), -90.0, Vector3(0.9, 6.0, -0.9)],
	Stage.DUCT: [Vector3(14.55, 3.14, -4.9), 90.0, Vector3.ZERO],
	Stage.LAUNDRY: [Vector3(11.5, 3.0, -3.7), 90.0, Vector3(10.2, 3.0, -4.87)],
}
const FIRE_DOOR_X := 5.25
const BLOCKS_STAIRS := Vector3(2.3, 5.4, -2.6)
const BLOCKS_BAY := Vector3(15.1, 6.0, -0.95)
const BLOCKS_LANE := Vector3(10.2, 3.0, -4.87)
const BY_THE_HATCH := Vector3(14.22, 6.0, -4.45)
## The foot of the shaft, where it lands behind him, and how far on he must be.
const SHAFT_FOOT := Vector3(15.05, 3.13, -4.9)
const DROPS_IN := 13.62
## Round the duct's corner: there it has him by the ankle.
const ANKLE := Vector2(13.75, -4.72)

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
## Seconds until its next surge, left of this one, and left of a stumble.
var _until_surge: float = 2.2
var _surge: float = 0.0
var _stumble: float = 0.0
## How often it has come up close behind him, and had him by the ankle (tests).
var surges: int = 0
var grabbed: int = 0
## How far it has come since it was last in a duct.
var _out_by: float = INF
var _busy := false
var _turn_wait: float = 0.0
var _bed: AudioStreamPlayer
var _done_here: Dictionary[StringName, bool] = {}


func _ready() -> void:
	_bed = AudioStreamPlayer.new()
	_bed.bus = &"SFX"
	_bed.stream = drone
	_bed.volume_db = -60.0
	add_child(_bed)
	var at_his_back := get_node_or_null("../AtHisBack") as AtHisBack
	if at_his_back:
		at_his_back.missed.connect(_misses)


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
	# He may have shut 407 behind him. Open it during the turn.
	var door := $"../Building/Doors/Door_307" as Door
	door.open()
	var jamb := door.global_position + Vector3.FORWARD * 0.1
	occupant.vanish()
	occupant.act(Occupant.State.MANIFEST, &"flight")
	cutscene(true, HELD, 0.4)
	sound(duct_land, jamb, -2.0, false, 7.0)
	_music(-14.0, 0.8)
	await player.look_toward(jamb + Vector3.UP * MayaGhost.LURK_EYES, 0.55)
	maya.lurk(jamb, player.camera.global_position, Vector3.FORWARD, 0.12)
	await maya.grin(1.05, 0.85)
	await wait(0.42)
	await maya.draw_back(0.26)
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(Vector3(25.48, 9.0, 0.42), Vector3(25.48, 9.0, -0.8))
	occupant.act(Occupant.State.PURSUE)
	occupant.crawl_as_maya()
	var emerge := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	emerge.tween_property(occupant, "global_position", Vector3(25.48, 9.0, -0.78), 0.89)
	await player.look_toward(Vector3(25.44, 9.42, -0.55), 0.89)
	occupant.face(player.global_position)
	occupant.shriek()
	sound(scare_hit, occupant.global_position + Vector3.UP, 0.0, false, 9.0)
	Events.camera_shake_requested.emit(0.35)
	await wait(0.65)
	_music(-5.0, 0.4)
	await player.look_toward(player.camera.global_position + Vector3(-5.0, 0.0, 0.0), 0.32)
	cutscene(false, HELD, 0.3)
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
	occupant.crawl_as_maya()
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


## Over his head; then in the shaft behind him, down on its hands, and after him.
func _in_the_duct() -> void:
	_stop()
	occupant.vanish()
	_music(-18.0, 0.8)
	var death := deaths
	var still := func() -> bool: return stage == Stage.DUCT and deaths == death and not _busy
	await wait(0.5)
	if not still.call():
		return
	sound(beaten, player.camera.global_position + Vector3.UP * 0.7, 2.0, false, 5.0)
	Events.camera_shake_requested.emit(0.4)
	DustPuff.burst(player.get_parent() as Node3D, player.camera.global_position + Vector3.UP * 0.2 - player.global_basis.z * 0.4, 0.5, 18)
	await until(func() -> bool: return not still.call() or player.global_position.x < DROPS_IN, 9.0)
	if not still.call() or player.is_input_locked():
		return
	await _drops_in()
	await until(func() -> bool:
		return not still.call() or player.global_position.x < ANKLE.x and player.global_position.z > ANKLE.y)
	if still.call() and _running and player.is_crawling and not player.is_input_locked():
		_by_the_ankle()


## He looks back down the duct at it (a cut).
func _drops_in() -> void:
	_busy = true
	cuts += 1
	var way := -player.global_basis.z
	cutscene(true, HELD, 0.2)
	sound(duct_land, SHAFT_FOOT, 5.0, false, 8.0)
	Events.camera_shake_requested.emit(0.5)
	Events.flashlight_flicker_requested.emit(0.45)
	caption("[Something drops into the duct behind you]", 2.2)
	await wait(0.45)
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(SHAFT_FOOT, player.global_position)
	occupant.act(Occupant.State.PURSUE, &"flight")
	occupant.crawl_as_maya()
	await player.look_toward(SHAFT_FOOT + Vector3.UP * 0.42, 0.42)
	# Hand over hand, its face up: the first of it slow.
	var comes := create_tween()
	comes.tween_property(occupant, "global_position", SHAFT_FOOT + (player.global_position - SHAFT_FOOT).normalized() * 0.26, 1.05) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await wait(0.7)
	occupant.shriek()
	_music(-4.0, 0.3)
	Events.camera_shake_requested.emit(0.4)
	await comes.finished
	await player.look_toward(player.camera.global_position + way, 0.3)
	cutscene(false, HELD, 0.2)
	_run_after(occupant.global_position)
	_busy = false


## Its hand round his ankle: dragged back, and he kicks loose.
func _by_the_ankle() -> void:
	_busy = true
	grabbed += 1
	player.lock_input(HELD)
	player.velocity = Vector3.ZERO
	var boots := player.global_position + player.global_basis.z * 0.7
	sound(grabs, boots, 3.0, false, 5.0)
	Events.camera_shake_requested.emit(0.75)
	Events.flashlight_flicker_requested.emit(0.5)
	var back := _back_along(0.24)
	player.set_physics_process(false)
	var pull := create_tween()
	pull.tween_property(player, "global_position", back, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pull.parallel().tween_property(player.head, "rotation:x", deg_to_rad(-24.0), 0.16)
	pull.tween_property(player.head, "rotation:x", 0.0, 0.3)
	occupant.shriek()
	await pull.finished
	sound(beaten, boots, 0.0, false, 5.0)                       # his boot against the tin
	player.set_physics_process(true)
	player.unlock_input(HELD)
	_stumble = STUMBLE
	_busy = false


## `by` metres back along the way he came.
func _back_along(by: float) -> Vector3:
	var at := player.global_position
	for i in range(_went.size() - 1, -1, -1):
		if _went[i].distance_to(at) >= by:
			return at + (_went[i] - at).normalized() * by
	return at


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
	var low := stage == Stage.DUCT
	if occupant.is_crawling():
		occupant.global_position = from
		occupant.face(player.global_position)
	else:
		occupant.appear(from, player.global_position)
		occupant.crawl_as_maya()
	occupant.act(Occupant.State.PURSUE, &"flight")
	_out_by = 0.0 if low else INF
	_running = true
	_standing = false
	_surge = 0.0
	_stumble = 0.0
	_until_surge = randf_range(SURGES.x, SURGES.y) * 0.7


## There, all at once, in front of him; after a breath it comes on.
func _blink(at: Vector3, way: StringName) -> void:
	_running = false
	_standing = true
	_stood = 0.0
	_out_by = INF
	blocked.append(way)
	Events.flashlight_flicker_requested.emit(0.25)
	sound(appears, at + Vector3.UP * 1.2, 2.0, false, 7.0)
	occupant.seen_by(Occupant.Seen.EVERYONE)
	occupant.appear(at, player.global_position)
	occupant.act(Occupant.State.MANIFEST, &"flight")
	occupant.crawl_as_maya()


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
	var low := _gets_down(from)
	var left := (_low_pace(gap) if low else _pace(gap, delta)) * delta
	if player.is_input_locked() and gap < BEHIND / 2.0:       # climbing into a vent: it does not come through him
		left = 0.0
	_out_by += left
	if FloorSurface.at(get_tree(), from + Vector3.UP * 0.05) == Footsteps.METAL:
		_out_by = 0.0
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
	if Vector2(way.x, way.z).length() > 0.001:             # it turns into a corner, its length behind it
		occupant.rotation.y = lerp_angle(occupant.rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-(5.0 if low else 14.0) * delta))
	occupant.global_position = from


## Is it on its hands and knees at `from`: in a duct, about to be, or not yet all out.
func _gets_down(from: Vector3) -> bool:
	if FloorSurface.at(get_tree(), from + Vector3.UP * 0.05) == Footsteps.METAL or _out_by < UP_BY:
		return true
	var on := 0.0
	var was := from
	for point in _trail:
		on += was.distance_to(point)
		was = point
		if FloorSurface.at(get_tree(), point + Vector3.UP * 0.05) == Footsteps.METAL:
			return true
		if on > DOWN_BY:
			break
	return false


## Its open-floor speed, `gap` metres behind him along his way.
func _pace(gap: float, delta: float) -> float:
	var his := Vector2(player.velocity.x, player.velocity.z).length()
	_stumble = maxf(_stumble - delta, 0.0)
	if _stumble > 0.0:
		return STUMBLES
	if _surge > 0.0:
		_surge -= delta
	elif player.is_sprinting and gap < BEHIND + 2.0 and absf(player.global_position.y - occupant.global_position.y) < 0.4:
		_until_surge -= delta
		if _until_surge <= 0.0:                              # on the flat, and he is running
			_surge = SURGE
			surges += 1
			_until_surge = randf_range(SURGES.x, SURGES.y)
	return clampf(his + CLOSES * (gap - (CLOSE if _surge > 0.0 else BEHIND)), SLOW, FAST)


func _low_pace(gap: float) -> float:
	_stumble = maxf(_stumble - get_physics_process_delta_time(), 0.0)
	var least := LOW_WAITS if stage == Stage.DUCT and not laundry_grille.is_open or _stumble > 0.0 else LOW_SLOW
	if not player.is_crawling:
		return LOW_FAST                                      # he is out: it is nearly
	var his := Vector2(player.velocity.x, player.velocity.z).length()
	return clampf(his + CLOSES * (gap - LOW_BEHIND), least, LOW_FAST)


## It swiped at him and missed: it loses its feet, and the ground it had made.
func _misses() -> void:
	if _running:
		_surge = 0.0
		_stumble = STUMBLE


func _caught() -> bool:
	if not (_running or _standing) or not occupant.visible or player.is_input_locked():
		return false
	var to := player.global_position - occupant.global_position
	return absf(to.y) < 1.2 and Vector2(to.x, to.z).length() < (LOW_CATCH if player.is_crawling else CATCH)


func _catch() -> void:
	_busy = true
	deaths += 1
	_stop()
	player.lock_input(HELD)
	player.velocity = Vector3.ZERO
	occupant.shriek()
	sound(scare_hit, player.camera.global_position, 2.0, false, 6.0)
	if player.is_crawling or occupant.is_crawling():
		player.look_toward(occupant.face_at(), 0.2)
		await wait(0.12)
		await occupant.seize(player.camera, 0.24)
	else:
		player.look_toward(occupant.global_position + Vector3.UP * 1.5, 0.12)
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
	stage = back
	if player.is_crawling != (back == Stage.DUCT):
		player.crawl(back == Stage.DUCT, 0.0)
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
	_busy = false
	if back == Stage.LAUNDRY:
		_blink(again[2] as Vector3, &"lane")
	elif back == Stage.DUCT:
		_in_the_duct()
	else:
		_run_after(again[2] as Vector3)


func _music(volume_db: float, seconds: float) -> void:
	if not _bed.playing and volume_db > -50.0:
		_bed.volume_db = -40.0
		_bed.play()
	var swell := create_tween()
	swell.tween_property(_bed, "volume_db", volume_db, seconds)
	if volume_db <= -50.0:
		swell.tween_callback(_bed.stop)
