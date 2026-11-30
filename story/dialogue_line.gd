class_name DialogueLine
extends Resource
## One spoken line or sound caption.
##
## Leave `speaker` empty for the protagonist's self-talk. Write sound captions
## in square brackets, e.g. "[The radio crackles back on]".

const SECONDS_PER_CHARACTER := 0.065
const MIN_DURATION := 1.4

@export var speaker: String = ""
@export_multiline var text: String = ""
@export var audio: AudioStream
## How long the subtitle stays up. 0 = audio length, or estimated from text.
@export var duration: float = 0.0
## Pause before this line starts (for beats like "the lights go out... then").
@export var delay_before: float = 0.0


func get_duration() -> float:
	if duration > 0.0:
		return duration
	if audio:
		return audio.get_length() + 0.25
	return maxf(MIN_DURATION, text.length() * SECONDS_PER_CHARACTER)


## Convenience for building lines in code (level scripts, tests).
static func make(line_text: String, line_speaker: String = "", line_duration: float = 0.0) -> DialogueLine:
	var line := DialogueLine.new()
	line.text = line_text
	line.speaker = line_speaker
	line.duration = line_duration
	return line
