extends RefCounted

const FRAME_TIMEOUT := 6.0
const AUDIO_GRACE := 2.0

var _phase := ""
var _elapsed := 0.0

func reset() -> void:
	_phase = ""
	_elapsed = 0.0

func expired(phase: String, delta: float, player: AudioStreamPlayer) -> bool:
	if _phase != phase:
		_phase = phase
		_elapsed = 0.0
	_elapsed += delta
	match phase:
		"framing":
			return _elapsed >= FRAME_TIMEOUT
		"voice", "sfx":
			var duration := player.stream.get_length() / player.pitch_scale if player.stream != null else 0.0
			return _elapsed >= duration + AUDIO_GRACE or (_elapsed >= 0.3 and not player.playing)
	return false
