class_name WayIn
extends InvestigationBeat
## S0-S2 of Matsubara Heights (the Japanese conversion, approved 13 Dec 2026;
## screenplay in the proposal doc). Every scare happens in front of him; none
## needs the camcorder. Staged in M2 (the direct scares); the Occupant says
## what it is doing (Occupant.act: street OBSERVE, gate OBSERVE, lobby
## MANIFEST then WITHDRAW).
##
##   S0 the window   from the street, 307's window is lit and a figure stands
##                   behind its curtain; as he comes in at the gate, the light
##                   goes out. Walking up to the gate, the intercom's call
##                   light blinks once, by itself.
##   S1 the yard     just inside the gate: a bicycle by the wall goes over;
##                   when it lies still its bell rings once, by itself
##                   (owner, 21 Dec 2026: no runner, "a small subtitle and a
##                   better scare with the cycle dropping"). "...Who's there?"
##                   Turning back, the compound gate slams.
##   S2 the lobby    the caretaker's log on the desk (the first clue: Ms Kuroda
##                   of 407); his "Excuse me... is anyone here?" (LobbyHello).
##                   Three knocks at the ground floor corridor's far end: he
##                   goes to the door (G-8, padlocked), silence. Walking back,
##                   the lift's motor starts somewhere above; the dial over its
##                   gate comes down floor by floor, the lobby lamps dipping
##                   as it passes each (owner: "it just comes up ... very
##                   abrupt"); it chimes and folds its gates open: lit inside,
##                   a figure stands facing the car's back wall. The lamps drop
##                   out for half a second: it is gone, the gates drawn, and
##                   the car climbs away to 407's floor. "...What was that?"

## 307's lit window from the street (two glowing panes; part1.tscn).
@export var window_glow: Node3D
## The Occupant for its manifestations.
@export var figure: Occupant
@export var compound_gate: Door
@export var caretaker_log: ExamineItem
## S0: the gate's intercom (its call light blinks as he walks up).
@export var intercom: Intercom
## S1: the bicycle by the wall that goes over.
@export var bicycle: Bicycle
## S2: the lift's car and ropes (Building/Lift/Shaft) and the ground floor's gate.
@export var shaft: LiftShaft
@export var landing_gate: LiftGate
@export var lift_dial: FloorDial
## The lamps that drop out at the lift (the lobby's and the landing's).
@export var lobby_lamps: Array[PoweredLight] = []
@export var crash: AudioStream
## S1: the fallen bicycle's bell, once, by itself.
@export var bell: AudioStream
## S2: three knocks behind the ground floor's far door.
@export var knocks: AudioStream
@export var run_steps: Array[AudioStream] = []
@export var lift_motor: AudioStream
@export var chime: AudioStream
@export var lines_who: Array[DialogueLine] = []
@export var lines_what_was_that: Array[DialogueLine] = []
## The window goes dark when he comes this close to it, or in at the gate.
@export var window_out_distance: float = 18.0
## The intercom blinks when he comes this close to it.
@export var intercom_distance: float = 2.6

var window_lit: bool = true
## S1: the fallen bicycle's bell rang (tests).
var bell_rang: bool = false
var corridor_knocks := false
## S2: how many floors the lift came down past, the lamps dipping (tests).
var lift_floors_passed: int = 0
## S2: walking back from the knocks past this x, the lift comes.
const LIFT_COMES_X := 15.0
## S2: how long the car takes to come down from 407's floor.
const LIFT_DOWN_SECONDS := 6.0
var intercom_blinked: bool = false
## S2, for tests: the car's light came on, the gates folded open.
var lift_opened: bool = false
var _silhouette: MeshInstance3D


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)
	var sign := preload("res://props/caretaker_sign.tscn").instantiate() as Node3D
	caretaker_log.get_parent().add_child(sign)
	sign.global_position = caretaker_log.global_position + Vector3(0.18, 0.0, -0.235)
	var stamp := Label3D.new()
	stamp.text = "LOG"
	stamp.font = preload("res://assets/fonts/noto_sans_jp/sign_bold.tres")
	stamp.font_size = 48
	stamp.pixel_size = 0.0009
	stamp.outline_size = 0
	stamp.modulate = Color(0.93, 0.79, 0.47)
	stamp.rotation.x = -PI / 2.0
	stamp.position = Vector3(0.006, 0.026, -0.018)
	caretaker_log.held_visual.add_child(stamp)
	caretaker_log.examined.connect(_on_log, CONNECT_ONE_SHOT)
	_light_window()


func resume() -> void:
	window_lit = false
	window_glow.visible = false
	figure.act(Occupant.State.HIDDEN)
	intercom_blinked = true
	bell_rang = true
	bicycle.lie_fallen()
	compound_gate.stand_shut()
	if has(StoryFlags.CARETAKER_LOG_READ):
		caretaker_log.examined.disconnect(_on_log)
	if has(StoryFlags.LIFT_FIGURE_SEEN):
		shaft.set_car_y(3 * shaft.storey_height)


func _on_flag_changed(name: StringName, value: bool) -> void:
	if not value:
		return
	match name:
		StoryFlags.GATE_ENTERED:
			_window_out()
			_yard()


func _physics_process(_delta: float) -> void:
	if window_lit and player:
		var at := mark(&"WindowFigure").global_position
		if Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length() < window_out_distance:
			_window_out()
	if not intercom_blinked and intercom and player \
			and player.global_position.distance_to(intercom.global_position) < intercom_distance:
		intercom_blinked = true
		intercom.blink(1)


# --- S0 ------------------------------------------------------------------------------

## The panes lit for everyone, and a figure's dark shape against the nearer
## one: something standing behind the curtain.
func _light_window() -> void:
	if window_glow == null:
		return
	window_glow.visible = true
	for pane: MeshInstance3D in window_glow.find_children("*", "MeshInstance3D", false, false):
		pane.layers = 1
	# An orthographic image of Maya's animated rig gives the curtain a
	# moving shadow without projecting the player into the window.
	var stage := SubViewport.new()
	stage.name = "CurtainStage"
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.size = Vector2i(384, 384)
	stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(stage)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 1.36
	eye.position = Vector3(0, 1.26, 2.5)
	stage.add_child(eye)
	var model := preload("res://assets/models/people/maya/Maya_Ghost.glb").instantiate() as Node3D
	# Only coverage is sampled. Avoid rendering skin scattering into alpha.
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.material_override = ink
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(model)
	model.rotation.y = PI + 0.34
	model.position.x = -0.156
	var motion := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if motion and motion.has_animation(&"Idle"):
		motion.play(&"Idle", -1, 0.46)
	var dark := ShaderMaterial.new()
	dark.shader = preload("res://assets/shaders/curtain_shadow.gdshader")
	dark.set_shader_parameter("projection", stage.get_texture())
	dark.set_shader_parameter("cloth", preload("res://assets/textures/cloth_linen/cloth_linen_albedo.jpg"))
	var east := window_glow.get_node("East") as MeshInstance3D
	_silhouette = MeshInstance3D.new()
	_silhouette.name = "Silhouette"
	_silhouette.mesh = east.mesh
	_silhouette.material_override = dark
	_silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	window_glow.add_child(_silhouette)
	_silhouette.position = east.position + Vector3.BACK * 0.003
	figure.act(Occupant.State.OBSERVE, &"street")


func _window_out() -> void:
	if not window_lit:
		return
	window_lit = false
	if window_glow:
		window_glow.visible = false
	figure.act(Occupant.State.HIDDEN)
	sighting.emit()
	flag(StoryFlags.WINDOW_FIGURE_SEEN)


# --- S1 ------------------------------------------------------------------------------

func _yard() -> void:
	await wait(0.9)
	var from := mark(&"YardFrom").global_position
	# A bicycle by the wall goes over (its own crash). Nobody is there.
	if bicycle:
		bicycle.knock_over()
	else:
		sound(crash, from + Vector3.UP * 0.4, 2.0, false, 6.0)
	caption("[A bicycle crashes over]", 2.0)
	await wait(2.6)
	# Lying still, its bell rings once, by itself.
	var at := bicycle.global_position if bicycle else from
	sound(bell, at + Vector3.UP * 0.5, -1.0, false, 6.0)
	caption("[Its bell rings, once]", 2.5)
	bell_rang = true
	await wait(1.4)
	flag(StoryFlags.YARD_RUNNER_SEEN)
	await say(lines_who)
	# Let the player turn back toward the yard. The gate slams when he sees it;
	# it stays unlocked, as the later escape still depends on the entrance.
	if compound_gate:
		await until(func() -> bool: return looking_at(compound_gate.global_position + Vector3.UP * 1.1) > 0.62)
		await wait(0.12)
		compound_gate.slam_shut(false, true)
		flag(StoryFlags.YARD_GATE_SLAMMED)


# --- S2 ------------------------------------------------------------------------------

func _on_log(_item: ItemData) -> void:
	flag(StoryFlags.CARETAKER_LOG_READ)
	objective("Room 407")
	_knocks_down_the_corridor()


## Three knocks at the far end of the ground floor's corridor (owner, 21 Dec
## 2026: "lead the user somehow to the corridor on the ground floor, and then
## while coming back from there, the elevator ... comes"): he goes to the
## door, padlocked, and nothing; walking back, the lift comes.
func _knocks_down_the_corridor() -> void:
	await until(func() -> bool: return not player.inspector.is_active())
	await until_flag(StoryFlags.CORRIDOR_1_CLEAR)
	await wait(0.8)
	var door := mark(&"KnocksG8").global_position
	sound(knocks, door, 2.0, false, 14.0)
	caption("[Three knocks, down the corridor]", 3.0)
	corridor_knocks = true
	await until(func() -> bool:
		return absf(player.global_position.y) < 0.35 and player.global_position.distance_to(door) < 2.2)
	flag(StoryFlags.KNOCKS_GROUND_FOUND)
	await until(func() -> bool: return player.global_position.x < LIFT_COMES_X)
	flag(&"lift_called")
	_lift()


func _lift() -> void:
	await until_flag(StoryFlags.YARD_RUNNER_SEEN)
	# Its motor starts somewhere above; the car comes down by itself, dark,
	# the dial over the gate unwinding floor by floor, the lobby lamps dipping
	# each time it passes one.
	if shaft.car_y < 1.0:
		shaft.set_car_y(3 * shaft.storey_height)        # it was up at 407's floor
	caption("[A lift motor, starting up somewhere above]", 3.0)
	await wait(0.4)
	shaft.move_car(0, LIFT_DOWN_SECONDS)                # its motor is the shaft's own
	for i in 3:
		await wait(LIFT_DOWN_SECONDS / 3.0)
		lift_floors_passed += 1
		for lamp in lobby_lamps:
			lamp.burst(0.35)
	await until(func() -> bool: return shaft.car_y < 0.01, 2.0)
	# A resident's slack stance in the middle of the car, its back to him,
	# facing the car's back wall (the car runs toward -X from its gate).
	var inside := shaft.car.global_position + shaft.car.global_basis * Vector3(0.0, 0.0, -0.72)
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(inside, inside + Vector3.LEFT)
	figure.play(&"Idle")
	figure.act(Occupant.State.MANIFEST, &"lobby")
	shaft.car_light.light_energy = 1.3
	sound(chime, landing_gate.global_position + Vector3.UP * 2.2, -2.0, false, 6.0)
	landing_gate.fold(true, 1.1)
	await shaft.fold_car_gate(1.0, 1.1)
	lift_opened = true
	# Held about three seconds once he has seen it.
	await until(func() -> bool: return looking_at(figure.global_position + Vector3.UP * 1.2) > 0.8, 6.0)
	await wait(2.2)
	# The lamps drop out for half a second. In the dark: gone, the gates drawn.
	for lamp in lobby_lamps:
		lamp.set_powered(false)
	shaft.car_light.light_energy = 0.0
	figure.act(Occupant.State.WITHDRAW)
	await wait(0.2)
	figure.vanish()
	landing_gate.fold(false, 0.12)
	shaft.fold_car_gate(0.0, 0.12)
	await wait(0.3)
	for lamp in lobby_lamps:
		lamp.set_powered(lamp.should_be_lit())
	flag(StoryFlags.LIFT_FIGURE_SEEN)
	# The car climbs away to 407's floor; the dial follows it up.
	shaft.move_car(3, 6.0)
	await wait(1.2)
	await say(lines_what_was_that)
