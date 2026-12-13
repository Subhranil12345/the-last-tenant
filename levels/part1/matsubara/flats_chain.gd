class_name FlatsChain
extends InvestigationBeat
## S3-S7 of Matsubara Heights: the flats on the way to 407, each sending him to
## the next with something he sees or hears (the doors open on the flags:
## Door.unlock_flag, tools/greybox/gen_building.py CHAIN_DOORS). Node names
## keep the building's numbers: 103 reads 203, 303 reads 403, 307 reads 407.
## [M1: greybox placeholders. M2 stages the scares, M3 the 305 chase.]
##
##   S3 103   a slam inside the bedroom's closet; he goes to it: empty ("It's
##            empty."). Behind him a sliding door shuts. Then water drips
##            from the kitchen ceiling: the flat above (203 opens).
##   S4 203   by the opened riser the water runs to it and climbs. A shape by
##            the far wall of the front room charges, stops short, and is
##            gone; the front door slams behind him. Three knocks climb the riser
##            through the ceiling (303 opens).
##   S5 stair on the half-landing up to the 3rd floor, Maya at the head of the
##            flight, head down; she raises a hand: stop. The torch falters;
##            she is gone.
##   S6 303   the cassette deck starts by itself: a kitchen, a television in
##            another room. Three knocks from the deck, the wall, behind him;
##            a dark figure in the doorway steps back out of sight. Wet
##            footprints from the door, along the corridor, into 305 (305 opens).
##   S7 305   407's spare key on the desk (407 opens). Footsteps at the head
##            of the stairs: the Occupant comes along the corridor; he keeps
##            out of its way; it stands at 305's door, listens, and goes on into
##            407. "...Is it gone?"

@export var figure: Occupant
@export var maya: MayaGhost
@export var cassette: ExamineItem
@export var door_203: Door
@export var knocks: AudioStream
@export var knock: AudioStream
@export var slam: AudioStream
@export var slide: AudioStream
@export var tv_murmur: AudioStream
@export var steps: Array[AudioStream] = []
@export var lines_empty: Array[DialogueLine] = []
@export var lines_gone: Array[DialogueLine] = []
## How close he must come to the closet to have opened it (S3).
@export var closet_reach: float = 1.8

var prints: WetFootprints
var _stage_305_done: bool = false


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)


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
	var closet := mark(&"Closet103").global_position
	sound(slam, closet + Vector3.UP * 1.2, 2.0, false, 6.0)
	caption("[A slam, inside the bedroom's closet]", 2.2)
	flag(StoryFlags.CLOSET_103_SLAMMED)
	var reached := await until(func() -> bool:
		return Vector2(player.global_position.x - closet.x, player.global_position.z - closet.z).length() < closet_reach, 40.0)
	if reached:
		await say(lines_empty)          # (said only where he opens it)
	await wait(1.5)
	var behind := player.global_position + player.global_basis.z * 1.6 + Vector3.UP * 1.2
	sound(slide, behind, 0.0, false, 5.0)
	caption("[Behind him, a sliding door shuts]", 2.2)
	await wait(2.5)
	var drip := mark(&"Drip103").global_position
	caption("[Water drips from the kitchen ceiling. From the flat above.]", 3.5)
	flag(StoryFlags.WATER_FROM_ABOVE)
	objective("Find where the water comes from")
	_drip_marks(drip)


## A wet patch under the drip (placeholder for the drip itself: M2).
func _drip_marks(at: Vector3) -> void:
	var patch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.55, 0.42)
	patch.mesh = plane
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.02, 0.025, 0.03, 0.55)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.05
	patch.material_override = wet
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)
	patch.global_position = at + Vector3.UP * 0.004


# --- S4 ------------------------------------------------------------------------------

func _flat_203() -> void:
	caption("[The water on the floor runs to the riser, and climbs it]", 3.0)
	await wait(2.6)
	var shape := mark(&"Shape203").global_position
	var stop := mark(&"Charge203").global_position
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(shape, player.global_position)
	await until(func() -> bool: return looking_at(figure.global_position + Vector3.UP * 1.2) > 0.7, 3.0)
	await wait(0.4)
	figure.play(&"Run")
	sound(steps[0] if not steps.is_empty() else null, shape, 2.0, false, 6.0)
	var charge := create_tween()
	charge.tween_property(figure, "global_position", stop, 1.1)
	await charge.finished
	# It cannot catch him here: it stops short, and is gone (never left
	# standing). Out of the flat, the front door slams behind him.
	await wait(0.35)
	await gone(figure, 0.8)
	await until(func() -> bool: return player.global_position.z < 0.05 or player.global_position.y > 8.0, 15.0)
	if door_203:
		door_203.slam_shut(false)
	flag(StoryFlags.CHARGE_203_ESCAPED)
	await wait(1.4)
	var riser := mark(&"Riser203").global_position
	for i in 3:
		sound(knock, riser + Vector3.UP * (1.0 + 1.0 * i), 0.0, false, 9.0)
		await wait(0.75)
	caption("[Three knocks, climbing the pipe through the ceiling]", 3.0)
	flag(StoryFlags.RISER_KNOCKS_HEARD)
	objective("Follow the knocks upstairs")


# --- S5 ------------------------------------------------------------------------------

func _maya_on_the_landing() -> void:
	var at := mark(&"MayaLanding").global_position
	maya.appear(at, player.global_position)
	maya.play(&"Idle")
	await until(func() -> bool: return looking_at(at + Vector3.UP * 1.4) > 0.75, 4.0)
	# Her hung head comes up to him; then her hand, palm out: stop.
	maya.play(&"HeadRaise")
	await wait(1.3)
	maya.play(&"Warn")
	await wait(1.6)
	Events.flashlight_flicker_requested.emit(0.7)
	await wait(0.35)
	maya.vanish()
	flag(StoryFlags.MAYA_LANDING_SEEN)


# --- S6 ------------------------------------------------------------------------------

func _flat_303() -> void:
	await wait(2.0)
	var deck := cassette.global_position
	sound(tv_murmur, deck, -6.0, false, 4.0)
	caption("[The cassette deck starts by itself: a kitchen, a television in another room]", 3.5)
	await wait(4.0)
	sound(knocks, deck, -2.0, false, 5.0)
	await wait(2.4)
	var wall := Vector3(9.25, deck.y + 0.4, deck.z - 1.6)
	sound(knocks, wall, -1.0, false, 6.0)
	await wait(2.4)
	sound(knocks, player.global_position + player.global_basis.z * 1.0 + Vector3.UP * 1.3, 0.0, false, 4.0)
	caption("[Three knocks. Behind him.]", 2.0)
	await wait(0.7)
	var door := mark(&"Doorway303").global_position
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(door, player.global_position)
	await until(func() -> bool: return looking_at(door + Vector3.UP * 1.2) > 0.75, 6.0)
	await wait(1.4)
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
	caption("[Wet footprints, from the door, along the corridor]", 3.0)
	flag(StoryFlags.FOOTPRINTS_FOLLOWED)
	objective("Follow the footprints")


# --- S7 ------------------------------------------------------------------------------

func _pursuit_305() -> void:
	if _stage_305_done:
		return
	_stage_305_done = true
	objective("Room 407")
	await wait(2.5)
	var head := mark(&"StairHead3").global_position
	var door := mark(&"Search305").global_position
	sound(steps[0] if not steps.is_empty() else null, head, 0.0, false, 10.0)
	caption("[Footsteps at the head of the stairs]", 2.2)
	await wait(1.2)
	objective("Hide")
	figure.seen_by(Occupant.Seen.EVERYONE)
	figure.appear(head, door)
	figure.play(&"Walk")
	var walk := create_tween()
	walk.tween_property(figure, "global_position", door, head.distance_to(door) / 1.3)
	var t := 0.0
	while walk.is_running():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > 0.6 and not steps.is_empty():
			t = 0.0
			sound(steps[randi() % steps.size()], figure.global_position, -3.0, false, 6.0)
	# It stands at 305's door and listens, turning its head; then on to 307.
	figure.play(&"Idle")
	figure.face(door + Vector3(0, 0, 2.0))
	await wait(3.0)
	figure.face(door + Vector3(4.0, 0, 0))
	figure.play(&"Walk")
	var away := mark(&"Withdraw307").global_position
	var go := create_tween()
	go.tween_property(figure, "global_position", away, door.distance_to(away) / 1.3)
	await go.finished
	await gone(figure, 0.5)                         # into 307
	flag(StoryFlags.CHASE_305_SURVIVED)
	await wait(1.0)
	await say(lines_gone)
	objective("Room 407")
