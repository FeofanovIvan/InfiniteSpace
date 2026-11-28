extends "res://mika_motion_comic/scripts/ch01_modular_bridge_core.gd"

## CH06 P02: reuse the shared camera-first / independent MP3 sequencer.
## Whole-page camera, no panel masking, no parallel timing clock.
## Silent visuals use the same camera-render gate, not fake audio resources.
var _silent_remaining: float = 0.0

func _play_line() -> void:
    if str(_line().get("audio_kind", "")) != "silent":
        super._play_line()
        return
    var hold: float = maxf(0.12, float(_line().get("camera_visible_lead_s", 0.12)))
    if not _active or _phase != "framing" or not _render_seen or _camera_commits < 3 or _visible_hold_s < hold or not _camera_is_committed():
        return
    _silent_remaining = maxf(0.1, float(_line().get("visual_hold_s", 2.2)))
    _phase = "visual_hold"

func tick_before_camera(delta: float) -> void:
    if _active and _phase == "visual_hold":
        _silent_remaining -= maxf(0.0, delta)
        if _silent_remaining <= 0.0:
            _phase = "awaiting_panel"
            _panel_done = true
        return
    super.tick_before_camera(delta)

func _page_number() -> int:
    return 62

func _load_locale() -> void:
    var wanted: String = _effective_locale()
    if wanted == _locale and not _all_lines.is_empty() and _texture != null:
        return
    _locale = wanted
    _texture = null
    _data = {}
    _all_lines.clear()
    var path: String = "res://mika_motion_comic/ch06_timeline/%s/ch06_p02.json" % wanted
    if FileAccess.file_exists(path):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if parsed is Dictionary and str(parsed.get("page_id", "")) == "CH06_P02":
            _data = parsed
            _all_lines = parsed.get("lines", [])
    var pic: String = str(_data.get("image_path", ""))
    _texture = MIKA_ADAPTIVE_PILOT.base_from_legacy(pic)
    if _all_lines.is_empty() or _texture == null:
        push_error("CH06 P02: missing locale resources: " + wanted)
        _all_lines.clear()

func _p62_page_fit(cam: Vector3, view: Vector2) -> Vector3:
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
    return _p62_page_fit(cam, view)

func camera_state(panel: String, _elapsed: float, view: Vector2, _continuous: bool, _from_camera: Vector3) -> Vector3:
    if not is_active_for(panel):
        return Vector3(0.5, 0.5, 0.25)
    # Clamp to the WHOLE page only. Adjacent panels are deliberately allowed.
    return _p62_page_fit(_camera_now, view)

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

# MIKA_DIRECTOR_P62_V5_2_FAST_PAIR_AND_LEFT_MIKA — this subclass only; canonical camera remains the audio/SVG reference.
const DIRECTOR_MODES = ["hold", "hold", "dissolve", "dissolve", "dissolve", "dissolve", "dissolve", "dissolve", "dissolve", "dissolve", "dissolve", "dissolve"]
const DIRECTOR_TIMES = [0, 0, 0.75, 0.72, 0.85, 0.0, 0.64, 0.78, 0.78, 0.58, 0.58, 0.58]
const DIRECTOR_ZOOM = [0, 0, -0.025, -0.035, 0, 0, 0, 0, 0, 0, 0, 0]
const DIRECTOR_DRIFT = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
# Visual targets from the localized CH06 P02 page and original timeline.
const DIRECTOR_SHOTS = [Vector3(0.253, 0.131, 0.215), Vector3(0.253, 0.131, 0.215), Vector3(0.751, 0.131, 0.215), Vector3(0.186, 0.36, 0.21), Vector3(0.679, 0.363, 0.235), Vector3(0.679, 0.363, 0.235), Vector3(0.200, 0.645, 0.160), Vector3(0.686, 0.650, 0.31), Vector3(0.138, 0.903, 0.15), Vector3(0.388, 0.903, 0.15), Vector3(0.646, 0.903, 0.15), Vector3(0.882, 0.903, 0.15)]
# Approximate subject masks measured from the localized page; not verified against the clean art.
const DIRECTOR_MASKS = [
    [Rect2(0.075, 0.058, 0.12, 0.083)],
    [Rect2(0.075, 0.058, 0.12, 0.083)],
    [Rect2(0.6, 0.12, 0.22, 0.075)],
    [Rect2(0.11, 0.31, 0.15, 0.12)],
    [Rect2(0.48, 0.31, 0.12, 0.12), Rect2(0.76, 0.31, 0.18, 0.12)],
    [],
    [Rect2(0.1, 0.55, 0.21, 0.15)],
    [Rect2(0.51, 0.545, 0.13, 0.06), Rect2(0.78, 0.54, 0.15, 0.065), Rect2(0.64, 0.61, 0.1, 0.08), Rect2(0.76, 0.65, 0.17, 0.08), Rect2(0.42, 0.58, 0.1, 0.15)],
    [],
    [],
    [],
    []
]
# One SVG overlay on the EXISTING artwork Control. Never draws or replaces artwork.
const P62_ROW_CUTS = {"ru": [0.4466, 0.6408, 0.8058], "en": [0.4495, 0.5963, 0.8257], "pt_BR": [0.4261, 0.5826, 0.7913], "es": [0.4414, 0.6036, 0.8198], "fr": [0.4597, 0.6129, 0.8065], "de": [0.4569, 0.6293, 0.8017]}
const P62_CARD_IDS = [-1, -1, 2, 3, 4, -1, 5, 6, 7, 8, 9, 10]
const P62_CARD_ROOT = "res://mika_motion_comic/adaptive_pilot/ch06_p02/director_v4/"
var _p62_overlay: TextureRect
var _p62_overlay_key: String = ""
var _p62_row_completed: bool = false
var _p62_row_reached: int = 8
var _p62_row_time: float = 0.0
var _director_last: Vector3 = Vector3.ZERO
var _director_valid: bool = false
var _director_origin: Vector3 = Vector3.ZERO
var _director_arrival: Vector3 = Vector3.ZERO
var _director_shader_on: bool = false

func _director_index() -> int:
    return clampi(_line_index, 0, 11)

func _director_ease(t: float) -> float:
    t = clampf(t, 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

func _director_view() -> Vector2:
    return _owner.size if _owner.size.x > 1.0 and _owner.size.y > 1.0 else _owner.get_viewport_rect().size

func _p62_fit_beat(cam: Vector3, beat: int, view: Vector2) -> Vector3:
    var row: Dictionary = _all_lines[beat] as Dictionary
    var panel_bounds: Dictionary = _data.get("panel_bounds", {}) as Dictionary
    var raw: Variant = row.get("visual_bounds", panel_bounds.get(str(row.get("panel_id", "")), [0.0, 0.0, 1.0, 1.0]))
    if beat == 4 or beat == 5:
        # Birth and death of galaxies are presented as one linked pair; do not cut to a full separate fifth panel.
        raw = [0.389323, 0.25391, 0.580729, 0.218031]
    elif beat >= 8:
        raw = panel_bounds.get(str(row.get("panel_id", "")), raw)
    if beat == 6:
        # Keep Mika mostly alone in frame. A slight edge of the neighboring illustration is acceptable, but never the full adjacent panel.
        raw = [0.018, 0.485741, 0.360, 0.327507]
    var bounds: Rect2 = _rect(raw)
    var aspect: float = maxf(0.01, view.x / maxf(1.0, view.y))
    var h: float = minf(cam.z, minf(bounds.size.y, bounds.size.x * PAGE_RATIO / aspect) * 0.985)
    var w: float = h * aspect / PAGE_RATIO
    var center_x: float = bounds.position.x + w * 0.5 if beat == 6 else clampf(cam.x, bounds.position.x + w * 0.5, bounds.end.x - w * 0.5)
    return Vector3(center_x, clampf(cam.y, bounds.position.y + h * 0.5, bounds.end.y - h * 0.5), h)

func _director_fit(cam: Vector3) -> Vector3:
    return _p62_fit_beat(cam, _director_index(), _director_view())

func _director_set_shots(animate: bool) -> void:
    var beat: int = _director_index()
    # Do not revisit an illustration that the final voice has already shown.
    if _p62_row_completed and beat >= 9 and beat <= _p62_row_reached:
        _director_arrival = _director_last
    else:
        _director_arrival = _p62_fit_beat(DIRECTOR_SHOTS[beat], beat, _director_view())
    if beat == 8:
        _p62_row_time = 0.0
        _p62_row_reached = 8
    _director_origin = _director_last if animate and _director_valid else _director_arrival

func _ru_begin_line(animate: bool) -> void:
    if not _active or _line().is_empty() or not is_instance_valid(_owner):
        return
    _voice.stop()
    _voice.stream = null
    _sfx.stop()
    _sfx.stream = null
    _panel_done = false
    if not (_p62_row_completed and _director_index() >= 9):
        _p62_hide_card()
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
    print("MIKA_DIRECTOR P62 ", _line_index + 1, " ", DIRECTOR_MODES[_director_index()], " seconds=", seconds if move else 0.0)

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
    if not (_p62_row_completed and _director_index() >= 9):
        _p62_hide_card()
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

func _p62_hide_card() -> void:
    if is_instance_valid(_p62_overlay):
        _p62_overlay.hide()

func _p62_hide_legacy() -> void:
    if _mika_adaptive == null:
        return
    _mika_adaptive.hide_bubble()
    var bubble: TextureRect = _mika_adaptive.get("_bubble") as TextureRect
    if is_instance_valid(bubble):
        bubble.hide()
    for item in _mika_adaptive.get("_extra_nodes"):
        var extra: CanvasItem = item as CanvasItem
        if is_instance_valid(extra):
            extra.hide()

func _p62_card(beat: int) -> bool:
    _p62_hide_legacy()
    var card: int = int(P62_CARD_IDS[beat])
    if card < 0:
        _p62_hide_card()
        return true
    var artwork: Control = _owner.get("_artwork") as Control
    if artwork == null:
        return false
    if not is_instance_valid(_p62_overlay):
        _p62_overlay = TextureRect.new()
        _p62_overlay.name = "P62SingleSVGOverlay"
        _p62_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _p62_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        _p62_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        _p62_overlay.z_index = 40
        artwork.add_child(_p62_overlay)
    var key: String = _locale + "/" + str(card) + ("_side.svg" if beat == 6 else "_wide.svg")
    if key != _p62_overlay_key or _p62_overlay.texture == null:
        var path: String = P62_CARD_ROOT + key
        var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
        if tex == null and FileAccess.file_exists(path):
            var im: Image = Image.new()
            if im.load_svg_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
                tex = ImageTexture.create_from_image(im)
        if tex == null:
            _p62_hide_card()
            return false
        _p62_overlay.texture = tex
        _p62_overlay_key = key
        print("MIKA P62 SVG ", beat, " ", key)
    var view: Vector2 = _director_view()
    var natural: Vector2 = _p62_overlay.texture.get_size()
    # Hand-authored positions; overlays on the SAME screen, no separate art slots.
    var max_w: float = 0.86 if beat in [4,7,8] else 0.74
    var max_h: float = 0.31 if beat == 7 else 0.28
    if beat == 6:
        # Keep the question away from Mika's head: place it at the lower-left of the same page shot.
        var scale: float = minf(view.x * 0.44 / natural.x, view.y * 0.25 / natural.y)
        var bubble_extent: Vector2 = natural * scale
        _p62_overlay.size = bubble_extent
        _p62_overlay.position = Vector2(view.x * 0.035, view.y * 0.965 - bubble_extent.y)
        _p62_overlay.show()
        return true
    var factor: float = minf(view.x * max_w / natural.x, view.y * max_h / natural.y)
    var extent: Vector2 = natural * factor
    var at_top: bool = beat in [2,3]
    _p62_overlay.size = extent
    _p62_overlay.position = Vector2((view.x - extent.x) * 0.5, view.y * 0.035 if at_top else view.y * 0.965 - extent.y)
    _p62_overlay.show()
    return true

func _p62_row_shot(mat: ShaderMaterial, delta: float) -> void:
    var length: float = maxf(0.001, _voice.stream.get_length()) if _voice.stream != null else 1.0
    # Monotonic audiovisual clock: smooth the audio-block position between mixes.
    var audio_clock: float = clampf(_voice.get_playback_position() + AudioServer.get_time_since_last_mix(), 0.0, length)
    _p62_row_time = minf(length, maxf(_p62_row_time, move_toward(_p62_row_time + maxf(delta, 0.0), audio_clock, maxf(delta, 0.0) * 0.35)))
    var cuts: Array = P62_ROW_CUTS.get(_locale, P62_ROW_CUTS["ru"])
    var view: Vector2 = _director_view()
    var beat: int = 8
    var shot: Vector3 = _p62_fit_beat(DIRECTOR_SHOTS[8], 8, view)
    var moving: bool = false
    for k in range(3):
        var boundary: float = float(cuts[k]) * length
        # Smooth pan on the same page. Finish at the next phrase boundary.
        var previous_boundary: float = float(cuts[k - 1]) * length if k > 0 else 0.0
        var span: float = minf(0.68, (boundary - previous_boundary) * 0.70)
        span = maxf(0.10, span)
        if _p62_row_time < boundary - span:
            break
        var t: float = clampf((_p62_row_time - (boundary - span)) / span, 0.0, 1.0)
        var a: Vector3 = _p62_fit_beat(DIRECTOR_SHOTS[8+k], 8+k, view)
        var b: Vector3 = _p62_fit_beat(DIRECTOR_SHOTS[9+k], 9+k, view)
        shot = RU_SEQUENCE.fit_page(a.lerp(b, _director_ease(t)), view)
        beat = 9+k
        moving = t < 1.0
    _camera_now = shot
    if _locale == "ru":
        _ru_sequence.current = shot
        _ru_sequence.target = shot
    mat.set_shader_parameter("focus", Vector2(shot.x, shot.y))
    mat.set_shader_parameter("crop_height", shot.z)
    _director_write(mat, shot, shot, 0.0)
    if moving:
        _p62_hide_legacy()
        _p62_hide_card()
    else:
        _p62_row_reached = maxi(_p62_row_reached, beat)
        _p62_card(beat)

func camera_committed(delta: float) -> void:
    if not _active or not is_instance_valid(_owner):
        return
    var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
    if mat == null:
        return
    var i: int = _director_index()
    var moving: bool = _ru_sequence.phase == "moving" if _locale == "ru" else _phase == "transition"
    var speaking: bool = _ru_sequence.phase == "voice" if _locale == "ru" else _phase == "voice"
    if i == 8 and speaking and _voice.playing:
        _p62_row_shot(mat, delta)
        return
    if moving:
        var t: float = _ru_sequence.move_elapsed / maxf(_ru_sequence.move_duration, 0.001) if _locale == "ru" else _move_elapsed / maxf(_move_duration, 0.001)
        if i >= 9:
            var shot: Vector3 = RU_SEQUENCE.fit_page(_director_origin.lerp(_director_arrival, _director_ease(t)), _director_view())
            _director_write(mat, shot, shot, 0.0)
        else:
            _director_write(mat, RU_SEQUENCE.fit_page(_director_origin, _director_view()), RU_SEQUENCE.fit_page(_director_arrival, _director_view()), _director_ease(t))
    else:
        var shot: Vector3 = _ru_actual_shot()
        _director_write(mat, shot, shot, 0.0)
    if i <= 1:
        _p62_hide_card()
        super.camera_committed(delta)
        _director_place_bubble()
        return
    _p62_hide_legacy()
    if moving:
        _p62_hide_card()
    elif not _p62_card(maxi(i, _p62_row_reached) if _p62_row_completed and i >= 8 else i):
        return
    if str(_line().get("audio_kind", "")) == "silent":
        _director_silent_commit(delta)
        return
    if _locale == "ru":
        _ru_sequence.commit(_ru_actual_shot(), _ru_visible(), delta)
        if _ru_sequence.can_start(_ru_actual_shot(), _ru_visible()):
            _ru_play_line()
        return
    if _phase != "framing":
        return
    if not _camera_is_committed():
        _camera_commits = 0
        _render_seen = false
        _visible_hold_s = 0.0
        return
    _camera_commits += 1
    _visible_hold_s += maxf(delta,0.0)
    if _render_seen and _camera_commits >= 3 and _visible_hold_s >= maxf(0.12,float(_line().get("camera_visible_lead_s",0.12))):
        _play_line()

func _ru_visible() -> bool:
    if not _active or _director_index() <= 1:
        return super._ru_visible()
    var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial if is_instance_valid(_owner) else null
    if not is_instance_valid(_owner) or not _owner.is_visible_in_tree() or mat == null or _texture == null or mat.get_shader_parameter("artwork") != _texture:
        return false
    if _ru_sequence.phase == "voice" or _director_index() == 5:
        return true
    return is_instance_valid(_p62_overlay) and _p62_overlay.visible and _p62_overlay.texture != null

func _on_clip_finished() -> void:
    if _active and _director_index() == 8:
        # Never force the camera to a new coordinate on AudioStreamPlayer.finished.
        # Keep the actual last displayed shot; native silent cues can finish the row.
        _p62_row_completed = true
        _camera_now = _director_last
        if _locale == "ru":
            _ru_sequence.current = _director_last
            _ru_sequence.target = _director_last
    super._on_clip_finished()

func _director_silent_commit(delta: float) -> void:
    var moving: bool = _ru_sequence.phase == "moving" if _locale == "ru" else _phase == "transition"
    if _phase == "visual_hold" or _panel_done or moving:
        return
    if _locale == "ru":
        _ru_sequence.commit(_ru_actual_shot(), _ru_visible(), delta)
        if not _ru_sequence.can_start(_ru_actual_shot(), _ru_visible()):
            return
        _ru_sequence.reset()
    else:
        if _phase != "framing" or not _camera_is_committed():
            _camera_commits = 0
            _render_seen = false
            _visible_hold_s = 0.0
            return
        _camera_commits += 1
        _visible_hold_s += maxf(delta,0.0)
        if not _render_seen or _camera_commits < 3 or _visible_hold_s < maxf(0.12,float(_line().get("camera_visible_lead_s",0.12))):
            return
    _silent_remaining = maxf(0.1,float(_line().get("visual_hold_s",2.2)))
    if _director_index() == 5:
        # The fifth beat is no longer a standalone pause; keep only a very brief visual confirmation.
        _silent_remaining = 0.12
    if _p62_row_completed and _director_index() >= 9 and _director_index() <= _p62_row_reached:
        _silent_remaining = 0.05 if _director_index() < 11 else 0.85
    _phase = "visual_hold"
    print("MIKA P62 VISUAL_HOLD ", str(_line().get("line_id", "")))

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
    if i == 8:
        return # keep the existing five-part educational SVG layout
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
        # Preserve the existing layout whenever supplemental graphics are present.
        return
    var best: Rect2 = Rect2()
    var best_scale: float = 0.0
    var best_score: float = 0.0
    for region in regions:
        var width_limit: float = 0.92 if i in [1, 2, 3, 4, 6, 7] else 0.88
        var height_limit: float = 0.66 if i in [0, 1] else 0.56
        var factor: float = minf(minf(region.size.x, view.x * width_limit) / natural.x, minf(region.size.y, view.y * height_limit) / natural.y)
        # Size is the priority; favour lower/right corners only for near ties.
        var lower_bias: float = 0.16 if i in [4, 6, 7] else 0.035
        var score: float = factor * (1.0 + lower_bias * region.get_center().y / view.y + 0.025 * region.get_center().x / view.x)
        if score > best_score:
            best_score = score
            best_scale = factor
            best = region
    if best_scale <= 0.0:
        return
    var target_size: Vector2 = natural * best_scale
    bubble.size = target_size
    # Narration at the top, dialogue in the largest face-safe strip.
    bubble.position = Vector2(best.get_center().x - target_size.x * 0.5, best.position.y if i in [0, 1, 2, 3] else best.end.y - target_size.y)

func stop_sequence() -> void:
    if is_instance_valid(_p62_overlay):
        _p62_overlay.hide()
        _p62_overlay.queue_free()
    _p62_overlay = null
    _p62_overlay_key = ""
    _p62_row_completed = false
    _p62_row_reached = 8
    _p62_row_time = 0.0
    if _director_shader_on and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            mat.set_shader_parameter("director_enabled", false)
    _director_shader_on = false
    _director_valid = false
    super.stop_sequence()

