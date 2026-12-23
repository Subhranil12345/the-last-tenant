class_name Footsteps
extends AudioStreamPlayer3D
## His footsteps (owner, 23 Dec 2026: "subtle footsteps for the player, for the
## usual walk for the focussed slow walk and the running ... it should match the
## timing of the corresponding animation"). The Player calls step() at each low
## point of his head bob, as the foot comes down; every sound starts with its
## foot landing (tools/audio/gen_steps.py cuts them so), so what he hears and
## what he sees are one step.
##
## What he walks on is the FloorSurface he stands in (group `floor_surface`),
## else tiles. Wading has its own steps (FloodRoom gives them to set_wading()).

enum Gait { WALK, CREEP, RUN }

const TILE := &"tile"
const WET := &"wet"
const METAL := &"metal"

## How loud each gait is (dB). The takes are level with one another; the 3D
## player adds nothing at his own feet (unit_size is his height). Under the
## building's own sounds on purpose: subtle.
const VOLUME := {Gait.WALK: -13.0, Gait.CREEP: -20.0, Gait.RUN: -6.0}
const WADE_VOLUME := {Gait.WALK: 3.0, Gait.CREEP: 0.0, Gait.RUN: 3.0}
const PITCH := Vector2(0.94, 1.06)
const NAMES := {Gait.WALK: "walk", Gait.CREEP: "creep", Gait.RUN: "run"}
const FOLDER := "res://assets/audio/sfx/steps/"
const PER_SET := 5

## "surface_gait" -> its steps.
var _sets: Dictionary[StringName, Array] = {}
var _last: AudioStream
var chase_gain_db := 0.0


func _ready() -> void:
	for surface: StringName in [TILE, WET, METAL]:
		for gait: Gait in NAMES:
			var id := StringName("%s_%s" % [surface, NAMES[gait]])
			var steps: Array[AudioStream] = []
			for n in range(1, PER_SET + 1):
				var path := "%s%s_%d.wav" % [FOLDER, id, n]
				if ResourceLoader.exists(path):
					steps.append(load(path) as AudioStream)
			if not steps.is_empty():
				_sets[id] = steps


## One foot comes down. `wading`: the water's steps instead of the floor's.
func step(gait: Gait, wading: Array[AudioStream] = []) -> void:
	var wet_through := not wading.is_empty()
	var pool := wading if wet_through else steps_for(surface_here(), gait)
	if pool.is_empty():
		return
	var pick: AudioStream = pool.pick_random()
	if pick == _last and pool.size() > 1:              # never the same foot twice running
		pick = pool[(pool.find(pick) + 1) % pool.size()]
	_last = pick
	stream = pick
	pitch_scale = randf_range(PITCH.x, PITCH.y)
	volume_db = (WADE_VOLUME if wet_through else VOLUME)[gait] + chase_gain_db
	play()


## A surface without a set for the gait (nobody runs in a duct) uses its careful one.
func steps_for(surface: StringName, gait: Gait) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for id: String in ["%s_%s" % [surface, NAMES[gait]], "%s_creep" % surface]:
		if _sets.has(StringName(id)):
			out.assign(_sets[StringName(id)])
			break
	return out


func surface_here() -> StringName:
	return FloorSurface.at(get_tree(), global_position)
