class_name MayaOnStairs
extends InvestigationBeat
## Scene 6, Maya's apparition (docs/investigation/02 v2). Going down past the
## 2nd floor's landing once he has reviewed his 307 footage: slow footsteps
## above; on the half-landing above him a woman in off-white, her hair over
## her face, seen by his eyes and the camera alike. She stands, then looks
## down the stairs (a door opens below), back at him, and is gone. From below,
## his own "Hello?", played back (the Occupant has his recording), and for a
## moment, through the camera, a figure in his clothes at the foot of the
## flight. No line. Then the drawer downstairs stands open
## (maya_apparition_seen; props/decor/drawer_cabinet.gd).
## [PLACEHOLDER: her raised hand and the pointing wait for phase 3's
## animations; the tape's copy of her, two steps closer, is not built.]

@export var maya: MayaGhost
## His body's stand-in, as his double (lens only, for a moment).
@export var double: StandInMan
@export var steps: Array[AudioStream] = []
@export var door_open: AudioStream
## His own "Hello?" from the lobby (its recording is played back).
@export var his_hello: DialogueLine


func _ready() -> void:
	GameState.flag_changed.connect(func(name: StringName, value: bool) -> void:
		if value and name == &"maya_on_stairs":
			_apparition())


func _apparition() -> void:
	var at := mark(&"MayaStairs").global_position
	for i in 2:
		if not steps.is_empty():
			sound(steps[i % steps.size()], at + Vector3.UP * 0.1, -2.0, false, 5.0)
		await wait(0.9)
	maya.appear(at, player.global_position)
	maya.play(&"Idle")
	await wait(3.2)
	var below := mark(&"DoorBelow").global_position
	sound(door_open, below, 0.0, false, 8.0)
	await wait(0.4)
	maya.face(below)
	await wait(1.1)
	maya.face(player.global_position)
	await wait(0.8)
	maya.vanish()
	flag(StoryFlags.MAYA_APPARITION_SEEN)
	await wait(1.4)
	var foot := mark(&"DoubleStairsFoot")
	var voice := sound(his_hello.get_audio() if his_hello else null, foot.global_position + Vector3.UP * 1.5, -3.0, false, 7.0)
	if voice:
		voice.pitch_scale = 0.94
	double.global_transform = foot.global_transform
	double.seen_by(CameraLayers.bit(CameraLayers.LENS))
	double.visible = true
	await wait(0.6)
	double.visible = false
	objective("Find out who lived in 307")
