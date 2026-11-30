class_name NightAmbience
extends Node
## The sound of the neighbourhood at night: a looping bed (crickets, katydids,
## a tree cricket, the low hum of the city), single crickets placed in the
## street (AudioStreamPlayer3D on the Ambience bus), and a far-off car horn
## now and then. Indoors (`indoor_area`, Maya's building) it all drops and is
## muffled through the Ambience bus's low-pass filter.
##
## Sounds are synthesised placeholders (tools/audio/gen_night_ambience.py).

const BUS := &"Ambience"
## Positional ambience players in the level (the street's crickets).
const EMITTER_GROUP := &"ambience_emitter"
const OUTDOOR_CUTOFF_HZ := 20000.0
const FADE_SECONDS := 1.2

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

var is_indoors: bool = false

var _lowpass: AudioEffectLowPassFilter
var _tween: Tween
var _horn_index: int = 0

@onready var _bed: AudioStreamPlayer = $Bed
@onready var _horn: AudioStreamPlayer = $Horn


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
	_horn_loop()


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


func _horn_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(randf_range(horn_interval.x, horn_interval.y), false).timeout
		if is_inside_tree():
			play_horn()


func _exit_tree() -> void:
	# Stop every player so no playback outlives the level (else the audio
	# server still holds them at quit).
	_bed.stop()
	_horn.stop()
	for emitter in get_tree().get_nodes_in_group(EMITTER_GROUP):
		(emitter as AudioStreamPlayer3D).stop()
	if _lowpass:
		_lowpass.cutoff_hz = OUTDOOR_CUTOFF_HZ             # the bus outlives this level
