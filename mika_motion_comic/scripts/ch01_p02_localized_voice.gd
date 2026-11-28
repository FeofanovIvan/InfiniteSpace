extends "res://mika_motion_comic/scripts/ch01_modular_bridge_core.gd"
func _page_number() -> int:
    return 2

# MIKA_DIRECTOR_P02_V1 — this subclass only; canonical camera remains the audio/SVG reference.
const DIRECTOR_MODES = ["hold", "dissolve", "hold", "pan", "dissolve", "pan"]
const DIRECTOR_TIMES = [0.0, 0.46, 0.0, 0.86, 0.48, 0.82]
const DIRECTOR_ZOOM = [-0.06, 0.0, 0.0, -0.035, -0.04, 0.0]
var _director_last: Vector3 = Vector3.ZERO
var _director_valid: bool = false
var _director_origin: Vector3 = Vector3.ZERO
var _director_arrival: Vector3 = Vector3.ZERO
var _director_shader_on: bool = false

func _director_index() -> int:
    return clampi(_line_index, 0, 5)

func _director_ease(t: float) -> float:
    t = clampf(t, 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

func _director_view() -> Vector2:
    return _owner.size if _owner.size.x > 1.0 and _owner.size.y > 1.0 else _owner.get_viewport_rect().size

func _director_fit(cam: Vector3) -> Vector3:
    var bounds: Rect2 = _rect((_data.get("panel_bounds", {}) as Dictionary).get(_panel, [0.0, 0.0, 1.0, 1.0]))
    var view: Vector2 = _director_view()
    return _panel_limited_camera(cam, bounds, maxf(0.3, view.x / maxf(1.0, view.y)))

func _director_set_shots(animate: bool) -> void:
    _director_arrival = _director_fit(_camera_for_line(_line()))
    _director_origin = _director_last if animate and _director_valid else _director_arrival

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
    print("MIKA_DIRECTOR P02 ", _line_index + 1, " ", DIRECTOR_MODES[_director_index()], " seconds=", seconds if move else 0.0)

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
    if _transition_has_motion and str(DIRECTOR_MODES[_director_index()]) == "pan":
        _play_move_effect(_line())

func _director_write(mat: ShaderMaterial, first: Vector3, second: Vector3, blend: float) -> void:
    mat.set_shader_parameter("director_focus_a", Vector2(first.x, first.y))
    mat.set_shader_parameter("director_crop_a", first.z)
    mat.set_shader_parameter("director_focus_b", Vector2(second.x, second.y))
    mat.set_shader_parameter("director_crop_b", second.z)
    mat.set_shader_parameter("director_mix", blend)
    mat.set_shader_parameter("director_enabled", true)
    _director_shader_on = true
    _director_last = first if blend < 0.5 else second
    _director_valid = true

func camera_committed(delta: float) -> void:
    if _active and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            # The shared FSM and SVG read focus/crop_height, not these optical uniforms.
            var actual: Vector3 = _ru_actual_shot()
            var moving: bool = _ru_sequence.phase == "moving" if _locale == "ru" else _phase == "transition"
            var speaking: bool = _ru_sequence.phase == "voice" if _locale == "ru" else _phase == "voice"
            var ended: bool = _panel_done
            var view: Vector2 = _director_view()
            if moving:
                var t: float = _ru_sequence.move_elapsed / maxf(_ru_sequence.move_duration, 0.001) if _locale == "ru" else _move_elapsed / maxf(_move_duration, 0.001)
                t = _director_ease(t)
                var a: Vector3 = RU_SEQUENCE.fit_page(_director_origin, view)
                var b: Vector3 = RU_SEQUENCE.fit_page(_director_arrival, view)
                if str(DIRECTOR_MODES[_director_index()]) == "dissolve":
                    _director_write(mat, a, b, t)
                else:
                    var shot: Vector3 = RU_SEQUENCE.fit_page(a.lerp(b, t), view)
                    _director_write(mat, shot, shot, 0.0)
            elif speaking or ended:
                var u: float = 1.0 if ended else 0.0
                if speaking and _voice.stream != null:
                    u = _voice.get_playback_position() / maxf(_voice.stream.get_length(), 0.001)
                var shot: Vector3 = actual
                shot.z *= 1.0 + float(DIRECTOR_ZOOM[_director_index()]) * _director_ease(u)
                shot = _director_fit(shot)
                _director_write(mat, shot, shot, 0.0)
            else:
                _director_write(mat, actual, actual, 0.0)
    super.camera_committed(delta)

func stop_sequence() -> void:
    if _director_shader_on and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            mat.set_shader_parameter("director_enabled", false)
    _director_shader_on = false
    _director_valid = false
    super.stop_sequence()
