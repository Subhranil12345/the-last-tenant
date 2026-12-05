class_name NightAmbience
extends Node
## The sound of the neighbourhood at night (all on the Ambience bus):
##   Bed      the low hum of the city, always there
##   Chorus   crickets, katydids and a tree cricket, in bouts: they swell, sing
##            a while, die away and leave the night quiet for a while (owner,
##            4 Dec 2026: "the cricket sounds are very frequent and too
##            overwhelming we can add that like in intervals")
##   the street's single crickets (AudioStreamPlayer3D in EMITTER_GROUP), each
##            in bouts of its own, and quiet while the player is close, as
##            real crickets fall silent when someone walks up
##   Wind     a recording of wind round a building (CC0), swelling and dropping
##            with the gusts that bend the yard trees (the same function as
##            assets/shaders/tree_wind.gdshaderinc, at the nearest tree)
##   Gust     now and then a gust whooshes down the street (owner: "whooshing
##            sounds of the wind")
##   Howl     every few minutes a dog howls somewhere far off, and one of the
##            street dogs may answer it, or one of them starts and a far one
##            answers (owner: "dog howling sounds too with the dogs but not too
##            frequent")
##   Horn     a far-off car horn now and then
##   Rain     the rain (owner, 5 Dec 2026: "cloudy and rainy or rather
##            drizzles", later "make the rain a little heavier"), two layers
##            if the level has the players: Rain, a CC0 recording of light
##            rain whose patter carries indoors, and RainHeavy, a denser,
##            brighter rain on top (ElevenLabs, tools/audio/gen_sfx.py) that
##            the indoor low-pass all but removes. The thunder is
##            LightningStorm's.
## Indoors (`indoor_area`, Maya's building) it all drops and is muffled through
## the Ambience bus's low-pass filter.
##
## Sounds: tools/audio/gen_night_ambience.py, gen_dog_barks.py (synthesised
## placeholders) and fetch_cc0_sounds.py (the wind). Timing is stepped in
## advance(), so tests can run minutes of it at once.

const BUS := &"Ambience"
## Positional ambience players in the level (the street's crickets).
const EMITTER_GROUP := &"ambience_emitter"
const OUTDOOR_CUTOFF_HZ := 20000.0
const FADE_SECONDS := 1.2
const SILENT := 0.001                 # linear level counted as silent (-60 dB)

## Whose position decides indoors / outdoors.
@export var player: Player
## Being inside this volume counts as indoors.
@export var indoor_area: Area3D
@export var outdoor_volume_db: float = -4.0
@export var indoor_volume_db: float = -15.0
@export var indoor_cutoff_hz: float = 800.0
## Seconds between distant horns (random in this range).
@export var horn_interval: Vector2 = Vector2(25.0, 60.0)
@export var horns: Array[AudioStream] = []

@export_group("Crickets")
## Seconds a bout of the chorus lasts, and the quiet between bouts.
@export var chorus_on_seconds: Vector2 = Vector2(12.0, 25.0)
@export var chorus_off_seconds: Vector2 = Vector2(15.0, 40.0)
@export var chorus_fade_in: float = 4.0
@export var chorus_fade_out: float = 6.0
@export var chorus_volume_db: float = -10.0
## The single crickets: a bout, the quiet after it.
@export var cricket_on_seconds: Vector2 = Vector2(5.0, 14.0)
@export var cricket_off_seconds: Vector2 = Vector2(10.0, 35.0)
@export var cricket_volume_db: float = -14.0
## A cricket this close to the player stops; it starts again a while after he
## has gone further than cricket_resume_distance.
@export var cricket_hush_distance: float = 4.5
@export var cricket_resume_distance: float = 6.5

@export_group("Wind")
## The wind bed's volume in a lull and at the top of a gust.
@export var wind_lull_db: float = -30.0
@export var wind_gust_db: float = -16.0
## Seconds between the whooshing gusts, and their volume.
@export var gust_interval: Vector2 = Vector2(22.0, 55.0)
@export var gust_volume_db: Vector2 = Vector2(-14.0, -8.0)
@export var gusts: Array[AudioStream] = []

@export_group("Rain")
## The light rain's volume outside, and the heavy rain's over it (inside both
## drop and are muffled with the rest).
@export var rain_volume_db: float = -8.0
@export var rain_heavy_volume_db: float = -13.0

@export_group("Dogs howling")
## Seconds between howls (a far dog, perhaps answered by a street dog).
@export var howl_interval: Vector2 = Vector2(80.0, 170.0)
## How far off a distant dog howls (metres from the player).
@export var howl_distance: Vector2 = Vector2(45.0, 70.0)
## Chance a street dog answers a far howl (or starts one itself).
@export_range(0.0, 1.0) var street_dog_chance: float = 0.6
@export var howls: Array[AudioStream] = []

var is_indoors: bool = false
## 0..1: how loud the chorus is now (0 between bouts).
var chorus_level: float = 0.0
var chorus_singing: bool = true
## Howls so far (far ones and street dogs started by this node).
var howl_events: int = 0
var gusts_played: int = 0

var _lowpass: AudioEffectLowPassFilter
var _tween: Tween
var _horn_index: int = 0
var _rng := RandomNumberGenerator.new()
var _room_level: float = 0.0          # 0 outdoors .. 1 indoors (fades)
var _chorus_timer: float = 0.0
var _emitters: Array[AudioStreamPlayer3D] = []
var _emitter_on: Array[bool] = []
var _emitter_timer: Array[float] = []
var _emitter_level: Array[float] = []
var _emitter_hushed: Array[bool] = []
var _wind_time: float = 0.0
var _tree_phases: Array[Vector3] = []     # (x, z, phase) of each yard tree
var _gust_timer: float = 0.0
var _howl_timer: float = 0.0

@onready var _bed: AudioStreamPlayer = $Bed
@onready var _horn: AudioStreamPlayer = $Horn
@onready var _chorus: AudioStreamPlayer = $Chorus
@onready var _wind: AudioStreamPlayer = $Wind
@onready var _gust: AudioStreamPlayer = $Gust
@onready var _howl: AudioStreamPlayer3D = $Howl
@onready var _rain: AudioStreamPlayer = get_node_or_null("Rain")
@onready var _rain_heavy: AudioStreamPlayer = get_node_or_null("RainHeavy")


func _ready() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	_lowpass = AudioServer.get_bus_effect(bus, 0) as AudioEffectLowPassFilter
	_lowpass.cutoff_hz = OUTDOOR_CUTOFF_HZ
	_bed.volume_db = outdoor_volume_db
	_bed.play()
	if indoor_area:
		indoor_area.collision_layer = 0
		indoor_area.collision_mask = 1 << 1                    # the player
		indoor_area.body_entered.connect(func(body: Node3D) -> void:
			if body == player:
				set_indoors(true))
		indoor_area.body_exited.connect(func(body: Node3D) -> void:
			if body == player:
				set_indoors(false))
	# The night starts with the crickets singing, part way into a bout.
	chorus_singing = true
	chorus_level = 1.0
	_chorus_timer = _rng.randf_range(6.0, 14.0)
	_chorus.play()
	_wind_time = Time.get_ticks_msec() / 1000.0               # about the shaders' TIME
	_wind.play()
	if _rain:
		_rain.volume_db = rain_volume_db
		_rain.play()
	if _rain_heavy:
		_rain_heavy.volume_db = rain_heavy_volume_db
		_rain_heavy.play()
	_gust_timer = _rng.randf_range(gust_interval.x * 0.4, gust_interval.y * 0.6)
	_howl_timer = _rng.randf_range(howl_interval.x * 0.5, howl_interval.y)
	_find_emitters.call_deferred()                             # the street is a sibling: ready after us
	_find_trees.call_deferred()
	_horn_loop()


func _process(delta: float) -> void:
	advance(delta)


## Moves the ambience on by `delta` seconds: the crickets' bouts, the wind,
## gusts and howls when they're due.
func advance(delta: float) -> void:
	_room_level = move_toward(_room_level, 1.0 if is_indoors else 0.0, delta / FADE_SECONDS)
	var room_db := lerpf(0.0, indoor_volume_db - outdoor_volume_db, _room_level)
	_advance_chorus(delta, room_db)
	_advance_emitters(delta)
	_advance_wind(delta, room_db)
	if _rain:
		_rain.volume_db = rain_volume_db + room_db
	if _rain_heavy:
		_rain_heavy.volume_db = rain_heavy_volume_db + room_db
	_gust_timer -= delta
	if _gust_timer <= 0.0:
		play_gust()
	_howl_timer -= delta
	if _howl_timer <= 0.0:
		start_howl()


## Fades the ambience to its indoor (quiet, muffled) or outdoor mix.
func set_indoors(value: bool) -> void:
	if value == is_indoors:
		return
	is_indoors = value
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(_bed, "volume_db", indoor_volume_db if value else outdoor_volume_db, FADE_SECONDS)
	_tween.tween_property(_lowpass, "cutoff_hz", indoor_cutoff_hz if value else OUTDOOR_CUTOFF_HZ, FADE_SECONDS)


## Plays the next distant horn now (also called by the timer loop).
func play_horn() -> void:
	if horns.is_empty():
		return
	_horn.stream = horns[_horn_index % horns.size()]
	_horn_index += 1
	_horn.pitch_scale = randf_range(0.94, 1.06)
	_horn.play()


## A gust whooshes down the street now; the next one in gust_interval.
func play_gust() -> void:
	_gust_timer = _rng.randf_range(gust_interval.x, gust_interval.y)
	if gusts.is_empty():
		return
	_gust.stream = gusts[_rng.randi() % gusts.size()]
	_gust.pitch_scale = _rng.randf_range(0.9, 1.08)
	_gust.volume_db = _rng.randf_range(gust_volume_db.x, gust_volume_db.y) \
		+ lerpf(0.0, indoor_volume_db - outdoor_volume_db, _room_level)
	_gust.play()
	gusts_played += 1


## Starts a howl now: a far dog (and maybe a street dog answering it), or a
## street dog (and a far one answering). The next one in howl_interval.
func start_howl() -> void:
	_howl_timer = _rng.randf_range(howl_interval.x, howl_interval.y)
	howl_events += 1
	var dog := _pick_dog()
	if dog and _rng.randf() < 0.4:                              # a street dog starts
		dog.howl()
		await get_tree().create_timer(_rng.randf_range(2.5, 4.5), false).timeout
		play_distant_howl()
		return
	play_distant_howl()
	if dog and _rng.randf() < street_dog_chance:
		await get_tree().create_timer(_rng.randf_range(1.5, 3.0), false).timeout
		if is_instance_valid(dog) and dog.can_howl():
			dog.howl()


## A dog howls far off, somewhere round the player beyond the houses.
func play_distant_howl() -> void:
	if howls.is_empty():
		return
	var centre := player.global_position if player else Vector3.ZERO
	var angle := _rng.randf() * TAU
	var distance := _rng.randf_range(howl_distance.x, howl_distance.y)
	_howl.position = centre + Vector3(cos(angle) * distance, 4.0, sin(angle) * distance)
	_howl.stream = howls[_rng.randi() % howls.size()]
	_howl.pitch_scale = _rng.randf_range(0.88, 1.02)
	_howl.play()


func _pick_dog() -> StreetDog:
	var ready_dogs: Array[StreetDog] = []
	for node in get_tree().get_nodes_in_group(StreetDog.GROUP):
		var dog := node as StreetDog
		if dog and dog.can_howl():
			ready_dogs.append(dog)
	return ready_dogs[_rng.randi() % ready_dogs.size()] if not ready_dogs.is_empty() else null


func _advance_chorus(delta: float, room_db: float) -> void:
	_chorus_timer -= delta
	if _chorus_timer <= 0.0:
		chorus_singing = not chorus_singing
		var span := chorus_on_seconds if chorus_singing else chorus_off_seconds
		_chorus_timer = _rng.randf_range(span.x, span.y)
	var fade := chorus_fade_in if chorus_singing else chorus_fade_out
	chorus_level = move_toward(chorus_level, 1.0 if chorus_singing else 0.0, delta / maxf(fade, 0.01))
	_chorus.volume_db = chorus_volume_db + room_db + linear_to_db(maxf(chorus_level, SILENT))


func _find_emitters() -> void:
	_emitters.clear()
	for node in get_tree().get_nodes_in_group(EMITTER_GROUP):
		var emitter := node as AudioStreamPlayer3D
		if emitter == null:
			continue
		_emitters.append(emitter)
		var on := _rng.randf() < 0.35                          # a few already singing
		_emitter_on.append(on)
		_emitter_level.append(1.0 if on else 0.0)
		var span := cricket_on_seconds if on else cricket_off_seconds
		_emitter_timer.append(_rng.randf_range(0.0, span.y))
		_emitter_hushed.append(false)
		emitter.volume_db = cricket_volume_db + linear_to_db(maxf(_emitter_level[-1], SILENT))
		if not emitter.playing:
			emitter.play()


func _advance_emitters(delta: float) -> void:
	var at := player.global_position if player else Vector3.INF
	for i in _emitters.size():
		var emitter := _emitters[i]
		if not is_instance_valid(emitter):
			continue
		var distance := emitter.global_position.distance_to(at)
		if distance < cricket_hush_distance:
			_emitter_hushed[i] = true
		elif _emitter_hushed[i] and distance > cricket_resume_distance:
			_emitter_hushed[i] = false
			_emitter_on[i] = false                             # quiet a while longer, then a new bout
			_emitter_timer[i] = _rng.randf_range(4.0, 10.0)
		if not _emitter_hushed[i]:
			_emitter_timer[i] -= delta
			if _emitter_timer[i] <= 0.0:
				_emitter_on[i] = not _emitter_on[i]
				var span := cricket_on_seconds if _emitter_on[i] else cricket_off_seconds
				_emitter_timer[i] = _rng.randf_range(span.x, span.y)
		var singing := _emitter_on[i] and not _emitter_hushed[i]
		var fade := 1.5 if singing else 0.6                    # they stop quicker than they start
		_emitter_level[i] = move_toward(_emitter_level[i], 1.0 if singing else 0.0, delta / fade)
		emitter.volume_db = cricket_volume_db + linear_to_db(maxf(_emitter_level[i], SILENT))


## How loud a street cricket is singing now (0 silent .. 1), or -1 if it isn't one.
func cricket_level(emitter: AudioStreamPlayer3D) -> float:
	var i := _emitters.find(emitter)
	return _emitter_level[i] if i >= 0 else -1.0


## The trees' gust strength (0.35 lull .. 1 gust) for a tree with `phase`:
## tree_gust() in assets/shaders/tree_wind.gdshaderinc.
static func tree_gust(time: float, phase: float) -> float:
	var g := sin(time * 0.23 + phase) * sin(time * 0.071 + phase * 2.3 + 1.0)
	return 0.35 + 0.65 * smoothstep(-0.35, 0.65, g)


## The wind bed's volume now (dB, before the indoor drop).
func wind_volume_db() -> float:
	var phase := 0.0
	if not _tree_phases.is_empty() and player:
		var best := INF
		for tree in _tree_phases:
			var d := Vector2(tree.x - player.global_position.x, tree.y - player.global_position.z).length()
			if d < best:
				best = d
				phase = tree.z
	var gust := tree_gust(fmod(_wind_time, 3600.0), phase)
	return lerpf(wind_lull_db, wind_gust_db, inverse_lerp(0.35, 1.0, gust))


func _advance_wind(delta: float, room_db: float) -> void:
	_wind_time += delta
	_wind.volume_db = wind_volume_db() + room_db


func _find_trees() -> void:
	var root := get_parent()
	if root == null:
		return
	for node in root.find_children("*", "Node3D", true, false):
		if node.scene_file_path.ends_with("Tree_Jacaranda.glb"):
			var foot := (node as Node3D).global_position
			_tree_phases.append(Vector3(foot.x, foot.z, foot.x * 0.173 + foot.z * 0.291))   # tree_phase()


func _horn_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(randf_range(horn_interval.x, horn_interval.y), false).timeout
		if is_inside_tree():
			play_horn()


func _exit_tree() -> void:
	# Stop every player so no playback outlives the level (else the audio
	# server still holds them at quit).
	for p: Node in [_bed, _horn, _chorus, _wind, _gust, _howl]:
		if p:
			p.call(&"stop")
	for emitter in get_tree().get_nodes_in_group(EMITTER_GROUP):
		(emitter as AudioStreamPlayer3D).stop()
	if _lowpass:
		_lowpass.cutoff_hz = OUTDOOR_CUTOFF_HZ             # the bus outlives this level
