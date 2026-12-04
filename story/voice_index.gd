class_name VoiceIndex
extends Resource
## Every voiced line's recording, keyed "speaker|text" (the DialogueLine's
## speaker and its exact subtitle text).
##
## tools/audio/gen_voices.py writes res://assets/audio/voice/voice_index.tres
## from the ElevenLabs recordings (owner, 5 Dec 2026). No scene stores a voice:
## a DialogueLine with no `audio` of its own finds its recording here, so
## regenerating the building or the street needs nothing. A line whose text
## changes plays silent (subtitle only) until it is voiced again.

const PATH := "res://assets/audio/voice/voice_index.tres"

## "speaker|text" -> AudioStream.
@export var lines: Dictionary = {}

static var _shared: VoiceIndex
static var _loaded: bool = false


static func key(speaker: String, text: String) -> String:
	return speaker + "|" + text


## The recording of this line, or null if it has none.
static func lookup(speaker: String, text: String) -> AudioStream:
	var index := shared()
	if index == null:
		return null
	return index.lines.get(key(speaker, text)) as AudioStream


## The game's index (loaded once), or null if nothing is voiced yet.
static func shared() -> VoiceIndex:
	if not _loaded:
		_loaded = true
		if ResourceLoader.exists(PATH):
			_shared = load(PATH) as VoiceIndex
	return _shared


## Tests: play from `index` instead (null = no voices). use_default() undoes it.
static func use(index: VoiceIndex) -> void:
	_shared = index
	_loaded = true


static func use_default() -> void:
	_shared = null
	_loaded = false
