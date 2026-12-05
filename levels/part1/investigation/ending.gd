class_name NextTenant
extends InvestigationBeat
## Scene 12, the next tenant (docs/investigation/02 v2).
##
##   the loop  GET OUT. Through the basement door he is straight in the lobby,
##             no stairs between; the register lies open with his name in it
##             ([name TBD] — FLAT 307, no date); three knocks upstairs. Out of
##             the compound gate: he is back inside, at the far end of the
##             ground floor's corridor; turning back, a tall thin dark figure
##             crosses the lit landing, stops, and goes slowly up the stairs
##             (levels/part1/stairs_sighting.gd, armed by back_inside). Out of
##             the lobby's way out: the 3rd floor's corridor, 307's door open,
##             the TV glowing. Down the stairs from there: the 3rd floor again.
##   307       the TV shows the room live from the bedroom's corner: he sits
##             on the iron cot (his camcorder sees it too; his eyes don't).
##             The seated him raises its head. Three slow knocks behind him:
##             Maya in the doorway, sorrowful; she shakes her head. "Help me."
##             She takes one step. Static. The door shuts. Dark.
##   the end   from his camcorder on the floor, still recording: the REC
##             light, the TV's static flicker, and on the cot a figure, barely
##             there. Black. Three knocks, a long pause, a fourth.
##             THE LAST TENANT — PART I — THE INVESTIGATION.

const LOCK := &"ending"

@export var register: ExamineItem
@export var tv: HauntedTV
@export var door_307: Door
@export var maya: MayaGhost
@export var seated: StandInMan
@export var end_card: CanvasLayer
@export var knocks: AudioStream
@export var knock: AudioStream
@export var lines_help: Array[DialogueLine] = []
@export_multiline var register_page: String = "The watchman's register, open at its last page.\nThe last line is new, in a hand like his own: \"[name TBD] — FLAT 307\". There is no date beside it."

enum Stage { WAITING, BASEMENT_DOOR, GATE, LOBBY_EXIT, FLAT_307, DONE }
var stage: Stage = Stage.WAITING


func _ready() -> void:
	end_card.visible = false
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == StoryFlags.ESCAPE_STARTED:
			stage = Stage.BASEMENT_DOOR)


func _physics_process(_delta: float) -> void:
	var at := player.global_position
	match stage:
		Stage.BASEMENT_DOOR:
			if at.y < -1.5 and at.x < 2.95:                 # through the basement door, onto the landing
				_arrive(&"LobbyArrive")
				_name_in_register()
				stage = Stage.GATE
		Stage.GATE:
			if at.z > 14.3 and at.y > -0.5:                 # out through the compound gate
				_arrive(&"CorridorEndArrive")
				flag(&"back_inside")                        # the tall figure, on the stairs (stairs_sighting.gd)
				stage = Stage.LOBBY_EXIT
		Stage.LOBBY_EXIT:
			# The lobby's way out (or anywhere outside the building, should he
			# have got past it).
			var doorway := at.z > 8.0 and at.z < 9.5 and at.x > 2.8 and at.x < 5.2 and absf(at.y) < 0.5
			if doorway or (at.z > 9.5 and at.y > -0.5):
				_arrive(&"ThirdFloorArrive")
				tv.set_on(true, false)
				stage = Stage.FLAT_307
		Stage.FLAT_307:
			if at.x > 21.2 and at.z > 0.3 and at.z < 4.2 and at.y > 8.5 and at.y < 10.5:
				stage = Stage.DONE
				_finale()
			elif at.y < 7.6:
				# Back down the stairs (owner, 6 Dec 2026: he walked down and out
				# to the street): at the half-landing he is on the 3rd floor
				# again. The only way on is 307.
				_arrive(&"ThirdFloorArrive")


## The building puts him somewhere else, facing the way the mark faces.
func _arrive(where: StringName) -> void:
	var m := mark(where)
	player.global_position = m.global_position + Vector3.UP * 0.02
	player.rotation.y = m.global_rotation.y
	player.velocity = Vector3.ZERO


func _name_in_register() -> void:
	var page := register.item.duplicate() as ItemData
	page.description = register_page
	register.item = page
	register.examined.connect(func(_i: ItemData) -> void: flag(&"his_name_in_register"), CONNECT_ONE_SHOT)
	await wait(1.6)
	sound(knocks, Vector3(1.5, 9.0 + 1.3, -0.8), 2.0, false, 14.0)


func _finale() -> void:
	var cot := mark(&"CotSeat")
	seated.global_transform = cot.global_transform
	seated.pose = StandInMan.Pose.SITTING
	seated.head_down = true
	seated.seen_by(CameraLayers.bit(CameraLayers.BODY) | CameraLayers.bit(CameraLayers.LENS))
	seated.visible = true
	if not tv.is_on:
		tv.set_on(true, false)
	var feed := tv.feed_camera()
	feed.global_position = Vector3(21.8, 11.2, 4.75)
	feed.look_at(cot.global_position + Vector3(0, 0.9, 0))
	feed.fov = 70.0
	tv.show_feed(12.0)
	await wait(3.5)
	seated.raise_head(2.4)
	await wait(3.0)
	var door := mark(&"MayaDoorway")
	sound(knocks, door.global_position + Vector3.UP * 1.3, 0.0, false, 6.0)
	await wait(3.2)
	maya.appear(door.global_position, player.global_position)
	maya.play(&"Idle")
	await wait(1.6)
	maya.rotation.y += 0.25                          # she shakes her head
	await wait(0.25)
	maya.rotation.y -= 0.5
	await wait(0.25)
	maya.rotation.y += 0.25
	await say(lines_help)
	var tween := create_tween()
	tween.tween_property(maya, "global_position", door.global_position + (player.global_position - door.global_position).normalized() * 0.5, 0.8)
	await tween.finished
	tv.set_on(false, false)
	door_307.slam_shut(true)
	player.lock_input(LOCK)
	Events.screen_fade_requested.emit(true, 0.2)
	maya.vanish()
	await wait(1.6)
	_last_shot()


func _last_shot() -> void:
	var cam := camcorder()
	if not cam.is_recording:
		cam.start_recording()
	seated.seen_by(1)
	var shot := Camera3D.new()
	shot.fov = 66.0
	add_child(shot)
	shot.global_transform = mark(&"FinalCamera").global_transform
	shot.look_at(mark(&"CotSeat").global_position + Vector3(0, 0.8, 0))
	shot.rotate_object_local(Vector3.FORWARD, deg_to_rad(-14.0))       # it lies on its side
	shot.current = true
	tv.set_on(true, false)                                              # static, flickering in the dark
	cam.show_viewfinder(true)
	Events.screen_fade_requested.emit(false, 1.6)
	await wait(7.0)
	Events.screen_fade_requested.emit(true, 1.2)
	await wait(1.6)
	cam.show_viewfinder(false)
	tv.set_on(false, false)
	sound(knocks, player.camera.global_position + Vector3(0, 0, -1.5), 0.0, false, 6.0)
	await wait(5.0)
	sound(knock, player.camera.global_position + Vector3(0, 0, -1.5), 0.0, false, 6.0)
	await wait(2.0)
	flag(StoryFlags.TRAPPED_IN_307)
	end_card.visible = true
