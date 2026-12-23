class_name StreetDog
extends Node3D
## A street dog (owner, 3 Dec 2026: "2-3 streetdogs playing around somewhere
## in the streets and barking"). The model, rig and animations are
## assets/models/animals/Dog_Street.glb (tools/blender/build_dog.py).
##
## What it does, inside its patch of road (`roam_area`):
##   rest     sits or stands about, looking round
##   wander   walks (now and then trots) somewhere else in its patch
##   play     with its `buddy`: a play bow, then one chases the other at a run,
##            round and round, and they swap
##   bark     only when it matters (owner, 11 Dec 2026): at the player when he
##            walks up, or answering a dog barking elsewhere on the street (one
##            dog's alarm sets the others off); never at nothing (until then a
##            dog barked at random every few seconds, at night)
##   watch    he comes within GROWL_DISTANCE: it stops, turns to watch him and
##            growls, low, once (again only after GROWL_COOLDOWN)
##   wary     keeps a few metres from the player: if he walks up, it barks
##            once or twice and trots off
##   calm     approaching at a creep lets him pet a settled dog
##   howl     sits, lifts its muzzle and howls (owner, 4 Dec 2026: "we can add
##            dog howling sounds too with the dogs but not too frequent"):
##            only when the night ambience starts it (levels/part1/
##            night_ambience.gd, a few minutes apart) or another dog howls
##            near it, and never with the player close
##
## It never collides with anything: it keeps out of the player's way itself, and
## its patch is chosen clear of parked vehicles and poles. It keeps clear of the
## other dogs too (owner, 3 Dec 2026: "the dogs were going through each
## other"): each dog's body is a line from rump to chest with a little width
## (BODY_*), and a dog that would step into another one turns aside, or waits. It moves at the speed
## its gait's paws move on the ground (the Blender cycles' speeds), so nothing
## slides, and follows the ground's height with a ray.

signal barked(dog: StreetDog)
signal howled(dog: StreetDog)

const PETTING_ARM := preload("res://props/dog/petting_arm.gd")
const GROUP := &"street_dogs"
## Ground speed of each gait's cycle (tools/blender/build_dog.py prints them).
const WALK_SPEED := 0.825
const TROT_SPEED := 1.6
const RUN_SPEED := 3.0
const TURN_RATE := 5.0                  # rad/s
const BLEND := 0.25
const WARY_DISTANCE := 3.5
const GROWL_DISTANCE := 6.0
const GROWL_COOLDOWN := 12.0
const CALM_DISTANCE := 7.0
## The body seen from above: the middle line from rump to chest (metres behind
## and ahead of the pivot; the model is 1.06 m from tail tip to nose) and the
## half-width round it (shoulders, legs). Two dogs keep their bodies this far
## apart, plus GAP.
const BODY_REAR := 0.3
const BODY_FRONT := 0.42
const BODY_RADIUS := 0.15
const GAP := 0.04
## Turns tried, in order, when the way ahead runs into another dog (radians).
const SIDESTEPS: Array[float] = [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]
## Seconds a wandering dog waits behind another before it gives up the walk.
const BLOCKED_PATIENCE := 1.5

enum State { REST, WANDER, PLAY_BOW, CHASE, FLEE, BARK, WARY, HOWL, WATCH, CALM, PET }
const PET_SOUND := preload("res://assets/audio/animals/dog_pet.wav")
const PET_LOCK := &"pet_street_dog"

## Where the dog may go: x and z of the box on the ground (its y is ignored).
@export var roam_area: AABB = AABB(Vector3(-2, 0, -2), Vector3(4, 1, 4))
## The dog it plays with (they share a patch), or none.
@export var buddy: StreetDog
## What it does when it rests: "Sit" or "Idle".
@export var rest_animation: StringName = &"Sit"
## Barks to pick from (one per bark).
@export var barks: Array[AudioStream] = []
## Howls to pick from (one per "Howl" animation).
@export var howls: Array[AudioStream] = []
## Growls to pick from (one as he comes near).
@export var growls: Array[AudioStream] = []
## Seed for this dog's choices (each dog its own, so they don't move in step).
@export var choice_seed: int = 1

var state: State = State.REST
var barks_done: int = 0
var howls_done: int = 0
var growls_done: int = 0

var _rng := RandomNumberGenerator.new()
var _anim: AnimationPlayer
var _voice: AudioStreamPlayer3D
var _target := Vector3.ZERO
var _speed := 0.0
var _timer := 0.0
var _barks_left := 0
var _growl_cooldown := 0.0
var _bark_at := Vector3.ZERO
var _chasing := false
var _cooldown := 0.0
var _blocked := 0.0
var _hinted := false
@onready var _pet_target: Interactable = $Pet


func _ready() -> void:
	add_to_group(GROUP)
	_rng.seed = choice_seed
	_anim = find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_voice = $Voice
	_pet_target.interacted.connect(_pet)
	_anim.animation_finished.connect(_on_animation_finished)
	for dog in get_tree().get_nodes_in_group(GROUP):
		if dog != self:
			(dog as StreetDog).barked.connect(_on_other_barked)
			barked.connect((dog as StreetDog)._on_other_barked)
			(dog as StreetDog).howled.connect(_on_other_howled)
			howled.connect((dog as StreetDog)._on_other_howled)
	_wander()


func _physics_process(delta: float) -> void:
	_anim.speed_scale = 1.0
	_cooldown = maxf(_cooldown - delta, 0.0)
	_growl_cooldown = maxf(_growl_cooldown - delta, 0.0)
	var player := _player()
	var gap := _flat(player.global_position - global_position).length() if player else INF
	if state == State.PET:
		return
	var visitor := player as Player
	if state == State.CALM:
		if gap > GROWL_DISTANCE or visitor == null or visitor.is_sprinting:
			_pet_target.enabled = false
			_rest(1.0)
		else:
			_turn_toward(visitor.global_position, delta)
			_pet_target.enabled = gap < 1.75 and not visitor.is_input_locked()
			return
	if visitor and gap < GROWL_DISTANCE and state in [State.REST, State.WANDER, State.WATCH] and not visitor.is_input_locked():
		if visitor.is_creeping:
			state = State.CALM
			_voice.stop()
			_anim.play(&"Idle", BLEND)
			return
		if not _hinted and gap > WARY_DISTANCE:
			_hinted = true
			Events.tutorial_prompt_shown.emit(InputHints.format("Hold {creep} to approach slowly. Look down to pet the dog."), 4.0)
	if gap < WARY_DISTANCE and state not in [State.WARY, State.FLEE, State.BARK]:
		_wary(player)
	elif gap < GROWL_DISTANCE and state in [State.REST, State.WANDER] and _growl_cooldown <= 0.0:
		_watch(player)
	match state:
		State.REST, State.PLAY_BOW:
			_timer -= delta
			if _timer <= 0.0:
				_next()
		State.WANDER, State.FLEE:
			if _move_to(_target, delta) or _blocked > BLOCKED_PATIENCE:
				_next()
		State.CHASE:
			_timer -= delta
			var goal := _target
			if not _chasing and buddy:
				goal = buddy.global_position
			var caught := not _chasing and buddy != null and body_gap(buddy) < 0.15     # nose to its flank
			if _move_to(goal, delta) and not _chasing or caught or _timer <= 0.0:
				_end_chase()
			elif _chasing and _flat(_target - global_position).length() < 0.6:
				_target = _random_point(2.5)
		State.WARY:
			_turn_toward(player.global_position if player else _bark_at, delta)
		State.WATCH:
			_timer -= delta
			_turn_toward(player.global_position if player else _bark_at, delta)
			if _timer <= 0.0:
				_next()
		State.BARK:
			_turn_toward(_bark_at, delta)
	_follow_ground()


func _pet(by: Node3D) -> void:
	var player := by as Player
	if state != State.CALM or player == null or player.is_input_locked():
		return
	state = State.PET
	_pet_target.enabled = false
	player.lock_input(PET_LOCK)
	player.velocity = Vector3.ZERO
	var rest := player.head.position
	var torch_energy := player.flashlight.light_energy
	var pitch := player.head.rotation.x
	var yaw := player.rotation.y
	var crown := global_position - global_basis.z * 0.36 + Vector3.UP * 0.72
	var to := crown - player.global_position
	var distance := _flat(to).length()
	# Lean to arm's reach even at the outer edge of the interaction ray.
	var kneel := player.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	kneel.tween_property(player.head, "position", Vector3(0.0, 1.06, 0.33 - distance), 0.44)
	kneel.tween_property(player.head, "rotation:x", -0.70, 0.44)
	kneel.tween_property(player.flashlight, "light_energy", torch_energy * 0.25, 0.44)
	kneel.tween_property(player, "rotation:y", yaw + wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI), 0.44)
	await kneel.finished
	_anim.play(&"Pet", 0.18, _anim.get_animation(&"Pet").length / PETTING_ARM.SECONDS)
	var hand := PETTING_ARM.new()
	add_child(hand)
	hand.reach($Model, player.camera)
	_voice.stream = PET_SOUND
	_voice.pitch_scale = 1.0
	_voice.play()
	await get_tree().create_timer(PETTING_ARM.SECONDS, false).timeout
	hand.queue_free()
	_anim.play(&"Idle", BLEND)
	var rise := player.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	rise.tween_property(player.head, "position", rest, 0.47)
	rise.tween_property(player.head, "rotation:x", pitch, 0.47)
	rise.tween_property(player.flashlight, "light_energy", torch_energy, 0.47)
	rise.tween_property(player, "rotation:y", yaw, 0.47)
	await rise.finished
	player.unlock_input(PET_LOCK)
	state = State.CALM


## Starts barking at `at`, `count` barks.
func bark_at(at: Vector3, count: int) -> void:
	state = State.BARK
	_bark_at = at
	_barks_left = count
	_bark_once()


func _bark_once() -> void:
	_anim.play(&"Bark", 0.15)
	_anim.seek(0.0, true)
	if not barks.is_empty():
		_voice.stream = barks[_rng.randi() % barks.size()]
		_voice.pitch_scale = _rng.randf_range(0.93, 1.07) * (1.0 + 0.05 * (choice_seed % 3 - 1))
		_voice.play(0.0)
	barks_done += 1
	_cooldown = 4.0
	barked.emit(self)


func _on_animation_finished(name: StringName) -> void:
	if name == &"Howl":
		if state == State.HOWL:
			_rest(_rng.randf_range(3.0, 7.0))
		return
	if name != &"Bark":
		return
	_barks_left -= 1
	if _barks_left > 0:
		await get_tree().create_timer(_rng.randf_range(0.15, 0.5), false).timeout
		if state in [State.BARK, State.WARY]:
			_bark_once()
		return
	if state == State.WARY:
		_flee()
	elif state == State.BARK:
		_rest(_rng.randf_range(2.0, 5.0))


## Whether it would howl now: settled (resting or ambling), not just after
## barking or howling, and the player well away.
func can_howl() -> bool:
	var player := _player()
	var far := player == null or _flat(player.global_position - global_position).length() > CALM_DISTANCE
	return state in [State.REST, State.WANDER] and _cooldown <= 0.0 and far


## Sits, lifts its muzzle and howls once (the "Howl" animation, 4 s).
func howl() -> void:
	state = State.HOWL
	_anim.play(&"Howl", 0.4)
	if not howls.is_empty():
		_voice.stream = howls[_rng.randi() % howls.size()]
		_voice.pitch_scale = _rng.randf_range(0.95, 1.05) * (1.0 + 0.04 * (choice_seed % 3 - 1))
		_voice.play(0.0)
	howls_done += 1
	_cooldown = 8.0
	howled.emit(self)


## Another dog howled: now and then this one joins in.
func _on_other_howled(_dog: StreetDog) -> void:
	if can_howl() and _rng.randf() < 0.25:
		await get_tree().create_timer(_rng.randf_range(1.0, 2.5), false).timeout
		if can_howl():
			howl()


## Another dog barked: sometimes answer it, from wherever this one is.
func _on_other_barked(dog: StreetDog) -> void:
	if state in [State.REST, State.WANDER, State.WATCH] and _cooldown <= 0.0 and _rng.randf() < 0.5:
		await get_tree().create_timer(_rng.randf_range(0.4, 1.4), false).timeout
		if state in [State.REST, State.WANDER, State.WATCH]:
			bark_at(dog.global_position, _rng.randi_range(1, 3))


func _next() -> void:
	var roll := _rng.randf()
	if state == State.PLAY_BOW:
		_start_chase()
	elif buddy and roll < 0.35 and buddy.state in [State.REST, State.WANDER] \
			and _flat(buddy.global_position - global_position).length() < 8.0:
		_play_bow()
		buddy._play_bow()
	elif state == State.REST:
		_wander()
	else:
		_rest(_rng.randf_range(3.0, 9.0))


func _rest(seconds: float) -> void:
	state = State.REST
	_timer = seconds
	_anim.play(rest_animation if _rng.randf() < 0.7 else &"Idle", 0.5)


func _wander() -> void:
	state = State.WANDER
	_target = _random_point(3.0)
	var trot := _rng.randf() < 0.25
	_speed = TROT_SPEED if trot else WALK_SPEED
	_anim.play(&"Trot" if trot else &"Walk", BLEND)


func _play_bow() -> void:
	state = State.PLAY_BOW
	_timer = _rng.randf_range(1.2, 2.4)
	_anim.play(&"Play", BLEND)


func _start_chase() -> void:
	state = State.CHASE
	_chasing = buddy != null and choice_seed < buddy.choice_seed       # one leads, the other chases
	_timer = _rng.randf_range(5.0, 9.0)
	_target = _random_point(2.5)
	_speed = RUN_SPEED
	_anim.play(&"Run", BLEND)


func _end_chase() -> void:
	if buddy and buddy.state == State.CHASE and _rng.randf() < 0.4:
		_play_bow()                        # again
		buddy._play_bow()
		return
	_rest(_rng.randf_range(3.0, 7.0))


## He is coming closer: it stops, watches him and growls, low.
func _watch(player: Node3D) -> void:
	state = State.WATCH
	_timer = _rng.randf_range(2.5, 4.0)
	_growl_cooldown = GROWL_COOLDOWN
	_bark_at = player.global_position
	_anim.play(&"Idle", BLEND)
	if not growls.is_empty():
		_voice.stream = growls[_rng.randi() % growls.size()]
		_voice.pitch_scale = _rng.randf_range(0.94, 1.06)
		_voice.play()
	growls_done += 1


func _wary(player: Node3D) -> void:
	state = State.WARY
	_bark_at = player.global_position
	if _cooldown <= 0.0:
		_barks_left = _rng.randi_range(1, 2)
		_bark_once()
	else:
		_flee()


func _flee() -> void:
	var player := _player()
	state = State.FLEE
	_speed = TROT_SPEED
	_anim.play(&"Trot", BLEND)
	_target = _random_point(2.0)
	if player:
		var best := -1.0
		for i in 8:
			var p := _random_point(2.0)
			var d := _flat(p - player.global_position).length()
			if d > best:
				best = d
				_target = p
			if d > CALM_DISTANCE:
				break


## Moves toward `goal` at the current gait; true once there. If the step ahead
## would take its body into another dog's, it turns aside (the smallest turn
## that keeps clear); if every way is blocked, it stays where it is.
func _move_to(goal: Vector3, delta: float) -> bool:
	var to := _flat(goal - global_position)
	if to.length() < 0.3:
		_blocked = 0.0
		return true
	_turn_toward(goal, delta)
	var step := minf(_speed * delta, to.length())
	var now := _gap_to_dogs(global_position, rotation.y)
	for turn in SIDESTEPS:
		var facing := rotate_toward(rotation.y, rotation.y + turn, TURN_RATE * delta)
		var forward := Vector3(-sin(facing), 0.0, -cos(facing))
		var next := _clamp_to_area(global_position + forward * step)
		var gap := _gap_to_dogs(next, facing)
		if gap >= GAP or gap > now + 0.001:          # clear, or at least moving apart
			rotation.y = facing
			# Slow the gait with the actual advance at a patch edge or while yielding.
			_anim.speed_scale = clampf((next - global_position).dot(forward) / step, 0.0, 1.0)
			# Walking into its patch's edge with another dog at its side (so it
			# cannot turn) goes nowhere: that is waiting too, or both stood there
			# for minutes.
			var advanced := _flat(next - global_position).length() > step * 0.2
			_blocked = 0.0 if advanced else _blocked + delta
			global_position = next
			return false
	_blocked += delta
	_anim.speed_scale = 0.0
	return false


## The space between this dog's body and `other`'s (negative: they overlap).
func body_gap(other: StreetDog) -> float:
	return _body_gap(global_position, rotation.y, other.global_position, other.rotation.y)


## The smallest space between a body at `at`, turned `yaw`, and every other dog.
func _gap_to_dogs(at: Vector3, yaw: float) -> float:
	var smallest := INF
	for node in get_tree().get_nodes_in_group(GROUP):
		var dog := node as StreetDog
		if dog != self:
			smallest = minf(smallest, _body_gap(at, yaw, dog.global_position, dog.rotation.y))
	return smallest


static func _body_gap(a: Vector3, a_yaw: float, b: Vector3, b_yaw: float) -> float:
	var a_line := _body_line(a, a_yaw)
	var b_line := _body_line(b, b_yaw)
	return _segment_distance(a_line[0], a_line[1], b_line[0], b_line[1]) - 2.0 * BODY_RADIUS


## Rump and chest of a body at `at` turned `yaw`, on the ground (x, z).
static func _body_line(at: Vector3, yaw: float) -> PackedVector2Array:
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var centre := Vector2(at.x, at.z)
	return PackedVector2Array([centre - forward * BODY_REAR, centre + forward * BODY_FRONT])


static func _segment_distance(p1: Vector2, q1: Vector2, p2: Vector2, q2: Vector2) -> float:
	var closest := Geometry2D.get_closest_points_between_segments(p1, q1, p2, q2)
	return closest[0].distance_to(closest[1])


## Turning swings the whole body round, so it is checked like a step: a dog
## does not turn into another one (owner, 3 Dec 2026: "the dogs were going
## through each other"; a dog turning on the spot to bark used to).
func _turn_toward(point: Vector3, delta: float) -> void:
	var to := _flat(point - global_position)
	if to.length() < 0.05:
		return
	var turned := rotate_toward(rotation.y, atan2(-to.x, -to.z), TURN_RATE * delta)
	var gap := _gap_to_dogs(global_position, turned)
	if gap >= GAP or gap > _gap_to_dogs(global_position, rotation.y) + 0.001:
		rotation.y = turned


func _follow_ground() -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.0, 1)
	var hit := space.intersect_ray(query)
	if not hit.is_empty():
		global_position.y = move_toward(global_position.y, (hit.position as Vector3).y, 1.5 * get_physics_process_delta_time())


func _random_point(min_distance: float) -> Vector3:
	var p := global_position
	for i in 12:
		p = Vector3(_rng.randf_range(roam_area.position.x, roam_area.end.x), global_position.y,
			_rng.randf_range(roam_area.position.z, roam_area.end.z))
		if _flat(p - global_position).length() >= min_distance:
			break
	return p


func _clamp_to_area(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, roam_area.position.x, roam_area.end.x), p.y,
		clampf(p.z, roam_area.position.z, roam_area.end.z))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D
