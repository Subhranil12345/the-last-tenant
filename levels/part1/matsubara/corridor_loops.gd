class_name CorridorLoops
extends InvestigationBeat
## Revisit the same real stretch on each floor. The first pass is the reference;
## walk on if nothing changed, or retrace the stretch if something did.

enum Phase { IDLE, LEARN, COMPARE, FADING }

const LOCK := &"corridor_loop"
const STARTS: Array[StringName] = [StoryFlags.CARETAKER_LOG_READ, StoryFlags.LIFT_FIGURE_SEEN,
	StoryFlags.WATER_FROM_ABOVE, StoryFlags.CHASE_305_SURVIVED]
const CLEARED: Array[StringName] = [StoryFlags.CORRIDOR_1_CLEAR, StoryFlags.CORRIDOR_2_CLEAR,
	StoryFlags.CORRIDOR_3_CLEAR, StoryFlags.CORRIDOR_4_CLEAR]
const STRETCH: Array[Vector2] = [Vector2(9.4, 16.5), Vector2(4.7, 12.1), Vector2(4.1, 8.55), Vector2(20.25, 24.5)]
const CLUES: Array[String] = ["door numbers", "family photograph", "first tube light", "mannequin"]

@export var signs: Node3D
@export var portrait: FramedPhoto
@export var tube: PoweredLight
@export var mannequin: Mannequin

var phase := Phase.IDLE
var _floor := -1
var _numbers: Array[Label3D] = []
var _tilt: float
var _facing: float
var _changed: Array[bool] = [true, true, false, false]
var _variant: int


func _ready() -> void:
	_changed.shuffle()
	for sign: Label3D in signs.find_children("*", "Label3D", false, false):
		if sign.text in ["103", "104"]:
			_numbers.append(sign)
	_tilt = portrait.rotation.z


func _physics_process(_delta: float) -> void:
	if phase == Phase.FADING or player.is_input_locked() or has(StoryFlags.TV_307_SEEN) or has(StoryFlags.POWER_OUT):
		return
	var at := player.global_position
	var storey := roundi(at.y / 3.0)
	if storey < 0 or storey >= STRETCH.size() or absf(at.y - storey * 3.0) > 0.35 or at.z < -1.65 or at.z > 0.05:
		return
	var ends := STRETCH[storey]
	if phase == Phase.IDLE:
		if not has(STARTS[storey]) or has(CLEARED[storey]) or at.x < ends.x or at.x > ends.y:
			return
		_floor = storey
		_variant = randi_range(0, 1)
		if _floor == 3:
			mannequin.set_process(false)
			_facing = mannequin.figure.rotation.y
		phase = Phase.LEARN
		hint("%dF   Remember the %s as you walk through." % [_floor + 1, CLUES[_floor]], 6.0)
		return
	if _floor != storey:
		return
	if phase == Phase.LEARN:
		if at.x >= ends.y:
			_repeat(false)
		elif at.x < ends.x - 0.3:
			_release()
	elif at.x >= ends.y or at.x <= ends.x:
		var turned_back := at.x <= ends.x
		if turned_back == _changed[_floor]:
			_finish(turned_back)
		else:
			_repeat(true)


func _repeat(wrong: bool) -> void:
	await _blackout()
	_apply_change(_changed[_floor])
	_place(STRETCH[_floor].x + 0.65)
	_return_control()
	phase = Phase.COMPARE
	var prefix := "Try again. " if wrong else "Back here again. "
	hint(prefix + "Check the %s.\nChanged: turn back.   Unchanged: keep going." % CLUES[_floor], 12.0)


func _finish(turned_back: bool) -> void:
	if turned_back:
		await _blackout()
		_apply_change(false)
		_place(STRETCH[_floor].y)
		_return_control()
	flag(CLEARED[_floor])
	hint("%dF   The passage is clear." % [_floor + 1], 2.5)
	_release()


func _release() -> void:
	if _floor == 3:
		mannequin.set_process(true)
	phase = Phase.IDLE
	_floor = -1


func _blackout() -> void:
	phase = Phase.FADING
	player.lock_input(LOCK)
	player.velocity = Vector3.ZERO
	Events.screen_fade_requested.emit(true, 0.25)
	await wait(0.35)


func _place(x: float) -> void:
	player.global_position = Vector3(x, 3.0 * _floor + 0.02, -0.8)
	player.rotation.y = -PI / 2.0
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO


func _return_control() -> void:
	Events.screen_fade_requested.emit(false, 0.35)
	player.unlock_input(LOCK)


func _apply_change(changed: bool) -> void:
	match _floor:
		0:
			for label in _numbers:
				label.text = ("407" if _variant == 0 else "404") if changed else ("103" if label.position.z > -0.8 else "104")
		1:
			portrait.rotation.z = _tilt + ((PI if _variant == 0 else PI / 2.0) if changed else 0.0)
		2:
			if not changed:
				tube.go_normal()
				tube.set_powered(tube.should_be_lit())
			elif _variant == 0:
				if not tube.is_red:
					tube.go_red()
			else:
				tube.set_powered(false)
		3:
			mannequin.set_empty_stand(changed and _variant == 0)
			mannequin.figure.rotation.y = _facing + (PI if changed and _variant == 1 else 0.0)
