extends "res://mika_motion_comic/scripts/ch01_modular_bridge_core.gd"
## CH01 P07: existing shared sequencer, page-specific camera composition.
func _page_number() -> int:
    return 7

func _camera_for_line(line: Dictionary) -> Vector3:
    return _p07_fit(_vec(line.get("camera_target", [])), str(line.get("panel_id", "")), _owner.size if _owner != null else Vector2(1280, 720))

func _p07_fit(cam: Vector3, panel: String, view: Vector2) -> Vector3:
    var bounds: Rect2 = _rect((_data.get("panel_bounds", {}) as Dictionary).get(panel, [0.0, 0.0, 1.0, 1.0]))
    var aspect: float = clampf(view.x / maxf(1.0, view.y), 0.4, 3.25)
    var h: float = minf(cam.z, minf(bounds.size.y, bounds.size.x * PAGE_RATIO / aspect) * 0.985)
    var w: float = h * aspect / PAGE_RATIO
    return Vector3(clampf(cam.x, bounds.position.x + w * 0.5, bounds.end.x - w * 0.5), clampf(cam.y, bounds.position.y + h * 0.5, bounds.end.y - h * 0.5), h)

func camera_state(panel: String, _elapsed: float, view: Vector2, _continuous: bool, _from_camera: Vector3) -> Vector3:
    if not is_active_for(panel):
        return Vector3(0.5, 0.5, 0.25)
    return _p07_fit(_camera_now, panel, view)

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
        _owner.set("_page_seven_texture", _texture)
        _camera_now = _camera_for_line(_line())
        _start_line(false)
        _owner.call("_update_camera")

# MIKA_DIRECTOR_P07_V2_PROFESSOR — this subclass only; canonical camera remains the audio/SVG reference.
const DIRECTOR_MODES = ["hold", "pan", "pan", "pan", "pan", "dissolve", "hold", "pan", "dissolve", "pan", "pan", "hold", "dissolve", "hold"]
const DIRECTOR_TIMES = [0, 0.75, 0.76, 0.95, 0.65, 0.44, 0, 0.85, 0.44, 0.75, 0.82, 0, 0.5, 0]
const DIRECTOR_ZOOM = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
const DIRECTOR_DRIFT = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
# Artwork-space shots and masks measured from the clean P07 report, independent of locale.
const DIRECTOR_SHOTS = [Vector3(0.29, 0.124, 0.179), Vector3(0.213, 0.151, 0.119), Vector3(0.425, 0.161, 0.105), Vector3(0.624, 0.113, 0.14), Vector3(0.817, 0.073, 0.123), Vector3(0.383, 0.321, 0.171), Vector3(0.383, 0.321, 0.171), Vector3(0.825, 0.282, 0.142), Vector3(0.425, 0.481, 0.15), Vector3(0.18, 0.514, 0.147), Vector3(0.648, 0.558, 0.147), Vector3(0.648, 0.558, 0.147), Vector3(0.5, 0.806, 0.315), Vector3(0.5, 0.806, 0.315)]
# Each mask encloses the subject's expression (or the relevant object), not the old lettering.
const DIRECTOR_MASKS = [
    [Rect2(0.25, 0.078, 0.17, 0.07)],
    [Rect2(0.191, 0.122, 0.04, 0.039)],
    [Rect2(0.397, 0.136, 0.038, 0.036)],
    [Rect2(0.581, 0.09, 0.082, 0.053)],
    [Rect2(0.779, 0.032, 0.074, 0.055)],
    [Rect2(0.322, 0.277, 0.131, 0.069)],
    [Rect2(0.322, 0.277, 0.131, 0.069)],
    [Rect2(0.785, 0.232, 0.085, 0.053)],
    [Rect2(0.375, 0.436, 0.085, 0.066)],
    [Rect2(0.132, 0.464, 0.095, 0.067)],
    [Rect2(0.61, 0.531, 0.053, 0.039)],
    [Rect2(0.61, 0.531, 0.053, 0.039)],
    [Rect2(0.16, 0.771, 0.15, 0.074), Rect2(0.752, 0.751, 0.116, 0.087)],
    [Rect2(0.16, 0.771, 0.15, 0.074), Rect2(0.752, 0.751, 0.116, 0.087)]
]
var _director_last: Vector3 = Vector3.ZERO
var _director_valid: bool = false
var _director_origin: Vector3 = Vector3.ZERO
var _director_arrival: Vector3 = Vector3.ZERO
var _director_shader_on: bool = false

func _director_index() -> int:
    return clampi(_line_index, 0, 13)

func _director_ease(t: float) -> float:
    t = clampf(t, 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

func _director_view() -> Vector2:
    return _owner.size if _owner.size.x > 1.0 and _owner.size.y > 1.0 else _owner.get_viewport_rect().size

func _director_fit(cam: Vector3) -> Vector3:
    return _p07_fit(cam, _panel, _director_view())

func _director_set_shots(animate: bool) -> void:
    _director_arrival = _director_fit(DIRECTOR_SHOTS[_director_index()])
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
    print("MIKA_DIRECTOR P07 ", _line_index + 1, " ", DIRECTOR_MODES[_director_index()], " seconds=", seconds if move else 0.0)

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
                shot.x += float(DIRECTOR_DRIFT[_director_index()]) * _director_ease(u)
                shot = _director_fit(shot)
                _director_write(mat, shot, shot, 0.0)
            else:
                _director_write(mat, actual, actual, 0.0)
    super.camera_committed(delta)
    _director_place_bubble()

# Split a screen rectangle into non-overlapping safe strips around a protected subject.
func _director_subtract(region: Rect2, mask: Rect2) -> Array[Rect2]:
    var result: Array[Rect2] = []
    var cut: Rect2 = region.intersection(mask)
    if not cut.has_area():
        result.append(region)
        return result
    # Overlapping alternatives are intentional: choose a single largest available rectangle.
    for candidate in [Rect2(region.position, Vector2(cut.position.x - region.position.x, region.size.y)), Rect2(Vector2(cut.end.x, region.position.y), Vector2(region.end.x - cut.end.x, region.size.y)), Rect2(region.position, Vector2(region.size.x, cut.position.y - region.position.y)), Rect2(Vector2(region.position.x, cut.end.y), Vector2(region.size.x, region.end.y - cut.end.y))]:
        if candidate.has_area():
            result.append(candidate)
    return result

func _director_project(mask: Rect2, shot: Vector3, view: Vector2) -> Rect2:
    var extent: Vector2 = Vector2(shot.z * view.x / view.y / PAGE_RATIO, shot.z)
    var origin: Vector2 = Vector2(shot.x, shot.y) - extent * 0.5
    return Rect2((mask.position - origin) / extent * view, mask.size / extent * view)

func _director_place_bubble() -> void:
    if not _active or _line().is_empty() or _mika_adaptive == null:
        return
    if str(_mika_adaptive.get("_shown")) != str(_line().get("line_id", "")):
        return
    var bubble: TextureRect = _mika_adaptive.get("_bubble") as TextureRect
    if not is_instance_valid(bubble) or not bubble.visible or bubble.texture == null:
        return
    var view: Vector2 = _director_view()
    if view.x < 30.0 or view.y < 30.0:
        return
    var i: int = _director_index()
    var arrival: Vector3 = _director_fit(DIRECTOR_SHOTS[i])
    var ending: Vector3 = arrival
    ending.x += float(DIRECTOR_DRIFT[i])
    ending.z *= 1.0 + float(DIRECTOR_ZOOM[i])
    ending = _director_fit(ending)
    var inset: Vector2 = Vector2(maxf(12.0, view.x * 0.035), maxf(12.0, view.y * 0.035))
    var safe: Rect2 = Rect2(inset, view - inset * 2.0)
    var regions: Array[Rect2] = [safe]
    for raw in DIRECTOR_MASKS[i]:
        var mask: Rect2 = raw
        # Use the union of beginning and ending projections: lettering stays fixed during voice.
        var protected: Rect2 = _director_project(mask, arrival, view).merge(_director_project(mask, ending, view)).grow(maxf(10.0, view.y * 0.018))
        var next: Array[Rect2] = []
        for region in regions:
            next.append_array(_director_subtract(region, protected))
        regions = next
    var natural: Vector2 = bubble.texture.get_size()
    if natural.x <= 0.0 or natural.y <= 0.0:
        return
    var extra_nodes: Array[TextureRect] = []
    for item in _mika_adaptive.get("_extra_nodes"):
        var extra: TextureRect = item as TextureRect
        if is_instance_valid(extra) and extra.visible and extra.texture != null:
            extra_nodes.append(extra)
    if not extra_nodes.is_empty():
        if str(_line().get("line_id", "")) == "CH01_P07_L008" and extra_nodes.size() == 3:
            var professor_mask: Rect2 = DIRECTOR_MASKS[i][0]
            var face: Rect2 = _director_project(professor_mask, arrival, view).merge(_director_project(professor_mask, ending, view)).grow(maxf(10.0, view.y * 0.018))
            if _director_place_professor(bubble, extra_nodes, safe, face, view):
                return
        _director_place_group(bubble, extra_nodes, regions, view)
        return
    var best: Rect2 = Rect2()
    var best_scale: float = 0.0
    var best_score: float = 0.0
    for region in regions:
        var factor: float = minf(minf(region.size.x, view.x * 0.76) / natural.x, minf(region.size.y, view.y * 0.64) / natural.y)
        # Size is the priority; favour lower/right corners only for near ties.
        var score: float = factor * (1.0 + 0.035 * region.get_center().y / view.y + 0.025 * region.get_center().x / view.x)
        if score > best_score:
            best_score = score
            best_scale = factor
            best = region
    if best_scale <= 0.0:
        return
    var target_size: Vector2 = natural * best_scale
    bubble.size = target_size
    bubble.position = best.end - target_size

# P07 L008 only: the main caption below the face, one mini caption left,
# two right. All three use actual texture aspect ratios, never crop/stretch.
func _director_place_professor(primary: TextureRect, extras: Array[TextureRect], safe: Rect2, face: Rect2, view: Vector2) -> bool:
    var gap: float = maxf(6.0, view.y * 0.012)
    var ratio: float = primary.texture.get_size().y / maxf(1.0, primary.texture.get_size().x)
    var bottom_y: float = maxf(safe.position.y, face.end.y + gap)
    var available_h: float = safe.end.y - bottom_y
    var pw: float = minf(minf(safe.size.x, view.x * 0.76), minf(available_h, view.y * 0.32) / maxf(ratio, 0.001))
    if pw <= 0.0:
        return false
    var ph: float = pw * ratio
    var main_rect: Rect2 = Rect2(Vector2(safe.get_center().x - pw * 0.5, safe.end.y - ph), Vector2(pw, ph))
    var left_end: float = minf(safe.end.x, face.position.x - gap)
    var right_start: float = maxf(safe.position.x, face.end.x + gap)
    var mini_end: float = main_rect.position.y - gap
    var left: Rect2 = Rect2(safe.position, Vector2(left_end - safe.position.x, mini_end - safe.position.y))
    var right: Rect2 = Rect2(Vector2(right_start, safe.position.y), Vector2(safe.end.x - right_start, mini_end - safe.position.y))
    if not left.has_area() or not right.has_area() or right.size.y <= gap:
        return false
    var ratios: Array[float] = []
    for item in extras:
        ratios.append(item.texture.get_size().y / maxf(1.0, item.texture.get_size().x))
    # One left / two right; balance widths without shrinking the primary caption.
    var lw: float = minf(minf(left.size.x, view.x * 0.34), left.size.y / maxf(0.001, ratios[0]))
    var rw: float = minf(minf(right.size.x, view.x * 0.34), (right.size.y - gap) / maxf(0.001, ratios[1] + ratios[2]))
    if lw <= 0.0 or rw <= 0.0:
        return false
    # Limit disparity between the two sides, while allowing different SVG proportions.
    lw = minf(lw, rw * 1.20)
    rw = minf(rw, lw * 1.20)
    var lh: float = lw * ratios[0]
    var rh1: float = rw * ratios[1]
    var rh2: float = rw * ratios[2]
    var ly: float = left.position.y + (left.size.y - lh) * 0.5
    var ry: float = right.position.y + (right.size.y - rh1 - rh2 - gap) * 0.5
    primary.position = main_rect.position
    primary.size = main_rect.size
    extras[0].position = Vector2(left.position.x, ly)
    extras[0].size = Vector2(lw, lh)
    extras[1].position = Vector2(right.end.x - rw, ry)
    extras[1].size = Vector2(rw, rh1)
    extras[2].position = Vector2(right.end.x - rw, ry + rh1 + gap)
    extras[2].size = Vector2(rw, rh2)
    return true

# P07 display-only captions: reflow existing nodes, never add or drop a cue.
func _director_place_group(primary: TextureRect, extras: Array[TextureRect], regions: Array[Rect2], view: Vector2) -> void:
    var primary_ratio: float = primary.texture.get_size().y / maxf(1.0, primary.texture.get_size().x)
    var secondary_ratios: Array[float] = []
    var secondary_sum: float = 0.0
    for item in extras:
        var ratio: float = item.texture.get_size().y / maxf(1.0, item.texture.get_size().x)
        secondary_ratios.append(ratio)
        secondary_sum += ratio
    var gap: float = maxf(6.0, view.y * 0.012)
    var best: Rect2 = Rect2()
    var best_width: float = 0.0
    var best_side: bool = false
    const SECONDARY: float = 0.72
    for region in regions:
        # Vertical stack: all cards share one safe strip.
        var available_h: float = region.size.y - gap * extras.size()
        var stacked: float = minf(minf(region.size.x, view.x * 0.83), available_h / maxf(0.001, primary_ratio + SECONDARY * secondary_sum))
        if stacked > best_width:
            best_width = stacked
            best = region
            best_side = false
        # Side by side: main caption and a stack of smaller supplementary notes.
        var side: float = minf(minf((region.size.x - gap) / (1.0 + SECONDARY), view.x * 0.62), minf(region.size.y / maxf(primary_ratio, 0.001), (region.size.y - gap * (extras.size() - 1)) / maxf(0.001, SECONDARY * secondary_sum)))
        if side > best_width:
            best_width = side
            best = region
            best_side = true
    if best_width <= 0.0:
        return
    var pw: float = best_width
    var ew: float = pw * SECONDARY
    var ph: float = pw * primary_ratio
    var eh: float = ew * secondary_sum + gap * (extras.size() - 1)
    var total_w: float = pw + gap + ew if best_side else pw
    var total_h: float = maxf(ph, eh) if best_side else ph + gap + eh
    var origin: Vector2 = best.end - Vector2(total_w, total_h)
    primary.position = origin
    primary.size = Vector2(pw, ph)
    var x: float = origin.x + pw + gap if best_side else origin.x + pw - ew
    var y: float = origin.y if best_side else origin.y + ph + gap
    for i in range(extras.size()):
        var item: TextureRect = extras[i]
        var height: float = ew * secondary_ratios[i]
        item.position = Vector2(x, y)
        item.size = Vector2(ew, height)
        y += height + gap

func stop_sequence() -> void:
    if _director_shader_on and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            mat.set_shader_parameter("director_enabled", false)
    _director_shader_on = false
    _director_valid = false
    super.stop_sequence()
