class_name CamcorderClip
extends RefCounted
## One clip on the camcorder's card (docs/investigation/04_camera_spec.md,
## section 6). This first build keeps the camera's path, not its pictures:
## where it was, its zoom and night mode, 12 times a second, and every sound
## the story let its microphone hear. Playback (playback.gd) films the world
## again from that path with the `tape` layer on, so whatever stood there for
## the tape stands there in playback. [Frame capture is the later step: the
## spec's real low-res footage.]
##
## A clip can also be authored by the story (Maya's card, the clips he never
## shot): `on_play` / `on_stop` put its figures in the world while it plays
## and take them away after.

## Its number on the card, from 1.
var number: int = 0
## The clock (seconds after midnight) when it began, and how long it ran.
var start_clock: float = 0.0
var length: float = 0.0
## The samples: clock time, camera transform, field of view, night mode
## (0 day, 1 night, 2 night with his infrared lamp lit: the camcorder at his
## eye, where playback lights the tape with a lamp like it; an authored clip
## that is shot in the dark brings its own light and says 1).
var times := PackedFloat64Array()
var poses: Array[Transform3D] = []
var fovs := PackedFloat32Array()
var night := PackedByteArray()
## What its microphone heard: {"t": clock, "stream": AudioStream,
## "position": Vector3, "volume_db": float}.
var cues: Array[Dictionary] = []
## Stretches whose burnt-in timecode is wrong (Type C): {"from": sample
## index, "count": samples, "offset": seconds added to the clock}.
var splices: Array[Dictionary] = []
## What the story knows about it (&"in_307", ...).
var tags: Array[StringName] = []
## Marked by him (the bible's "he saves the recording").
var starred: bool = false
## Authored clips: called when playback starts and stops on it.
var on_play: Callable
var on_stop: Callable
## Authored clips: a title on the card, in place of the clip number.
var label: String = ""


func sample_count() -> int:
	return times.size()


## The sample at or just before clock time `t`.
func index_at(t: float) -> int:
	if times.is_empty():
		return -1
	var i := times.bsearch(t, false) - 1          # past every sample at exactly t, then back one
	return clampi(i, 0, times.size() - 1)


## The camera's transform at `t`, between samples.
func pose_at(t: float) -> Transform3D:
	var i := index_at(t)
	if i < 0:
		return Transform3D.IDENTITY
	if i + 1 >= times.size() or times[i + 1] <= times[i]:
		return poses[i]
	var w := clampf((t - times[i]) / (times[i + 1] - times[i]), 0.0, 1.0)
	return poses[i].interpolate_with(poses[i + 1], w)


func fov_at(t: float) -> float:
	var i := index_at(t)
	return fovs[i] if i >= 0 else 70.0


func night_at(t: float) -> bool:
	var i := index_at(t)
	return i >= 0 and night[i] >= 1


## Whether his infrared lamp was lit at `t` (night mode, at his eye).
func lamp_at(t: float) -> bool:
	var i := index_at(t)
	return i >= 0 and night[i] == 2


## The time burnt into the picture at `t`: the clock, unless a splice says
## otherwise.
func timecode_at(t: float) -> float:
	var i := index_at(t)
	for splice in splices:
		if i >= int(splice["from"]) and i < int(splice["from"]) + int(splice["count"]):
			return t + float(splice["offset"])
	return t


## The clip's first and last clock times.
func first_time() -> float:
	return times[0] if not times.is_empty() else start_clock


func last_time() -> float:
	return times[times.size() - 1] if not times.is_empty() else start_clock + length


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


func title() -> String:
	return label if not label.is_empty() else "CLIP %03d" % number
