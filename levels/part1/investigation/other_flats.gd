class_name OtherFlats
extends InvestigationBeat
## Scene 5, the other flats, all optional (docs/investigation/02 v2).
##
##   303  the cassette player, once looked at, plays its tape: a corridor, a
##        tube buzzing, footsteps, a stop at a door, three slow knocks,
##        silence (no voice: approved 3 Dec 2026). "That's the same three
##        knocks." Then three knocks at 303's own door. Nobody is outside.
##   203  wet footprints cross the room and stop at the bedroom doorway;
##        inside the floor is dry. Through the camera they go on, to a dark
##        figure by the far wall. Lowered, nothing; raised again, nothing.
##   103  an old woman humming in the bedroom: only his recording hears it
##        (the Occupant imitating the couple who lived there).
##   305  its notebook (story/items/notebook_flat_305.tres) and its
##        too-recent signs (dressing).

@export var cassette: ExamineItem
@export var apparition: Occupant
@export var knocks: AudioStream
@export var tube_buzz: AudioStream
@export var steps: Array[AudioStream] = []
@export var humming: AudioStream
@export var lines_after_tape: Array[DialogueLine] = []
@export_group("The finds and his line on each (BIBLE)")
@export var notebook_305: ExamineItem
@export var lines_305: Array[DialogueLine] = []
@export var job_sheet_203: ExamineItem
@export var lines_203: Array[DialogueLine] = []
@export var photo_103: ExamineItem
@export var lines_103: Array[DialogueLine] = []

var _figure_shown: bool = false
var _hum_recorded: bool = false
var _in_103: float = 0.0
var _prints_lens: Array[MeshInstance3D] = []


func _ready() -> void:
	# The tape plays the first time it is looked at; the item declares that.
	cassette.flag_on_first_look = &"tape_303_played"
	cassette.examined.connect(_on_cassette, CONNECT_ONE_SHOT)
	for pair: Array in [[notebook_305, lines_305], [job_sheet_203, lines_203], [photo_103, lines_103]]:
		if pair[0]:
			(pair[0] as ExamineItem).examined.connect(_after_look.bind(pair[1]), CONNECT_ONE_SHOT)
	_lay_prints()
	camcorder().raised_changed.connect(_on_raised)


func _process(delta: float) -> void:
	# 103's humming, for the tape: two seconds recording inside the flat.
	if _hum_recorded or not camcorder().is_recording:
		return
	var at := player.global_position
	if at.x > 9.2 and at.x < 15.2 and at.z > 0.2 and at.z < 8.2 and at.y > 2.5 and at.y < 5.5:
		_in_103 += delta
		if _in_103 > 2.0:
			_hum_recorded = true
			sound(humming, mark(&"Hum103").global_position, -6.0, true)
			flag(&"hum_103_recorded")


func _after_look(_item: ItemData, lines: Array[DialogueLine]) -> void:
	await say(lines)


func _on_cassette(_item: ItemData) -> void:
	var at := player.camera.global_position + player.camera.global_basis * Vector3(0.1, -0.2, -0.4)
	caption("[The tape: a quiet corridor. A tube light, buzzing.]", 3.2)
	sound(tube_buzz, at, -10.0, false, 2.0)
	await wait(3.4)
	caption("[Footsteps. They stop at a door.]", 3.0)
	for i in 4:
		if not steps.is_empty():
			sound(steps[i % steps.size()], at, -6.0, false, 2.0)
		await wait(0.7)
	await wait(0.6)
	sound(knocks, at, -4.0, false, 2.0)
	caption("[Three slow knocks. Then silence.]", 3.4)
	await wait(4.2)
	await say(lines_after_tape)
	await wait(1.0)
	sound(knocks, mark(&"Knock303").global_position, 0.0, false, 6.0)


## 203's footprints: to the bedroom doorway for everyone, then on, for the
## lens only, to where the figure stands.
func _lay_prints() -> void:
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.05, 0.05, 0.05, 0.85)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.08
	var a := mark(&"PrintsFrom").global_position
	var b := mark(&"PrintsDoor").global_position
	var c := mark(&"PrintsEnd").global_position
	_walk_prints(a, b, wet, 1, null)
	_walk_prints(b, c, wet, CameraLayers.bit(CameraLayers.LENS), _prints_lens)


func _walk_prints(from: Vector3, to: Vector3, material: Material, layers: int, keep) -> void:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var steps_n := int(flat.length() / 0.36)
	var side := flat.normalized().cross(Vector3.UP)
	for i in steps_n:
		var at := from + flat * (float(i) / maxf(steps_n, 1)) + side * (0.09 if i % 2 == 0 else -0.09)
		var mesh := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.1, 0.25)
		mesh.mesh = plane
		mesh.material_override = material
		mesh.layers = layers
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
		mesh.global_position = Vector3(at.x, from.y + 0.004, at.z)
		mesh.rotation.y = atan2(-flat.x, -flat.z)
		if keep != null:
			(keep as Array).append(mesh)


## The figure in 203's bedroom: the first time he raises the camera in there.
func _on_raised(raised: bool) -> void:
	var at := player.global_position
	var in_bedroom := at.x > 9.2 and at.x < 12.0 and at.z > 4.2 and at.z < 8.2 and at.y > 5.5 and at.y < 8.5
	# (Not while the figure is standing in 307's bedroom for his unreviewed tape.)
	var free := has(&"footage_reviewed_307") or not has(&"entered_307")
	if raised and in_bedroom and not _figure_shown and free:
		_figure_shown = true
		var spot := mark(&"PrintsFigure").global_position
		apparition.seen_by(Occupant.Seen.LENS)
		apparition.appear(spot, at)
		flag(&"footprint_figure_seen")
	elif not raised and _figure_shown and apparition.visible and apparition.seen == Occupant.Seen.LENS:
		apparition.vanish()
		apparition.seen_by(Occupant.Seen.EVERYONE)
