extends Control

class_name MikaSinglePageComicIntro

# MIKA_DIRECTOR_P01_V1
const MIKA_DIRECTOR_SHOTS = [[0.304, 0.141, 0.248], [0.733, 0.167, 0.222], [0.242, 0.374, 0.19], [0.59, 0.358, 0.128], [0.812, 0.447, 0.145], [0.272, 0.619, 0.222], [0.272, 0.619, 0.222], [0.746, 0.61, 0.204], [0.279, 0.823, 0.221], [0.751, 0.859, 0.24]]
const MIKA_DIRECTOR_MODES = ["hold", "pan", "dissolve", "pan", "pan", "dissolve", "hold", "dissolve", "dissolve", "dissolve"]
const MIKA_DIRECTOR_TIMES = [0, 0.92, 0.36, 0.78, 0.66, 0.34, 0, 0.42, 0.36, 0.28]
const MIKA_DIRECTOR_ZOOM = [-0.045, 0, 0, -0.05, -0.035, 0, 0, 0.045, 0, 0]
const MIKA_DIRECTOR_SHAKE = [0, 0, 0, 0, 0, 0, 0, 0, 0.008, 0.013]
var _director_last_render: Vector3 = Vector3.ZERO
var _director_last_valid: bool = false


const MIKA_ADAPTIVE_PILOT = preload("res://mika_motion_comic/scripts/adaptive_layout.gd")
var _mika_adaptive: MIKA_ADAPTIVE_PILOT


const MIKA_PAGE_ASSEMBLER = preload("res://mika_motion_comic/scripts/comic_page_assembler.gd")

## MIKA CH01 P01: every line owns its audio, picture and camera transition.
## One audio clip finishes -> move camera in silence -> start next audio.
## Existing ComicPrologue.begin/restart/stop/finished API remains unchanged.

signal finished

@export var show_lettering: bool = false
@export_file("*.json") var editable_cues_path: String = "res://mika_motion_comic/cues.json"
@export var autoplay: bool = true
@export var loop_playback: bool = false
@export_range(0.1, 3.0, 0.05) var playback_speed: float = 1.0

const COMIC_AUDIO = preload("res://mika_motion_comic/scripts/comic_audio.gd")
const CUE_WATCHDOG = preload("res://mika_motion_comic/scripts/comic_cue_watchdog.gd")
var _cue_watchdog = CUE_WATCHDOG.new()

const RU_SEQUENCE = preload("res://mika_motion_comic/scripts/ch01_ru_camera_sequence.gd")
var _ru_sequence = RU_SEQUENCE.new()

const PAGE_SHADER: Shader = preload("res://mika_motion_comic/shaders/ch01_p01_localized.gdshader")
const PAGE_ASPECT: float = 2480.0 / 3508.0
const LANGUAGE_CODES: Array[String] = ["ru", "en", "pt_BR", "es", "fr", "de"]

@onready var page: ColorRect = $Page
@onready var fade: ColorRect = $Fade
@onready var lettering: Control = $AdaptiveLettering

var elapsed: float = 0.0
var playing: bool = false
var page_material: ShaderMaterial
var _locale: String = ""
var _lines: Array = []
var _line_index: int = 0
var _voice: AudioStreamPlayer
var _sfx: AudioStreamPlayer
var _camera_commits: int = 0
var _render_seen: bool = false
var _visible_hold_s: float = 0.0
var _transition_has_motion: bool = false
var _phase: String = "off"
var _camera_now: Vector3 = Vector3(0.5, 0.5, 0.22)
var _camera_from: Vector3 = Vector3(0.5, 0.5, 0.22)
var _camera_to: Vector3 = Vector3(0.5, 0.5, 0.22)
var _transition_style: String = "cut"
var _move_duration: float = 0.0
var _move_elapsed: float = 0.0
var _cue_remaining: float = 0.0
var _seconds_before_line: float = 0.0
var _page_texture: Texture2D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item in [page, fade, lettering]:
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lettering.hide()
	show_lettering = false  # The new localized WebP already contains the bubbles.
	page_material = ShaderMaterial.new()
	page_material.shader = PAGE_SHADER
	page_material.set_shader_parameter("page_aspect", PAGE_ASPECT)
	page.material = page_material
	_voice = AudioStreamPlayer.new()
	_voice.name = "CH01_P01_IndividualVoiceClips"
	_voice.process_mode = Node.PROCESS_MODE_ALWAYS
	_voice.bus = "Voice"
	_voice.finished.connect(_on_clip_finished)
	RenderingServer.frame_post_draw.connect(_on_frame_post_draw)
	add_child(_voice)
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "CH01_P01_CameraTransitionEffect"
	_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	_sfx.finished.connect(_on_sfx_finished)
	add_child(_sfx)
	var mobile: Node = get_node_or_null("/root/MobileLocale")
	if mobile != null and mobile.has_signal("language_changed"):
		mobile.connect("language_changed", Callable(self, "_on_language_changed"))
	resized.connect(_fit_view)
	_fit_view()
	if autoplay:
		play()

func _effective_locale() -> String:
	var mobile: Node = get_node_or_null("/root/MobileLocale")
	var code: String = str(mobile.get("language")) if mobile != null else "en"
	if code.begins_with("pt"):
		code = "pt_BR"
	return code if LANGUAGE_CODES.has(code) else "en"

func _load_locale() -> void:
	_locale = _effective_locale()
	_lines = []
	var path: String = "res://mika_motion_comic/ch01_timeline/%s/ch01_p01.json" % _locale
	if not FileAccess.file_exists(path):
		push_error("CH01 P01: missing modular manifest: " + path)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data.get("lines", []) is Array) or data["lines"].size() != 10:
		push_error("CH01 P01: invalid voice manifest: " + path)
		return
	_lines = data["lines"]
	var pic_path: String = str(data.get("image_path", ""))
	_page_texture = MIKA_ADAPTIVE_PILOT.base_from_legacy(pic_path)
	if _mika_adaptive == null:
		_mika_adaptive = MIKA_ADAPTIVE_PILOT.new()
		_mika_adaptive.attach(page)
	_mika_adaptive.prepare("ch01_p01", _locale)
	if _page_texture != null:
		page_material.set_shader_parameter("artwork", _page_texture)
	else:
		push_error("CH01 P01: localized WebP not found: " + pic_path)

static func _vector(raw: Variant) -> Vector3:
	if raw is Array and raw.size() == 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3(0.5, 0.5, 0.22)

func _line() -> Dictionary:
	return _lines[_line_index] as Dictionary if _line_index >= 0 and _line_index < _lines.size() else {}

func _begin_line(animate: bool) -> void:
	_cue_watchdog.reset()
	if _locale == "ru":
		_ru_begin_line(animate)
		return

	if _line().is_empty():
		_finish_current()
		return
	if _voice != null:
		_voice.stop()
		_voice.stream = null
	if _sfx != null:
		_sfx.stop()
		_sfx.stream = null
	_camera_from = _director_last_render if animate and _director_last_valid else _camera_now
	_camera_to = _director_target()
	_transition_style = _director_mode()
	_move_duration = _director_transition_seconds(_line_index) if animate else 0.0
	_move_elapsed = 0.0
	if _transition_style not in ["pan", "dissolve"] or _move_duration <= 0.02:
		_camera_now = _camera_to
		_move_duration = 0.0
	_transition_has_motion = _move_duration > 0.015
	_phase = "transition" if _transition_has_motion else "framing"
	_camera_commits = 0
	_render_seen = false
	_visible_hold_s = 0.0
	_render()

func _process(delta: float) -> void:
	if not playing:
		return
	var cue_phase: String = _ru_sequence.phase if _locale == "ru" else _phase
	if _cue_watchdog.expired(cue_phase, delta, _sfx if cue_phase == "sfx" else _voice):
		push_warning("CH01 P01: %s timed out for %s" % [cue_phase, _line().get("line_id", "")])
		if cue_phase == "sfx":
			_on_sfx_finished()
		else:
			_skip_cue()
		return
	var advance: float = delta * playback_speed
	elapsed += advance
	if _locale == "ru":
		_ru_tick(delta)
		return
	if _phase == "transition":
		_move_elapsed = minf(_move_duration, _move_elapsed + advance)
		var t: float = clampf(_move_elapsed / maxf(_move_duration, 0.001), 0.0, 1.0)
		t = _director_ease(t)
		_camera_now = _camera_from.lerp(_camera_to, t)
		if _move_elapsed >= _move_duration:
			_camera_now = _camera_to
			_phase = "framing"
			_camera_commits = 0
			_render_seen = false
			_visible_hold_s = 0.0
	# Render camera BEFORE contemplating any sound for this frame.
	_render()
	if _phase == "framing":
		if _mika_adaptive != null and not _mika_adaptive.ready_for(str(_line().get("line_id", ""))):
			return
		var actual: Vector2 = page_material.get_shader_parameter("focus_a") as Vector2
		var crop: float = float(page_material.get_shader_parameter("crop_height_a"))
		if actual.distance_to(Vector2(_camera_to.x, _camera_to.y)) > 0.0015 or absf(crop - _camera_to.z) > 0.0015:
			_camera_commits = 0
			_render_seen = false
			_visible_hold_s = 0.0
		else:
			_camera_commits += 1
			_visible_hold_s += advance
			if _render_seen and _camera_commits >= 3 and _visible_hold_s >= 0.12:
				_play_transition_effect_or_voice()

func _on_frame_post_draw() -> void:
	if _locale == "ru":
		if playing:
			_ru_sequence.post_draw(_ru_actual_shot(), _ru_visible())
		return

	if playing and _phase == "framing" and _camera_commits > 0 and visible:
		_render_seen = true

func _play_transition_effect_or_voice() -> void:
	var line: Dictionary = _line()
	var path: String = str(line.get("transition_sfx_path", ""))
	if _transition_has_motion and not path.is_empty():
		var stream: AudioStream = _ch01_export_audio(path)
		if stream != null:
			_sfx.stream = stream
			_sfx.volume_db = float(line.get("transition_sfx_volume_db", -26.0))
			_phase = "sfx"
			_sfx.play()
			return
	_play_voice()

func _on_sfx_finished() -> void:
	if not playing or _phase != "sfx":
		return
	_sfx.stop()
	_sfx.stream = null
	_play_voice()

func _play_voice() -> void:
	var path: String = str(_line().get("audio_path", ""))
	var stream: AudioStream = _ch01_export_audio(path)
	if stream == null:
		push_error("CH01 P01: missing or unreadable clip: " + path)
		_skip_cue()
		return
	_voice.stream = stream
	_voice.pitch_scale = playback_speed
	_phase = "voice"
	_voice.play()

func _skip_cue() -> void:
	_voice.stop()
	_voice.stream = null
	_phase = "voice"
	if _locale == "ru":
		_ru_sequence.phase = "voice"
	_complete_cue(true)

func _on_clip_finished() -> void:
	_complete_cue(false)

func _complete_cue(recovered: bool) -> void:
	var detail := "cue recovered" if recovered else "AudioStreamPlayer.finished"
	if playing and _phase == "voice" and OS.is_debug_build():
		print("MIKA_COMIC_CUE ", _locale, " ", _line().get("line_id", ""), " ", detail)
	if _locale == "ru":
		if not playing or _ru_sequence.phase != "voice":
			return
		_ru_sequence.voice_finished(detail)
		_voice.stream = null
		if _line_index + 1 < _lines.size():
			_line_index += 1
			_ru_begin_line(true)
		else:
			_finish_current()
		return

	if not playing or _phase != "voice":
		return
	_voice.stop()
	_voice.stream = null
	if _line_index + 1 < _lines.size():
		_line_index += 1
		_begin_line(true)
	else:
		_finish_current()

func _finish_current() -> void:
	if not playing:
		return
	if loop_playback:
		restart()
	else:
		playing = false
		_phase = "off"
		_voice.stop()
		if _sfx != null:
			_sfx.stop()
		if _mika_adaptive != null:
			_mika_adaptive.clear()
		finished.emit()

func play() -> void:
	if _lines.is_empty() or _page_texture == null:
		_load_locale()
	if _lines.is_empty():
		finished.emit.call_deferred()
		return
	if playing:
		return
	if _mika_adaptive != null:
		_mika_adaptive.prepare("ch01_p01", _locale)
	playing = true
	if _phase == "voice" and _voice != null and _voice.playing:
		_voice.stream_paused = false
	elif _phase == "sfx" and _sfx != null and _sfx.playing:
		_sfx.stream_paused = false
	elif _phase == "off":
		_line_index = 0
		_seconds_before_line = 0.0
		_camera_now = _vector(_lines[0].get("camera_target", []))
		_begin_line(false)
	_render()

func pause() -> void:
	playing = false
	if _voice != null and _voice.playing:
		_voice.stream_paused = true
	if _sfx != null and _sfx.playing:
		_sfx.stream_paused = true

func resume() -> void:
	play()

func restart() -> void:
	stop()
	play()

func stop() -> void:
	_ru_sequence.reset()

	playing = false
	_phase = "off"
	_line_index = 0
	elapsed = 0.0
	if _voice != null:
		_voice.stop()
		_voice.stream = null
	if _sfx != null:
		_sfx.stop()
		_sfx.stream = null
	if not _lines.is_empty():
		_camera_now = _vector(_lines[0].get("camera_target", []))
	_render()

func release_page_texture() -> void:
	_page_texture = null
	if page_material != null:
		page_material.set_shader_parameter("artwork", null)

func seek(seconds: float) -> void:
	# Explicit debug seek: jump to the *start of a line* so it stays synchronized.
	var offset: float = maxf(0.0, seconds)
	if _page_texture == null:
		_load_locale()
	if _lines.is_empty():
		return
	if _voice != null:
		_voice.stop()
	_line_index = 0
	for i in range(_lines.size()):
		var length: float = float((_lines[i] as Dictionary).get("audio_duration_s", 1.0))
		if offset <= length or i == _lines.size() - 1:
			_line_index = i
			break
		offset -= length + _director_transition_seconds(i + 1)
	elapsed = seconds
	_camera_now = _vector(_line().get("camera_target", []))
	if playing or _locale == "ru":
		_begin_line(false)
	_render()

func get_duration() -> float:
	var total: float = 0.0
	for i in range(_lines.size()):
		var row: Dictionary = _lines[i] as Dictionary
		total += float(row.get("audio_duration_s", 0.0)) + _director_transition_seconds(i) + 0.10
	return total

func get_playhead() -> float:
	return elapsed

func get_camera_state() -> Vector3:
	return _director_last_render if playing and _director_last_valid else _camera_now

func _on_language_changed(code: String) -> void:
	if not playing and _page_texture == null:
		return
	if code != _locale:
		_ru_sequence.reset()

	if code == _locale:
		return
	var active: bool = playing
	var current: int = _line_index
	if _voice != null:
		_voice.stop()
	_load_locale()
	_line_index = mini(current, _lines.size() - 1)
	playing = active
	if not active and _locale == "ru":
		_phase = "off"
	if active and not _lines.is_empty():
		_camera_now = _vector(_line().get("camera_target", []))
		_begin_line(false)
	_render()

func _fit_view() -> void:
	if page_material == null:
		return
	if size.y > 1.0:
		page_material.set_shader_parameter("viewport_aspect", size.x / size.y)
	_render()

func _render() -> void:
	if page_material == null:
		return
	var a: Vector3 = _camera_now
	if _locale == "ru" and _ru_sequence.phase != "off":
		a = _ru_sequence.current
	var b: Vector3 = a
	var dissolve: float = 0.0
	if _locale != "ru" and _phase == "transition" and _transition_style == "dissolve":
		a = _camera_from
		b = _camera_to
		dissolve = clampf(_move_elapsed / maxf(_move_duration, 0.001), 0.0, 1.0)
	if _locale == "ru" and _ru_sequence.phase == "moving" and _director_mode() == "dissolve":
		a = _ru_sequence.origin
		b = _ru_sequence.target
		dissolve = _director_ease(_ru_sequence.move_elapsed / maxf(_ru_sequence.move_duration, 0.001))
	elif _locale != "ru" and _phase == "transition" and _transition_style == "dissolve":
		dissolve = _director_ease(_move_elapsed / maxf(_move_duration, 0.001))
	elif playing and _phase == "voice":
		a = _director_voice_shot()
		b = a
		dissolve = 0.0
	_director_last_render = a if dissolve < 0.5 else b
	_director_last_valid = true
	page_material.set_shader_parameter("focus_a", Vector2(a.x, a.y))
	page_material.set_shader_parameter("crop_height_a", a.z)
	page_material.set_shader_parameter("focus_b", Vector2(b.x, b.y))
	page_material.set_shader_parameter("crop_height_b", b.z)
	page_material.set_shader_parameter("dissolve", dissolve)
	fade.color = Color(0.015, 0.006, 0.025, 0.0)
	if _mika_adaptive != null:
		if playing:
			var moving: bool = _ru_sequence.phase == "moving" if _locale == "ru" else _phase == "transition"
			_mika_adaptive.update_line(str(_line().get("line_id", "")), _director_target(), moving)
		else:
			_mika_adaptive.hide_bubble()
	lettering.hide()


func _ru_visible() -> bool:
	if _ru_sequence.phase == "framing" and _mika_adaptive != null and not _mika_adaptive.ready_for(str(_line().get("line_id", ""))):
		return false
	return is_visible_in_tree() and page.is_visible_in_tree() and page_material != null and _page_texture != null and page_material.get_shader_parameter("artwork") == _page_texture

func _ru_actual_shot() -> Vector3:
	if page_material == null:
		return Vector3(-1.0, -1.0, -1.0)
	var f: Vector2 = page_material.get_shader_parameter("focus_a") as Vector2
	return Vector3(f.x, f.y, float(page_material.get_shader_parameter("crop_height_a")))

func _ru_begin_line(animate: bool) -> void:
	_cue_watchdog.reset()
	if _line().is_empty():
		_finish_current()
		return
	_voice.stop()
	_voice.stream = null
	_voice.stream_paused = false
	_sfx.stop()
	_sfx.stream = null
	var line: Dictionary = _line()
	var same_panel: bool = animate and _line_index > 0 and str((_lines[_line_index - 1] as Dictionary).get("panel_id", "")) == str(line.get("panel_id", ""))
	var target: Vector3 = _director_target()
	var origin: Vector3 = _director_last_render if animate and _director_last_valid else target
	_ru_sequence.begin(str(line.get("line_id", "")), str(get_path()), origin, target, animate, same_panel, "pan" if _director_transition_seconds(_line_index) > 0.0 else "hold", false)
	if _ru_sequence.phase == "moving":
		_ru_sequence.move_duration = _director_transition_seconds(_line_index)
	print("MIKA_DIRECTOR P01 ", _line_index + 1, " ", _director_mode(), " seconds=", _director_transition_seconds(_line_index))
	_camera_now = _ru_sequence.current
	_phase = "ru_sequence"
	_render()

func _ru_tick(delta: float) -> void:
	if _ru_sequence.phase == "voice" and (not _ru_visible() or not _director_voice_frame_matches()):
		_voice.stop()
		push_warning("CH01 P01: camera or artwork changed during voice")
		_skip_cue()
		return
	_ru_sequence.step(delta)
	if _ru_sequence.phase == "moving":
		var director_t: float = _ru_sequence.move_elapsed / maxf(_ru_sequence.move_duration, 0.001)
		_ru_sequence.current = _ru_sequence.origin.lerp(_ru_sequence.target, _director_ease(director_t))
	_camera_now = _ru_sequence.current
	_render()
	_ru_sequence.commit(_ru_actual_shot(), _ru_visible(), delta)
	if not _ru_sequence.can_start(_ru_actual_shot(), _ru_visible()):
		return
	var path: String = str(_line().get("audio_path", ""))
	var clip: AudioStream = _ch01_export_audio(path)
	if clip == null:
		push_error("CH01 P01: missing or invalid clip: " + path)
		_skip_cue()
		return
	_voice.stream = clip
	_voice.pitch_scale = playback_speed
	_voice.stream_paused = false
	_ru_sequence.voice_started()
	_phase = "voice"
	_voice.play()

func _ch01_export_audio(path: String) -> AudioStream:
	return COMIC_AUDIO.load_stream(path)

# MIKA_DIRECTOR_P01_V1 — one shared visual score, independent of text language.
# The original arrival coordinates are retained until the artwork is reviewed.
func _director_target() -> Vector3:
	var raw: Array = MIKA_DIRECTOR_SHOTS[clampi(_line_index, 0, MIKA_DIRECTOR_SHOTS.size() - 1)]
	var view: Vector2 = size if size.x > 1.0 and size.y > 1.0 else get_viewport_rect().size
	return RU_SEQUENCE.fit_page(Vector3(float(raw[0]), float(raw[1]), float(raw[2])), view)

func _director_mode() -> String:
	return str(MIKA_DIRECTOR_MODES[clampi(_line_index, 0, MIKA_DIRECTOR_MODES.size() - 1)])

func _director_transition_seconds(index: int) -> float:
	return float(MIKA_DIRECTOR_TIMES[clampi(index, 0, MIKA_DIRECTOR_TIMES.size() - 1)])

func _director_ease(t: float) -> float:
	var u: float = clampf(t, 0.0, 1.0)
	return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)

func _director_voice_shot() -> Vector3:
	var base: Vector3 = _director_target()
	if not playing or not is_instance_valid(_voice) or _voice.stream == null:
		return base
	var duration: float = maxf(_voice.stream.get_length(), 0.001)
	var u: float = clampf(_voice.get_playback_position() / duration, 0.0, 1.0)
	var effect: float = float(MIKA_DIRECTOR_ZOOM[clampi(_line_index, 0, MIKA_DIRECTOR_ZOOM.size() - 1)])
	base.z *= 1.0 + effect * _director_ease(u)
	# Restrained, deterministic turbulence, with a smooth envelope and no UI shake.
	var strength: float = float(MIKA_DIRECTOR_SHAKE[clampi(_line_index, 0, MIKA_DIRECTOR_SHAKE.size() - 1)])
	if strength > 0.0:
		var wave: float = sin(PI * u)
		var envelope: float = wave * wave
		var seconds: float = _voice.get_playback_position()
		base.x += sin(seconds * TAU * 2.1) * strength * base.z * envelope
		base.y += sin(seconds * TAU * 2.7) * strength * base.z * envelope * 0.65
	var view: Vector2 = size if size.x > 1.0 and size.y > 1.0 else get_viewport_rect().size
	return RU_SEQUENCE.fit_page(base, view)

func _director_voice_frame_matches() -> bool:
	return _director_last_valid and _ru_actual_shot().distance_to(_director_last_render) <= 0.0005
