extends "res://mika_motion_comic/scripts/ch01_modular_bridge_core.gd"

## CH08 P01: reuse the shared camera-first / independent MP3 sequencer.
## Whole-page camera, no panel masking, no parallel timing clock.
func _page_number() -> int:
    return 81

func _load_locale() -> void:
    var wanted: String = _effective_locale()
    if wanted == _locale and not _all_lines.is_empty() and _texture != null:
        return
    _locale = wanted
    _texture = null
    _data = {}
    _all_lines.clear()
    var path: String = "res://mika_motion_comic/ch08_timeline/%s/ch08_p01.json" % wanted
    if FileAccess.file_exists(path):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if parsed is Dictionary and str(parsed.get("page_id", "")) == "CH08_P01":
            _data = parsed
            _all_lines = parsed.get("lines", [])
    var pic: String = str(_data.get("image_path", ""))
    _texture = MIKA_ADAPTIVE_PILOT.base_from_legacy(pic)
    if _all_lines.is_empty() or _texture == null:
        push_error("CH08 P01: missing locale resources: " + wanted)
        _all_lines.clear()

func _p81_page_fit(cam: Vector3, view: Vector2) -> Vector3:
    var aspect: float = maxf(0.01, view.x / maxf(1.0, view.y))
    var h: float = clampf(cam.z, 0.001, minf(1.0, PAGE_RATIO / aspect))
    var w: float = h * aspect / PAGE_RATIO
    return Vector3(clampf(cam.x, w * 0.5, 1.0 - w * 0.5), clampf(cam.y, h * 0.5, 1.0 - h * 0.5), h)

func _camera_for_line(line: Dictionary) -> Vector3:
    var view: Vector2 = _owner.size if _owner != null else Vector2(1280, 720)
    var cam: Vector3 = _vec(line.get("camera_target", []))
    var bounds: Rect2 = _rect(line.get("visual_bounds", (_data.get("panel_bounds", {}) as Dictionary).get(str(line.get("panel_id", "")), [0.0, 0.0, 1.0, 1.0])))
    var aspect: float = maxf(0.01, view.x / maxf(1.0, view.y))
    if str(line.get("shot_type", "")) == "wide":
        cam.z = maxf(cam.z, bounds.size.x * PAGE_RATIO / aspect)
    elif str(line.get("shot_type", "")) == "scene":
        cam.z = minf(bounds.size.y, bounds.size.x * PAGE_RATIO / aspect) * 1.18
    return _p81_page_fit(cam, view)

func camera_state(panel: String, _elapsed: float, view: Vector2, _continuous: bool, _from_camera: Vector3) -> Vector3:
    if not is_active_for(panel):
        return Vector3(0.5, 0.5, 0.25)
    # Clamp to the WHOLE page only. Adjacent panels are deliberately allowed.
    return _p81_page_fit(_camera_now, view)

func _on_language_changed(_new_code: String) -> void:
    var was_active: bool = _active
    var saved_panel: String = _panel
    var saved_line: String = str(_line().get("line_id", ""))
    stop_sequence()
    _locale = ""
    if not was_active or _owner == null:
        release_texture()
        return
    _load_locale()
    _panel = saved_panel
    _line_index = _find_line_for_panel(saved_panel)
    for i in range(_all_lines.size()):
        if str((_all_lines[i] as Dictionary).get("line_id", "")) == saved_line:
            _line_index = i
            break
    _active = _line_index >= 0 and _texture != null
    if _active:
        _camera_now = _camera_for_line(_line())
        _start_line(false)
        _owner.call("_update_camera")

# MIKA_DIRECTOR_P81_V1_CONTINUOUS_PAGE — this subclass only; canonical camera remains the audio/SVG reference.
const DIRECTOR_MODES = ["hold", "pan", "hold", "pan", "pan", "pan", "pan"]
const DIRECTOR_TIMES = [0, 1.15, 0, 0.8, 1.13, 1.16, 0.9]
const DIRECTOR_ZOOM = [0, 0, 0, 0, 0, 0, 0]
const DIRECTOR_DRIFT = [-0.29, 0, 0, 0, 0, 0, 0]
const DIRECTOR_DY = [0, 0, 0, 0, 0, 0, 0]
# The door opening and greeting share the same shot.
const DIRECTOR_SHOTS = [Vector3(0.72, 0.135, 0.202), Vector3(0.259, 0.365, 0.235), Vector3(0.259, 0.365, 0.235), Vector3(0.745, 0.369, 0.225), Vector3(0.51, 0.615, 0.22), Vector3(0.262, 0.845, 0.217), Vector3(0.746, 0.855, 0.217)]
# The reunion uses the whole-page bounds to keep all six friends in view.
const DIRECTOR_BOUNDS = [Rect2(0.03, 0.02, 0.94, 0.209), Rect2(0.035, 0.24, 0.44, 0.26), Rect2(0.035, 0.24, 0.44, 0.26), Rect2(0.52, 0.24, 0.448, 0.26), Rect2(0, 0, 1, 1), Rect2(0.032, 0.74, 0.442, 0.237), Rect2(0.52, 0.74, 0.447, 0.237)]
# Size the existing SVG directly; no shrinking into narrow free strips.
const DIRECTOR_SVG_WIDTH = [0.74, 0.46, 0.24, 0.25, 0.76, 0.86, 0.53]
const DIRECTOR_SVG_HEIGHT = [0.23, 0.18, 0.15, 0.18, 0.2, 0.25, 0.18]
var _director_last: Vector3 = Vector3.ZERO
var _director_valid: bool = false
var _director_origin: Vector3 = Vector3.ZERO
var _director_arrival: Vector3 = Vector3.ZERO
var _director_shader_on: bool = false
var _director_voice_u: float = 0.0

func _director_index() -> int:
    return clampi(_line_index, 0, 6)

func _director_ease(t: float) -> float:
    t = clampf(t, 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

func _director_view() -> Vector2:
    return _owner.size if _owner.size.x > 1.0 and _owner.size.y > 1.0 else _owner.get_viewport_rect().size

func _director_fit(cam: Vector3) -> Vector3:
    var view: Vector2 = _director_view()
    var bounds: Rect2 = DIRECTOR_BOUNDS[_director_index()]
    var aspect: float = maxf(0.01, view.x / maxf(1.0, view.y))
    var h: float = minf(cam.z, minf(bounds.size.y, bounds.size.x * PAGE_RATIO / aspect) * 0.985)
    if _director_index() == 4:
        # Wide composition: no character is sacrificed to fill the screen.
        h = minf(1.0, 0.93 * PAGE_RATIO / aspect)
    var w: float = h * aspect / PAGE_RATIO
    return Vector3(clampf(cam.x, bounds.position.x + w * 0.5, bounds.end.x - w * 0.5), clampf(cam.y, bounds.position.y + h * 0.5, bounds.end.y - h * 0.5), h)

func _director_set_shots(animate: bool) -> void:
    _director_arrival = _director_fit(DIRECTOR_SHOTS[_director_index()])
    # Every transition begins at the last rendered shot, not a nominal endpoint.
    _director_origin = RU_SEQUENCE.fit_page(_director_last, _director_view()) if animate and _director_valid else _director_arrival
    _director_voice_u = 0.0

func _ru_begin_line(animate: bool) -> void:
    if not _active or _line().is_empty() or not is_instance_valid(_owner):
        return
    _voice.stop()
    _voice.stream = null
    _sfx.stop()
    _sfx.stream = null
    _panel_done = false
    _director_set_shots(animate)
    var line: Dictionary = _line()
    var seconds: float = float(DIRECTOR_TIMES[_director_index()]) if animate and _director_valid else 0.0
    var move: bool = seconds > 0.0 and _director_origin.distance_to(_director_arrival) > 0.0005
    var origin: Vector3 = _director_origin if move else _director_arrival
    _ru_sequence.begin(str(line.get("line_id", "")), str(_owner.get_path()), origin, _director_arrival, move, false, "pan" if move else "hold", not animate and _line_index == 0)
    if _ru_sequence.phase == "moving":
        _ru_sequence.move_duration = seconds
    _camera_now = _ru_sequence.current
    _phase = "ru_sequence"
    print("MIKA_DIRECTOR P81 ", _line_index + 1, " ", DIRECTOR_MODES[_director_index()], " seconds=", seconds if move else 0.0)

func _start_line(animate: bool) -> void:
    if _locale == "ru":
        _ru_begin_line(animate)
        return
    if not _active or _line().is_empty() or not is_instance_valid(_owner):
        return
    _voice.stop()
    _voice.stream = null
    _sfx.stop()
    _sfx.stream = null
    _panel_done = false
    _director_set_shots(animate)
    _camera_from = _director_origin
    _camera_target = _director_arrival
    _move_duration = float(DIRECTOR_TIMES[_director_index()]) if animate and _director_valid else 0.0
    if _camera_from.distance_to(_camera_target) <= 0.0005:
        _move_duration = 0.0
    _move_elapsed = 0.0
    _transition_style = "pan" if _move_duration > 0.015 else "hold"
    _transition_has_motion = _move_duration > 0.015
    _camera_now = _camera_from if _transition_has_motion else _camera_target
    _phase = "transition" if _transition_has_motion else "framing"
    _camera_commits = 0
    _render_seen = false
    _visible_hold_s = 0.0
    _emit_sync("CAMERA_START", "director panel=%s duration=%.3f" % [_panel, _move_duration])
    # No additional transition SFX or delay introduced on this page.

func _director_write(mat: ShaderMaterial, shot: Vector3) -> void:
    # A single viewport crop drives artwork, SVG and synchronization together.
    mat.set_shader_parameter("focus", Vector2(shot.x, shot.y))
    mat.set_shader_parameter("crop_height", shot.z)
    mat.set_shader_parameter("director_focus_a", Vector2(shot.x, shot.y))
    mat.set_shader_parameter("director_crop_a", shot.z)
    mat.set_shader_parameter("director_focus_b", Vector2(shot.x, shot.y))
    mat.set_shader_parameter("director_crop_b", shot.z)
    mat.set_shader_parameter("director_mix", 0.0)
    mat.set_shader_parameter("director_enabled", true)
    _director_shader_on = true
    _director_last = shot
    _director_valid = true

func camera_committed(delta: float) -> void:
    if _active and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            var actual: Vector3 = _ru_actual_shot()
            var moving: bool = _ru_sequence.phase == "moving" if _locale == "ru" else _phase == "transition"
            var speaking: bool = _ru_sequence.phase == "voice" if _locale == "ru" else _phase == "voice"
            var view: Vector2 = _director_view()
            var shot: Vector3 = actual
            if moving:
                var t: float = _ru_sequence.move_elapsed / maxf(_ru_sequence.move_duration, 0.001) if _locale == "ru" else _move_elapsed / maxf(_move_duration, 0.001)
                # No panel-local clamp during travel; only the whole page bounds.
                var a: Vector3 = RU_SEQUENCE.fit_page(_director_origin, view)
                var b: Vector3 = RU_SEQUENCE.fit_page(_director_arrival, view)
                shot = RU_SEQUENCE.fit_page(a.lerp(b, _director_ease(t)), view)
                _camera_now = shot
                if _locale == "ru":
                    _ru_sequence.current = shot
            elif _panel_done and _director_valid:
                # Hold the exact last rendered position at every audio completion.
                # Never force progress=1; that creates a visible jump before the next shot.
                shot = RU_SEQUENCE.fit_page(_director_last, view)
                _camera_now = shot
                if _locale == "ru":
                    _ru_sequence.current = shot
                    _ru_sequence.target = shot
            elif speaking:
                if _voice.stream != null and _voice.playing:
                    var duration: float = maxf(_voice.stream.get_length(), 0.001)
                    var measured: float = clampf((_voice.get_playback_position() + AudioServer.get_time_since_last_mix()) / duration, 0.0, 1.0)
                    # Monotonic, frame-rate-based movement; audio-buffer updates cannot snap the shot.
                    var predicted: float = minf(1.0, _director_voice_u + maxf(delta, 0.0) / duration)
                    var corrected: float = move_toward(predicted, measured, maxf(delta, 0.0) * 0.25 / duration)
                    _director_voice_u = clampf(maxf(_director_voice_u, corrected), 0.0, 1.0)
                var i: int = _director_index()
                var progress: float = _director_ease(_director_voice_u)
                shot = _director_arrival
                shot.z *= 1.0 + float(DIRECTOR_ZOOM[i]) * progress
                shot.x += float(DIRECTOR_DRIFT[i]) * progress
                shot.y += float(DIRECTOR_DY[i]) * progress
                shot = _director_fit(shot)
                _camera_now = shot
                if _locale == "ru":
                    _ru_sequence.current = shot
                    _ru_sequence.target = shot
            _director_write(mat, shot)
    # Shared render/voice gate remains responsible for starting MP3s and SVGs.
    super.camera_committed(delta)
    _director_place_bubble()

# Reuse the project's adaptive SVG node. Stable bottom anchor, independent of zoom.
func _director_place_bubble() -> void:
    if not _active or _line().is_empty() or _mika_adaptive == null:
        return
    if str(_mika_adaptive.get("_shown")) != str(_line().get("line_id", "")):
        return
    var bubble: TextureRect = _mika_adaptive.get("_bubble") as TextureRect
    if not is_instance_valid(bubble) or not bubble.visible or bubble.texture == null:
        return
    var view: Vector2 = _director_view()
    var natural: Vector2 = bubble.texture.get_size()
    if view.x < 30.0 or view.y < 30.0 or natural.x <= 0.0 or natural.y <= 0.0:
        return
    var i: int = _director_index()
    var scale_factor: float = minf(view.x * float(DIRECTOR_SVG_WIDTH[i]) / natural.x, view.y * float(DIRECTOR_SVG_HEIGHT[i]) / natural.y)
    var extent: Vector2 = natural * scale_factor
    bubble.size = extent
    # Author captions and greeting stay away from the characters' eyes.
    var x: float = (view.x - extent.x) * 0.5
    var y: float = view.y * 0.035
    if i in [0, 1, 2, 3]:
        x = view.x * 0.035
    if i in [2, 4, 5, 6]:
        y = view.y * 0.965 - extent.y
    bubble.position = Vector2(x, y)

func _on_clip_finished() -> void:
    if _active and _director_valid:
        _camera_now = _director_last
        if _locale == "ru":
            _ru_sequence.current = _director_last
            _ru_sequence.target = _director_last
    super._on_clip_finished()

func stop_sequence() -> void:
    if _director_shader_on and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            mat.set_shader_parameter("director_enabled", false)
    _director_shader_on = false
    _director_valid = false
    _director_voice_u = 0.0
    super.stop_sequence()

