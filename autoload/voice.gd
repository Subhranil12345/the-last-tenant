extends Node
## Plays non-positional dialogue (protagonist self-talk, phone calls) one line
## at a time and drives the subtitles.
##
## Positional sounds (the TV, footsteps upstairs, the laughter) belong to
## objects in the world, not here.
##
## Each line plays its recorded voice (DialogueLine.get_audio(): its own audio,
## else the ElevenLabs recording in the VoiceIndex) on the Voice bus. A speaker
## whose name ends in "(distant)" (Puja two floors up) plays through
## VoiceDistant instead: muffled and roomy, then into Voice.

signal line_started(line: DialogueLine)
## Emitted when the queue empties, or when playback is interrupted by stop().
signal sequence_finished

const BUS := &"Voice"
const DISTANT_BUS := &"VoiceDistant"

var is_playing: bool = false

var _queue: Array[DialogueLine] = []
## Bumped on every stop(); a running sequence exits when its id goes stale.
var _run_id: int = 0
var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = BUS
	add_child(_player)
	VoiceIndex.shared()            # load every recording now, not on the first line


## The bus a speaker's lines play on.
static func bus_for(speaker: String) -> StringName:
	return DISTANT_BUS if speaker.ends_with("(distant)") else BUS


## Queues lines after whatever is playing. With interrupt, cuts it off first.
func play(lines: Array[DialogueLine], interrupt: bool = false) -> void:
	if lines.is_empty():
		return
	if interrupt:
		stop()
	_queue.append_array(lines)
	if not is_playing:
		_run()


func stop() -> void:
	var was_playing := is_playing
	_queue.clear()
	_run_id += 1
	is_playing = false
	_player.stop()
	Events.subtitles_cleared.emit()
	if was_playing:
		sequence_finished.emit()


func _run() -> void:
	is_playing = true
	var id := _run_id
	while not _queue.is_empty():
		var line: DialogueLine = _queue.pop_front()
		if line.delay_before > 0.0:
			await _wait(line.delay_before)
			if id != _run_id:
				return
		_show(line)
		await _wait(line.get_duration())
		if id != _run_id:
			return
	is_playing = false
	Events.subtitles_cleared.emit()
	sequence_finished.emit()


func _show(line: DialogueLine) -> void:
	line_started.emit(line)
	var sound := line.get_audio()
	if sound:
		_player.stream = sound
		_player.bus = bus_for(line.speaker)
		_player.play()
	else:
		_player.stop()              # never let the last line's voice run on under this one
	if Settings.subtitles_enabled:
		Events.subtitle_shown.emit(line.subtitle_name(), line.text, 0.0)


## Timer that respects the pause menu (process_always = false).
func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout
