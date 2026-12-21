class_name StairsUp
extends InvestigationBeat
## The way up to the 3rd floor (it reads 4F) is not given (owner, 18 Dec 2026:
## "there should be some blockade to get up to 4th floor some psychological
## puzzle ... when the user thinks or works on the puzzle when they least
## expect they get jumpscared"). After Maya's "Stop!" (S5) the stairs will
## not take him up: at the top of the flight he is on the floor he left, its
## sign reading 3F again (the building's 2nd floor). Behind one of that
## floor's shut doors something knocks. He finds it by ear and knocks back
## (Door.answers_knocks: while he searches every shut door on the floor says
## "Knock"). A knock on the wrong door quiets it for a while. Looking down the
## corridor as he searches, Maya comes at him out of the dark, screaming, and
## is gone: the scare he does not expect while his mind is on the doors. The
## right door answers him, three knocks and a fourth; a silence; then
## something throws itself against it from inside, again and again, and stops.
## The stairs go up.
##
## Node names keep the building's numbers: Door_205 reads 305.

## The lamps that blink as the building moves him (Building/Lights).
@export var lights: Node3D
@export var maya: MayaGhost
## Building/Doors.
@export var doors: Node3D
## One knock on a door.
@export var knock: AudioStream
## A body thrown against a door.
@export var pound: AudioStream
## Its scream, behind the door.
@export var shriek: AudioStream
## The door that knocks.
@export var knocking_door: StringName = &"Door_205"
## The floor's shut doors: each says "Knock" while he searches.
@export var floor_doors: Array[StringName] = [&"Door_201", &"Door_202", &"Door_204", &"Door_205",
	&"Door_206", &"Door_207", &"Door_208"]
## Seconds between its knockings.
@export var knock_every: float = 4.5
## Seconds it is quiet after a knock on the wrong door.
@export var quiet_after_wrong: float = 6.0
## His word, the first time the stairs put him back ("...Third floor?"). It
## replaced a caption that told the player what had happened (a cold
## playtest, 18 Dec 2026: captions describe sound, never narrate).
@export var lines_loop: Array[DialogueLine] = []

## Armed by S5 (Maya on the stairs), until he has answered the knocking.
var armed: bool = false
var loops: int = 0
var solved: bool = false
var searching: bool = false
var lunged: bool = false
var wrong_knocks: int = 0
## How many times the knocking door has knocked (tests).
var knockings: int = 0
## How many blows it struck the door with (tests).
var blows: int = 0
var _quiet: float = 0.0
var _searched: float = 0.0
var _jumping: bool = false


func _ready() -> void:
	# Armed by S5, once S4 has really played (a test that only opens the chain's
	# doors sets riser_knocks_heard, and its walk up the stairs must not loop).
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.MAYA_LANDING and GameState.has_flag(StoryFlags.CHARGE_203_ESCAPED):
			armed = true)


func _physics_process(delta: float) -> void:
	if player == null or _jumping:
		return
	var at := player.global_position
	if searching:
		_searched += delta
		_quiet = maxf(_quiet - delta, 0.0)
		# While his mind is on the doors: Maya, out of the dark ahead of him.
		if not lunged and at.y > 5.5 and at.y < 6.6 and at.x > 8.5 and (_searched > 7.0 or wrong_knocks > 0) \
				and looking_at(at + Vector3(6.0, 1.4, 0.0)) > 0.8:
			_lunge()
	if armed and not solved and has(StoryFlags.MAYA_LANDING_SEEN):
		# The top of flight B, from the 2nd floor up to the 3rd (it reads 4F).
		if at.y > 8.55 and at.y < 9.4 and at.x > 1.5 and at.x < 3.1 and at.z > -2.5 and at.z < -0.9:
			_loop()


## The building puts him back on the floor he left: his torch and the lamps
## round him blink, and he is a storey lower, walking on as he was.
func _loop() -> void:
	_jumping = true
	loops += 1
	var near: Array[PoweredLight] = []
	if lights:
		for node: Node in lights.find_children("*", "Light3D", true, false):
			var lamp := node as PoweredLight
			if lamp and lamp.is_powered and lamp.global_position.distance_to(player.global_position) < 9.0:
				near.append(lamp)
	var torch := player.flashlight.is_on
	for lamp in near:
		lamp.set_powered(false)
	if torch:
		player.flashlight.set_on(false, false)
	await wait(0.18)
	player.global_position += Vector3(0.0, -3.0, 0.0)
	await wait(0.22)
	for lamp in near:
		lamp.set_powered(lamp.should_be_lit())
	if torch:
		player.flashlight.set_on(true, false)
		player.flashlight.flicker(0.5)
	_jumping = false
	if loops == 1:
		flag(StoryFlags.STAIRS_WONT_GO_UP)
		say(lines_loop)
		objective("Find a way up")
		await wait(2.5)
		_search()


## Something knocks behind one of the floor's doors, every few seconds, until
## he answers it.
func _search() -> void:
	searching = true
	for door_name in floor_doors:
		var door := doors.get_node_or_null(String(door_name)) as Door
		if door:
			door.knock_sound = knock
			door.answers_knocks = true
			door.knocked.connect(_on_knocked.bind(door))
	caption("[Knocking, behind one of these doors]", 3.5)
	var door := doors.get_node(String(knocking_door)) as Door
	while searching:
		if _quiet <= 0.0:
			knockings += 1
			_knock_from(door, 3, -1.0)
		await wait(knock_every)


## Where a sound behind `door` comes from: inside, at a man's height.
func _inside(door: Door) -> Vector3:
	var at := door.panel.global_position
	var into := Vector3(0.0, 0.0, 0.6 if at.z > -0.8 else -0.6)      # the south row's flats lie south
	return Vector3(at.x, door.global_position.y + 1.3, at.z) + into


func _knock_from(door: Door, times: int, volume_db: float) -> void:
	for i in times:
		sound(knock, _inside(door), volume_db, false, 5.0)
		await wait(0.42)


func _on_knocked(door: Door) -> void:
	if not searching:
		return
	if door.name != knocking_door:
		wrong_knocks += 1
		_quiet = quiet_after_wrong
		return
	searching = false
	await wait(1.0)
	# It answers: three, and a fourth.
	await _knock_from(door, 3, 0.0)
	await wait(0.5)
	sound(knock, _inside(door), 3.0, false, 6.0)
	await wait(2.4)
	# Then it throws itself against the door, again and again.
	sound(shriek, _inside(door), -8.0, false, 6.0)
	var head := Node3D.new()
	head.name = "DoorHead"
	add_child(head)
	head.global_position = Vector3(door.panel.global_position.x, door.global_position.y + 2.05,
		door.panel.global_position.z + (-0.12 if door.panel.global_position.z > -0.8 else 0.12))
	for i in 4:
		blows += 1
		door.batter(pound)
		Events.camera_shake_requested.emit(0.5 - i * 0.08)
		DustPuff.burst(head, Vector3.ZERO, 0.8, 48 if i == 0 else 24)
		await wait(0.34 + i * 0.06)
	await wait(1.6)
	for door_name in floor_doors:
		var each := doors.get_node_or_null(String(door_name)) as Door
		if each:
			each.answers_knocks = false
	solved = true
	flag(StoryFlags.STAIRS_FREED)
	caption("[Silence]", 2.5)
	objective("Go upstairs")
	await wait(8.0)
	head.queue_free()


## Maya, out of the dark ahead of him, screaming, at his face; black for a
## breath; gone.
func _lunge() -> void:
	lunged = true
	var from := player.global_position + Vector3(4.0, 0.0, 0.0)
	from.z = clampf(player.global_position.z, -1.3, -0.3)                 # in the corridor's width
	maya.pounce(from, player.camera, 0.42)
	await maya.reached
	Events.camera_shake_requested.emit(0.7)
	player.add_trauma(0.5)
	Events.screen_fade_requested.emit(true, 0.04)
	await wait(0.3)
	maya.vanish()
	Events.screen_fade_requested.emit(false, 0.5)
	flag(StoryFlags.MAYA_LUNGED)
