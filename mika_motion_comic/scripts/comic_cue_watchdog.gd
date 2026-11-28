extends RefCounted

const FRAME_TIMEOUT := 6.0
const AUDIO_GRACE := 2.0

var _phase := ""
var _elapsed := 0.0
var _stopped_elapsed := 0.0

func reset() -> void:
	_phase = ""
	_elapsed = 0.0
	_stopped_elapsed = 0.0

func expired(phase: String, delta: float, player: AudioStreamPlayer) -> bool:
	if _phase != phase:
		_phase = phase
		_elapsed = 0.0
		_stopped_elapsed = 0.0
	_elapsed += delta
	match phase:
		"framing":
			return _elapsed >= FRAME_TIMEOUT
		"voice", "sfx":
			var duration := player.stream.get_length() / player.pitch_scale if player.stream != null else 0.0
			# The audio server can mark playback stopped one frame before
			# AudioStreamPlayer dispatches finished on the main thread.
			_stopped_elapsed = 0.0 if player.playing else _stopped_elapsed + delta
			return _elapsed >= duration + AUDIO_GRACE or _stopped_elapsed >= 0.35
	return false
