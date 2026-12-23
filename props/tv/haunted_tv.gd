class_name HauntedTV
extends Node3D
## The old CRT TV in 307. It plays the broadcast (the scream and laughter),
## hisses and crackles, rattles faintly while on, and switches itself back on
## after the player turns it off. (It replaced the GDD's radio: owner's
## decision, 2 Dec 2026. The Part I story already has a TV heard faintly from
## the lobby.)
##
## The picture: snow with a rolling hum bar and torn rows. Now and then the
## snow clears for a moment onto a picture of the room the TV is in, seen from
## where nobody is standing (`feed_offset`): a feed camera in a SubViewport.
## [What the TV shows is placeholder: snow + the room. Owner to decide.]
##
## Until real audio exists, the static is generated so the scene still reads
## by ear: hiss, crackle bursts and the 50 Hz hum of Indian mains.

signal switched(is_on: bool)

## Render layer only the screen is on, so the feed camera never films itself.
const SCREEN_LAYER := 1 << 19

@export var start_on: bool = true
## The scream/laughter recording. Leave empty to hear only generated static.
@export var broadcast: AudioStream
@export var static_volume: float = 0.3
@export var hum_volume: float = 0.06
@export var turns_itself_back_on: bool = true
## Random delay range (seconds) before it switches itself back on.
@export var restart_delay: Vector2 = Vector2(2.0, 3.5)
## Small rattle of the set while it's on (kept tiny: it sits on a table).
@export var rattle_degrees: float = 0.5
@export var switched_off_flag: StringName = &""
## Caption shown when it turns itself back on.
@export var restart_caption: String = "[The TV crackles back on by itself]"
@export_group("Picture")
## Seconds between glimpses of the room, and how long one lasts.
@export var glimpse_every: Vector2 = Vector2(5.0, 11.0)
@export var glimpse_length: Vector2 = Vector2(0.5, 1.8)
## Glimpses only play when the viewer is this close (no point rendering the feed otherwise).
@export var glimpse_range: float = 12.0
## The feed camera, in the TV's space (+Z is out of the screen): up in the
## room, looking back at the TV and whoever stands in front of it.
@export var feed_offset: Vector3 = Vector3(0.6, 2.0, 3.0)
@export var feed_look_at: Vector3 = Vector3(0.0, 0.6, 0.0)
## Now and then, by itself, the snow clears onto the room. Off when the story
## decides when it shows (The Investigation, Scene 3: show_feed()).
@export var glimpses: bool = true
## He can switch it on and off.
@export var switchable: bool = true

var is_on: bool = false
## 0..1: how badly the set is failing now (Room407): the picture tears and
## rolls and its light jumps, on top of what it does by itself.
var trouble: float = 0.0
## Added to its light: a burst of white (Room407).
var glare: float = 0.0
const CLEAR_SIZE := Vector2i(480, 360)
var _feed_size: Vector2i

var _playback: AudioStreamGeneratorPlayback
var _hiss: float = 0.0
var _hum_phase: float = 0.0
var _crackle: float = 0.0
var _power: float = 0.0
var _rattle_timer: float = 0.0
var _glimpse_timer: float = 0.0
var _glimpsing: bool = false
var _feed: float = 0.0
var _vhold: float = 0.0
var _material: ShaderMaterial

@onready var _body: Node3D = $Body
@onready var _screen: MeshInstance3D = $Body/Model.find_child("*Screen*", true, false) as MeshInstance3D
@onready var _light: OmniLight3D = $Body/ScreenLight
@onready var _feed_viewport: SubViewport = $FeedViewport
@onready var _feed_camera: Camera3D = $FeedViewport/FeedCamera
@onready var _broadcast_player: AudioStreamPlayer3D = $BroadcastPlayer
@onready var _static_player: AudioStreamPlayer3D = $StaticPlayer
@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 22050.0
	generator.buffer_length = 0.15
	_static_player.stream = generator
	_material = (_screen.get_active_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
	_material.set_shader_parameter(&"feed", _feed_viewport.get_texture())
	_material.set_shader_parameter(&"seed", randf() * 100.0)
	_screen.material_override = _material
	_screen.layers = SCREEN_LAYER
	_feed_camera.cull_mask &= ~SCREEN_LAYER
	_light.light_specular = 0.0                          # its own light is not a lamp mirrored in its glass
	_feed_size = _feed_viewport.size
	_feed_camera.global_transform = global_transform * Transform3D(Basis.IDENTITY, feed_offset)
	_feed_camera.look_at(global_transform * feed_look_at)
	_feed_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_glimpse_timer = randf_range(glimpse_every.x, glimpse_every.y)
	_interactable.interacted.connect(_on_interacted)
	_interactable.enabled = switchable
	set_on(start_on, false)
	_power = 1.0 if start_on else 0.0


func _exit_tree() -> void:
	# Stop first so the AudioServer releases the generator playback, then drop
	# our own reference; otherwise it leaks on quit.
	_static_player.stop()
	_playback = null


func _process(delta: float) -> void:
	_power = move_toward(_power, 1.0 if is_on else 0.0, delta / (0.5 if is_on else 0.3))
	_material.set_shader_parameter(&"power", _power)
	_light.visible = _power > 0.0
	if not is_on:
		_light.light_energy = 1.5 * _power
		return
	_fill_static()
	_update_glimpse(delta)
	if trouble > 0.0:
		_crackle = maxf(_crackle, trouble * randf_range(0.55, 1.0))
	if _crackle > 0.7 and _vhold <= 0.0 and randf() < 0.3:
		_vhold = 0.001                                    # the picture rolls once
	if _vhold > 0.0:
		_vhold += delta * 2.5
		if _vhold >= 1.0:
			_vhold = 0.0
	_material.set_shader_parameter(&"crackle", _crackle)
	_material.set_shader_parameter(&"vhold", _vhold)
	_material.set_shader_parameter(&"feed_amount", _feed)
	_light.light_energy = (0.45 + glare + randf_range(0.0, 0.15) + 0.8 * _crackle) * (1.0 - 0.35 * _feed) * _power
	_rattle_timer -= delta
	if _rattle_timer <= 0.0:
		_rattle_timer = randf_range(0.04, 0.1)
		var r := deg_to_rad(rattle_degrees) * (0.4 + _crackle)
		_body.rotation = Vector3(randf_range(-r, r) * 0.2, randf_range(-r, r), randf_range(-r, r) * 0.2)


func set_on(value: bool, from_player: bool = true) -> void:
	is_on = value
	_interactable.prompt = "Switch off" if is_on else "Switch on"
	if is_on:
		_static_player.play()
		_playback = _static_player.get_stream_playback() as AudioStreamGeneratorPlayback
		# Godot 4.7's generator playback keeps only a bare pointer to its
		# AudioStreamGenerator, and the audio thread reads it once more after
		# stop(). When the generator died with this TV (a level change,
		# quitting the game), that read hit freed memory: an access violation
		# or a hang on exit. So the playback carries a reference, and the
		# generator lives for as long as it is mixed. The engine does the same
		# from 4.8 on (godotengine/godot#124816); this line is harmless there.
		_playback.set_meta(&"generator", _static_player.stream)
		if broadcast:
			_broadcast_player.stream = broadcast
			_broadcast_player.play()
	else:
		_static_player.stop()
		_broadcast_player.stop()
		_playback = null
		_body.rotation = Vector3.ZERO
		_end_glimpse()
		if from_player and not switched_off_flag.is_empty():
			GameState.set_flag(switched_off_flag)
	switched.emit(is_on)


## True while the picture shows the room instead of snow.
func is_glimpsing() -> bool:
	return _glimpsing


## The snow clears onto the room for `seconds` (it must be on).
## On or off all at once, without the tube's warming up or dying away.
func slam(value: bool) -> void:
	if value != is_on:
		set_on(value, false)
	_power = 1.0 if value else 0.0


## `clear`: how well the set holds the picture (0 the usual glimpse through
## snow; 1: what it shows is meant to be read).
func show_feed(seconds: float, clear: float = 0.0) -> void:
	if not is_on:
		return
	_material.set_shader_parameter(&"clear_picture", clear)
	_feed_viewport.size = CLEAR_SIZE if clear > 0.0 else _feed_size
	_feed_camera.environment = _clear_air() if clear > 0.0 else null
	_light.light_volumetric_fog_energy = 0.0 if clear > 0.0 else 1.0     # no glow in the haze before the glass
	_glimpsing = true
	_crackle = maxf(_crackle, 0.6)
	_feed_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_glimpse_timer = seconds


## What a clear picture is filmed in: no haze, and light enough to see by, as a
## cheap camera's gain lifts a dark room.
func _clear_air() -> Environment:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color.BLACK
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.8, 0.88, 1.0)
	air.ambient_light_energy = 0.5
	air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return air


## The middle of the picture, in the room.
func screen_middle() -> Vector3:
	return _screen.global_transform * _screen.get_aabb().get_center()


## The camera the feed is filmed with (to point it somewhere else).
func feed_camera() -> Camera3D:
	return _feed_camera


func _on_interacted(_by: Node3D) -> void:
	set_on(not is_on)
	if not is_on and turns_itself_back_on:
		_restart_after_delay()


func _restart_after_delay() -> void:
	await get_tree().create_timer(randf_range(restart_delay.x, restart_delay.y), false).timeout
	if is_on or not turns_itself_back_on:
		return
	_crackle = 1.0
	set_on(true, false)
	if not restart_caption.is_empty() and Settings.subtitles_enabled:
		Events.subtitle_shown.emit("", restart_caption, 2.5)


func _update_glimpse(delta: float) -> void:
	if glimpses or _glimpsing:
		_glimpse_timer -= delta
	if _glimpse_timer <= 0.0:
		if _glimpsing:
			_end_glimpse()
		elif glimpses:
			var viewer := get_viewport().get_camera_3d()
			if viewer and viewer.global_position.distance_to(global_position) <= glimpse_range:
				_glimpsing = true
				_crackle = maxf(_crackle, 0.6)
				_feed_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				_glimpse_timer = randf_range(glimpse_length.x, glimpse_length.y)
			else:
				_glimpse_timer = randf_range(glimpse_every.x, glimpse_every.y)
	_feed = move_toward(_feed, 1.0 if _glimpsing else 0.0, delta * 6.0)


func _end_glimpse() -> void:
	_glimpsing = false
	_crackle = maxf(_crackle, 0.5)
	_feed_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_glimpse_timer = randf_range(glimpse_every.x, glimpse_every.y)


## TV static: a bright hiss (lightly filtered noise), crackle bursts, and the
## mains hum under it.
func _fill_static() -> void:
	if _playback == null:
		return
	var hum_step := TAU * 50.0 / 22050.0
	for i in _playback.get_frames_available():
		_hiss = lerpf(_hiss, randf_range(-1.0, 1.0), 0.65)
		_crackle = maxf(_crackle - 0.00011, 0.0)        # a burst fades in ~0.4 s
		if randf() < 0.000015:                           # about one every 3 s
			_crackle = randf_range(0.4, 1.0)
		_hum_phase = fmod(_hum_phase + hum_step, TAU)
		var hum := (sin(_hum_phase) + 0.35 * sin(_hum_phase * 3.0)) * hum_volume
		var pop := randf_range(-1.0, 1.0) * _crackle * 0.5 if randf() < 0.3 else 0.0
		var sample := (_hiss * 0.6 + pop) * static_volume + hum
		_playback.push_frame(Vector2(sample, sample))
