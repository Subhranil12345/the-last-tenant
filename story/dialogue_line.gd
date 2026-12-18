class_name DialogueLine
extends Resource
## One spoken line or sound caption.
##
## Leave `speaker` empty for the protagonist's self-talk. Write sound captions
## in square brackets, e.g. "[The TV crackles back on]".
##
## A spoken line plays its own `audio`, or else its recorded voice from the
## VoiceIndex (tools/audio/gen_voices.py, ElevenLabs). A caption is never voiced.

const SECONDS_PER_CHARACTER := 0.065
const MIN_DURATION := 1.4
## The subtitle stays up this long after its voice ends.
const VOICE_TAIL := 0.25

@export var speaker: String = ""
## The name the subtitle shows, when it is not yet `speaker`: someone the
## world has not named (a cold playtest, 18 Dec 2026, met "Maya" in a
## subtitle before anything had told who she was). Empty: `speaker`.
@export var shown_as: String = ""
@export_multiline var text: String = ""
## A recording of this line only. Leave empty to play its voice from the VoiceIndex.
@export var audio: AudioStream
## How long the subtitle stays up. 0 = the voice's length, or estimated from
## the text. Never shorter than the voice, so no line is cut off.
@export var duration: float = 0.0
## Pause before this line starts (for beats like "the lights go out... then").
@export var delay_before: float = 0.0


## The speaker as the subtitle names them.
func subtitle_name() -> String:
	return speaker if shown_as.is_empty() else shown_as


func is_caption() -> bool:
	return text.strip_edges().begins_with("[")


## What this line plays: its own audio, else its recorded voice, else null.
func get_audio() -> AudioStream:
	if audio:
		return audio
	if is_caption() or text.strip_edges().is_empty():
		return null
	return VoiceIndex.lookup(speaker, text)


func get_duration() -> float:
	var sound := get_audio()
	var spoken := sound.get_length() + VOICE_TAIL if sound else 0.0
	if duration > 0.0:
		return maxf(duration, spoken)
	if sound:
		return maxf(MIN_DURATION, spoken)
	return maxf(MIN_DURATION, text.length() * SECONDS_PER_CHARACTER)


## Convenience for building lines in code (level scripts, tests).
static func make(line_text: String, line_speaker: String = "", line_duration: float = 0.0) -> DialogueLine:
	var line := DialogueLine.new()
	line.text = line_text
	line.speaker = line_speaker
	line.duration = line_duration
	return line
