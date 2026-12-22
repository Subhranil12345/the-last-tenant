class_name FlatsChain
extends InvestigationBeat
## S3-S7 of Matsubara Heights: the flats on the way to 407, each sending him to
## the next with something he sees or hears (the doors open on the flags:
## Door.unlock_flag, tools/greybox/gen_building.py CHAIN_DOORS). Node names
## keep the building's numbers: 103 reads 203, 303 reads 403, 307 reads 407.
## Staged in M2; re-planned from 203 on (owner, 18 Dec 2026: "the scenes does
## not look well planned starting from the point I get to the 2nd floor"):
## one thread runs through them now. The Occupant draws him up toward 407,
## each lure answered by Maya trying to stop him, and she is frightening, not
## kind (her laugh, her cries); the Occupant shows itself by its sound (a
## wet rattle, a shriek when it comes), its head held wrong, water dripping
## off it; and 305's "Hide" has somewhere to hide, and a cost. The Occupant
## says what it is doing (Occupant.act: 203 MANIFEST then PURSUE, 303
## MANIFEST then WITHDRAW, 305 STALK, SEARCH, WITHDRAW).
##
##   S3 103   something bangs inside the bedroom's closet (押入れ); at the
##            bedroom door, looking at it, it bangs again. He slides it open:
##            futons, nothing else ("It's empty."). With his back to the
##            doorway (the photograph on the nightstand), the fusuma slides
##            shut behind him. Then water drips from the kitchen ceiling: a
##            stain spreading, drops falling, a puddle (the relay on 3F).
##   S4 203   by the opened riser the water on the floor runs to it and climbs
##            the pipe. A knock on glass: behind the bedroom's frosted door a
##            shape stands, lit from the window behind it. The door bangs open
##            and it is standing there, hunched on its good leg, its head hung
##            over and jerking, its breath rattling; then it screams and leaps
##            at him across the front room, at his face: black, and it is gone
##            (owner, 21 Dec 2026: no walking at him there, "it should just
##            jump on us"). Out of the flat, the front door slams behind him.
##            Three knocks climb the riser through the ceiling (303 opens).
##   S5 stair the empty rail ticks, a woman laughs above him. A closer
##            answer, then silence. Only her head comes round
##            the corner, hair hanging loose. Her mouth
##            widens into a grin. "Stop." The lights die once, her
##            laugh at his ear; the light comes back on empty stairs. (Then
##            the stairs will not take him up: StairsUp, the tripped breaker.)
##   S6 303   the cassette player starts by itself (its light on): a kitchen,
##            a television in another room, then his own voice from the
##            lobby, played back. Three knocks from the deck, from the wall
##            (the picture there jumps on its nail), behind him; in the
##            doorway the dark figure, its head hanging over, rattling; it
##            steps back out of sight. The tape runs on; a cushion lies in the
##            ring's empty place ("Take the empty place"). He sits: his voice
##            on the tape, slower; his torch dies; round the ring each seat
##            creaks as a weight settles in it; the torch comes back on an
##            empty ring. A drop falls from the ceiling in front of him, then
##            another, quicker; a wet rattle above; his eyes go up: it hangs
##            head down out of the stained ceiling, reaching, and drops onto
##            his face. Its tracks, wet, a bare left print and the drag of
##            its stiff right foot, from the empty place, out of the door,
##            along the corridor, into 305 and to the desk where 407's key
##            lies (305 opens); at 305's door the door behind him is battered.
##   S7 305   407's spare key in a desk drawer. Footsteps at the head
##            of the stairs: "Hide". The steel almirah in the bedroom. It
##            comes along the corridor, stops at 305's door and listens; comes
##            in, switches the bedroom's light on at the doorway, like the
##            tenant coming home; to the almirah he is in, and stands at its doors, its head
##            cocked, rattling; the doors give a finger's width; it turns
##            away, out, back to the stairs, and its steps go down. "...Is it
##            gone?" If it sees him, or he is not hidden when it comes in, it
##            shrieks and comes at him: black, and he is back in the bedroom
##            as the steps begin again (M3's 305 kill, its checkpoint).

@export var figure: Occupant
@export var maya: MayaGhost
## S5: the building's lamps (Building/Lights).
@export var lights: Node3D
@export var cassette: ExamineItem
@export var door_203: Door
## S3: 103's closet, its bedroom's fusuma, the photograph on its nightstand.
@export var closet_103: Closet
@export var fusuma_103: SlidingDoor
@export var photo_103: ExamineItem
## S4: 203's bedroom door (frosted glass).
@export var frosted_203: SlidingDoor
## S6: the picture on 303's wall by the kitchen that jumps at the knock.
@export var picture_303: Node3D
@export var drip_sound: AudioStream
@export var trickle: AudioStream
@export var knocks: AudioStream
@export var knock: AudioStream
@export var tv_murmur: AudioStream
@export var steps: Array[AudioStream] = []
@export var lines_empty: Array[DialogueLine] = []
@export var lines_gone: Array[DialogueLine] = []
## S5: Maya's "Stop!" (English subtitle and spatial Japanese voice).
@export var lines_stop: Array[DialogueLine] = []
@export var maya_stop: AudioStream
## S6: the very same recording he heard in the lobby.
@onready var tape_voice := VoiceIndex.lookup("", TextTable.en("line.he.anyone_here"))
@onready var puzzles := FlatPuzzles.new()
## S7: the steel almirah in 305's bedroom he hides in.
@export var almirah_305: Almirah
## S6: a seat taking a weight (the ring, in the dark).
@export var creak: AudioStream
## S7: the door behind him at 305 (it reads 406), and a body thrown at it.
@export var door_306: Door
@export var pound: AudioStream
## S7: 305's bedroom tube (Building/Flats/Flat305/Ceiling/BedroomTube), a
## fitting nobody had switched on since the tenant left. It switches it on as
## it comes in, like the tenant coming home, and off as it goes (a cold
## playtest, 18 Dec 2026: from inside the almirah he saw only slats in the
## dark; now it stands against the lit room).
@export var tube_305: Node3D
## The switch, the starter ticking, the tube stuttering on (its first click
## alone switches it off).
@export var tube_on_sound: AudioStream

## S6: the seats of 303's ring, round from the east (gen_building.py dress_303).
const RING_SEATS: Array[StringName] = [&"SeatE", &"SeatSE", &"SeatS", &"SeatSW", &"SeatW", &"SeatNW", &"SeatN"]
const HELD_BY_MAYA := &"held_by_maya"
const RAIL := preload("res://assets/audio/sfx/stair_rail.wav")
## S6: the drops before it (how many, the wait after each), and where its eyes
## hang: m in front of his, m above them, m to his left (clear of the hall's
## fan over the ring, whose lamp drowned it right overhead).
const DRIPS_303 := 3
const DRIP_GAPS_303: Array[float] = [1.3, 0.9, 0.6]
const HANG_303 := Vector3(0.7, 0.32, 0.22)
const TORCH_REMINDERS := 2
## S7: in tube_on_sound, when the tube comes on after the click (s), and how
## long the click alone lasts.
const TUBE_ON_AT := 0.6
const SWITCH_CLICK := 0.22
const TUBE_305_ENERGY := 1.4
## S6/S7: where its tracks end in 305, before the desk with 407's key (x, z).
const PRINTS_END_305 := Vector2(19.72, 2.3)
## S7: the bedroom's doorway on its way in (WAY_IN_305), where the switch is.
const SWITCH_AT_305 := 3
const SEATED := &"seated_303"

## S7: its way in 305 from its door, across the front room clear of what
## stands there and through the bedroom's doorway, to the almirah (x, z).
const WAY_IN_305: Array[Vector2] = [Vector2(19.5, 1.25), Vector2(18.3, 2.25), Vector2(17.0, 3.4),
	Vector2(16.9, 4.3), Vector2(16.75, 5.6)]
## S4: how long it stands in the opened doorway before it leaps (s; under
## the stare rule's 5.5 with the second before the door opens), and how long
## the leap takes to reach his face.
const LURK_203 := 1.6
const LEAP_203 := 0.5
## Its pace coming at him (m/s); walking it limps (Occupant.WALK_SPEED).
const RUN_305 := 4.0
## Going, its limp is heard along the corridor toward the stairs: where each
## step falls (x) after it leaves 305's door, fainter each time.
const RECEDING_305: Array[float] = [17.6, 15.4, 13.0, 10.4]
## How far it sees him from, in front of it and nothing between.
const SEES_305 := 9.0
const CAUGHT_305 := &"caught_305"

var prints: WetFootprints
## S3: the drip from 203 through 103's kitchen ceiling (made when it starts).
var drip: CeilingDrip
## S4: the water that runs to 203's riser and climbs it.
var creep: WaterCreep
var laughed_at_his_ear: bool = false
## S6: drops fallen before it, and it hung from the ceiling over him (tests).
var drips_303: int = 0
var hung_303: bool = false
## S4: it leapt at his face from the opened door (tests).
var leapt_203: bool = false
## S4: the light from the bedroom's window behind the shape.
var backlight: SpotLight3D
## S6: the cassette player's light.
var deck_light: OmniLight3D
var photo_looked: bool = false
## S5: her laugh was heard before she was seen (tests).
var laughed_unseen: bool = false
## S6: the empty place's cushion, its "Sit", and whether he sat.
var cushion: MeshInstance3D
var seat: Interactable
var sat: bool = false
## S6: how low his eyes went, seated (tests).
var seated_eye: float = INF
## S7: how many times it has caught him in 305 (each a restart).
var deaths_305: int = 0
## S7: it stood at the almirah he was in (tests).
var stood_at_almirah: bool = false
var _stage_305_done: bool = false
## How many times he was reminded of his torch, walking into a dark flat with
## it off (a cold playtest, 18 Dec 2026: the key was named once, on the
## street, and the flats' scares played in the dark). At most TORCH_REMINDERS.
var torch_reminders: int = 0
## S7: the light under 305's bedroom tube; whether it is on; whether it was
## on while it stood at the almirah (tests).
var tube_light_305: OmniLight3D
var tube_305_on: bool = false
var lit_at_almirah: bool = false
var _tube_305_glass: Material


func _ready() -> void:
	add_child(puzzles)
	GameState.flag_changed.connect(_on_flag_changed)
	if photo_103:
		photo_103.examined.connect(func(_item: ItemData) -> void: photo_looked = true)


func _on_flag_changed(name: StringName, value: bool) -> void:
	if not value:
		return
	match name:
		StoryFlags.ENTERED_103:
			_flat_103()
		StoryFlags.AT_RISER_203:
			_flat_203()
		StoryFlags.RISER_KNOCKS_HEARD:
			_empty_stairs()
		StoryFlags.MAYA_LANDING:
			_maya_on_the_landing()
		StoryFlags.ENTERED_303:
			_flat_303()
		StoryFlags.ENTERED_305:
			if not has(StoryFlags.HAS_KEY_307):
				objective("Search the desk drawers in 405")
		StoryFlags.HAS_KEY_307:
			_pursuit_305()


func resume() -> void:
	if has(StoryFlags.SCREENS_OPENED):
		puzzles.stand_open()
	if has(StoryFlags.WATER_FROM_ABOVE):
		_make_drip(0.0)
	if has(StoryFlags.CHARGE_203_ESCAPED):
		creep = _water_to_the_riser(mark(&"Riser203").global_position.y)
		creep.set_progress(1.0)
		frosted_203.stand_open()
		door_203.stand_shut()
	if has(StoryFlags.RISER_KNOCKS_HEARD) and not has(StoryFlags.MAYA_LANDING):
		_empty_stairs()
	if has(StoryFlags.PORTRAITS_MATCHED):
		puzzles.stand_matched(picture_303.get_parent() as Node3D)
	if has(StoryFlags.TAPE_STOPPED):
		sat = true
		_lay_cushion(mark(&"EighthPlace303"))
		seat.queue_free()
	if has(StoryFlags.FOOTPRINTS_FOLLOWED):
		_lay_prints()
		if not has(StoryFlags.HAS_KEY_307):
			_door_behind_305()
	_stage_305_done = has(StoryFlags.CHASE_305_SURVIVED)


# --- S3 ------------------------------------------------------------------------------

func _flat_103() -> void:
	_remind_torch()
	objective("Open the screens with no shadow")
	await wait(3.0)
	# Something inside the bedroom's closet throws a panel against its stop.
	closet_103.rattle(2)
	caption("[A bang, from the bedroom closet]", 2.2)
	flag(StoryFlags.CLOSET_103_SLAMMED)
	await until_flag(StoryFlags.SCREENS_OPENED)
	objective("Check the bedroom closet")
	# At the bedroom's doorway, looking at it: it bangs again, in front of him.
	var doorway := fusuma_103.global_position
	# (The half that opens, toward the doorway: the one seen through it.)
	var front := closet_103.to_global(Vector3(closet_103.opening_side * closet_103.width * 0.25, 1.0, 0.3))
	if await until(func() -> bool: return _near(doorway, 1.8) and looking_at(front) > 0.8 and in_sight(front), 40.0):
		await until(func() -> bool: return not closet_103.is_busy(), 3.0)   # the first bang has finished
		await wait(0.35)
		await closet_103.rattle(1)
	# He slides it open: futons on the shelf, nothing else.
	if await until(func() -> bool: return closet_103.openness > 0.5, 30.0):
		await wait(0.5)
		await say(lines_empty)
	# Behind him, the fusuma slides shut: as he looks at the photograph, or
	# once his back is to the doorway (only while he is in the bedroom).
	var in_bedroom := func() -> bool:
		var at := player.global_position
		return at.x < doorway.x - 0.15 and at.z > 4.2 and absf(at.y - doorway.y) < 0.5
	await until(func() -> bool:
		return in_bedroom.call() and (photo_looked or looking_at(doorway + Vector3.UP * 1.2) < -0.2) \
				or not in_bedroom.call() and closet_103.openness > 0.5, 25.0)
	if in_bedroom.call():
		await wait(0.4)
		fusuma_103.slide(false, 0.5, true)
	await wait(2.5)
	_drip_103()


## In a dark flat with his torch off: which key lights it.
func _remind_torch() -> void:
	if player.flashlight.is_on or torch_reminders >= TORCH_REMINDERS:
		return
	torch_reminders += 1
	hint("{flashlight} Light", 5.0)


## The water starts coming through the kitchen ceiling: a stain, drops, a puddle.
func _drip_103() -> void:
	_make_drip()
	flag(StoryFlags.WATER_FROM_ABOVE)
	objective("Find where the water comes from")


## `spread`: the seconds its stain and puddle take to grow (0: grown).
func _make_drip(spread: float = 25.0) -> void:
	var at := mark(&"Drip103").global_position
	drip = CeilingDrip.new()
	drip.spread_seconds = spread
	drip.name = "Drip103"
	drip.drip_sound = drip_sound
	drip.ceiling = _ceiling_over(at)
	add_child(drip)
	drip.global_position = at
	drip.start()


## How high the ceiling is over `at` (a ray straight up; 2.8 m if nothing).
func _ceiling_over(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.UP * 4.0, 1)
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(query)
	return ((hit.position as Vector3).y - at.y) if not hit.is_empty() else 2.8


func _near(point: Vector3, metres: float) -> bool:
	var at := player.global_position
	return absf(at.y - point.y) < 1.0 and Vector2(at.x - point.x, at.z - point.z).length() < metres


# --- S4 ------------------------------------------------------------------------------

func _flat_203() -> void:
	# The water on the floor runs to the riser, and climbs the pipe.
	var riser := mark(&"Riser203").global_position
	creep = _water_to_the_riser(riser.y)
	sound(trickle, Vector3(riser.x, riser.y + 0.3, riser.z), -4.0, false, 4.0)
	await creep.flow(4.5)
	await wait(0.8)
	# A knock on glass. Behind the bedroom's frosted door a shape stands, the
	# street's light from the window behind it.
	var shape := mark(&"Shape203")
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(shape.global_position, frosted_203.global_position)
	figure.play(&"Idle")
	figure.act(Occupant.State.MANIFEST, &"203")
	_backlight_203(true)
	var glass := frosted_203.global_position + Vector3.UP * 1.3
	sound(knock, glass, 0.0, false, 5.0)
	# Held until he looks at it (from the kitchen's doorway or the front
	# room), or ten seconds.
	var pane: Array[RID] = [frosted_203.panel.get_rid()]
	await until(func() -> bool:
		return looking_at(glass) > 0.85 and player.global_position.distance_to(glass) < 7.0 and in_sight(glass, pane), 10.0)
	await wait(0.6)
	# The door bangs open: it is standing right there, as it stood behind the
	# glass, facing him, its breath rattling.
	Events.camera_shake_requested.emit(0.25)
	figure.face(player.global_position)
	await frosted_203.bang_open()
	figure.rattle()
	await wait(LURK_203)
	# Then it screams and leaps at him, through the doorway, at his face.
	figure.act(Occupant.State.PURSUE)
	figure.shriek()
	figure.pounce(figure.global_position, player.camera, LEAP_203)
	await figure.reached
	Events.camera_shake_requested.emit(0.8)
	player.add_trauma(0.6)
	Events.screen_fade_requested.emit(true, 0.05)
	await wait(0.6)
	figure.vanish()
	_backlight_203(false)
	var trapped := player.global_position.z > 1.55 and player.global_position.x > 9.0 and player.global_position.x < 15.0
	if trapped:
		door_203.jam_shut()
		player.flashlight.set_on(false, false)
		objective("Pull the front door free")
		hint("{flashlight} Relight your phone. Use the door handle to get out.", 6.0)
	Events.screen_fade_requested.emit(false, 0.9)
	leapt_203 = true
	if trapped:
		await door_203.opened
	# Once he is out in the corridor, clear of the door's sweep (a door that
	# shuts on him is pushed open again: now he can run, he is out sooner).
	await until(func() -> bool: return player.global_position.z < -0.6 or player.global_position.y > 8.0)
	if door_203:
		door_203.slam_shut(false)
	flag(StoryFlags.CHARGE_203_ESCAPED)
	await wait(1.4)
	for i in 3:
		sound(knock, riser + Vector3.UP * (1.0 + 1.0 * i), 0.0, false, 9.0)
		await wait(0.75)
	caption("[Three knocks, climbing the pipe]", 3.0)
	flag(StoryFlags.RISER_KNOCKS_HEARD)
	objective("Follow the knocks upstairs")


## The wet trail: in from the front room through the kitchen's doorway,
## across the kitchen clear of what stands there, to the foot of the riser,
## and up the pipe's face to the ceiling.
func _water_to_the_riser(floor_y: float) -> WaterCreep:
	var trail := WaterCreep.new()
	trail.name = "Creep203"
	var pipe := mark(&"Riser203").global_position     # in front of the riser
	var face_z := 0.248                                  # the pipe's room face (gen_building.py RISER_X, pipe_z + PIPE_R)
	var top := floor_y + _ceiling_over(Vector3(pipe.x, floor_y, face_z + 0.05)) - 0.02
	var path: Array[Vector3] = [Vector3(12.1, floor_y, 2.85), Vector3(11.2, floor_y, 2.7), Vector3(10.7, floor_y, 2.0),
		Vector3(10.5, floor_y, 1.3), Vector3(10.38, floor_y, 0.62), Vector3(pipe.x, floor_y, face_z + 0.03),
		Vector3(pipe.x, floor_y + 0.002, face_z + 0.001), Vector3(pipe.x, top, face_z + 0.001)]
	var normals: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP,
		Vector3.BACK, Vector3.BACK]
	trail.points = PackedVector3Array(path)
	trail.normals = PackedVector3Array(normals)
	trail.width = 0.06
	# Up the pipe it is no wider than the pipe's face (36 mm across).
	trail.widths = PackedFloat32Array([0.16, 0.15, 0.13, 0.12, 0.09, 0.05, 0.026, 0.022])
	add_child(trail)
	return trail


## The cold light of the street through 203's bedroom window, behind the
## shape, filling the room round it: on the frosted glass the room glows and
## the shape stands out against it as a dark form.
func _backlight_203(on: bool) -> void:
	if backlight == null:
		backlight = SpotLight3D.new()
		backlight.name = "Backlight203"
		backlight.light_color = Color(0.62, 0.7, 0.78)
		backlight.light_energy = 0.0
		backlight.spot_range = 5.0
		backlight.spot_angle = 40.0
		backlight.shadow_enabled = true
		add_child(backlight)
		var floor_y := mark(&"Shape203").global_position.y
		backlight.global_position = Vector3(10.5, floor_y + 1.7, 7.9)
		backlight.look_at(frosted_203.global_position + Vector3.UP * 1.1)
		var fill := OmniLight3D.new()
		fill.name = "Fill"
		fill.light_color = Color(0.6, 0.68, 0.76)
		fill.omni_range = 2.6
		fill.shadow_enabled = true
		backlight.add_child(fill)
		var shape := mark(&"Shape203").global_position
		fill.global_position = Vector3(shape.x - 0.9, shape.y + 1.4, shape.z)   # behind it, toward the party wall
	backlight.light_energy = 1.6 if on else 0.0
	(backlight.get_node("Fill") as OmniLight3D).light_energy = 1.4 if on else 0.0


# --- S5 ------------------------------------------------------------------------------

## He still controls the approach. A sound on the empty rail draws him
## toward the turn, before the laugh in the storey above.
func _empty_stairs() -> void:
	await until(func() -> bool:
		var feet := player.global_position
		return has(StoryFlags.MAYA_LANDING) or (feet.x < 4.0 and absf(feet.y - 6.0) < 0.45))
	if has(StoryFlags.MAYA_LANDING):
		return
	sound(RAIL, Vector3(1.3, 8.1, -3.6), 4.0)
	caption("[Something brushes the handrail above]", 2.0)
	(lights.get_node("Half2") as PoweredLight).burst(0.55)


func _maya_on_the_landing() -> void:
	var at := mark(&"MayaLanding").global_position
	# Above him, before anything is seen: a woman laughing, soft, then out
	# of control, the stairwell carrying it down.
	var start := at + Vector3.RIGHT * 0.55 + Vector3.BACK * 0.3
	maya.global_position = start
	maya.laugh(maya.laugh_sound, 6.0)
	caption("[A woman laughing, upstairs]", 3.0)
	# From the first flight the dividing wall hides her. Let him round it
	# himself, but catch a sprint before the next stair loop.
	await until(func() -> bool:
		var feet := player.global_position
		return (feet.x > 1.8 and feet.x < 3.0 and feet.y > 8.0 and feet.y < 9.2
			and feet.z > -2.95 and feet.z < -1.6))
	player.lock_input(HELD_BY_MAYA)
	player.velocity = Vector3.ZERO
	await player.look_toward(at + Vector3.UP * 1.33, 1.15)
	maya.hush()
	await wait(0.32)
	maya.global_position = at + Vector3(-0.15, -0.1, 0.06)
	maya.laugh(maya.answer, -5.0)
	caption("[The laugh answers from just around the corner]", 1.65)
	await wait(1.55)
	laughed_unseen = not maya.visible and maya.is_laughing()
	maya.hush()
	for lamp in _lamps_near(at, 6.0):
		lamp.burst(0.4)
	Events.flashlight_flicker_requested.emit(0.35)
	await wait(0.95)
	var fov := player.camera.fov
	var focus := create_tween().set_trans(Tween.TRANS_SINE)
	focus.tween_property(player.camera, "fov", fov * 0.65, 3.3)
	# A little of the landing tube's spill reaches her face even with the phone off.
	var spill := OmniLight3D.new()
	spill.light_color = Color(0.78, 0.89, 0.93)
	spill.light_energy = 0.23
	spill.omni_range = 1.1
	spill.shadow_enabled = true
	add_child(spill)
	spill.global_position = at + Vector3(-0.37, 1.45, -0.38)
	await maya.peek(at, player.camera.global_position)
	await wait(0.65)
	await maya.grin()
	await wait(0.7)
	maya.cry(maya_stop, 0.0)
	Events.camera_shake_requested.emit(0.25)
	await say(lines_stop)
	await _empty_landing(at, spill, fov)
	player.unlock_input(HELD_BY_MAYA)
	flag(StoryFlags.MAYA_LANDING_SEEN)


## Only her voice gets closer. Her feet never jump down the stairs.
func _empty_landing(from: Vector3, spill: OmniLight3D, fov: float) -> void:
	var lamps := _lamps_near(player.global_position, 12.0)
	var torch := player.flashlight.is_on
	await wait(1.2)
	_dark(lamps, true, torch)
	spill.queue_free()
	await wait(0.3)
	maya.vanish()
	player.camera.fov = fov
	var ear := player.camera.global_position + player.camera.global_basis.x * 0.35 + player.camera.global_basis.z * 0.2
	maya.global_position = ear - Vector3.UP * 1.5                     # her voice rides 1.5 m up on her
	maya.laugh(maya.ear, 6.0)
	laughed_at_his_ear = true
	await wait(1.3)
	maya.hush()
	_dark(lamps, false, torch)
	if torch:
		player.flashlight.flicker(0.6)
	maya.global_position = from


## The building's working lamps within `metres` of `point`.
func _lamps_near(point: Vector3, metres: float) -> Array[PoweredLight]:
	var near: Array[PoweredLight] = []
	if lights:
		for node: Node in lights.find_children("*", "Light3D", true, false):
			var lamp := node as PoweredLight
			if lamp and lamp.is_powered and lamp.global_position.distance_to(point) < metres:
				near.append(lamp)
	return near


## Those lamps and his torch (if it was on) out, or back as they were.
func _dark(lamps: Array[PoweredLight], out: bool, torch: bool) -> void:
	for lamp in lamps:
		lamp.set_powered(false if out else lamp.should_be_lit())
	if torch:
		player.flashlight.set_on(not out, false)


# --- S6 ------------------------------------------------------------------------------

func _flat_303() -> void:
	_remind_torch()
	await wait(2.0)
	var deck := cassette.global_position
	_deck_light(true)
	sound(tv_murmur, deck, -6.0, false, 4.0)
	caption("[On a cassette: a kitchen, a television in another room]", 3.5)
	await wait(3.6)
	# Then, on the tape, a voice he knows: his own, in the lobby, an hour ago.
	var played := sound(tape_voice, deck, -3.0, false, 3.0)
	if played:
		played.pitch_scale = 0.93                      # the tape runs slow
		played.attenuation_filter_cutoff_hz = 3200.0
	caption("[On the tape, a man's voice. Yours]", 2.6)
	await wait(2.8)
	sound(knocks, deck, -2.0, false, 5.0)
	await wait(2.4)
	# From the wall by the kitchen: the picture there jumps on its nail.
	var wall := picture_303.global_position if picture_303 else Vector3(9.25, deck.y + 0.4, deck.z - 1.6)
	sound(knocks, wall, -1.0, false, 6.0)
	if picture_303:
		var tilt := picture_303.rotation.z
		var jump := create_tween()
		for k in 3:
			jump.tween_property(picture_303, "rotation:z", tilt + deg_to_rad(4.0 + 1.5 * k), 0.05)
			jump.tween_property(picture_303, "rotation:z", tilt + deg_to_rad(2.0 + 2.0 * k), 0.12)
			jump.tween_interval(0.45)
	await wait(2.4)
	sound(knocks, player.global_position + player.global_basis.z * 1.0 + Vector3.UP * 1.3, 0.0, false, 4.0)
	caption("[Three knocks, close behind]", 2.0)
	await wait(0.7)
	_deck_light(false)                                 # the tape stops
	var door := mark(&"Doorway303").global_position
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(door, player.global_position)
	figure.act(Occupant.State.MANIFEST, &"303")
	await until(func() -> bool: return looking_at(door + Vector3.UP * 1.2) > 0.75, 6.0)
	await wait(1.4)
	# It turns, and limps away out of the doorway, the stiff leg dragging.
	figure.act(Occupant.State.WITHDRAW)
	await figure.limp_to(mark(&"PrintsCorridor303").global_position)
	figure.vanish()
	puzzles.show_prints(picture_303.get_parent() as Node3D)
	objective("Match the portraits to the glowing prints")
	hint("Turn the upside-down photographs in the order shown on the screen.", 7.0)
	await until_flag(StoryFlags.PORTRAITS_MATCHED)
	await _the_eighth_place()
	_lay_prints()
	flag(StoryFlags.FOOTPRINTS_FOLLOWED)
	objective("Follow the footprints")
	_door_behind_305()


## Its tracks, from the ring's empty place to 305 and the desk.
func _lay_prints() -> void:
	prints = WetFootprints.new()
	prints.name = "Footprints303"
	add_child(prints)
	var path: Array[Vector3] = []
	for m: StringName in [&"EighthPlace303", &"Prints303", &"PrintsCorridor303", &"PrintsCorridor305", &"Prints305"]:
		path.append(mark(m).global_position)
	# On to the desk where 407's spare key lies: it led him there (owner,
	# 21 Dec 2026: the footprints had "no link to the story"). Its own tracks:
	# a bare left print, the right foot dragged.
	path.append(Vector3(PRINTS_END_305.x, path.back().y, PRINTS_END_305.y))
	prints.lay(path, 303, true)


## The tape runs on, and a cushion lies in the ring's empty place. He takes
## it: his voice on the tape, slower; his torch dies; round the ring, in the
## dark, each seat creaks as a weight settles into it; the torch comes back
## on an empty ring, and nothing happens; then it is at his face (owner,
## 18 Dec 2026: "when the user thinks or works on the puzzle when they least
## expect they get jumpscared").
func _the_eighth_place() -> void:
	var place := mark(&"EighthPlace303")
	await wait(1.4)
	_deck_light(true)
	_lay_cushion(place)
	caption("[The tape runs on]", 3.0)
	objective("Take the empty place")
	var nudge := get_tree().create_timer(30.0, false)
	nudge.timeout.connect(func() -> void:
		if not sat:
			hint("Sit in the empty place in the ring ({interact})", 6.0))
	await until(func() -> bool: return sat)
	# Down onto the cushion, facing the stool and the tape.
	player.lock_input(SEATED)
	player.velocity = Vector3.ZERO
	var stand := player.head.position.y
	player.global_position = place.global_position
	player.rotation.y = place.global_rotation.y
	var down := create_tween().set_trans(Tween.TRANS_SINE)
	down.tween_property(player.head, "position:y", stand - 0.72, 0.9)
	down.parallel().tween_property(player.head, "rotation:x", -0.14, 0.9)
	flag(StoryFlags.SAT_IN_THE_RING)
	await down.finished
	seated_eye = player.camera.global_position.y - place.global_position.y
	await wait(0.8)
	# The tape: his own voice again, slower.
	var deck := cassette.global_position
	var voice := sound(tape_voice, deck, -1.0, false, 3.0)
	if voice:
		voice.pitch_scale = 0.84
		voice.attenuation_filter_cutoff_hz = 2600.0
	await wait(2.4)
	# His torch dies: only the tape's red light.
	var torch := player.flashlight.is_on
	player.flashlight.set_on(false, false)
	await wait(1.6)
	# Round the ring in the dark, one seat after another takes a weight.
	var furniture := cassette.get_parent().get_node("Furniture")
	for i in RING_SEATS.size():
		var chair := furniture.get_node_or_null(String(RING_SEATS[i])) as Node3D
		if chair:
			var settle := sound(creak, chair.global_position + Vector3.UP * 0.45, -5.0 + i * 0.6, false, 4.0)
			if settle:
				settle.pitch_scale = randf_range(0.85, 1.15)
		await wait(0.78 - i * 0.05)
	await wait(1.6)
	# The light comes back on an empty ring. Nothing.
	player.flashlight.set_on(true, false)
	player.flashlight.flicker(0.35)
	await wait(2.0)
	# Then water (owner, 21 Dec 2026: it came "off of the cassette ... there
	# should be some other sort of jump scare there. With some build up"): a
	# drop falls from the ceiling in front of his face, onto the floor between
	# him and the tape; another; quicker. A wet rattle over his head. His eyes
	# go up, slowly: it hangs there head down out of the stained ceiling,
	# reaching for him. Then it drops onto his face.
	var fwd := -player.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var cam := player.camera.global_position
	var floor_y := place.global_position.y
	var ceiling := floor_y + _ceiling_over(Vector3(cam.x, floor_y, cam.z))
	for i in DRIPS_303:
		var spot := cam + fwd * (0.42 + 0.04 * i) + player.global_basis.x * (0.06 * (i - 1))
		_drop_303(Vector3(spot.x, ceiling - 0.02, spot.z), floor_y)
		await wait(DRIP_GAPS_303[i])
	sound(figure.rattle_sound, Vector3(cam.x, ceiling - 0.3, cam.z) + fwd * 0.4, 4.0, false, 3.0)
	await wait(0.6)
	var eyes := hang_eyes_303(cam, player.global_basis, ceiling)
	_hang_303(eyes, cam)
	await player.look_toward(eyes, 1.4)
	await wait(0.55)
	figure.act(Occupant.State.PURSUE)
	figure.shriek()
	var reach := cam + (eyes - cam).normalized() * 0.2
	var drop := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	drop.tween_property(figure, "global_position", figure.global_position + (reach - eyes), 0.24)
	await drop.finished
	Events.camera_shake_requested.emit(0.8)
	player.add_trauma(0.6)
	Events.screen_fade_requested.emit(true, 0.05)
	await wait(0.7)
	figure.vanish()
	figure.rotation = Vector3.ZERO                                    # upright again for its next scene
	seat.queue_free()
	player.head.position.y = stand
	player.head.rotation.x = 0.0
	player.flashlight.set_on(torch, false)
	Events.screen_fade_requested.emit(false, 1.0)
	player.unlock_input(SEATED)
	# The tape survived the drop. Taking it stops the voice and exposes the trail.
	var handle := cassette.get_node("Interactable") as Interactable
	var old_prompt := handle.prompt
	handle.prompt = "Stop the cassette"
	objective("Stop the cassette")
	var playback := sound(tape_voice, deck, -1.0, false, 3.0)
	playback.finished.disconnect(playback.queue_free)
	playback.finished.connect(playback.play)
	await cassette.examined
	playback.stop()
	playback.queue_free()
	handle.prompt = old_prompt
	_deck_light(false)
	flag(StoryFlags.TAPE_STOPPED)


## S6: a drop from the ceiling, falling in front of him to the floor, and its
## sound where it lands.
func _drop_303(from: Vector3, floor_y: float) -> void:
	drips_303 += 1
	var bead := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.004
	sphere.height = 0.014
	sphere.radial_segments = 16
	sphere.rings = 8
	bead.mesh = sphere
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.5, 0.55, 0.58, 0.8)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.03
	wet.metallic_specular = 1.0
	bead.material_override = wet
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bead.add_to_group(&"visual_only")
	add_child(bead)
	bead.global_position = from
	var fall := sqrt(2.0 * maxf(from.y - floor_y, 0.1) / 9.8)
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(bead, "global_position:y", floor_y + 0.005, fall)
	tween.tween_callback(func() -> void:
		sound(drip_sound, bead.global_position, -2.0, false, 3.0)
		bead.queue_free())


## S6: where its eyes hang, for him seated with eyes at `cam` (HANG_303).
static func hang_eyes_303(cam: Vector3, his: Basis, ceiling: float) -> Vector3:
	var fwd := Vector3(-his.z.x, 0.0, -his.z.z).normalized()
	var left := Vector3(-his.x.x, 0.0, -his.x.z).normalized()
	return cam + fwd * HANG_303.x + left * HANG_303.z + Vector3.UP * minf(HANG_303.y, ceiling - cam.y - 0.25)


## S6: it hangs head down from the ceiling over him, its eyes at `eyes`,
## facing him, reaching (the lunge held); what is above the ceiling of it is
## in the slab, out of sight.
func _hang_303(eyes: Vector3, cam: Vector3) -> void:
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(eyes, cam)
	figure.face(cam)
	figure.rotate_object_local(Vector3(0, 0, 1), PI)                   # head down, still facing him
	figure.global_position = eyes - figure.global_basis * figure.eye_offset
	figure.play(&"Pounce", 0.0, MayaGhost.POUNCE_LUNGE + 0.1)
	figure.act(Occupant.State.MANIFEST, &"303")
	hung_303 = true


## A flat floor cushion (座布団) in the ring's empty place, and its "Sit".
## It was not there before the tape ran on.
func _lay_cushion(place: Marker3D) -> void:
	cushion = MeshInstance3D.new()
	cushion.name = "Zabuton303"
	var pad := BoxMesh.new()
	pad.size = Vector3(0.52, 0.05, 0.56)
	cushion.mesh = pad
	cushion.material_override = load("res://assets/materials/kit/futon_cover_indigo.tres") as Material
	cushion.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cushion.add_to_group(&"visual_only")
	add_child(cushion)
	cushion.global_transform = Transform3D(place.global_basis, place.global_position + Vector3.UP * 0.027)
	seat = Interactable.new()
	seat.name = "Seat303"
	seat.prompt = "Sit"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 0.9, 0.7)
	shape.shape = box
	seat.add_child(shape)
	add_child(seat)
	seat.global_position = place.global_position + Vector3.UP * 0.45
	seat.interacted.connect(func(_by: Node3D) -> void:
		if not sat:
			sat = true
			seat.enabled = false)


## Following the prints, at 305's door: the door behind him (306, it reads
## 406) is battered from inside, three times, and then nothing.
func _door_behind_305() -> void:
	await until(func() -> bool:
		var at := player.global_position
		return at.y > 8.5 and at.x > 18.7 and at.x < 20.3 and at.z < -0.3 and at.z > -1.5, 300.0)
	if door_306 == null:
		return
	await wait(0.35)
	var head := Node3D.new()
	head.name = "Door306Head"
	add_child(head)
	head.global_position = Vector3(door_306.panel.global_position.x, door_306.global_position.y + 2.05,
		door_306.panel.global_position.z + 0.12)
	for i in 3:
		door_306.batter(pound)
		Events.camera_shake_requested.emit(0.45 - i * 0.1)
		DustPuff.burst(head, Vector3.ZERO, 0.8, 40 if i == 0 else 20)
		await wait(0.32 + i * 0.08)
	flag(StoryFlags.DOOR_306_BATTERED)
	await wait(6.0)
	head.queue_free()


## The cassette player's little light: on while its tape plays.
func _deck_light(on: bool) -> void:
	if deck_light == null:
		deck_light = OmniLight3D.new()
		deck_light.name = "DeckLight"
		deck_light.light_color = Color(1.0, 0.25, 0.18)
		deck_light.omni_range = 0.45
		deck_light.shadow_enabled = false
		var lamp := MeshInstance3D.new()
		lamp.name = "Lamp"
		var bead := SphereMesh.new()
		bead.radius = 0.003
		bead.height = 0.006
		lamp.mesh = bead
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.3, 0.05, 0.04)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.2, 0.15)
		glow.emission_energy_multiplier = 3.0
		lamp.material_override = glow
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.add_to_group(&"visual_only")
		deck_light.add_child(lamp)
		cassette.add_child(deck_light)
		# On its top, toward its front edge.
		var box := AABB()
		var first := true
		for mesh: MeshInstance3D in cassette.find_children("*", "MeshInstance3D", true, false):
			var local := cassette.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			box = local if first else box.merge(local)
			first = false
		deck_light.position = Vector3(box.position.x + box.size.x * 0.8, box.end.y + 0.002, box.get_center().z)
	deck_light.light_energy = 0.12 if on else 0.0
	deck_light.visible = on


# --- S7 ------------------------------------------------------------------------------

func _pursuit_305() -> void:
	if _stage_305_done:
		return
	_stage_305_done = true
	objective("Room 407")
	await wait(2.5)
	await _comes_for_him_305(true)


## Footsteps at the stairs; it comes along the corridor; at 305's door it
## listens. He hidden, it comes in to the almirah he is in, stands at its
## doors, tries them, and goes back down the stairs. Seen, or not hidden
## when it comes in, it comes at him (_caught_305).
func _comes_for_him_305(first: bool) -> void:
	var head := mark(&"StairHead3").global_position
	var door := mark(&"Search305").global_position
	sound(steps[0] if not steps.is_empty() else null, head, 0.0, false, 10.0)
	caption("[Footsteps at the head of the stairs]", 2.2)
	await wait(1.2)
	objective("Hide")
	if first:
		hint("Hide: the almirah in the bedroom ({interact})", 6.0)
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(head, door)
	figure.act(Occupant.State.STALK, &"305")
	figure.play(&"Walk")
	if not await _walk_305(head, door, true):
		await _caught_305()
		return
	# At 305's door it stops, turns its head in to the flat, and listens.
	figure.act(Occupant.State.SEARCH)
	figure.play(&"Idle")
	figure.face(door + Vector3(0.0, 0.0, 2.0))
	await wait(2.2)
	if not _hidden_305():
		await _caught_305()
		return
	# He is hidden: it comes in, to the almirah.
	figure.play(&"Walk")
	var at := door
	for i in WAY_IN_305.size():
		var next := Vector3(WAY_IN_305[i].x, door.y, WAY_IN_305[i].y)
		if not await _walk_305(at, next, true):
			await _caught_305()
			return
		at = next
		if i == SWITCH_AT_305:
			# At the bedroom's doorway it reaches for the switch, as she would have.
			figure.play(&"Idle")
			await wait(0.5)
			_switch_305(true)
			await wait(1.3)
			figure.play(&"Walk")
	figure.play(&"Idle")
	figure.face(almirah_305.global_position)
	stood_at_almirah = true
	lit_at_almirah = tube_305_on
	await wait(1.4)
	# Its hand on the doors: they give a finger's width, and close.
	almirah_305.jolt()
	figure.rattle()
	await wait(2.2)
	if not _hidden_305():
		await _caught_305()
		return
	# It turns away: out of the flat, back along the corridor to the stairs.
	figure.act(Occupant.State.WITHDRAW)
	figure.play(&"Walk")
	var out: Array[Vector2] = WAY_IN_305.duplicate()
	out.reverse()
	out.append(Vector2(door.x, door.z))
	for point in out.slice(1):
		var next := Vector3(point.x, door.y, point.y)
		if not await _walk_305(at, next, true):
			await _caught_305()
			return
		at = next
		if tube_305_on and point == WAY_IN_305[SWITCH_AT_305]:
			figure.play(&"Idle")
			await wait(0.4)
			_switch_305(false)
			await wait(0.6)
			figure.play(&"Walk")
	# Out of the flat and out of his sight it is gone; its limp goes on along
	# the corridor to the stairs, fainter (a cold walk at its pace was 35 s
	# more in the almirah).
	await _walk_305(at, Vector3(door.x - 0.6, door.y, door.z), false)
	await gone(figure, 0.5)
	for i in RECEDING_305.size():
		var at_step := Vector3(RECEDING_305[i], door.y + 0.1, door.z)
		sound(figure.footfall_sound, at_step, -6.0 - 3.0 * i, false, 6.0)
		await wait(0.33)
		sound(figure.drag_sound, at_step + Vector3(0.3, 0.0, 0.0), -2.0 - 3.0 * i, false, 6.0)
		await wait(0.77)
	# Its steps go down the stairs, fainter, and stop.
	for i in 3:
		sound(steps[i % steps.size()] if not steps.is_empty() else null,
			head + Vector3(-2.5, -1.0 - 0.7 * i, -2.5), -5.0 - 3.0 * i, false, 6.0)
		await wait(0.7)
	flag(StoryFlags.CHASE_305_SURVIVED)
	await wait(1.0)
	await say(lines_gone)
	objective("Room 407")


## 305's bedroom light, on (the click, the starter, the tube stuttering on)
## or off (the click; `quiet`: not even that).
func _switch_305(on: bool, quiet: bool = false) -> void:
	if tube_305 == null or on == tube_305_on:
		return
	tube_305_on = on
	var glass := tube_305.get_node_or_null(^"Tube") as MeshInstance3D
	if tube_light_305 == null:
		tube_light_305 = OmniLight3D.new()
		tube_light_305.name = "BedroomTube305Light"
		tube_light_305.light_color = Color(0.86, 1.0, 0.88)
		tube_light_305.omni_range = 5.5
		tube_light_305.omni_attenuation = 1.1
		tube_light_305.light_volumetric_fog_energy = 0.6
		tube_light_305.visible = false
		add_child(tube_light_305)
		tube_light_305.global_position = tube_305.global_position + Vector3.DOWN * 0.15
		if glass:
			_tube_305_glass = glass.material_override
	if not on:
		if not quiet:
			var click := sound(tube_on_sound, tube_305.global_position, -4.0, false, 5.0)
			if click:
				get_tree().create_timer(SWITCH_CLICK, false).timeout.connect(click.queue_free)
		_tube_305(0.0, glass)
		return
	sound(tube_on_sound, tube_305.global_position, -2.0, false, 5.0)
	await wait(TUBE_ON_AT)
	# It stutters on: a few flickers, then it holds.
	for flash: float in [0.06, 0.05, 0.12, 0.04, 0.2]:
		if not tube_305_on:
			return
		_tube_305(randf_range(0.5, 1.0), glass)
		await wait(flash)
		_tube_305(0.0, glass)
		await wait(flash * 0.8)
	if tube_305_on:
		_tube_305(1.0, glass)


func _tube_305(level: float, glass: MeshInstance3D) -> void:
	tube_light_305.visible = level > 0.0
	tube_light_305.light_energy = TUBE_305_ENERGY * level
	if glass == null:
		return
	if level <= 0.0:
		glass.material_override = _tube_305_glass
		return
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color(0.9, 0.95, 0.92)
	lit.emission_enabled = true
	lit.emission = Color(0.86, 1.0, 0.9)
	lit.emission_energy_multiplier = 4.0 * level
	glass.material_override = lit


## Walks it from `from` to `to` at its pace, its steps sounding. With
## `watching`, stops and answers false the moment it sees him.
func _walk_305(from: Vector3, to: Vector3, watching: bool) -> bool:
	figure.face(to)
	var length := from.distance_to(to)
	var t := 0.0
	while t * Occupant.WALK_SPEED < length:              # its limp; its feet are its own (Occupant)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		figure.global_position = from.lerp(to, minf(t * Occupant.WALK_SPEED / maxf(length, 0.001), 1.0))
		if watching and _sees_him():
			return false
	return true


## He is shut in 305's almirah.
func _hidden_305() -> bool:
	return almirah_305 != null and almirah_305.occupant == player


## It sees him: not hidden, in front of it, near enough, nothing solid between.
func _sees_him() -> bool:
	if _hidden_305():
		return false
	var eye := figure.global_position + Vector3.UP * 1.6
	var his := player.camera.global_position
	var to := his - eye
	if to.length() > SEES_305:
		return false
	var ahead := -figure.global_basis.z
	if Vector2(ahead.x, ahead.z).normalized().dot(Vector2(to.x, to.z).normalized()) < 0.2:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, his, 1)
	query.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## It has him: it shrieks and comes at him (through 305's rooms the way it
## walks them), and the screen goes black; he is back in the bedroom, the
## almirah shut, and the steps begin again.
func _caught_305() -> void:
	figure.act(Occupant.State.PURSUE)
	figure.play(&"Run")
	figure.shriek()
	Events.camera_shake_requested.emit(0.45)
	var way: Array[Vector3] = []
	var his := player.global_position
	if his.z > 0.2 and his.x > 15.2 and his.x < 20.8 and figure.global_position.z < 0.2:
		way.append(mark(&"Search305").global_position)            # in by its door
	if his.z > 4.4 and his.x > 15.2 and his.x < 20.8 and figure.global_position.z < 4.3:
		for point in WAY_IN_305.slice(0, 4):                       # through to the bedroom
			way.append(Vector3(point.x, his.y, point.y))
	var left := 7.0
	while left > 0.0:
		await get_tree().physics_frame
		var delta := get_physics_process_delta_time()
		left -= delta
		var goal := way[0] if not way.is_empty() else player.global_position
		var to := goal - figure.global_position
		to.y = 0.0
		if way.is_empty() and to.length() < 0.9:
			break
		if not way.is_empty() and to.length() < 0.2:
			way.pop_front()
			continue
		figure.face(goal)
		figure.global_position += to.normalized() * minf(RUN_305 * delta, to.length())
	deaths_305 += 1
	player.lock_input(CAUGHT_305)
	player.add_trauma(0.8)
	Events.screen_fade_requested.emit(true, 0.12)
	await wait(1.8)
	figure.vanish()
	almirah_305.reset()
	_switch_305(false, true)
	var back := mark(&"Checkpoint305")
	player.global_position = back.global_position
	player.rotation.y = back.global_rotation.y
	player.velocity = Vector3.ZERO
	Events.screen_fade_requested.emit(false, 1.0)
	player.unlock_input(CAUGHT_305)
	await wait(2.0)
	await _comes_for_him_305(false)
