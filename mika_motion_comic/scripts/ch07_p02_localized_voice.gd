extends "res://mika_motion_comic/scripts/ch01_modular_bridge_core.gd"

## CH07 P02: reuse the shared camera-first / independent MP3 sequencer.
## Whole-page camera, no panel masking, no parallel timing clock.
func _page_number() -> int:
    return 72

func _load_locale() -> void:
    var wanted: String = _effective_locale()
    if wanted == _locale and not _all_lines.is_empty() and _texture != null:
        return
    _locale = wanted
    _texture = null
    _data = {}
    _all_lines.clear()
    var path: String = "res://mika_motion_comic/ch07_timeline/%s/ch07_p02.json" % wanted
    if FileAccess.file_exists(path):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if parsed is Dictionary and str(parsed.get("page_id", "")) == "CH07_P02":
            _data = parsed
            _all_lines = parsed.get("lines", [])
    var pic: String = str(_data.get("image_path", ""))
    _texture = MIKA_ADAPTIVE_PILOT.base_from_legacy(pic)
    if _all_lines.is_empty() or _texture == null:
        push_error("CH07 P02: missing locale resources: " + wanted)
        _all_lines.clear()

func _p72_page_fit(cam: Vector3, view: Vector2) -> Vector3:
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
    return _p72_page_fit(cam, view)

func camera_state(panel: String, _elapsed: float, view: Vector2, _continuous: bool, _from_camera: Vector3) -> Vector3:
    if not is_active_for(panel):
        return Vector3(0.5, 0.5, 0.25)
    # Clamp to the WHOLE page only. Adjacent panels are deliberately allowed.
    return _p72_page_fit(_camera_now, view)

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

# MIKA_DIRECTOR_P72_V1_CONTINUOUS_PAGE — this subclass only; canonical camera remains the audio/SVG reference.
const DIRECTOR_MODES = ["hold", "pan", "pan", "hold", "pan", "pan", "pan", "pan", "pan"]
const DIRECTOR_TIMES = [0, 0.78, 1.05, 0.42, 1.05, 1.15, 1.05, 1.15, 1.05]
const DIRECTOR_SHOTS = [Vector3(0.715, 0.170, 0.245), Vector3(0.499, 0.176, 0.298), Vector3(0.165, 0.451, 0.145), Vector3(0.165, 0.451, 0.145), Vector3(0.62, 0.451, 0.145), Vector3(0.250, 0.671, 0.195), Vector3(0.741, 0.671, 0.193), Vector3(0.256, 0.884, 0.185), Vector3(0.743, 0.881, 0.190)]
const P72_KEYS = ["L001", "L002", "L003", "L004_visual_a", "L005_visual_a", "L006", "L007", "L008", "L009"]
const P72_SECOND = {3:"L004_visual_b",4:"L005_visual_b"}
# Estimated sentence boundaries, not word-aligned timestamps. Existing MP3s stay intact.
const P72_CUTS = {"ru":[0.28,0.39],"en":[0.32,0.41],"pt_BR":[0.31,0.40],"es":[0.31,0.39],"fr":[0.32,0.40],"de":[0.31,0.40]}
const P72_ROOT = "res://mika_motion_comic/adaptive_pilot/ch07_p02/director_v1/"
var _p72_overlay: TextureRect
var _p72_key: String = ""
var _director_last: Vector3 = Vector3.ZERO
var _director_valid: bool = false
var _director_origin: Vector3 = Vector3.ZERO
var _director_arrival: Vector3 = Vector3.ZERO
var _director_shader_on: bool = false
var _director_voice_u: float = 0.0

func _director_index() -> int:
    return clampi(_line_index, 0, 8)

func _director_ease(t: float) -> float:
    t = clampf(t, 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

func _director_view() -> Vector2:
    return _owner.size if _owner.size.x > 1.0 and _owner.size.y > 1.0 else _owner.get_viewport_rect().size

func _director_fit(cam: Vector3, beat: int = -1) -> Vector3:
    var view: Vector2 = _director_view()
    var bounds: Rect2 = _rect((_data.get("panel_bounds", {}) as Dictionary).get(_panel, [0.0, 0.0, 1.0, 1.0]))
    var i: int = _director_index() if beat < 0 else beat
    if i == 0:
        bounds = Rect2(0.36, 0.0224609375, 0.607, 0.3076171875)
    elif i == 2 or i == 3:
        bounds = Rect2(0.03125, 0.3564453125, 0.451, 0.1953125)
    elif i == 4:
        bounds = Rect2(0.489, 0.3564453125, 0.477, 0.1953125)
    var aspect: float = maxf(0.01, view.x / maxf(1.0, view.y))
    var h: float = minf(cam.z, minf(bounds.size.y, bounds.size.x * PAGE_RATIO / aspect) * 0.985)
    if i in [2, 3, 4]:
        h = minf(h, bounds.size.x * 0.80 * PAGE_RATIO / aspect)
    var w: float = h * aspect / PAGE_RATIO
    return Vector3(clampf(cam.x, bounds.position.x + w * 0.5, bounds.end.x - w * 0.5), clampf(cam.y, bounds.position.y + h * 0.5, bounds.end.y - h * 0.5), h)

func _director_set_shots(animate: bool) -> void:
    _director_arrival = _director_fit(DIRECTOR_SHOTS[_director_index()])
    # Every transition begins at the last rendered shot, not a nominal endpoint.
    _director_origin = RU_SEQUENCE.fit_page(_director_last, _director_view()) if animate and _director_valid else _director_arrival
    _director_voice_u = 0.0
    _p72_hide_card()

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
    print("MIKA_DIRECTOR P72 ", _line_index + 1, " ", DIRECTOR_MODES[_director_index()], " seconds=", seconds if move else 0.0)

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

func _p72_hide_card() -> void:
    if is_instance_valid(_p72_overlay):
        _p72_overlay.hide()

func _p72_hide_legacy() -> void:
    if _mika_adaptive == null:
        return
    _mika_adaptive.hide_bubble()
    for item in _mika_adaptive.get("_extra_nodes"):
        var extra: CanvasItem = item as CanvasItem
        if is_instance_valid(extra):
            extra.hide()

func _p72_card(key: String) -> bool:
    _p72_hide_legacy()
    if key.is_empty():
        _p72_hide_card()
        return true
    var artwork: Control = _owner.get("_artwork") as Control
    if artwork == null:
        return false
    if not is_instance_valid(_p72_overlay):
        _p72_overlay = TextureRect.new()
        _p72_overlay.name = "P72SingleSVGOverlay"
        _p72_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _p72_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        _p72_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        _p72_overlay.z_index = 40
        artwork.add_child(_p72_overlay)
    var path: String = P72_ROOT + _locale + "/" + key + ".svg"
    if path != _p72_key or _p72_overlay.texture == null:
        var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
        if tex == null and FileAccess.file_exists(path):
            var im: Image = Image.new()
            if im.load_svg_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
                tex = ImageTexture.create_from_image(im)
        if tex == null:
            _p72_hide_card()
            return false
        _p72_overlay.texture = tex
        _p72_key = path
        print("MIKA P72 SVG ", key)
    var view: Vector2 = _director_view()
    var natural: Vector2 = _p72_overlay.texture.get_size()
    var max_w: float = 0.84
    var max_h: float = 0.30
    var top: bool = false
    var anchor: float = 0.5
    if key == "L001":
        max_w = 0.48
        max_h = 0.35
        anchor = 0.0
    elif key == "L002":
        max_w = 0.60
        max_h = 0.27
    elif key == "L003":
        top = true
        max_h = 0.22
    elif key.ends_with("_visual_a") or key.ends_with("_visual_b"):
        max_w = 0.72
        max_h = 0.27
        anchor = 0.0 if key.ends_with("_a") else 1.0
    elif key == "L006" or key == "L007":
        top = true
        anchor = 0.0
        max_w = 0.52
        max_h = 0.27
    elif key == "L008":
        max_w = 0.90
        max_h = 0.24
    elif key == "L009":
        max_w = 0.43
        max_h = 0.28
        anchor = 0.0
    var factor: float = minf(view.x * max_w / natural.x, view.y * max_h / natural.y)
    var extent: Vector2 = natural * factor
    _p72_overlay.size = extent
    _p72_overlay.position = Vector2(lerpf(view.x * 0.035, view.x * 0.965 - extent.x, anchor), view.y * 0.035 if top else view.y * 0.965 - extent.y)
    _p72_overlay.show()
    return true

func _p72_apply_shot(mat: ShaderMaterial, shot: Vector3) -> void:
    _camera_now = shot
    if _locale == "ru":
        _ru_sequence.current = shot
        _ru_sequence.target = shot
    mat.set_shader_parameter("focus", Vector2(shot.x, shot.y))
    mat.set_shader_parameter("crop_height", shot.z)

func _p72_art_visible() -> bool:
    var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial if is_instance_valid(_owner) else null
    return is_instance_valid(_owner) and _owner.is_visible_in_tree() and mat != null and _texture != null and mat.get_shader_parameter("artwork") == _texture

func _ru_visible() -> bool:
    if not _active or not _p72_art_visible():
        return false
    if _ru_sequence.phase == "voice":
        return true
    return is_instance_valid(_p72_overlay) and _p72_overlay.visible and _p72_overlay.texture != null

func _p72_play_voice() -> void:
    var stream: AudioStream = _ch01_export_audio(str(_line().get("audio_path", "")))
    if stream == null:
        push_error("P72 missing voice clip: " + str(_line().get("line_id", "")))
        if _locale == "ru":
            _ru_sequence.fail("missing voice clip")
        else:
            _phase = "error"
        return
    _voice.stop()
    _voice.stream = stream
    if _locale == "ru":
        _ru_sequence.voice_started()
    else:
        _phase = "voice"
        _emit_sync("VOICE_START", "P72 camera and SVG presented")
    _voice.play()

func camera_committed(delta: float) -> void:
    if not _active or not is_instance_valid(_owner):
        return
    var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
    if mat == null:
        return
    _p72_hide_legacy()
    var i: int = _director_index()
    var moving: bool = _ru_sequence.phase == "moving" if _locale == "ru" else _phase == "transition"
    var speaking: bool = _ru_sequence.phase == "voice" if _locale == "ru" else _phase == "voice"
    var view: Vector2 = _director_view()
    if moving:
        var t: float = _ru_sequence.move_elapsed / maxf(_ru_sequence.move_duration, 0.001) if _locale == "ru" else _move_elapsed / maxf(_move_duration, 0.001)
        var shot: Vector3 = RU_SEQUENCE.fit_page(_director_origin.lerp(_director_arrival, _director_ease(t)), view)
        _camera_now = shot
        if _locale == "ru":
            _ru_sequence.current = shot
        _director_write(mat, shot)
        _p72_hide_card()
        return
    if _panel_done:
        if _director_valid:
            _p72_apply_shot(mat, _director_last)
            _director_write(mat, _director_last)
        return
    if speaking:
        var shot: Vector3 = _director_arrival
        var key: String = str(P72_KEYS[i])
        if _voice.stream != null and _voice.playing:
            var duration: float = maxf(0.001, _voice.stream.get_length())
            var measured: float = clampf((_voice.get_playback_position() + AudioServer.get_time_since_last_mix()) / duration, 0.0, 1.0)
            var predicted: float = minf(1.0, _director_voice_u + maxf(delta, 0.0) / duration)
            var corrected: float = move_toward(predicted, measured, maxf(delta, 0.0) * 0.25 / duration)
            _director_voice_u = clampf(maxf(_director_voice_u, corrected), 0.0, 1.0)
            if P72_SECOND.has(i):
                var cuts: Array = P72_CUTS.get(_locale, P72_CUTS["ru"])
                var boundary: float = float(cuts[i - 3])
                var span: float = minf(0.66 / duration, boundary * 0.55)
                var progress: float = _director_ease((_director_voice_u - boundary + span) / maxf(0.001, span))
                # Two parts of a single row; pan within the corresponding pair.
                var target: Vector3 = _director_fit(Vector3(0.35 if i == 3 else 0.85, 0.451, 0.145), i)
                shot = _director_arrival.lerp(target, progress)
                if _director_voice_u >= boundary:
                    key = str(P72_SECOND[i])
                elif progress > 0.0:
                    _p72_hide_card()
                    _p72_apply_shot(mat, shot)
                    _director_write(mat, shot)
                    return
            elif i in [0, 5, 6, 7]:
                shot.z *= 1.0 - 0.025 * _director_ease(_director_voice_u)
                shot = _director_fit(shot)
        elif _director_valid:
            # Audio finished between render ticks: do not reset to nominal arrival.
            shot = _director_last
            _p72_apply_shot(mat, shot)
            _director_write(mat, shot)
            return
        _p72_apply_shot(mat, shot)
        _director_write(mat, shot)
        _p72_card(key)
        return
    var actual: Vector3 = _ru_actual_shot()
    _director_write(mat, actual)
    if not _p72_card(str(P72_KEYS[i])):
        return
    if _locale == "ru":
        _ru_sequence.commit(_ru_actual_shot(), _ru_visible(), delta)
        if _ru_sequence.can_start(_ru_actual_shot(), _ru_visible()):
            _p72_play_voice()
        return
    if _phase != "framing":
        return
    if not _camera_is_committed() or not _p72_art_visible():
        _camera_commits = 0
        _render_seen = false
        _visible_hold_s = 0.0
        return
    _camera_commits += 1
    _visible_hold_s += maxf(delta, 0.0)
    if _render_seen and _camera_commits >= 3 and _visible_hold_s >= maxf(0.12, float(_line().get("camera_visible_lead_s", 0.12))):
        _p72_play_voice()

func _on_clip_finished() -> void:
    if _active and _director_valid:
        _camera_now = _director_last
        if _locale == "ru":
            _ru_sequence.current = _director_last
            _ru_sequence.target = _director_last
    super._on_clip_finished()

func stop_sequence() -> void:
    if is_instance_valid(_p72_overlay):
        _p72_overlay.hide()
        _p72_overlay.queue_free()
    _p72_overlay = null
    _p72_key = ""
    if _director_shader_on and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            mat.set_shader_parameter("director_enabled", false)
    _director_shader_on = false
    _director_valid = false
    _director_voice_u = 0.0
    super.stop_sequence()

