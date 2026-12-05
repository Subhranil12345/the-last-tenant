class_name BasementHunt
extends InvestigationBeat
## Scenes 8 and 9, the basement (docs/investigation/02 v2).
##
##   archive   on a crate by the almirahs, Maya's box (notebook, cards by
##             flat number, a plan with flats crossed off). Looking at it puts
##             card 307 on his camcorder: Maya walking the 3rd floor's
##             corridor toward 307, filming; a bang; the camera drops; at the
##             corridor's end a woman's figure and beside her a dark one,
##             standing still. Silent. Her camcorder hangs dead on its charger
##             on the hall's north wall.
##   the hunt  when he has played the card: an almirah's doors swing open by
##             themselves. A dark shape at the hall's far end, seen through
##             the camera only; each time he raises the camera it is 3 m
##             closer. Then the emergency lamps die from the far end, it is
##             there for his eyes too, and it comes (levels/part1/chase.gd):
##             hide in an almirah or the drum. It searches two. Found: black,
##             and he is back inside the basement door (the checkpoint).
##             Not found: it goes, the lamps come back, "Is it... gone?"

@export var occupant: Occupant
@export var maya: MayaGhost
@export var apparition: Occupant
@export var chase: Chase
@export var maya_box: ExamineItem
@export var almirahs: Node3D
@export var drums: Node3D
## Building/Lights (the tubes) and Building/Emergency (the battery lamps
## that are lit once the power is out): the lamps that die from the far end.
@export var lights: Node3D
@export var emergency: Node3D
@export var lines_survived: Array[DialogueLine] = []
## Raises of the camera before it stops waiting and comes.
@export var approach_raises: int = 3
@export var approach_step: float = 3.0
@export var approach_patience: float = 14.0
@export var restart_black: float = 2.0

var card: CamcorderClip
var deaths: int = 0
var _approaching: bool = false
var _raises: int = 0
var _card_watched: float = 0.0
var _clip_light: OmniLight3D


func _ready() -> void:
	maya_box.examined.connect(_on_box, CONNECT_ONE_SHOT)
	camcorder().raised_changed.connect(_on_raised)
	camcorder().playback.shown.connect(_on_shown)
	camcorder().playback.closed.connect(_on_playback_closed)
	chase.caught.connect(_on_caught)
	chase.escaped.connect(_on_escaped)


# --- Scene 8: the archive and card 307 -------------------------------------------

func _on_box(_item: ItemData) -> void:
	flag(&"maya_archive_found")
	card = _card_307()
	camcorder().add_clip(card)
	objective("Play Maya's card")
	hint("{playback}: play the card marked 307.", 6.0)


## Her camera, walking the 3rd floor's corridor toward 307 in night mode,
## then dropped: from the floor, two figures at the far end.
func _card_307() -> CamcorderClip:
	var clip := CamcorderClip.new()
	clip.label = "CARD 307 (MAYA)"
	var t0 := 0.0
	var y := 9.0
	for i in 85:                                   # 7 s at 12 a second: walking east
		var t := i / 12.0
		var x := 6.0 + 2.0 * t
		var bob := sin(t * 11.0) * 0.025
		var pose := Transform3D(Basis.IDENTITY, Vector3(x, y + 1.5 + bob, -0.8))
		pose = pose.looking_at(Vector3(x + 5.0, y + 1.4, -0.8 + sin(t * 2.0) * 0.15))
		_sample(clip, t0 + t, pose)
	for i in range(1, 8):                          # the drop
		var w := i / 7.0
		var from := Vector3(20.0, y + 1.5, -0.8)
		var at := from.lerp(Vector3(20.6, y + 0.1, -0.7), w)
		var pose := Transform3D(Basis.IDENTITY, at).looking_at(Vector3(26.0, y + 0.6 + (1.0 - w) * 0.8, -0.8))
		pose.basis = pose.basis.rotated(pose.basis.z.normalized(), deg_to_rad(65.0) * w)
		_sample(clip, 7.0 + i / 12.0, pose)
	var lying := clip.poses[clip.poses.size() - 1]
	for i in range(1, 49):                         # 4 s on the floor
		_sample(clip, 7.6 + i / 12.0, lying)
	clip.start_clock = clip.times[0]
	clip.length = clip.times[clip.times.size() - 1]
	var bang := chase.footstep_sounds[0] if not chase.footstep_sounds.is_empty() else null
	clip.cues.append({"t": 7.0, "stream": bang, "position": Vector3(20.0, y + 1.0, -0.8), "volume_db": 4.0})
	clip.tags.append(&"card_307")
	clip.on_play = _card_on
	clip.on_stop = _card_off
	return clip


func _sample(clip: CamcorderClip, t: float, pose: Transform3D) -> void:
	clip.times.append(t)
	clip.poses.append(pose)
	clip.fovs.append(64.0)
	clip.night.append(1)


func _card_on() -> void:
	maya.appear(Vector3(26.2, 9.0, -1.05), Vector3(20.0, 9.0, -0.8))
	InvestigationBeat.show_to(maya, CameraLayers.bit(CameraLayers.TAPE))
	apparition.seen_by(Occupant.Seen.TAPE)
	apparition.appear(Vector3(26.2, 9.0, -0.5), Vector3(20.0, 9.0, -0.8))
	_clip_light = OmniLight3D.new()                # her camera's light
	_clip_light.light_energy = 1.2
	_clip_light.omni_range = 14.0
	_clip_light.light_cull_mask = CameraLayers.tape_mask(0xFFFFF)
	add_child(_clip_light)


func _card_off() -> void:
	maya.vanish()
	InvestigationBeat.show_to(maya, 1)
	apparition.vanish()
	apparition.seen_by(Occupant.Seen.EVERYONE)
	if _clip_light:
		_clip_light.queue_free()
		_clip_light = null


func _on_shown(clip: CamcorderClip, t: float) -> void:
	if clip == card:
		_card_watched += get_process_delta_time()
		if _clip_light:
			_clip_light.global_position = clip.pose_at(t).origin + Vector3.UP * 0.3


func _on_playback_closed(clip: CamcorderClip) -> void:
	if clip == card and _card_watched > 4.0 and not has(&"maya_card_played"):
		flag(&"maya_card_played")
		await wait(3.0)
		_hunt(true)


# --- Scene 9: the Occupant ---------------------------------------------------------

func _hunt(first: bool) -> void:
	if first:
		(almirahs.get_child(1) as HidingSpot).search_open()   # its doors swing open by themselves
		await wait(1.6)
	flag(&"occupant_seen")
	occupant.seen_by(Occupant.Seen.LENS)
	occupant.appear(mark(&"OccupantFar").global_position, player.global_position)
	_raises = 0
	_approaching = true
	if first:
		hint("Raise the camcorder ({camera_raise}).", 4.0)
	var waited := 0.0
	while _approaching and _raises < approach_raises and waited < approach_patience:
		await get_tree().process_frame
		waited += get_process_delta_time()
	_approaching = false
	await _lamps_die()
	occupant.seen_by(Occupant.Seen.EVERYONE)
	chase.start_marker.global_position = occupant.global_position
	flag(&"sprint_unlocked")                       # the first time he has to run
	chase.start()
	objective("Hide")
	hint("Hold {sprint} to run. Hide: an almirah or the drum ({interact}).", 6.0)


func _on_raised(raised: bool) -> void:
	if not (raised and _approaching):
		return
	_raises += 1
	var to := player.global_position - occupant.global_position
	to.y = 0.0
	if to.length() > approach_step + 2.0:
		occupant.global_position += to.normalized() * approach_step
		occupant.face(player.global_position)


func _all_lamps() -> Array[PoweredLight]:
	var all: Array[PoweredLight] = []
	for group: Node3D in [lights, emergency]:
		if group == null:
			continue
		for node: Node in group.find_children("*", "Light3D", true, false):
			if node is PoweredLight:
				all.append(node as PoweredLight)
	return all


func _basement_lamps() -> Array[PoweredLight]:
	var found: Array[PoweredLight] = []
	for light in _all_lamps():
		if light.global_position.y < -0.5 and light.is_powered:
			found.append(light)
	found.sort_custom(func(a: PoweredLight, b: PoweredLight) -> bool: return a.global_position.x > b.global_position.x)
	return found


func _lamps_die() -> void:
	for light in _basement_lamps():
		light.set_powered(false)
		await wait(0.45)


func _lamps_back() -> void:
	for light in _all_lamps():
		light.set_powered(light.should_be_lit())


func _spots() -> Array[HidingSpot]:
	var all: Array[HidingSpot] = []
	for group in [almirahs, drums]:
		for spot: Node in group.get_children():
			if spot is HidingSpot:
				all.append(spot as HidingSpot)
	return all


func _on_caught() -> void:
	deaths += 1
	player.add_trauma(0.8)
	Events.screen_fade_requested.emit(true, 0.15)
	await wait(restart_black)
	chase.stop()
	for spot in _spots():
		spot.reset()
	_lamps_back()
	var at := mark(&"Checkpoint")
	player.global_position = at.global_position
	player.rotation.y = at.global_rotation.y
	player.velocity = Vector3.ZERO
	Events.screen_fade_requested.emit(false, 1.0)
	await wait(2.0)
	_hunt(false)


func _on_escaped() -> void:
	occupant.vanish()
	_lamps_back()
	flag(StoryFlags.OCCUPANT_HUNT_SURVIVED)
	await wait(1.5)
	await say(lines_survived)
	objective("Find the generator")
