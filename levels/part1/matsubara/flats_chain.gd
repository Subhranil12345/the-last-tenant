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
##            stain spreading, drops falling, a puddle (203 opens).
##   S4 203   by the opened riser the water on the floor runs to it and climbs
##            the pipe. A knock on glass: behind the bedroom's frosted door a
##            shape stands, lit from the window behind it. The door bangs open
##            and it comes at him across the front room, stops short, and is
##            gone; out of the flat, the front door slams behind him. Three
##            knocks climb the riser through the ceiling (303 opens).
##            (It shrieks as the door bangs open; its head hangs over.)
##   S5 stair going up to the 3rd floor, a woman laughs above him, soft, then
##            out of control. At the head of the flight Maya, head down; the
##            laugh stops dead, her head comes up, her hand: "Stop!" (torn,
##            the stairwell ringing). The torch falters; she is gone.
##   S6 303   the cassette player starts by itself (its light on): a kitchen,
##            a television in another room, then his own voice from the
##            lobby, played back. Three knocks from the deck, from the wall
##            (the picture there jumps on its nail), behind him; in the
##            doorway the dark figure, its head hanging over, rattling; it
##            steps back out of sight. Wet footprints from the door, along
##            the corridor, into 305 (305 opens).
##   S7 305   407's spare key on the desk (407 opens). Footsteps at the head
##            of the stairs: "Hide". The steel almirah in the bedroom. It
##            comes along the corridor, stops at 305's door and listens; comes
##            in, to the almirah he is in, and stands at its doors, its head
##            cocked, rattling; the doors give a finger's width; it turns
##            away, out, back to the stairs, and its steps go down. "...Is it
##            gone?" If it sees him, or he is not hidden when it comes in, it
##            shrieks and comes at him: black, and he is back in the bedroom
##            as the steps begin again (M3's 305 kill, its checkpoint).

@export var figure: Occupant
@export var maya: MayaGhost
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
## S5: Maya's "Stop!" (the subtitle) and aloud (her placeholder voice).
@export var lines_stop: Array[DialogueLine] = []
@export var maya_stop: AudioStream
## S6: his own voice from the lobby, on the tape. [Placeholder: his old
## recording of "Hello?" until his Japanese line is voiced, M6.]
@export var tape_voice: AudioStream
## S7: the steel almirah in 305's bedroom he hides in.
@export var almirah_305: Almirah

## S7: its way in 305 from its door, across the front room clear of what
## stands there and through the bedroom's doorway, to the almirah (x, z).
const WAY_IN_305: Array[Vector2] = [Vector2(19.5, 1.25), Vector2(18.3, 2.25), Vector2(17.0, 3.4),
	Vector2(16.9, 4.3), Vector2(16.75, 5.6)]
## Its pace walking (m/s), and coming at him.
const WALK_305 := 1.2
const RUN_305 := 4.0
## How far it sees him from, in front of it and nothing between.
const SEES_305 := 9.0
const CAUGHT_305 := &"caught_305"

var prints: WetFootprints
## S3: the drip from 203 through 103's kitchen ceiling (made when it starts).
var drip: CeilingDrip
## S4: the water that runs to 203's riser and climbs it.
var creep: WaterCreep
## S4: the light from the bedroom's window behind the shape.
var backlight: SpotLight3D
## S6: the cassette player's light.
var deck_light: OmniLight3D
var photo_looked: bool = false
## S5: her laugh was heard before she was seen (tests).
var laughed_unseen: bool = false
## S7: how many times it has caught him in 305 (each a restart).
var deaths_305: int = 0
## S7: it stood at the almirah he was in (tests).
var stood_at_almirah: bool = false
var _stage_305_done: bool = false


func _ready() -> void:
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
		StoryFlags.MAYA_LANDING:
			_maya_on_the_landing()
		StoryFlags.ENTERED_303:
			_flat_303()
		StoryFlags.HAS_KEY_307:
			_pursuit_305()


# --- S3 ------------------------------------------------------------------------------

func _flat_103() -> void:
	await wait(3.0)
	# Something inside the bedroom's closet throws a panel against its stop.
	closet_103.rattle(2)
	caption("[A bang, inside the bedroom's closet]", 2.2)
	flag(StoryFlags.CLOSET_103_SLAMMED)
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


## The water starts coming through the kitchen ceiling: a stain, drops, a puddle.
func _drip_103() -> void:
	var at := mark(&"Drip103").global_position
	drip = CeilingDrip.new()
	drip.name = "Drip103"
	drip.drip_sound = drip_sound
	drip.ceiling = _ceiling_over(at)
	add_child(drip)
	drip.global_position = at
	drip.start()
	flag(StoryFlags.WATER_FROM_ABOVE)
	objective("Find where the water comes from")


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
	await wait(1.0)
	# The door bangs open and it screams.
	figure.shriek()
	Events.camera_shake_requested.emit(0.3)
	await frosted_203.bang_open()
	# Out through the doorway and across the front room at him. It cannot
	# catch him here: it stops short, and is gone.
	figure.act(Occupant.State.PURSUE)
	figure.play(&"Run")
	sound(steps[0] if not steps.is_empty() else null, shape.global_position, 2.0, false, 6.0)
	var out := frosted_203.global_position + Vector3(0.75, 0.0, 0.0)
	out.y = shape.global_position.y
	var through := create_tween()
	through.tween_property(figure, "global_position", out, 0.3)
	await through.finished
	var to := player.global_position - out
	to.y = 0.0
	var stop := out + to.normalized() * maxf(to.length() - 1.3, 0.4)
	stop.x = maxf(stop.x, 12.2)                 # it stays in the front room
	figure.face(player.global_position)
	var charge := create_tween()
	charge.tween_property(figure, "global_position", stop, out.distance_to(stop) / 4.2)
	await charge.finished
	await wait(0.3)
	await gone(figure, 0.8)
	_backlight_203(false)
	# Once he is out in the corridor, clear of the door's sweep (a door that
	# shuts on him is pushed open again: now he can run, he is out sooner).
	await until(func() -> bool: return player.global_position.z < -0.6 or player.global_position.y > 8.0, 15.0)
	if door_203:
		door_203.slam_shut(false)
	flag(StoryFlags.CHARGE_203_ESCAPED)
	await wait(1.4)
	for i in 3:
		sound(knock, riser + Vector3.UP * (1.0 + 1.0 * i), 0.0, false, 9.0)
		await wait(0.75)
	caption("[Three knocks, climbing the pipe through the ceiling]", 3.0)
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

func _maya_on_the_landing() -> void:
	var at := mark(&"MayaLanding").global_position
	# Above him, before anything is seen: a woman laughing, soft, then out
	# of control, the stairwell carrying it down.
	maya.global_position = at
	maya.laugh(0.0, 0.0, 2.0)
	caption("[Above him, a woman laughing]", 2.4)
	await wait(1.8)
	laughed_unseen = maya.is_laughing()
	maya.appear(at, player.global_position)
	maya.play(&"Idle")
	await until(func() -> bool: return looking_at(at + Vector3.UP * 1.4) > 0.75, 4.0)
	# He sees her: the laugh stops dead. Her hung head comes up to him; her
	# hand, palm out: "Stop!"
	maya.hush()
	maya.play(&"HeadRaise")
	await wait(1.0)
	maya.play(&"Warn")
	maya.cry(maya_stop, 4.0)
	Events.camera_shake_requested.emit(0.25)
	await say(lines_stop)
	Events.flashlight_flicker_requested.emit(0.7)
	await wait(0.3)
	maya.vanish()
	flag(StoryFlags.MAYA_LANDING_SEEN)


# --- S6 ------------------------------------------------------------------------------

func _flat_303() -> void:
	await wait(2.0)
	var deck := cassette.global_position
	_deck_light(true)
	sound(tv_murmur, deck, -6.0, false, 4.0)
	caption("[A cassette plays: a kitchen, a television in another room]", 3.5)
	await wait(3.6)
	# Then, on the tape, a voice he knows: his own, in the lobby, an hour ago.
	var played := sound(tape_voice, deck, -3.0, false, 3.0)
	if played:
		played.pitch_scale = 0.93                      # the tape runs slow
		played.attenuation_filter_cutoff_hz = 3200.0
	caption("[On the tape, his own voice, from the lobby]", 2.6)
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
	caption("[Three knocks. Behind him.]", 2.0)
	await wait(0.7)
	_deck_light(false)                                 # the tape stops
	var door := mark(&"Doorway303").global_position
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(door, player.global_position)
	figure.act(Occupant.State.MANIFEST, &"303")
	await until(func() -> bool: return looking_at(door + Vector3.UP * 1.2) > 0.75, 6.0)
	await wait(1.4)
	figure.act(Occupant.State.WITHDRAW)
	figure.play(&"Walk")
	var back := create_tween()
	back.tween_property(figure, "global_position", mark(&"PrintsCorridor303").global_position, 0.9)
	await back.finished
	figure.vanish()
	prints = WetFootprints.new()
	prints.name = "Footprints303"
	add_child(prints)
	var path: Array[Vector3] = []
	for m: StringName in [&"Prints303", &"PrintsCorridor303", &"PrintsCorridor305", &"Prints305"]:
		path.append(mark(m).global_position)
	prints.lay(path)
	flag(StoryFlags.FOOTPRINTS_FOLLOWED)
	objective("Follow the footprints")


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
	for point in WAY_IN_305:
		var next := Vector3(point.x, door.y, point.y)
		if not await _walk_305(at, next, true):
			await _caught_305()
			return
		at = next
	figure.play(&"Idle")
	figure.face(almirah_305.global_position)
	stood_at_almirah = true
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
	await _walk_305(at, head, false)
	await gone(figure, 0.5)
	# Its steps go down the stairs, fainter, and stop.
	for i in 3:
		sound(steps[i % steps.size()] if not steps.is_empty() else null,
			head + Vector3(-2.5, -1.0 - 0.7 * i, -2.5), -5.0 - 3.0 * i, false, 6.0)
		await wait(0.7)
	flag(StoryFlags.CHASE_305_SURVIVED)
	await wait(1.0)
	await say(lines_gone)
	objective("Room 407")


## Walks it from `from` to `to` at its pace, its steps sounding. With
## `watching`, stops and answers false the moment it sees him.
func _walk_305(from: Vector3, to: Vector3, watching: bool) -> bool:
	figure.face(to)
	var length := from.distance_to(to)
	var t := 0.0
	var step := 0.0
	while t * WALK_305 < length:
		await get_tree().physics_frame
		var delta := get_physics_process_delta_time()
		t += delta
		figure.global_position = from.lerp(to, minf(t * WALK_305 / maxf(length, 0.001), 1.0))
		step += delta
		if step > 0.6 and not steps.is_empty():
			step = 0.0
			sound(steps[randi() % steps.size()], figure.global_position, -3.0, false, 6.0)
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
	var back := mark(&"Checkpoint305")
	player.global_position = back.global_position
	player.rotation.y = back.global_rotation.y
	player.velocity = Vector3.ZERO
	Events.screen_fade_requested.emit(false, 1.0)
	player.unlock_input(CAUGHT_305)
	await wait(2.0)
	await _comes_for_him_305(false)
