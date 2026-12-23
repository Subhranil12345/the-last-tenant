class_name Occupant
extends MayaGhost
## The Occupant (story bible v1.0 section 2.2; docs/investigation/02 v2): a
## dark, faceless human shape that imitates whoever lived here. It never
## speaks. Pale is Maya, dark is the Occupant.
##
## Its figure is its own (tools/blender/build_occupant.py, 10 Dec 2026; it was
## Maya's model drawn near black until then): a thin, faceless human shape,
## drawn in assets/shaders/occupant.gdshader (near black, light-absorbing, its
## edge crawling). Scene 12's tall figure is this script on its own model
## (props/occupant/tall_figure.tscn), whose plain material `darken` turns to
## the silhouette colour.
##
## Who can see it is a layer choice (CameraLayers): everyone, the lens only
## (seen through the camcorder, recorded), or the tape only (in playback).
##
## What it is doing is its State (the Japanese conversion, M2): each beat says
## which, in which encounter, and the history is what the tests assert.

## The dark it is drawn in.
const SILHOUETTE := Color(0.012, 0.012, 0.015)

enum Seen { EVERYONE, LENS, TAPE }

## Something of its came down, heard where it is: how hard, 0..1.
signal came_down(weight: float)

## Draw every surface in SILHOUETTE (a model with ordinary materials). Off
## for a model already in the Occupant's own material.
@export var darken: bool = true

@export_group("Character")
## Its scream as it comes at him (203's charge, 407's lunge, a catch). It has
## no words; this is the only sound it makes with a throat besides its breath.
## [Placeholder: tools/audio/gen_ghost_voices.py.]
@export var shriek_sound: AudioStream
## Its breath: a wet, clicking rattle, heard when it shows itself close or
## searches, every few seconds. [Placeholder: tools/audio/gen_ghost_voices.py.]
@export var rattle_sound: AudioStream
## Water drips off its hands and hem while it is in sight (the water that
## comes down through the building, and the wet footprints, are its).
@export var drips: bool = true
## Its head held over at a wrong angle and jerking (HeadTilt), by state.
@export var head_lean: bool = true
## Drawn out longer than a person: its arms, fingers and neck (Elongate;
## owner, 18 Dec 2026: "the black ghost should look menacing").
@export var elongated: bool = true
## Wet through (its clothes soaked dark and slick) and smoke rising off its
## outline (a second pass on every surface: SMOKE).
@export var menace: bool = true
## Its Walk is the limp (its own model's; the tall figure walks upright).
@export var limps: bool = true
## Its good foot coming down, once a step of its limp (Walk).
@export var footfall_sound: AudioStream = preload("res://assets/audio/sfx/occupant_footfall.wav")
## Its stiff leg dragged up after it, scraping, once a step.
@export var drag_sound: AudioStream = preload("res://assets/audio/sfx/occupant_drag.wav")

## After him, it breathes: heard from where it is, so it is at his neck when it is.
@export var breath_sound: AudioStream = preload("res://assets/audio/sfx/occupant_breath_loop.wav")
## Down onto its hands and knees, or up off them.
@export var folds_sound: AudioStream = preload("res://assets/audio/sfx/occupant_folds.wav")

## How it holds its head in each state (HeadTilt: nod, turn, roll; radians).
## Shown close it hangs its head right over toward a shoulder; searching it
## cocks it, listening, and turns it from side to side; coming at him it
## drops it forward.
const HEAD := {
	State.HIDDEN: Vector3.ZERO,
	State.OBSERVE: Vector3(0.1, 0.0, 0.42),
	State.MANIFEST: Vector3(0.18, 0.1, 0.8),
	State.WITHDRAW: Vector3(0.05, 0.0, 0.3),
	State.PURSUE: Vector3(0.38, 0.0, 0.22),
	State.STALK: Vector3(0.12, 0.0, 0.34),
	State.SEARCH: Vector3(0.06, 0.0, 0.55),
}
## Seconds between its rattles while it is close or searching.
const RATTLE_EVERY := Vector2(3.0, 5.5)

## It limps (owner, 21 Dec 2026: "it should walk sluggishly ... drag one of
## its legs ... walk in a creepy manner"): its Walk is a lurching step of the
## good leg and the stiff right one hauled up after it on its toes
## (tools/blender/mh_gait.py). Moved at this pace (m/s) while Walk plays, its
## planted foot stays put on the floor: mh_gait.LIMP_SPEED, change both.
const WALK_SPEED := 0.636
## Where in a Walk cycle (0..1) its good foot comes down, and its bad one
## starts to drag (mh_gait.py STEP[1], DRAG[0]).
const LIMP_FOOTFALL := 0.3
const LIMP_DRAG := 0.45

## Its Run is that limp thrown forward, its Crawl fits an air duct (mh_gait.py
## RUN_SPEED, CRAWL_SPEED: change both). Owner, 23 Dec 2026: "the footsteps of the
## ghost does not go well it does not crawl if i crawl through the wrong vent make it
## crawl". However fast it is moved, the clip is played to match (_keep_pace), so a
## planted foot stays planted and its steps are heard as they land.
const RUN_SPEED := 3.0
const CRAWL_SPEED := 0.9
const GAITS := {&"Run": RUN_SPEED, &"Crawl": CRAWL_SPEED}
const PACE := Vector2(0.4, 1.75)
## What comes down where in a cycle (0..1): which takes, how loud (dB), how heavy.
## Run: the good foot, the bad one, late and scuffing. Crawl: a hand and the far
## knee, the other hand, and the stiff leg hauled along the metal.
const LANDINGS := {
	&"Run": [[0.0, &"it_run", 5.0, 1.0], [0.56, &"it_scuff", 4.0, 0.0], [0.6, &"it_run", -2.0, 0.55]],
	&"Crawl": [[0.0, &"it_crawl", 3.0, 0.8], [0.3, &"it_claw", -3.0, 0.0], [0.5, &"it_crawl", 1.0, 0.7],
		[0.56, &"it_crawl", 5.0, 1.0], [0.86, &"it_claw", -6.0, 0.0]],
}
const STEPS_FOLDER := "res://assets/audio/sfx/steps/"
## In a duct its neck is already craned up at him; its head only hangs over.
const CRAWL_HEAD := Vector3(-0.05, 0.0, 0.5)

const SMOKE := preload("res://assets/shaders/occupant_smoke.gdshader")
const SMOKE_DENSITY := 0.85
## Its clothes' wetness and sheen (people_cloth.gdshader) when menace is on.
const SOAKED := 0.6
const SOAKED_SPECULAR := 0.16

var seen: Seen = Seen.EVERYONE
## Its limbs drawn out (null without a skeleton or with elongated off).
var stretch: Elongate
## The smoke pass on its surfaces (null with menace off).
var smoke: ShaderMaterial
## The lean on its neck (null without a skeleton or with head_lean off).
var head: HeadTilt
## How many times it has screamed and rattled (tests).
var shrieks: int = 0
var rattles: int = 0
## Its limp's footfalls and drags heard (tests).
var footfalls: int = 0
var drags: int = 0
## Its feet (the limp's sounds), apart from its throat (_voice).
var _feet: AudioStreamPlayer3D
var _walk_phase: float = -1.0
## Its run's and crawl's steps heard (tests), by the gait.
var landed: Dictionary[StringName, int] = {&"Run": 0, &"Crawl": 0}
var _tread: AudioStreamPlayer3D
var _breath: AudioStreamPlayer3D
var _gait_phase: float = -1.0
var _was_at: Vector3
var _pace: float = 0.0
static var _takes: Dictionary[StringName, Array] = {}
const Crawler := preload("res://props/occupant/maya_crawl.gd")
var crawler: Crawler
var _upright: AnimationPlayer
var _anim: AnimationPlayer
var _drip: CPUParticles3D
var _until_rattle: float = 1.5
var _search_time: float = 0.0


func _ready() -> void:
	super._ready()
	for anim: AnimationPlayer in find_children("*", "AnimationPlayer", true, false):
		_anim = anim
		break
	_dress_character()
	if darken:
		_darken()
	if menace:
		_soak_and_smoke()


func _darken() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var own := mesh.get_active_material(i)
			var dark: BaseMaterial3D = (own as BaseMaterial3D).duplicate() if own is BaseMaterial3D else StandardMaterial3D.new()
			dark.albedo_color = SILHOUETTE
			dark.metallic = 0.0
			dark.metallic_specular = 0.0
			dark.roughness = 1.0
			dark.emission_enabled = false
			dark.rim_enabled = false
			dark.normal_enabled = false
			mesh.set_surface_override_material(i, dark)


## Wet through and smoking: every surface its own copy, clothes soaked
## (people_cloth's wet), and the smoke drawn over each (SMOKE).
func _soak_and_smoke() -> void:
	smoke = ShaderMaterial.new()
	smoke.shader = SMOKE
	smoke.set_shader_parameter(&"density", SMOKE_DENSITY)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var own := mesh.get_active_material(i)
			if own == null:
				continue
			var soaked := own.duplicate() as Material
			var cloth := soaked as ShaderMaterial
			if cloth and cloth.shader and cloth.shader.resource_path.ends_with("people_cloth.gdshader"):
				cloth.set_shader_parameter(&"wet", SOAKED)
				cloth.set_shader_parameter(&"specular_amount", SOAKED_SPECULAR)
			soaked.next_pass = smoke
			mesh.set_surface_override_material(i, soaked)


## Who sees it from now on. Seen only through a camera, it casts no shadow
## (a shadow map is drawn for every camera).
func seen_by(who: Seen) -> void:
	seen = who
	var layers := 1
	match who:
		Seen.LENS:
			layers = CameraLayers.bit(CameraLayers.LENS)
		Seen.TAPE:
			layers = CameraLayers.bit(CameraLayers.TAPE)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.layers = layers
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if who == Seen.EVERYONE \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- What it is doing (the Japanese conversion, M2) -----------------------------------
# The plan's state machine (proposal doc, "Occupant states"): one per
# encounter, named, logged, so a test can say what it did and in what order.
# Every beat that moves it says which state it is in; vanish() is HIDDEN.

## HIDDEN: nowhere. OBSERVE: seen at a distance, doing nothing to him (the
## window, the yard, the corridor's end). MANIFEST: shown to him, close, and
## holding. WITHDRAW: going away (into the lift, back out of a doorway).
## PURSUE: coming at him. STALK: about, unseen or at a distance, closing.
## SEARCH: looking for him where he hid.
enum State { HIDDEN, OBSERVE, MANIFEST, WITHDRAW, PURSUE, STALK, SEARCH }

signal state_changed(encounter: StringName, state: State)

var state: State = State.HIDDEN
## The encounter it is in (the plan's table: street, gate, lobby, 203, 303,
## 305, 407, basement, way_out).
var encounter: StringName = &""
## Every change, in order: {"encounter", "state", "msec", "order"}; "order"
## counts across every figure, so changes in the same millisecond still sort.
var history: Array[Dictionary] = []
static var _changes: int = 0


## It is now doing `new_state` (in `at_encounter`, if given: the encounter
## carries over otherwise). A change is logged once.
func act(new_state: State, at_encounter: StringName = &"") -> void:
	if at_encounter != &"":
		encounter = at_encounter
	if new_state == state and (at_encounter == &"" or history.is_empty() or history.back()["encounter"] == encounter):
		return
	state = new_state
	_changes += 1
	history.append({"encounter": encounter, "state": new_state, "msec": Time.get_ticks_msec(), "order": _changes})
	if head:
		head.target = HEAD[new_state]
		head.twitching = new_state == State.MANIFEST or new_state == State.SEARCH or new_state == State.OBSERVE
		_search_time = 0.0
	if new_state == State.MANIFEST or new_state == State.SEARCH:
		_until_rattle = randf_range(0.6, 1.6)            # soon after it shows itself
	state_changed.emit(encounter, new_state)


func appear(at: Vector3, point: Vector3) -> void:
	super.appear(at, point)
	_was_at = at                                         # put there, not walked there


func crawl_as_maya() -> void:
	if not crawler:
		crawler = Crawler.new()
		crawler.build(self, _anim.get_animation(&"Crawl"))
		_upright = _anim
	if _anim == crawler.anim and _anim.is_playing():
		return
	_upright.stop()
	$Figure.visible = false
	crawler.figure.visible = true
	_anim = crawler.anim
	go(&"Crawl", 0.0)
	_anim.advance(0.0)


func _restore_figure() -> void:
	if crawler and _anim == crawler.anim:
		crawler.anim.stop()
		crawler.figure.visible = false
		$Figure.visible = true
		_anim = _upright
		_breath.position.y = 1.5
		_gait_phase = -1.0


func play(animation: StringName, speed: float = 1.0, from: float = 0.0) -> void:
	_restore_figure()
	super.play(animation, speed, from)


func vanish() -> void:
	_restore_figure()
	super.vanish()
	act(State.HIDDEN)
	_breath.stop()
	if _anim:
		_anim.speed_scale = 1.0
	if _voice and _voice.playing and _voice.stream == rattle_sound:
		_voice.stop()


# --- Its character (owner, 18 Dec 2026: "make its character better") ----------------

## Screams: coming at him.
func shriek() -> void:
	if shriek_sound == null:
		return
	shrieks += 1
	_voice.stream = shriek_sound
	# In the shaft it screams at arm's length over the racing heart and breath.
	_voice.volume_db = -3.0 if is_crawling() else 4.0
	_voice.pitch_scale = randf_range(0.94, 1.04)
	_voice.play()


## Its breath, once: unless it is screaming.
func rattle() -> void:
	if rattle_sound == null or (_voice.playing and _voice.stream == shriek_sound):
		return
	rattles += 1
	_until_rattle = randf_range(RATTLE_EVERY.x, RATTLE_EVERY.y)
	_voice.stream = rattle_sound
	_voice.volume_db = 6.0                              # the take is quiet (sfx_script.json occupant_rattle)
	_voice.pitch_scale = randf_range(0.9, 1.08)
	_voice.play()


func _dress_character() -> void:
	if elongated:
		var skeletons := find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			stretch = Elongate.new()
			stretch.name = "Elongate"
			(skeletons[0] as Skeleton3D).add_child(stretch)        # before HeadTilt: the lean goes on top
	if head_lean:
		var skeleton := find_children("*", "Skeleton3D", true, false)
		if not skeleton.is_empty():
			head = HeadTilt.new()
			head.name = "HeadTilt"
			head.frame = self
			(skeleton[0] as Skeleton3D).add_child(head)
	_feet = AudioStreamPlayer3D.new()
	_feet.name = "Feet"
	_feet.bus = &"SFX"
	_feet.unit_size = 5.0
	_feet.max_polyphony = 2
	_feet.position = Vector3(0.0, 0.1, 0.0)
	add_child(_feet)
	_tread = AudioStreamPlayer3D.new()
	_tread.name = "Tread"
	_tread.bus = &"SFX"
	_tread.unit_size = 6.0
	_tread.max_db = 6.0
	_tread.max_distance = 45.0
	_tread.max_polyphony = 5
	add_child(_tread)
	_breath = AudioStreamPlayer3D.new()
	_breath.name = "Breath"
	_breath.bus = &"SFX"
	_breath.unit_size = 2.2
	_breath.max_db = 6.0
	_breath.max_distance = 16.0
	_breath.stream = breath_sound
	_breath.volume_db = 8.0                             # the take is quiet
	_breath.position = Vector3(0.0, 1.5, -0.2)
	add_child(_breath)
	if drips:
		_drip = CPUParticles3D.new()
		_drip.name = "Drips"
		_drip.amount = 18
		_drip.lifetime = 0.55
		_drip.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_drip.emission_box_extents = Vector3(0.24, 0.4, 0.09)
		_drip.position = Vector3(0.0, 0.95, 0.0)
		_drip.direction = Vector3.DOWN
		_drip.spread = 3.0
		_drip.initial_velocity_min = 0.0
		_drip.initial_velocity_max = 0.25
		_drip.gravity = Vector3(0.0, -9.8, 0.0)
		_drip.local_coords = false                      # a drop that has fallen stays where it fell
		var drop := SphereMesh.new()
		drop.radius = 0.0028
		drop.height = 0.011
		drop.radial_segments = 12
		drop.rings = 6
		var wet := StandardMaterial3D.new()
		wet.albedo_color = Color(0.32, 0.35, 0.37, 0.75)
		wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wet.roughness = 0.04
		wet.metallic_specular = 1.0
		drop.material = wet
		_drip.mesh = drop
		_drip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_drip.emitting = false
		add_child(_drip)


func _process(delta: float) -> void:
	if _drip:
		var dripping := visible and _on_his_layer()
		if _drip.emitting != dripping:
			_drip.emitting = dripping
	if not visible:
		_walk_phase = -1.0
		_gait_phase = -1.0
		return
	_gait_sounds()
	var breathes := state == State.PURSUE and seen == Seen.EVERYONE
	if breathes != _breath.playing and breath_sound:
		if breathes:
			_breath.play(randf() * 4.0)
		else:
			_breath.stop()
	if limps:
		_limp_sounds()
	# Searching, it turns its cocked head from side to side, listening.
	if head and state == State.SEARCH:
		_search_time += delta
		head.target.y = 0.45 * sin(_search_time * 0.9)
	if state == State.MANIFEST or state == State.SEARCH:
		_until_rattle -= delta
		if _until_rattle <= 0.0:
			rattle()


## Walks it straight to `to` at its limp's pace, facing the way it goes
## (the floor's height is `to`'s). Returns when it is there.
func limp_to(to: Vector3) -> void:
	var from := global_position
	face(Vector3(to.x, from.y, to.z))
	play(&"Walk")
	var length := from.distance_to(to)
	var t := 0.0
	while t * WALK_SPEED < length:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		global_position = from.lerp(to, minf(t * WALK_SPEED / maxf(length, 0.001), 1.0))


## While it limps: its good foot falls, then the bad one drags, each cycle,
## heard where it is (not while only a lens or a tape sees it).
func _limp_sounds() -> void:
	var anim := _anim
	if anim == null or anim.current_animation != &"Walk" or not anim.is_playing():
		_walk_phase = -1.0
		return
	var phase := fmod(anim.current_animation_position / maxf(anim.current_animation_length, 0.001), 1.0)
	if _walk_phase >= 0.0 and seen == Seen.EVERYONE:
		if _crossed(_walk_phase, phase, LIMP_FOOTFALL):
			footfalls += 1
			_step(footfall_sound, -4.0)
		if _crossed(_walk_phase, phase, LIMP_DRAG):
			drags += 1
			_step(drag_sound, 2.0)
	_walk_phase = phase


# --- Its run and its crawl -----------------------------------------------------------

## Goes on in another gait, easing from the one it is in over `seconds`.
func go(gait: StringName, seconds: float = 0.2) -> void:
	if _anim == null or _anim.current_animation == gait and _anim.is_playing():
		return
	var up_or_down := (_anim.current_animation == &"Crawl") != (gait == &"Crawl")
	_anim.play(gait, seconds)
	_gait_phase = -1.0
	_breath.position.y = 0.5 if gait == &"Crawl" else 1.5
	if head:
		head.target = CRAWL_HEAD if gait == &"Crawl" else HEAD[state]
	if up_or_down and folds_sound:
		_feet.stream = folds_sound
		_feet.volume_db = 10.0                           # a quiet take
		_feet.pitch_scale = randf_range(0.95, 1.05)
		_feet.play()


func is_running() -> bool:
	return visible and _anim != null and _anim.current_animation == &"Run"


func is_crawling() -> bool:
	return visible and _anim != null and _anim.current_animation == &"Crawl"


## Where its face is now.
func face_at() -> Vector3:
	var skeleton := crawler.rig if crawler and crawler.figure.visible else find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"head")).origin


## Has him where he lies, in a duct: along the metal and into his face. pounce()
## stands it up, and there is no room.
func seize(camera: Camera3D, seconds: float) -> void:
	go(&"Crawl", 0.05)
	face(camera.global_position)
	var short := (camera.global_position - face_at()) * Vector3(1.0, 0.6, 1.0)
	short -= short.normalized() * stop_short
	var lunge := create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	lunge.tween_property(self, "global_position", global_position + short, seconds)
	await lunge.finished
	reached.emit()


func _physics_process(delta: float) -> void:
	_keep_pace(delta)


## Plays its run or crawl as fast as it is being moved.
func _keep_pace(delta: float) -> void:
	var moved := global_position.distance_to(_was_at)
	_was_at = global_position
	if _anim == null or not visible:
		return
	var gait := _anim.current_animation
	if not GAITS.has(gait):
		_anim.speed_scale = 1.0
		_pace = 0.0
		return
	if moved < 1.0:                                      # further in one tick: it was put there
		var speed := moved / maxf(delta, 0.0001)
		_pace = speed if _pace <= 0.0 else lerpf(_pace, speed, 1.0 - exp(-14.0 * delta))
	if crawler and _anim == crawler.anim:
		_anim.speed_scale = clampf(_pace / (CRAWL_SPEED * Crawler.HIP_RATIO), 0.32, 2.65)
	else:
		_anim.speed_scale = clampf(_pace / (GAITS[gait] as float), PACE.x, PACE.y)


## Each thing it puts down is heard as it lands, on what it lands on.
func _gait_sounds() -> void:
	if _anim == null or not _anim.is_playing() or not GAITS.has(_anim.current_animation):
		_gait_phase = -1.0
		return
	var gait := _anim.current_animation
	var phase := fmod(_anim.current_animation_position / maxf(_anim.current_animation_length, 0.001), 1.0)
	if _gait_phase >= 0.0 and seen == Seen.EVERYONE and _pace > 0.2:
		for landing: Array in LANDINGS[gait]:
			if not _crossed(_gait_phase, phase, landing[0]):
				continue
			_tread.stream = (takes(landing[1]) as Array).pick_random() as AudioStream
			_tread.volume_db = landing[2] - (4.0 if crawler and _anim == crawler.anim else 0.0)
			_tread.pitch_scale = randf_range(0.88, 1.0)
			_tread.play()
			if landing[3] > 0.0:
				landed[gait] += 1
				came_down.emit(landing[3])
	_gait_phase = phase


## The takes of one sound (tools/audio/gen_steps.py), loaded once.
static func takes(id: StringName) -> Array:
	if not _takes.has(id):
		var found: Array = []
		for n in range(1, Footsteps.PER_SET + 1):
			var path := "%s%s_%d.wav" % [STEPS_FOLDER, id, n]
			if ResourceLoader.exists(path):
				found.append(load(path))
		_takes[id] = found
	return _takes[id]


func _step(sound: AudioStream, volume_db: float) -> void:
	if sound == null:
		return
	_feet.stream = sound
	_feet.volume_db = volume_db
	_feet.pitch_scale = randf_range(0.92, 1.05)
	_feet.play()


## Did the cycle pass `mark` going from `was` to `now` (it wraps at 1).
static func _crossed(was: float, now: float, mark: float) -> bool:
	if now >= was:
		return was < mark and mark <= now
	return was < mark or mark <= now



## Drawn for his eyes (not only on a screen or a tape).
func _on_his_layer() -> bool:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		return mesh.layers & 1 != 0
	return false


static func state_name(which: State) -> String:
	return State.keys()[which]


## The history as "encounter:STATE" strings, in order (for tests and logs).
func story() -> PackedStringArray:
	var out := PackedStringArray()
	for entry: Dictionary in history:
		out.append("%s:%s" % [entry["encounter"], state_name(entry["state"])])
	return out
