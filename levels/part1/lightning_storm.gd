class_name LightningStorm
extends Node
## Lightning and thunder over the drizzle (owner, 5 Dec 2026: "make the outdoors
## cloudy and rainy or rather drizzles ... with lightnings and thunder here and
## there in the sky"). [PROPOSED]
##
## Every `interval` seconds a strike, somewhere round the colony: the sky
## flickers two to four times (the clouds light up from inside, now and then a
## bolt shows below them), `flash` (a cool directional light with shadows, off
## between strikes) lights the street, the mist and, through the windows, the
## rooms; then the thunder, late by the strike's distance (sound at 343 m/s,
## shortened so the wait never drags), louder and sharper the nearer it was.
##
## The sky shader (assets/sky/night_sky.gdshader) takes `lightning_flash` and
## `lightning_dir`. Thunder is on the Ambience bus, so it is muffled indoors
## like the rest of the night. Timing is stepped in advance(), so tests can run
## minutes of it at once; strike() runs one now.

signal struck(direction: Vector3, distance_m: float)

const FLASH_COLOR := Color(0.8, 0.86, 1.0)

## The level's environment (its sky material gets the flash).
@export var world: WorldEnvironment
## The light of a strike: off between strikes.
@export var flash: DirectionalLight3D
@export var thunder_player: AudioStreamPlayer
## Near strikes (a crack, then the roll) and far ones (only the rumble).
@export var thunder_near: Array[AudioStream] = []
@export var thunder_far: Array[AudioStream] = []
## Seconds between strikes.
@export var interval: Vector2 = Vector2(25.0, 70.0)
## How far off a strike is, metres. Under near_distance it counts as near.
@export var distance: Vector2 = Vector2(600.0, 6000.0)
@export var near_distance: float = 1500.0
## The thunder's wait is the true one times this (a 6 km strike: 17 s -> 7 s).
@export var delay_scale: float = 0.4
## The flash light's energy at the brightest flicker of a near strike.
@export var flash_energy: float = 1.6
## Volume of the thunder of the nearest and the farthest strike.
@export var thunder_db: Vector2 = Vector2(-2.0, -16.0)
@export var enabled: bool = true

var strikes: int = 0
## Thunders started so far (counted here: the player's `playing` flag is
## updated by the audio thread, and lags behind under load).
var thunders: int = 0
## 0..1: the flash right now (the sky's lightning_flash).
var flash_level: float = 0.0

var _rng := RandomNumberGenerator.new()
var _timer: float = 0.0
var _pulses: Array[Vector3] = []          # (start, peak, decay) of each flicker, seconds from the strike
var _since: float = INF                   # seconds since the strike began
var _strength: float = 1.0
var _thunder_in: float = INF
var _thunder_stream: AudioStream
var _thunder_volume: float = 0.0


func _ready() -> void:
	_timer = _rng.randf_range(interval.x * 0.3, interval.y * 0.6)
	if flash:
		flash.visible = false
		flash.light_color = FLASH_COLOR
		# Not a light the sky draws: the sky's first directional light is the
		# moon (night_sky.gdshader draws the moon disc where it comes from).
		flash.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_set_sky(0.0, Vector3.UP)


func _process(delta: float) -> void:
	advance(delta)


## Moves the storm on by `delta` seconds.
func advance(delta: float) -> void:
	if enabled:
		_timer -= delta
		if _timer <= 0.0:
			strike()
	_since += delta
	var level := 0.0
	for p in _pulses:
		var t := _since - p.x
		if t >= 0.0:
			level = maxf(level, p.y * (minf(t / 0.03, 1.0) if t < 0.03 else exp(-(t - 0.03) / p.z)))
	flash_level = level * _strength
	if flash:
		flash.visible = flash_level > 0.01
		flash.light_energy = flash_energy * flash_level
	_set_sky(flash_level, Vector3.INF)
	if _thunder_in < INF:
		_thunder_in -= delta
		if _thunder_in <= 0.0:
			_thunder_in = INF
			if thunder_player and _thunder_stream:
				thunder_player.stream = _thunder_stream
				thunder_player.volume_db = _thunder_volume
				thunder_player.pitch_scale = _rng.randf_range(0.9, 1.05)
				thunder_player.play()
				thunders += 1


## A strike now: the flickers, then (after its distance's delay) the thunder.
func strike() -> void:
	_timer = _rng.randf_range(interval.x, interval.y)
	strikes += 1
	var far := _rng.randf_range(distance.x, distance.y)
	var k := inverse_lerp(distance.x, distance.y, far)         # 0 near .. 1 far
	_strength = lerpf(1.0, 0.45, k)
	var azimuth := _rng.randf() * TAU
	# The cloud base the bolt comes down from: 20-40 degrees up, so it clears
	# the rooftops seen from the street.
	var dir := Vector3(cos(azimuth), _rng.randf_range(0.4, 0.8), sin(azimuth)).normalized()
	if flash:
		# Light from up in the clouds on that side, steep enough to light the street.
		var from := Vector3(dir.x, _rng.randf_range(0.8, 1.4), dir.z).normalized()
		flash.global_basis = Basis.looking_at(-from, Vector3.UP if absf(from.y) < 0.99 else Vector3.FORWARD)
	_pulses.clear()
	var at := 0.0
	for i in _rng.randi_range(2, 4):
		_pulses.append(Vector3(at, _rng.randf_range(0.55, 1.0) if i > 0 else 1.0, _rng.randf_range(0.05, 0.14)))
		at += _rng.randf_range(0.07, 0.22)
	_since = 0.0
	_set_sky(0.0, dir)
	var near := far < near_distance
	var pool := thunder_near if near and not thunder_near.is_empty() else thunder_far
	_thunder_stream = pool[_rng.randi() % pool.size()] if not pool.is_empty() else null
	_thunder_volume = lerpf(thunder_db.x, thunder_db.y, k)
	_thunder_in = far / 343.0 * delay_scale
	struck.emit(dir, far)


func _set_sky(level: float, dir: Vector3) -> void:
	if world == null or world.environment == null or world.environment.sky == null:
		return
	var sky := world.environment.sky.sky_material as ShaderMaterial
	if sky == null:
		return
	sky.set_shader_parameter(&"lightning_flash", level)
	if dir != Vector3.INF:
		sky.set_shader_parameter(&"lightning_dir", dir)
		sky.set_shader_parameter(&"lightning_seed", _rng.randf() * 100.0)


func _exit_tree() -> void:
	if thunder_player:
		thunder_player.stop()
	_set_sky(0.0, Vector3.UP)
