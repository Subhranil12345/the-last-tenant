class_name Chase
extends Node
## Maya's ghost chases him (owner, 3 Dec 2026: "the ghost should start chasing
## the player should come from the corridor of the ground floor keep a wardrobe
## or a few wardrobes down outside the generator room so that the player can
## hide there and the ghost will open lets say 2 out 5 of them to search for
## the player after chasing and then it goes back and shuts the outside door
## behind if the player luckily hides in the correct wardrobe he survives or he
## dies"). levels/part1/matsubara/descent.gd starts it and deals with the outcome.
##
##   chase   She comes from GhostChaseStart (the far end of the ground floor's
##           corridor) at a run: straight at him while she can see him on her
##           own floor, else along the building's ways (Story/ChaseWays: a
##           Marker3D per place, metadata "links") to the place nearest him.
##           Within catch_distance she has him: `caught`.
##   search  He has shut himself in a hiding place (a HidingSpot: the almirahs
##           in Almirahs/, the garbage drum in Drums/; owner, 5 Dec 2026: "a
##           drum for garbage where i should be able to hide"): she walks down
##           to them and opens search_count of them, picked at random
##           (`forced_search` for tests), or his first if it was near enough
##           to see him get in (saw_him_within). In one of those: `caught`.
##           If he steps out where she can see him, she runs at him again.
##   leave   None of them: she walks back out through the basement door to the
##           stair landing, pulls the door shut behind her and is gone:
##           `escaped`.

signal caught
signal escaped

enum State { IDLE, CHASE, SEARCH, LEAVE }

@export var ghost: MayaGhost
@export var player: Player
## Story/ChaseWays.
@export var ways: Node3D
@export var start_marker: Marker3D
@export var exit_marker: Marker3D
@export var basement_door: Door
## Almirahs/: Almirah0..4. Each hiding place has a way of its own name in
## front of it (Story/ChaseWays/Almirah0...).
@export var almirahs: Node3D
## Drums/: the garbage drum Drum0 (its way: Drum0). Hiding places after the
## almirahs: forced_search counts the almirahs 0..4, then the drum.
@export var drums: Node3D
## A little under his sprint (3.3 m/s): running flat out he gains on her.
@export var run_speed: float = 2.9
@export var walk_speed: float = 1.1
@export var catch_distance: float = 0.85
@export var sight_distance: float = 14.0
@export var search_count: int = 2
## This near and in its sight as he got in, it saw where he went: it opens that
## one first (owner, 23 Dec 2026: hiding from it in the room it stands in
## "makes no sense"). He has to lose it before he hides.
@export var saw_him_within: float = 6.0
## Tests only: the hiding places (indices) she opens, in this order. Empty: at random.
@export var forced_search: Array[int] = []
@export var footstep_sounds: Array[AudioStream] = []
@export var step_every_run: float = 0.32
@export var step_every_walk: float = 0.62

var state: State = State.IDLE
## The hiding places she opened in this search, in order.
var opened: Array[int] = []
## It saw him get in, this time.
var saw_him_hide: bool = false

## Getting in takes him under a second (almirah.gd, garbage_drum.gd).
const SAW_FOR := 1.0

const BLOW_TIMES := [0.25, 1.55, 2.35, 3.95]
var barricaded := false
var blows := 0
var _pounding := 0.0
var _offered := false
var _since_seen: float = INF
var _places: Dictionary[StringName, Vector3] = {}
var _links: Dictionary[StringName, PackedStringArray] = {}
var _path := PackedVector3Array()
var _replan: float = 0.0
var _step_timer: float = 0.0
var _moved: bool = false
var _steps: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()
var _run_id: int = 0          # a restart ends a search or a leaving still under way


func _ready() -> void:
	set_physics_process(false)
	_rng.randomize()
	# The Occupant searches at its limp's pace (its feet stay put on the floor)
	# and its limp makes its own steps.
	if _limps():
		walk_speed = Occupant.WALK_SPEED
	_steps = AudioStreamPlayer3D.new()
	_steps.bus = &"SFX"
	_steps.unit_size = 8.0
	_steps.max_db = 3.0
	ghost.add_child(_steps)
	for marker: Node3D in ways.get_children():
		_places[marker.name] = marker.global_position
		_links[marker.name] = marker.get_meta(&"links", PackedStringArray())
	for a: StringName in _links.keys():               # both ways
		for b in _links[a]:
			if not _links[StringName(b)].has(String(a)):
				_links[StringName(b)].append(String(a))
	for spot in _spots():
		spot.hidden.connect(_on_hidden)


## From the hall side, he can reach back without having to turn around.
func can_slam() -> bool:
	if not basement_door or state != State.CHASE or player.is_input_locked() or barricaded or basement_door.broken:
		return false
	var here := basement_door.to_local(player.global_position)
	return basement_door.is_open and absf(here.y) < 0.45 and absf(here.z + 0.5) < 1.1 \
		and here.x > 0.48 and here.x < 3.2 and basement_door.to_local(ghost.global_position).x < -0.48


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and can_slam():
		get_viewport().set_input_as_handled()
		barricaded = true
		_since_seen = INF
		basement_door.slam_shut()
		basement_door.interactable.enabled = false
		Events.tutorial_prompt_hidden.emit()


## Both a chasing and a searching ghost must get through the same door.
func _held_back(delta: float) -> bool:
	var at := basement_door.to_local(ghost.global_position)
	if absf(at.y) > 0.55 or at.x < -0.72:
		return false
	ghost.face(basement_door.global_position + Vector3.FORWARD * 0.5)
	_pounding += delta
	if _pounding >= BLOW_TIMES[blows]:
		blows += 1
		if blows == BLOW_TIMES.size():
			basement_door.burst_in()
			barricaded = false
		else:
			basement_door.batter(basement_door.impact_sound)
			Events.camera_shake_requested.emit(0.06 * blows)
	return true


func _pursue() -> void:
	if ghost is Occupant:
		(ghost as Occupant).crawl_as_maya()
	else:
		ghost.play(&"Run")


## She comes down the stairs.
func start() -> void:
	_run_id += 1
	opened.clear()
	blows = 0
	_pounding = 0.0
	_offered = false
	saw_him_hide = false
	_since_seen = INF
	ghost.appear(start_marker.global_position, player.global_position)
	_pursue()
	_path.clear()
	state = State.CHASE
	_act(Occupant.State.PURSUE)
	set_physics_process(true)
	if is_hidden():
		_search()                      # he hid before she came: she searches straight away


## Gone, as before she came (a checkpoint restart).
func stop() -> void:
	if basement_door and (barricaded or basement_door.broken):
		basement_door.reset_burst()
	barricaded = false
	_run_id += 1
	state = State.IDLE
	set_physics_process(false)
	_path.clear()
	opened.clear()
	_steps.stop()
	ghost.vanish()


## Tells the Occupant what it is doing now (its state log; M2). A ghost
## that is not the Occupant keeps no log.
func _act(what: Occupant.State) -> void:
	if ghost is Occupant:
		(ghost as Occupant).act(what)


func is_hidden() -> bool:
	return _spots().any(func(a: HidingSpot) -> bool: return a.occupant != null)


func _physics_process(delta: float) -> void:
	_moved = false
	if state == State.CHASE:
		if not _offered and can_slam():
			_offered = true
			Events.tutorial_prompt_shown.emit(InputHints.format("{interact} Slam the door behind you"), 0.85)
		_chase(delta)
	_footsteps(delta)


func _chase(delta: float) -> void:
	var sees := _sees_player()
	var near := ghost.global_position.distance_to(player.global_position) < saw_him_within
	_since_seen = 0.0 if sees and near else _since_seen + delta
	if is_hidden():
		return                                             # the hiding place's signal starts the search
	if sees:
		_path.clear()
		_step_toward(player.global_position, run_speed, delta)
	else:
		_replan -= delta
		if _replan <= 0.0 or _path.is_empty():
			_path = _route(ghost.global_position, player.global_position)
			_path.append(player.global_position)
			_replan = 0.4
		_follow(run_speed, delta)
	if not barricaded and _reached_player():
		_got_him()


func _got_him() -> void:
	state = State.IDLE
	set_physics_process(false)
	_steps.stop()
	caught.emit()


func _on_hidden(_by: Player) -> void:
	if state == State.CHASE:
		saw_him_hide = _since_seen < SAW_FOR
		_search()


func _search() -> void:
	var run := _run_id
	state = State.SEARCH
	_act(Occupant.State.SEARCH)
	if not barricaded:
		ghost.play(&"Walk")
	var picks: Array[int] = forced_search.duplicate()
	if picks.is_empty():
		var all: Array[int] = []
		for i in _spots().size():
			if saw_him_hide and _spots()[i].occupant:
				picks.append(i)
			else:
				all.append(i)
		for i in mini(search_count - picks.size(), all.size()):
			picks.append(all.pop_at(_rng.randi_range(0, all.size() - 1)))
	for index in picks:
		var spot := _spots()[index]
		if not await _walk_to(_places[StringName(spot.name)], run):
			return
		ghost.face(spot.global_position)
		ghost.play(&"Idle")
		await get_tree().create_timer(0.7, false).timeout
		if run != _run_id or state != State.SEARCH:
			return
		var found: Player = await spot.search_open()
		opened.append(index)
		if found:
			_got_him()
			return
		await get_tree().create_timer(1.3, false).timeout
		if run != _run_id or state != State.SEARCH:
			return
		ghost.play(&"Walk")
	state = State.LEAVE
	_act(Occupant.State.WITHDRAW)
	if not await _walk_to(exit_marker.global_position, run):
		return
	ghost.vanish()
	_steps.stop()
	state = State.IDLE
	set_physics_process(false)
	escaped.emit()


## Walks along the ways to `goal`. False if she stopped on the way: a
## restart, or he stepped out where she could see him (then she runs at him).
func _walk_to(goal: Vector3, run: int) -> bool:
	_path = _route(ghost.global_position, goal)
	_path.append(goal)
	while not _path.is_empty():
		await get_tree().physics_frame
		if run != _run_id or state == State.IDLE:
			return false
		if not is_hidden() and _sees_player():
			state = State.CHASE
			_act(Occupant.State.PURSUE)
			_pursue()
			return false
		# Even if he hid early, she runs to the slammed door before
		# slowing down to inspect the hiding places on the far side.
		var charging := barricaded
		_follow(run_speed if charging else walk_speed, get_physics_process_delta_time())
		if charging and not barricaded:
			ghost.play(&"Walk")
	return true


func _follow(speed: float, delta: float) -> void:
	while not _path.is_empty():
		var next := _path[0]
		if Vector2(next.x - ghost.global_position.x, next.z - ghost.global_position.z).length() < 0.2:
			_path.remove_at(0)
			continue
		_step_toward(next, speed, delta)
		return


## A step toward `target` on the ground: on a flight she rises and falls with
## its slope (the stairs' ramps).
func _step_toward(target: Vector3, speed: float, delta: float) -> void:
	if barricaded and _held_back(delta):
		return
	var at := ghost.global_position
	var to := Vector3(target.x - at.x, 0.0, target.z - at.z)
	if to.length() < 0.001:
		return
	var step := minf(speed * delta, to.length())
	var next := at + to.normalized() * step
	next.y = _ground(next, at.y)
	ghost.global_position = next
	ghost.face(next + to)
	_moved = true


func _ground(p: Vector3, fallback: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, fallback + 0.75, p.z), Vector3(p.x, fallback - 1.0, p.z), 1)
	query.exclude = [player.get_rid()]
	var hit := ghost.get_world_3d().direct_space_state.intersect_ray(query)
	return (hit.position as Vector3).y if not hit.is_empty() else fallback


func _sees_player() -> bool:
	if barricaded:
		return false
	var at := ghost.global_position
	var him := player.global_position
	if absf(him.y - at.y) > 0.9 or Vector2(him.x - at.x, him.z - at.z).length() > sight_distance:
		return false
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.4, player.head.global_position, 1)
	query.exclude = [player.get_rid()]
	return ghost.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _reached_player() -> bool:
	var at := ghost.global_position
	var him := player.global_position
	return absf(him.y - at.y) < 1.0 and Vector2(him.x - at.x, him.z - at.z).length() < catch_distance


## The places to walk through from `from` to `to`, shortest first (Dijkstra
## over the ways), from the place nearest each.
func _route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _nearest(from)
	var b := _nearest(to)
	var dist: Dictionary[StringName, float] = {a: 0.0}
	var prev: Dictionary[StringName, StringName] = {}
	var open: Array[StringName] = [a]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if dist[open[i]] < dist[open[best]]:
				best = i
		var here: StringName = open.pop_at(best)
		if here == b:
			break
		for n in _links[here]:
			var there := StringName(n)
			var d := dist[here] + _places[here].distance_to(_places[there])
			if not dist.has(there) or d < dist[there]:
				dist[there] = d
				prev[there] = here
				if not open.has(there):
					open.append(there)
	var path := PackedVector3Array()
	var step := b
	while true:
		path.insert(0, _places[step])
		if step == a or not prev.has(step):
			break
		step = prev[step]
	# Not back to a place she has already passed, nor on past the one before
	# the goal: the nearest place is often behind her (or beyond the goal).
	if path.size() >= 2 and _past(from, path[0], path[1]):
		path.remove_at(0)
	if path.size() >= 2 and _past(to, path[path.size() - 1], path[path.size() - 2]):
		path.remove_at(path.size() - 1)
	return path


## True if `p` lies beyond `a` on the way from `a` to `b` (on the ground).
func _past(p: Vector3, a: Vector3, b: Vector3) -> bool:
	return Vector2(p.x - a.x, p.z - a.z).dot(Vector2(b.x - a.x, b.z - a.z)) > 0.0


## The place nearest `p` on its own floor that can be walked to straight.
func _nearest(p: Vector3) -> StringName:
	var best: StringName = &""
	var best_d := INF
	var space := ghost.get_world_3d().direct_space_state
	for name: StringName in _places:
		var q := _places[name]
		var d := p.distance_to(q) + absf(p.y - q.y) * 3.0
		if d >= best_d:
			continue
		var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.9, q + Vector3.UP * 0.9, 1)
		query.exclude = [player.get_rid()]
		if absf(p.y - q.y) < 1.2 and space.intersect_ray(query).is_empty():
			best = name
			best_d = d
	if best == &"":                                       # nothing in sight: the nearest at all
		for name: StringName in _places:
			var d := p.distance_to(_places[name])
			if d < best_d:
				best = name
				best_d = d
	return best


## The ghost is the Occupant on its own model: its Walk is its limp.
func _limps() -> bool:
	return ghost is Occupant and (ghost as Occupant).limps


func _footsteps(delta: float) -> void:
	if not _moved or footstep_sounds.is_empty() or _limps():                     # its feet are its own, running too (occupant.gd)
		_step_timer = minf(_step_timer, 0.05)
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = step_every_run if state == State.CHASE else step_every_walk
		_steps.stream = footstep_sounds[_rng.randi_range(0, footstep_sounds.size() - 1)]
		_steps.pitch_scale = _rng.randf_range(0.94, 1.06)
		_steps.volume_db = -7.0 if state == State.CHASE else -5.0
		_steps.play()


## Every place he can hide: the almirahs, then the drums.
func _spots() -> Array[HidingSpot]:
	var list: Array[HidingSpot] = []
	for group: Node3D in [almirahs, drums]:
		if group == null:
			continue
		for node in group.get_children():
			if node is HidingSpot:
				list.append(node as HidingSpot)
	return list
