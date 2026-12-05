class_name Camcorder
extends Node3D
## The investigator's consumer camcorder, the game's main tool (story bible
## v1.0 section 6; docs/investigation/04_camera_spec.md; owner approved
## 5 Dec 2026). It sits under the player's camera, in his right hand.
##
##   lowered   the normal view. A recording started while raised runs on.
##   raised    hold [camera_raise]: the view becomes the viewfinder (REC or
##             STBY, timecode, battery, card time, zoom, NIGHT), and the
##             player's camera draws the `lens` layer instead of `eye_only`
##             (CameraLayers). Sprinting lowers it.
##   record    [record] while raised starts or stops a clip. (It shares the
##             left mouse button with interact: raised, the click records; E
##             still interacts.)
##   zoom      [zoom_in] / [zoom_out] while raised: 70 down to 7 degrees, at
##             the speed of a small zoom motor. Mouse look slows with it.
##   night     [night_mode] while raised: green-grey mono, the gain up, and an
##             infrared lamp that lights a few metres ahead.
##
## In his hand (lowered) the model shows; recording, its flip screen shows
## the lens live (a small SubViewport at `lcd_rate` frames a second) and its
## REC lamp is lit. The model, like the phone, is drawn for his eyes only
## (`eye_only`), so the lens never sees the hand that holds it.
##
## Off (`available` false) until a level hands it to him: the Puja story has
## no camera. The battery drains only while it is on (raised or recording).
## Until `floor_until_flag` is set it never goes below `battery_floor`, so no
## required beat can be lost to it (spec section 4). The night's clock runs
## from `start_clock`. Recording keeps a list of clips; their frames and the
## playback are phase 2.

signal raised_changed(raised: bool)
signal recording_changed(recording: bool)
signal night_mode_changed(on: bool)

## Whether he has it. Taking it away stops a recording and lowers it.
@export var available: bool = false:
	set(value):
		available = value
		if is_node_ready():
			if not value:
				shut_down()
			_show_hand()
## Hold the key to keep it raised (true), or press once to raise and again to
## lower (false).
@export var hold_to_raise: bool = true

@export_group("Optics")
@export var wide_fov: float = 70.0
@export var tele_fov: float = 7.0
## Wheel steps from wide to tele.
@export var zoom_steps: int = 12
## How fast the zoom motor runs: the whole range in 1/zoom_rate seconds.
@export var zoom_rate: float = 0.6

@export_group("Power")
## Percent of the battery per minute: on, recording, and the extra in night mode.
@export var standby_drain: float = 0.8
@export var record_drain: float = 1.6
@export var night_drain: float = 0.6
## The level it stops at until `floor_until_flag` is set (empty: no floor).
@export var battery_floor: float = 8.0
@export var floor_until_flag: StringName = &"generator_running"

@export_group("Clock")
## The night's clock when the level starts, in seconds after midnight
## (83220 = 23:07:00, owner approved 5 Dec 2026).
@export var start_clock: float = 83220.0
## How many minutes the card holds.
@export var card_minutes: float = 120.0

@export_group("Night mode")
@export var ir_range: float = 7.0
@export var ir_energy: float = 2.5

@export_group("Flip screen")
## How often its picture updates while it is live (frames a second).
@export var lcd_rate: float = 15.0

var is_raised: bool = false
var is_recording: bool = false
var is_night: bool = false
## The lens: 0 wide .. 1 tele, moving toward zoom_target.
var zoom: float = 0.0
var zoom_target: float = 0.0
## Percent.
var battery: float = 100.0
## Seconds after midnight.
var clock: float = 0.0
## Seconds of card used.
var card_used: float = 0.0
## Pictures the flip screen has drawn (it draws at lcd_rate while live).
var lcd_frames: int = 0
## The clips recorded, in order: {"number": int, "start_clock": float,
## "length": float}.
var clips: Array[Dictionary] = []

var _player: Player
var _camera: Camera3D
var _eye_fov: float = 72.0
var _base_mask: int = 0
var _clip_started: float = 0.0
var _ir: SpotLight3D
var _lcd_wait: float = 0.0
var _lcd_material := ShaderMaterial.new()
var _rec_material := StandardMaterial3D.new()

@onready var _viewfinder: Viewfinder = $Viewfinder
@onready var _model: Node3D = $Model
@onready var _lcd: SubViewport = $LcdViewport
@onready var _lcd_camera: Camera3D = $LcdViewport/LcdCamera
@onready var _lcd_screen: MeshInstance3D = _model.find_child("Camcorder_Handheld_Screen", true, false)
@onready var _rec_lamp: MeshInstance3D = _model.find_child("Camcorder_Handheld_RecLamp", true, false)


func _ready() -> void:
	clock = start_clock
	_camera = get_parent() as Camera3D
	var node := get_parent()
	while node and not node is Player:
		node = node.get_parent()
	_player = node as Player
	_eye_fov = _camera.fov
	_base_mask = _camera.cull_mask
	# His eyes never see what is only for the lens or the tape, camera or not.
	_camera.cull_mask = CameraLayers.eye_mask(_base_mask)
	_ir = SpotLight3D.new()
	_ir.name = "InfraredLamp"
	_ir.light_color = Color(0.92, 0.95, 1.0)
	_ir.light_energy = ir_energy
	_ir.spot_range = ir_range
	_ir.spot_angle = 32.0
	_ir.spot_attenuation = 1.4
	_ir.light_volumetric_fog_energy = 0.0
	_ir.visible = false
	add_child(_ir)
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = CameraLayers.bit(CameraLayers.EYE_ONLY)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lcd_camera.cull_mask = CameraLayers.lens_mask(_base_mask)
	_lcd.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_lcd_material.shader = preload("res://player/camcorder/lcd_screen.gdshader")
	_lcd_material.set_shader_parameter(&"picture", _lcd.get_texture())
	_lcd_screen.material_override = _lcd_material
	_rec_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rec_material.albedo_color = Color(1.0, 0.08, 0.05)
	_rec_material.emission_enabled = true
	_rec_material.emission = Color(1.0, 0.1, 0.05)
	_rec_material.emission_energy_multiplier = 3.0
	_show_hand()


func _unhandled_input(event: InputEvent) -> void:
	if not available:
		return
	# Letting go always lowers it, even if control was taken meanwhile.
	if hold_to_raise and event.is_action_released(&"camera_raise"):
		lower()
		return
	if _player.is_input_locked():
		return
	if event.is_action_pressed(&"camera_raise"):
		if is_raised and not hold_to_raise:
			lower()
		else:
			raise()
		get_viewport().set_input_as_handled()
	elif not is_raised:
		return
	elif event.is_action_pressed(&"record"):
		toggle_recording()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"zoom_in"):
		step_zoom(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"zoom_out"):
		step_zoom(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"night_mode"):
		set_night_mode(not is_night)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	clock += delta
	if not available:
		return
	if is_on():
		_drain(delta)
	if is_recording:
		card_used += delta
		if card_used >= card_minutes * 60.0:
			stop_recording()
	if is_raised and _player.is_sprinting:
		lower()
	zoom = move_toward(zoom, zoom_target, zoom_rate * delta)
	if is_raised:
		_camera.fov = fov_at(zoom)
		_player.look_scale = _camera.fov / _eye_fov
		_viewfinder.show_state(self)
	elif is_lcd_live():
		_lcd_wait -= delta
		if _lcd_wait <= 0.0:
			_lcd_wait = maxf(_lcd_wait + 1.0 / lcd_rate, 0.0)   # keeps the rate, never catches up in a burst
			_lcd_camera.global_transform = _camera.global_transform
			_lcd_camera.fov = fov_at(zoom)
			_lcd.render_target_update_mode = SubViewport.UPDATE_ONCE
			lcd_frames += 1
	_show_hand()


## On: raised, or recording.
func is_on() -> bool:
	return available and battery > 0.0 and (is_raised or is_recording)


## In his hand and recording: the flip screen shows the lens.
func is_lcd_live() -> bool:
	return available and is_recording and not is_raised


## Brings it up to his eye: the view becomes the viewfinder.
func raise() -> void:
	if not available or is_raised or battery <= 0.0 or _player.is_sprinting:
		return
	is_raised = true
	_camera.cull_mask = CameraLayers.lens_mask(_base_mask)
	_camera.fov = fov_at(zoom)
	_player.look_scale = _camera.fov / _eye_fov
	_ir.visible = is_night
	_viewfinder.set_active(true, self)
	_show_hand()
	Events.camcorder_raised.emit(true)
	raised_changed.emit(true)


## Takes it from his eye. A recording runs on.
func lower() -> void:
	if not is_raised:
		return
	is_raised = false
	_camera.cull_mask = CameraLayers.eye_mask(_base_mask)
	_camera.fov = _eye_fov
	_player.look_scale = 1.0
	_ir.visible = false
	_viewfinder.set_active(false, self)
	_show_hand()
	Events.camcorder_raised.emit(false)
	raised_changed.emit(false)


func toggle_recording() -> void:
	if is_recording:
		stop_recording()
	else:
		start_recording()


func start_recording() -> void:
	if is_recording or not available or battery <= 0.0 or card_used >= card_minutes * 60.0:
		return
	is_recording = true
	_clip_started = clock
	_show_hand()
	recording_changed.emit(true)


## Ends the clip and files it.
func stop_recording() -> void:
	if not is_recording:
		return
	is_recording = false
	clips.append({"number": clips.size() + 1, "start_clock": _clip_started, "length": clock - _clip_started})
	_show_hand()
	recording_changed.emit(false)


## One wheel step toward tele (+1) or wide (-1).
func step_zoom(direction: int) -> void:
	var step := 1.0 / float(zoom_steps)
	zoom_target = clampf(snappedf(zoom_target + direction * step, step), 0.0, 1.0)


func set_night_mode(on: bool) -> void:
	if on == is_night:
		return
	is_night = on
	_ir.visible = on and is_raised
	_show_hand()
	night_mode_changed.emit(on)


## Charges the battery by `percent` (sockets work once the generator runs).
func charge(percent: float) -> void:
	battery = clampf(battery + percent, 0.0, 100.0)


## Out of battery, or taken away: stops and lowers.
func shut_down() -> void:
	stop_recording()
	lower()


## The field of view at a zoom between 0 (wide) and 1 (tele), as a zoom lens
## moves: evenly in magnification, not in degrees.
func fov_at(z: float) -> float:
	return wide_fov * pow(tele_fov / wide_fov, z)


## Minutes the battery has left at the rate it is going now.
func minutes_left() -> float:
	return battery / maxf(_rate(), 0.01)


## "23:07:41".
static func timecode(seconds: float) -> String:
	var s := int(floor(fposmod(seconds, 86400.0)))
	return "%02d:%02d:%02d" % [floori(s / 3600.0), floori(s / 60.0) % 60, s % 60]


## The model in his hand (not while it is at his eye), its screen and its lamp.
func _show_hand() -> void:
	_model.visible = available and not is_raised
	_lcd_material.set_shader_parameter(&"on", 1.0 if is_lcd_live() else 0.0)
	_lcd_material.set_shader_parameter(&"night", 1.0 if is_night else 0.0)
	_rec_lamp.material_override = _rec_material if is_recording else null


func _rate() -> float:
	var rate := record_drain if is_recording else standby_drain
	if is_night and is_raised:
		rate += night_drain
	return rate


func _drain(delta: float) -> void:
	var lowest := 0.0
	if not floor_until_flag.is_empty() and not GameState.has_flag(floor_until_flag):
		lowest = minf(battery_floor, battery)
	battery = maxf(battery - _rate() * delta / 60.0, lowest)
	if battery <= 0.0:
		shut_down()
