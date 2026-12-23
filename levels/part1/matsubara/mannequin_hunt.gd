class_name MannequinHunt
extends InvestigationBeat
## The flooded generator room's mannequins (owner, 21 Dec 2026: "when we go
## towards the generator ... an objective of like walking slowly, and then if
## we make too much sound, the black ghost can come out of one of the
## mannequin ... and kind of walks towards us ... If the player again
## mistakenly makes some sound, again ... starts walking ... If the ghost is
## already out and then the player goes silent, the ghost just freezes there";
## decisions the same night: a creep key, it kills, a restart at the door).
##
## Armed once the basement hunt is survived. Wading in, he is told to go
## quietly (the creep key). The water carries his walking and running
## (Player.noise()): heard for NOISE_TO_WAKE seconds, the mannequin he is
## facing wakes (Mannequin.wake: black down it from the head, drawn out) and
## is the Occupant. While he is heard (and HEARD_FOR seconds after) it limps
## at him, faster if he runs; quiet, it stops dead, mid-step, the clip held.
## Reaching him it is at his face: black, and he is back on the landing at the
## room's door, every mannequin on its stand. On the generator's plinth he is
## past it: it is plastic again where it stopped.
##
## A noise meter low on the left (ui/noise_meter.gd, Events.noise_meter_changed)
## and the cold (owner, the same night: "noise meter as well as ... a limited
## time, but not exactly a timer"): in the water he gets colder, out of it he
## warms; past SHIVER_FROM he shivers now and then, oftener and louder the
## colder he is (a gasp, his teeth chattering), and a shiver is heard like a
## step: at the worst of the cold one shiver wakes a mannequin.

## The flooded room (Building/FloodRoom) and its mannequins.
@export var flood_room: FloodRoom
@export var mannequins: Node3D
@export var restart_black: float = 2.0
## His shivers (picked at random): a gasp through his teeth, his teeth chattering.
@export var shiver_sounds: Array[AudioStream] = [preload("res://assets/audio/sfx/shiver_breath.wav"),
	preload("res://assets/audio/sfx/teeth_chatter.wav")]

## Heard this long (seconds of noise, walking 1 a second, running 2), the one
## he faces wakes.
const NOISE_TO_WAKE := 0.7
## After his last noise it keeps coming this long.
const HEARD_FOR := 0.45
## It has him this near (m).
const CATCH := 0.95
## Running, it comes this much faster.
const RUN_PACE := 1.5
## The one that wakes: in front of him (cosine), this near and no nearer (m).
const WAKE_FACING := 0.5
const WAKE_NEAR := Vector2(3.5, 14.0)
## The generator's plinth (x from, z from, z to: gen_building.py GEN_PLINTH):
## up there he is past it.
const PLINTH := Vector3(40.3, -4.1, 0.1)
const LOCK := &"mannequin_hunt"
## The cold: seconds in the water to the worst of it, out of it to warm again;
## shivering from SHIVER_FROM; seconds between shivers (just past it, at the
## worst); what a shiver adds to his noise (NOISE_TO_WAKE wakes one).
const COLD_IN := 90.0
const COLD_OUT := 10.0
const SHIVER_FROM := 0.45
const SHIVER_EVERY := Vector2(7.0, 2.2)
const SHIVER_NOISE := Vector2(0.25, 0.85)

var armed: bool = false
var active: bool = false
var done: bool = false
## The one awake (or waking), if any.
var awake: Mannequin
var deaths: int = 0
## Times it stopped dead when he went quiet, metres it came, times woken (tests).
var froze: int = 0
var came: float = 0.0
var woken: int = 0
## How cold he is (0..1), and how many times he has shivered (tests).
var cold: float = 0.0
var shivers: int = 0
var _until_shiver: float = 0.0
var _shiver_player: AudioStreamPlayer
var _noise: float = 0.0
var _heard_left: float = 0.0
var _anim: AnimationPlayer
var _catching: bool = false


func _ready() -> void:
	_shiver_player = AudioStreamPlayer.new()
	_shiver_player.bus = &"SFX"
	add_child(_shiver_player)
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.OCCUPANT_HUNT_SURVIVED:
			armed = true)


func resume() -> void:
	armed = has(StoryFlags.OCCUPANT_HUNT_SURVIVED)
	done = has(StoryFlags.GENERATOR_RUNNING)


func _physics_process(delta: float) -> void:
	if not armed or done or _catching or player == null or flood_room == null:
		return
	if not active:
		if flood_room.wading:
			_begin()
		return
	var at := player.global_position
	if at.x > PLINTH.x and at.z > PLINTH.y and at.z < PLINTH.z and not flood_room.wading:
		_past_it()
		return
	cold = move_toward(cold, 1.0 if flood_room.wading else 0.0, delta / (COLD_IN if flood_room.wading else COLD_OUT))
	if cold > SHIVER_FROM:
		_until_shiver -= delta
		if _until_shiver <= 0.0:
			_shiver()
	var noise := player.noise() if flood_room.wading else 0.0
	_show_meter()
	if noise > 0.0:
		_heard_left = HEARD_FOR
		_noise += delta * noise
	else:
		_heard_left = maxf(_heard_left - delta, 0.0)
		_noise = maxf(_noise - delta * 0.5, 0.0)
	if awake == null:
		if _noise >= NOISE_TO_WAKE:
			_wake_one()
		return
	if not awake.awake:
		return
	var figure := awake.figure
	if _heard_left > 0.0:
		var pace := RUN_PACE if player.is_sprinting else 1.0
		if _anim.current_animation != &"Walk":
			figure.play(&"Walk")
		_anim.speed_scale = pace
		var from := figure.global_position
		var to := Vector3(at.x - from.x, 0.0, at.z - from.z)
		if to.length() < CATCH:
			_caught()
			return
		var step := minf(Occupant.WALK_SPEED * pace * delta, to.length())
		figure.global_position = from + to.normalized() * step
		figure.face(at)
		came += step
	elif _anim.speed_scale != 0.0:
		# He is quiet: it stops dead where it is, mid-step.
		_anim.speed_scale = 0.0
		froze += 1


## A shiver: a gasp through his teeth or his teeth chattering, heard.
func _shiver() -> void:
	shivers += 1
	var worse := inverse_lerp(SHIVER_FROM, 1.0, cold)
	_until_shiver = lerpf(SHIVER_EVERY.x, SHIVER_EVERY.y, worse) * randf_range(0.8, 1.2)
	if not shiver_sounds.is_empty():
		_shiver_player.stream = shiver_sounds.pick_random()
		_shiver_player.volume_db = lerpf(-10.0, -3.0, worse)
		_shiver_player.play()
	_noise += lerpf(SHIVER_NOISE.x, SHIVER_NOISE.y, worse)
	_heard_left = HEARD_FOR


## The meter: how near his noise is to waking one (once one is awake: full
## while it hears him), and the cold under it.
func _show_meter() -> void:
	var level := clampf(_noise / NOISE_TO_WAKE, 0.0, 1.0)
	if awake and awake.awake:
		level = maxf(level, 1.0 if _heard_left > 0.0 else 0.0)
	Events.noise_meter_changed.emit(level, cold, true)


func _begin() -> void:
	active = true
	_until_shiver = SHIVER_EVERY.x
	objective("Get to the generator")
	hint("Hold {creep} to move without a sound. The water carries every step", 8.0)


## The mannequin in front of him, nearest first (any near one if none is).
func _wake_one() -> void:
	var eye := player.camera.global_position
	var ahead := -player.camera.global_basis.z
	var best: Mannequin
	var best_score := INF
	for node in mannequins.get_children():
		var m := node as Mannequin
		if m == null or m.awake:
			continue
		var to := m.global_position + Vector3.UP * 1.5 - eye
		var d := to.length()
		if d < WAKE_NEAR.x or d > WAKE_NEAR.y:
			continue
		var facing := ahead.dot(to.normalized())
		var score := d + (0.0 if facing > WAKE_FACING else 20.0)
		if score < best_score:
			best_score = score
			best = m
	if best == null:
		return
	awake = best
	woken += 1
	_noise = 0.0
	_anim = best.figure.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	caption("[Plastic creaking, in the water]", 2.5)
	best.wake()


func _caught() -> void:
	_catching = true
	deaths += 1
	player.lock_input(LOCK)
	var figure := awake.figure
	_anim.speed_scale = 1.0
	figure.act(Occupant.State.PURSUE)
	figure.shriek()
	figure.pounce(figure.global_position, player.camera, 0.3)
	await figure.reached
	Events.noise_meter_changed.emit(0.0, 0.0, false)
	player.add_trauma(0.8)
	Events.screen_fade_requested.emit(true, 0.08)
	await wait(restart_black)
	for node in mannequins.get_children():
		if node is Mannequin:
			(node as Mannequin).reset()
	awake = null
	_noise = 0.0
	_heard_left = 0.0
	cold = 0.0
	var back := mark(&"FloodCheckpoint")
	player.global_position = back.global_position
	player.rotation.y = back.global_rotation.y
	player.velocity = Vector3.ZERO
	Events.screen_fade_requested.emit(false, 1.0)
	player.unlock_input(LOCK)
	_catching = false
	active = false                     # told again as he wades back in


func _past_it() -> void:
	done = true
	Events.noise_meter_changed.emit(0.0, 0.0, false)
	if awake:
		awake.sleep()                  # plastic again where it stopped
	objective("Start the generator")
