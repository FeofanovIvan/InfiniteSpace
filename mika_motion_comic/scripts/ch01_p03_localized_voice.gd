extends "res://mika_motion_comic/scripts/ch01_modular_bridge_core.gd"
func _page_number() -> int:
    return 3

# MIKA_DIRECTOR_P03_V4_LARGE_THOUGHT — this subclass only; canonical camera remains the audio/SVG reference.
const DIRECTOR_MODES = ["hold", "pan", "pan", "pan", "dissolve", "pan", "dissolve", "pan"]
const DIRECTOR_TIMES = [0.0, 0.94, 0.90, 0.96, 0.42, 0.86, 0.48, 0.82]
const DIRECTOR_ZOOM = [0.0, 0.0, 0.0, -0.025, 0.0, -0.035, -0.035, 0.0]
const DIRECTOR_DRIFT = [0.0, 0.0, 0.0, 0.0, 0.0, 0.012, 0.010, 0.0]
# Measured on the clean P03 page from MIKA_Blur_Report.zip (second drawing, left middle panel).
# This is artwork geometry, NOT the old SVG coordinates.
const DIRECTOR_FACE_LINE = "CH01_P03_L005"
const DIRECTOR_MIKA_HEAD = Rect2(0.109, 0.520, 0.171, 0.083)
const DIRECTOR_MIKA_SHOT = Vector3(0.213, 0.582, 0.200)
var _director_last: Vector3 = Vector3.ZERO
var _director_valid: bool = false
var _director_origin: Vector3 = Vector3.ZERO
var _director_arrival: Vector3 = Vector3.ZERO
var _director_shader_on: bool = false

func _director_index() -> int:
    return clampi(_line_index, 0, 7)

func _director_ease(t: float) -> float:
    t = clampf(t, 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

func _director_view() -> Vector2:
    return _owner.size if _owner.size.x > 1.0 and _owner.size.y > 1.0 else _owner.get_viewport_rect().size

func _director_fit(cam: Vector3) -> Vector3:
    var bounds: Rect2 = _rect((_data.get("panel_bounds", {}) as Dictionary).get(_panel, [0.0, 0.0, 1.0, 1.0]))
    var view: Vector2 = _director_view()
    return _panel_limited_camera(cam, bounds, maxf(0.3, view.x / maxf(1.0, view.y)))

func _director_thought_shot() -> Vector3:
    # Keep the eyes, brow and mouth visible even on ultrawide displays.
    var shot: Vector3 = _director_fit(DIRECTOR_MIKA_SHOT)
    var lo: float = DIRECTOR_MIKA_HEAD.end.y - shot.z * 0.5 + 0.003
    var hi: float = DIRECTOR_MIKA_HEAD.position.y + shot.z * 0.5 - 0.003
    if lo <= hi:
        shot.y = clampf(shot.y, lo, hi)
    else:
        shot.y = DIRECTOR_MIKA_HEAD.get_center().y
    return _director_fit(shot)

func _director_set_shots(animate: bool) -> void:
    var target: Vector3 = _camera_for_line(_line())
    if str(_line().get("line_id", "")) == DIRECTOR_FACE_LINE:
        target = DIRECTOR_MIKA_SHOT
    _director_arrival = _director_thought_shot() if str(_line().get("line_id", "")) == DIRECTOR_FACE_LINE else _director_fit(target)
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
    print("MIKA_DIRECTOR P03 ", _line_index + 1, " ", DIRECTOR_MODES[_director_index()], " seconds=", seconds if move else 0.0)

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
            var face_line: bool = str(_line().get("line_id", "")) == DIRECTOR_FACE_LINE
            if face_line:
                actual = _director_thought_shot()
            var moving: bool = _ru_sequence.phase == "moving" if _locale == "ru" else _phase == "transition"
            var speaking: bool = _ru_sequence.phase == "voice" if _locale == "ru" else _phase == "voice"
            var ended: bool = _panel_done
            var view: Vector2 = _director_view()
            if moving:
                var t: float = _ru_sequence.move_elapsed / maxf(_ru_sequence.move_duration, 0.001) if _locale == "ru" else _move_elapsed / maxf(_move_duration, 0.001)
                t = _director_ease(t)
                var a: Vector3 = RU_SEQUENCE.fit_page(_director_origin, view)
                var b: Vector3 = RU_SEQUENCE.fit_page(_director_arrival, view)
                if face_line:
                    b = _director_thought_shot()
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
                shot.x += float(DIRECTOR_DRIFT[_director_index()]) * _director_ease(u)
                shot = _director_fit(shot)
                _director_write(mat, shot, shot, 0.0)
            else:
                _director_write(mat, actual, actual, 0.0)
    super.camera_committed(delta)
    _director_place_mika_bubble()

func _director_place_mika_bubble() -> void:
    # Shared adaptive layout loads the existing SVG and gates voice. We only
    # re-position this one visible bubble, in the same render frame.
    if not _active or str(_line().get("line_id", "")) != DIRECTOR_FACE_LINE:
        return
    if _mika_adaptive == null or str(_mika_adaptive.get("_shown")) != DIRECTOR_FACE_LINE:
        return
    var bubble: TextureRect = _mika_adaptive.get("_bubble") as TextureRect
    if not is_instance_valid(bubble) or not bubble.visible or bubble.texture == null:
        return
    var view: Vector2 = _director_view()
    if view.x < 30.0 or view.y < 30.0:
        return
    # Static optical shot during this line. Project the protected head box
    # into screen coordinates using the same page ratio as the shader.
    var shot: Vector3 = _director_thought_shot()
    var extent: Vector2 = Vector2(shot.z * view.x / view.y / PAGE_RATIO, shot.z)
    var origin: Vector2 = Vector2(shot.x, shot.y) - extent * 0.5
    var head: Rect2 = Rect2((DIRECTOR_MIKA_HEAD.position - origin) / extent * view, DIRECTOR_MIKA_HEAD.size / extent * view)
    var gap: float = maxf(10.0, view.y * 0.022)
    head = head.grow(gap)
    var inset: Vector2 = Vector2(maxf(12.0, view.x * 0.035), maxf(12.0, view.y * 0.035))
    var safe: Rect2 = Rect2(inset, view - inset * 2.0)
    var right: float = clampf(head.end.x, safe.position.x, safe.end.x)
    var top: float = clampf(head.position.y, safe.position.y, safe.end.y)
    var bottom: float = clampf(head.end.y, safe.position.y, safe.end.y)
    # All three regions are disjoint from the protected expression.
    # Full bottom strip first, top strip second, right strip as fallback.
    var regions: Array[Rect2] = [
        Rect2(Vector2(safe.position.x, bottom), Vector2(safe.size.x, safe.end.y - bottom)),
        Rect2(safe.position, Vector2(safe.size.x, top - safe.position.y)),
        Rect2(Vector2(right, safe.position.y), Vector2(safe.end.x - right, safe.size.y))
    ]
    var natural: Vector2 = bubble.texture.get_size()
    if natural.x <= 0.0 or natural.y <= 0.0:
        return
    var best: Rect2 = Rect2()
    var best_scale: float = 0.0
    var best_index: int = -1
    for i in range(regions.size()):
        var region: Rect2 = regions[i]
        if region.size.x <= 1.0 or region.size.y <= 1.0:
            continue
        var factor: float = minf(minf(region.size.x, view.x * 0.76) / natural.x, minf(region.size.y, view.y * 0.68) / natural.y)
        # Prefer lower-right if the alternative is only marginally larger.
        if best_index < 0 or factor > best_scale * 1.08:
            best_scale = factor
            best = region
            best_index = i
    if best_scale <= 0.0:
        return
    var target_size: Vector2 = natural * best_scale
    var y: float = best.position.y if best_index == 1 else best.end.y - target_size.y
    bubble.size = target_size
    bubble.position = Vector2(best.end.x - target_size.x, y)


func stop_sequence() -> void:
    if _director_shader_on and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            mat.set_shader_parameter("director_enabled", false)
    _director_shader_on = false
    _director_valid = false
    super.stop_sequence()
