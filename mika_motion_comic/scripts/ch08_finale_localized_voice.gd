extends Node

const COMIC_AUDIO = preload("res://mika_motion_comic/scripts/comic_audio.gd")
const CUE_WATCHDOG = preload("res://mika_motion_comic/scripts/comic_cue_watchdog.gd")
var _cue_watchdog = CUE_WATCHDOG.new()

const MIKA_ADAPTIVE_ENDING = preload("res://mika_motion_comic/scripts/adaptive_layout.gd")
var _mika_ending: MIKA_ADAPTIVE_ENDING


const MIKA_PAGE_ASSEMBLER = preload("res://mika_motion_comic/scripts/comic_page_assembler.gd")
## Second ending only. Native panel IDs and cameras are resolved by the installer.
var _owner: Control
var _audio: AudioStreamPlayer
var _paper: ColorRect
var _picture: TextureRect
var _meta: Dictionary = {}
var _data: Dictionary = {}
var _locale: String = ""
var _panel: String = ""
var _texture: Texture2D
var _elapsed: float = 0.0
var _started: bool = false
var _voice_done: bool = false
var _final: bool = false
var _active: bool = false
var _shot: Vector3 = Vector3(0.5, 0.5, 0.25)
var _target: Vector3 = Vector3(0.5, 0.5, 0.25)
const CONFIG = "res://mika_motion_comic/ch08_timeline/ch08_finale_panels.json"

func _json(path: String) -> Dictionary:
    if FileAccess.file_exists(path):
        var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if d is Dictionary:
            return d
    return {}

func attach_player(player: Control) -> void:
    _owner = player
    _meta = _json(CONFIG)
    _audio = AudioStreamPlayer.new()
    _audio.process_mode = Node.PROCESS_MODE_ALWAYS
    _audio.bus = "Voice"
    add_child(_audio)
    _audio.finished.connect(_on_voice_finished)

func handles(panel: String) -> bool:
    return not panel.is_empty() and (panel in _meta.get("panels", []) or panel == str(_meta.get("final_panel", "")))

func _language() -> String:
    var other: Node = _owner.get("_ch07_p03_bridge") as Node
    var lang: String = TranslationServer.get_locale()
    if other != null and other.has_method("_effective_locale"):
        lang = str(other.call("_effective_locale"))
    lang = lang.replace("-", "_")
    if lang.begins_with("pt"):
        return "pt_BR"
    var base: String = lang.split("_")[0]
    return base if base in ["ru", "en", "es", "fr", "de"] else "en"

func _load() -> void:
    _locale = _language()
    _data = _json("res://mika_motion_comic/ch08_timeline/%s/ch08_finale.json" % _locale)

func _page() -> Dictionary:
    return _data.get("pages", {}).get("CH08_FINAL" if _final else "CH08_P02", {})

func _show_page() -> void:
    var path: String = str(_page().get("image_path", ""))
    _texture = MIKA_ADAPTIVE_ENDING.base_from_legacy(path)
    if _texture == null:
        push_error("Missing finale texture: " + path)
        return
    if _final:
        if _paper == null:
            var art: Control = _owner.get("_artwork") as Control
            if art == null:
                push_error("Finale artwork control unavailable")
                return
            _paper = ColorRect.new()
            _paper.color = Color.WHITE
            _paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
            art.add_child(_paper)
            _paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
            _picture = TextureRect.new()
            _picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
            _picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
            _picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
            _paper.add_child(_picture)
            _picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _picture.texture = _texture
        _paper.show()
    elif _paper != null:
        _paper.hide()

func _p82_original_enter(panel: String, final: bool, smooth: bool) -> void:
    _audio.stop()
    _panel = panel
    _final = final
    _active = true
    _elapsed = 0.0
    _started = false
    _voice_done = false
    if _locale != _language() or _data.is_empty():
        _load()
    var c: Array = _data.get("camera", {}).get(panel, {}).get("camera", [0.5, 0.5, 0.25])
    _target = Vector3(float(c[0]), float(c[1]), float(c[2]))
    if not smooth:
        _shot = _target
    if _mika_ending != null:
        _mika_ending.clear()
    _show_page()
    _prepare_adaptive_ending()

func begin_sequence(sequence: Array) -> void:
    stop_sequence()
    if sequence.is_empty():
        return
    var panel: String = str(sequence[0])
    if handles(panel):
        _enter(panel, panel == str(_meta.get("final_panel", "")), false)

func panel_advanced(_previous: String, next: String, _manual: bool) -> void:
    if handles(next):
        _enter(next, next == str(_meta.get("final_panel", "")), true)
    else:
        stop_sequence()

func is_active_for(panel: String) -> bool:
    return _active and panel == _panel and _texture != null

func selected_texture() -> Texture2D:
    return _texture

func tick_before_camera(delta: float) -> void:
    if not _active:
        return
    if _locale != _language():
        _enter(_panel, _final, false)
    _elapsed += delta
    if _started and not _voice_done and _cue_watchdog.expired("voice", delta, _audio):
        push_warning("Finale voice timed out: " + str(_page().get("audio_path", "")))
        _audio.stop()
        _voice_done = true
        _audio.stream = null
    _shot = _shot.lerp(_target, clampf(delta * 5.0, 0.0, 1.0))

func _speaks() -> bool:
    return _final or _panel == str(_data.get("storm_panel", ""))

func _p82_original_camera_committed(_delta: float) -> void:
    if _mika_ending != null and MIKA_ADAPTIVE_ENDING.page_enabled(_adaptive_ending_pid()):
        if _active and _speaks():
            var ending_shot: Vector3 = camera_state(_panel, 0.0, _owner.size, false, Vector3.ZERO)
            if _final:
                ending_shot = Vector3(0.5, 0.5, 1.0)
            _mika_ending.update_line(_adaptive_ending_pid().to_upper() + "_L001", ending_shot, false)
            if not _mika_ending.ready_for(_adaptive_ending_pid().to_upper() + "_L001"):
                return
        else:
            _mika_ending.hide_bubble()
    if _started or not _speaks() or _elapsed < 0.7:
        return
    _started = true
    var path: String = str(_page().get("audio_path", ""))
    var stream: AudioStream = COMIC_AUDIO.load_stream(path)
    if stream != null:
        _cue_watchdog.reset()
        _audio.stream = stream
        _audio.play()
    else:
        _voice_done = true
        push_error("Missing finale audio: " + path)


func _on_voice_finished() -> void:
    _voice_done = true
    _audio.stream = null
    if OS.is_debug_build():
        print("MIKA_FINALE_CUE ", _locale, " ", _panel, " AudioStreamPlayer.finished")

func _p82_original_camera_state(_panel_id: String, _t: float, view: Vector2, _continuous: bool, _from: Vector3) -> Vector3:
    var ratio: float = 2480.0 / 3508.0
    var aspect: float = maxf(0.01, view.x / maxf(1.0, view.y))
    var h: float = clampf(_shot.z, 0.001, minf(1.0, ratio / aspect))
    var w: float = h * aspect / ratio
    return Vector3(clampf(_shot.x, w * 0.5, 1.0 - w * 0.5), clampf(_shot.y, h * 0.5, 1.0 - h * 0.5), h)

func frame_duration(_id: String, _fallback: float) -> float:
    if _final:
        return 1.0 # Stay on the blank page until player input.
    var done: bool = _elapsed >= (3.8 if _panel == "p82_new_space" else 2.4)
    if _speaks():
        done = _started and _voice_done and _elapsed >= float(_page().get("duration", 0.0)) + 1.0
    if not done:
        return 1.0
    var panels: Array = _meta.get("panels", [])
    if str(_meta.get("final_panel", "")).is_empty() and not panels.is_empty() and _panel == str(panels.back()):
        _enter(_panel, true, false)
        return 1.0
    return 0.0

func intercept_advance() -> bool:
    if not _active:
        return false
    if _final:
        return not _started or not _voice_done
    var panels: Array = _meta.get("panels", [])
    if str(_meta.get("final_panel", "")).is_empty() and not panels.is_empty() and _panel == str(panels.back()):
        _enter(_panel, true, false)
        return true
    return false

func stop_sequence() -> void:
    if _mika_ending != null:
        _mika_ending.clear()
    if _audio != null:
        _audio.stop()
        _audio.stream = null
    _active = false
    _panel = ""
    _final = false
    if _paper != null:
        _paper.hide()

func release_texture() -> void:
    _texture = null
    if _picture != null:
        _picture.texture = null

func _adaptive_ending_pid() -> String:
    return "ch08_final" if _final else "ch08_p02"

func _prepare_adaptive_ending() -> void:
    var pid: String = _adaptive_ending_pid()
    if not MIKA_ADAPTIVE_ENDING.page_enabled(pid):
        return
    var host: Control = _paper if _final else _owner.get("_artwork") as Control
    if not is_instance_valid(host):
        return
    if _mika_ending == null:
        _mika_ending = MIKA_ADAPTIVE_ENDING.new()
    _mika_ending.attach(host)
    _mika_ending.prepare(pid, _locale)

# MIKA_DIRECTOR_P82_V1_CONTINUOUS_STORM
# P82 only: use the same sheet, native shader and existing adaptive narration.
const P82_IDS = ["p82_approach", "p82_portal", "p82_entry", "p82_change", "p82_transformation", "p82_beyond", "p82_new_space"]
const P82_SHOTS = [Vector3(0.19, 0.095, 0.145), Vector3(0.703, 0.094, 0.15), Vector3(0.25, 0.285, 0.19), Vector3(0.735, 0.285, 0.195), Vector3(0.285, 0.535, 0.22), Vector3(0.77, 0.535, 0.20), Vector3(0.32, 0.835, 0.25)]
const P82_BOUNDS = [Rect2(0.025, 0.018, 0.375, 0.151), Rect2(0.425, 0.018, 0.55, 0.151), Rect2(0.025, 0.18, 0.445, 0.215), Rect2(0.496, 0.18, 0.48, 0.215), Rect2(0.025, 0.407, 0.515, 0.26), Rect2(0.575, 0.407, 0.4, 0.26), Rect2(0.025, 0.678, 0.95, 0.304)]
const P82_TIMES = [0.0, 1.02, 1.05, 0.92, 1.07, 0.88, 1.12]
const P82_DRIFT = [0.035, 0.0, 0.018, 0.018, 0.025, 0.012, 0.34]
const P82_RATIO = 2480.0 / 3508.0
var _p82_origin: Vector3 = Vector3.ZERO
var _p82_last: Vector3 = Vector3.ZERO
var _p82_valid: bool = false
var _p82_motion_time: float = 0.0
var _p82_motion_on: bool = false

func _p82_ease(t: float) -> float:
    t = clampf(t, 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

func _p82_fit(cam: Vector3, view: Vector2, bounds: Rect2) -> Vector3:
    var aspect: float = maxf(0.01, view.x / maxf(1.0, view.y))
    var h: float = clampf(cam.z, 0.001, minf(bounds.size.y, bounds.size.x * P82_RATIO / aspect))
    var w: float = h * aspect / P82_RATIO
    return Vector3(clampf(cam.x, bounds.position.x + w * 0.5, bounds.end.x - w * 0.5), clampf(cam.y, bounds.position.y + h * 0.5, bounds.end.y - h * 0.5), h)

func _p82_view() -> Vector2:
    if not is_instance_valid(_owner):
        return Vector2(1280, 720)
    return _owner.size if _owner.size.x > 1.0 and _owner.size.y > 1.0 else _owner.get_viewport_rect().size

func _enter(panel: String, final: bool, smooth: bool) -> void:
    var same_sheet: bool = smooth and _active and not _final and not final and _p82_valid and P82_IDS.has(panel)
    var previous_shot: Vector3 = _p82_last
    _p82_original_enter(panel, final, smooth)
    _p82_motion_on = not final and P82_IDS.has(panel)
    _p82_valid = false
    _p82_motion_time = 0.0
    if not _p82_motion_on:
        return
    var i: int = P82_IDS.find(panel)
    var view: Vector2 = _p82_view()
    var destination: Vector3 = _p82_fit(P82_SHOTS[i], view, P82_BOUNDS[i])
    _p82_origin = _p82_fit(previous_shot, view, Rect2(0.0, 0.0, 1.0, 1.0)) if same_sheet else destination
    _p82_motion_time = float(P82_TIMES[i]) if same_sheet else 0.0
    _shot = _p82_origin
    _target = destination
    print("MIKA_DIRECTOR P82 ", panel, " pan=", _p82_motion_time)

func camera_state(panel_id: String, t: float, view: Vector2, continuous: bool, from_camera: Vector3) -> Vector3:
    if not _p82_motion_on or _final or not _active or panel_id != _panel:
        return _p82_original_camera_state(panel_id, t, view, continuous, from_camera)
    var i: int = P82_IDS.find(panel_id)
    if i < 0:
        return _p82_original_camera_state(panel_id, t, view, continuous, from_camera)
    var destination: Vector3 = _p82_fit(P82_SHOTS[i], view, P82_BOUNDS[i])
    var shot: Vector3 = destination
    if _p82_motion_time > 0.0 and _elapsed < _p82_motion_time:
        var a: Vector3 = _p82_fit(_p82_origin, view, Rect2(0.0, 0.0, 1.0, 1.0))
        shot = _p82_fit(a.lerp(destination, _p82_ease(_elapsed / _p82_motion_time)), view, Rect2(0.0, 0.0, 1.0, 1.0))
    elif i != 1:
        var hold_end: float = 3.8 if i == 6 else 2.4
        var u: float = _p82_ease((_elapsed - _p82_motion_time) / maxf(0.1, hold_end - _p82_motion_time - 0.16))
        var end: Vector3 = P82_SHOTS[i]
        end.x += float(P82_DRIFT[i])
        end = _p82_fit(end, view, P82_BOUNDS[i])
        shot = destination.lerp(end, u)
    # The owner writes this exact crop into the existing shader.
    _shot = shot
    _target = destination
    return shot

func camera_committed(delta: float) -> void:
    if _p82_motion_on and _active and not _final and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            mat.set_shader_parameter("director_enabled", false)
            var focus: Vector2 = mat.get_shader_parameter("focus") as Vector2
            _p82_last = Vector3(focus.x, focus.y, float(mat.get_shader_parameter("crop_height")))
            _p82_valid = true
        # On the voiced panel wait until the moving camera is fully presented.
        # Existing adaptive SVG/audio gate is called unchanged afterwards.
        if _panel == "p82_portal" and _elapsed < _p82_motion_time + 0.12:
            return
    _p82_original_camera_committed(delta)
