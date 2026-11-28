extends "res://mika_motion_comic/scripts/ch01_modular_bridge_core.gd"

## CH06 P04: reuse the shared camera-first / independent MP3 sequencer.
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
    return 64

func _load_locale() -> void:
    var wanted: String = _effective_locale()
    if wanted == _locale and not _all_lines.is_empty() and _texture != null:
        return
    _locale = wanted
    _texture = null
    _data = {}
    _all_lines.clear()
    var path: String = "res://mika_motion_comic/ch06_timeline/%s/ch06_p04.json" % wanted
    if FileAccess.file_exists(path):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if parsed is Dictionary and str(parsed.get("page_id", "")) == "CH06_P04":
            _data = parsed
            _all_lines = parsed.get("lines", [])
    var pic: String = str(_data.get("image_path", ""))
    _texture = MIKA_ADAPTIVE_PILOT.base_from_legacy(pic)
    if _all_lines.is_empty() or _texture == null:
        push_error("CH06 P04: missing locale resources: " + wanted)
        _all_lines.clear()

func _p64_page_fit(cam: Vector3, view: Vector2) -> Vector3:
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
    return _p64_page_fit(cam, view)

func camera_state(panel: String, _elapsed: float, view: Vector2, _continuous: bool, _from_camera: Vector3) -> Vector3:
    if not is_active_for(panel):
        return Vector3(0.5, 0.5, 0.25)
    # Clamp to the WHOLE page only. Adjacent panels are deliberately allowed.
    return _p64_page_fit(_camera_now, view)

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

# MIKA_DIRECTOR_P64_V1 — this subclass only; canonical camera remains the audio/SVG reference.
const DIRECTOR_MODES = ["hold", "dissolve", "dissolve", "hold", "dissolve", "dissolve", "dissolve", "dissolve", "dissolve"]
const DIRECTOR_TIMES = [0, 0.65, 0.68, 0, 0.72, 0.68, 0.68, 0.68, 0.72]
const DIRECTOR_ZOOM = [0, 0, 0, 0, 0, 0, 0, 0, -0.045]
const DIRECTOR_DRIFT = [0.16, 0, 0, 0, 0, 0, 0, 0, 0]
const DIRECTOR_SHOTS = [Vector3(0.42, 0.0796, 0.118), Vector3(0.243, 0.255, 0.213), Vector3(0.740, 0.266, 0.219), Vector3(0.740, 0.266, 0.219), Vector3(0.225, 0.503, 0.222), Vector3(0.745, 0.505, 0.222), Vector3(0.242, 0.746, 0.216), Vector3(0.745, 0.746, 0.216), Vector3(0.50, 0.928, 0.103)]
const P64_KEYS = ["L001", "L002", "L003_part_1", "L004", "L005_part_1", "", "L006_part_1", "L007_part_1", "L008"]
const P64_SECOND = {2:"L003_part_2",4:"L005_part_2",6:"L006_part_2",7:"L007_part_2"}
# Provisional speech boundaries, derived from the two localized text segments; no new audio.
const P64_CUTS = {"ru":[0.20,0.34,0.51,0.43],"en":[0.19,0.34,0.58,0.46],"pt_BR":[0.21,0.34,0.52,0.41],"es":[0.19,0.32,0.55,0.45],"fr":[0.19,0.30,0.52,0.43],"de":[0.17,0.33,0.55,0.45]}
const P64_ROOT = "res://mika_motion_comic/adaptive_pilot/ch06_p04/director_v1/"
var _p64_overlay: TextureRect
var _p64_key: String = ""
var _p64_time: float = 0.0
var _p64_cockpit_seen: bool = false
var _director_last: Vector3 = Vector3.ZERO
var _director_valid: bool = false
var _director_origin: Vector3 = Vector3.ZERO
var _director_arrival: Vector3 = Vector3.ZERO
var _director_shader_on: bool = false

func _director_index() -> int:
    return clampi(_line_index, 0, 8)

func _director_ease(t: float) -> float:
    t = clampf(t, 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

func _director_view() -> Vector2:
    return _owner.size if _owner.size.x > 1.0 and _owner.size.y > 1.0 else _owner.get_viewport_rect().size

func _p64_fit_beat(cam: Vector3, beat: int) -> Vector3:
    var view: Vector2 = _director_view()
    var bounds: Rect2 = _rect((_data.get("panel_bounds", {}) as Dictionary).get(str((_all_lines[beat] as Dictionary).get("panel_id", "")), [0.0, 0.0, 1.0, 1.0]))
    var aspect: float = maxf(0.01, view.x / maxf(1.0, view.y))
    var h: float = minf(cam.z, minf(bounds.size.y, bounds.size.x * PAGE_RATIO / aspect) * 0.985)
    var w: float = h * aspect / PAGE_RATIO
    return Vector3(clampf(cam.x, bounds.position.x + w * 0.5, bounds.end.x - w * 0.5), clampf(cam.y, bounds.position.y + h * 0.5, bounds.end.y - h * 0.5), h)

func _director_set_shots(animate: bool) -> void:
    _p64_time = 0.0
    _p64_hide_card()
    _director_arrival = _p64_fit_beat(DIRECTOR_SHOTS[_director_index()], _director_index())
    if _director_index() == 5 and _p64_cockpit_seen:
        _director_arrival = _director_last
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
    print("MIKA_DIRECTOR P64 ", _line_index + 1, " ", DIRECTOR_MODES[_director_index()], " seconds=", seconds if move else 0.0)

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

func _p64_hide_card() -> void:
    if is_instance_valid(_p64_overlay):
        _p64_overlay.hide()

func _p64_hide_legacy() -> void:
    if _mika_adaptive == null:
        return
    _mika_adaptive.hide_bubble()
    for item in _mika_adaptive.get("_extra_nodes"):
        var extra: CanvasItem = item as CanvasItem
        if is_instance_valid(extra):
            extra.hide()

func _p64_card(key: String) -> bool:
    _p64_hide_legacy()
    if key.is_empty():
        _p64_hide_card()
        return true
    var artwork: Control = _owner.get("_artwork") as Control
    if artwork == null:
        return false
    if not is_instance_valid(_p64_overlay):
        _p64_overlay = TextureRect.new()
        _p64_overlay.name = "P64SingleSVGOverlay"
        _p64_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _p64_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        _p64_overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        _p64_overlay.z_index = 40
        artwork.add_child(_p64_overlay)
    var path: String = P64_ROOT + _locale + "/" + key + ".svg"
    if path != _p64_key or _p64_overlay.texture == null:
        var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
        if tex == null and FileAccess.file_exists(path):
            var im: Image = Image.new()
            if im.load_svg_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
                tex = ImageTexture.create_from_image(im)
        if tex == null:
            _p64_hide_card()
            return false
        _p64_overlay.texture = tex
        _p64_key = path
        print("MIKA P64 SVG ", key)
    var view: Vector2 = _director_view()
    var natural: Vector2 = _p64_overlay.texture.get_size()
    var max_w: float = 0.90
    var max_h: float = 0.34
    var top: bool = key in ["L001", "L003_part_1", "L006_part_1", "L008"]
    var anchor: float = 0.5
    if key == "L002":
        max_w = 0.50
        max_h = 0.25
        anchor = 0.0
    elif key == "L004":
        max_w = 0.25
        max_h = 0.23
        anchor = 1.0
    elif key == "L005_part_1":
        max_w = 0.43
        max_h = 0.32
        anchor = 1.0
    elif key == "L007_part_1" or key == "L007_part_2":
        max_w = 0.45
        max_h = 0.35
        anchor = 0.0 if key.ends_with("1") else 1.0
    elif key == "L003_part_1":
        max_w = 0.49
        max_h = 0.26
        anchor = 0.0
    var factor: float = minf(view.x * max_w / natural.x, view.y * max_h / natural.y)
    var extent: Vector2 = natural * factor
    _p64_overlay.size = extent
    _p64_overlay.position = Vector2(lerpf(view.x * 0.035, view.x * 0.965 - extent.x, anchor), view.y * 0.035 if top else view.y * 0.965 - extent.y)
    _p64_overlay.show()
    return true

func _p64_apply_shot(mat: ShaderMaterial, shot: Vector3) -> void:
    _camera_now = shot
    if _locale == "ru":
        _ru_sequence.current = shot
        _ru_sequence.target = shot
    mat.set_shader_parameter("focus", Vector2(shot.x, shot.y))
    mat.set_shader_parameter("crop_height", shot.z)

func _p64_art_visible() -> bool:
    var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial if is_instance_valid(_owner) else null
    return is_instance_valid(_owner) and _owner.is_visible_in_tree() and mat != null and _texture != null and mat.get_shader_parameter("artwork") == _texture

func _ru_visible() -> bool:
    if not _active or not _p64_art_visible():
        return false
    if _director_index() == 5 or _ru_sequence.phase == "voice":
        return true
    return is_instance_valid(_p64_overlay) and _p64_overlay.visible and _p64_overlay.texture != null

func _p64_speaking(mat: ShaderMaterial, delta: float) -> void:
    var i: int = _director_index()
    var length: float = maxf(0.001, _voice.stream.get_length()) if _voice.stream != null else 1.0
    var measured: float = clampf(_voice.get_playback_position() + AudioServer.get_time_since_last_mix(), 0.0, length)
    _p64_time = minf(length, maxf(_p64_time, move_toward(_p64_time + maxf(delta,0.0), measured, maxf(delta,0.0) * 0.35)))
    var key: String = str(P64_KEYS[i])
    var shot: Vector3 = _director_arrival
    var u: float = _director_ease(_p64_time / length)
    shot.x += float(DIRECTOR_DRIFT[i]) * u
    shot.z *= 1.0 + float(DIRECTOR_ZOOM[i]) * u
    shot = _p64_fit_beat(shot,i)
    if P64_SECOND.has(i):
        var cuts: Array = P64_CUTS.get(_locale, P64_CUTS["ru"])
        var idx: int = [2,4,6,7].find(i)
        var boundary: float = float(cuts[idx]) * length
        if i == 4:
            var target: Vector3 = _p64_fit_beat(DIRECTOR_SHOTS[5],5)
            var span: float = minf(0.65,boundary * 0.4)
            if _p64_time >= boundary - span and _p64_time < boundary:
                var t: float = _director_ease((_p64_time - boundary + span) / maxf(0.001,span))
                _p64_apply_shot(mat,shot.lerp(target,t))
                _director_write(mat,shot,target,t)
                _p64_hide_card()
                return
            if _p64_time >= boundary:
                shot = target
                key = str(P64_SECOND[i])
                _p64_cockpit_seen = true
        elif _p64_time >= boundary:
            key = str(P64_SECOND[i])
    _p64_apply_shot(mat,shot)
    _director_write(mat,shot,shot,0.0)
    _p64_card(key)

func _p64_silent_commit(delta: float) -> void:
    if _phase == "visual_hold" or _panel_done:
        return
    if _locale == "ru":
        _ru_sequence.commit(_ru_actual_shot(), _ru_visible(), delta)
        if not _ru_sequence.can_start(_ru_actual_shot(), _ru_visible()):
            return
        _ru_sequence.reset()
    else:
        if _phase != "framing" or not _camera_is_committed():
            return
        _camera_commits += 1
        _visible_hold_s += maxf(delta,0.0)
        if not _render_seen or _camera_commits < 3 or _visible_hold_s < 0.12:
            return
    _silent_remaining = 0.12 if _p64_cockpit_seen else maxf(0.1,float(_line().get("visual_hold_s",2.2)))
    _phase = "visual_hold"
    print("MIKA P64 VISUAL_HOLD ", _silent_remaining)

func _p64_play_voice() -> void:
    var stream: AudioStream = _ch01_export_audio(str(_line().get("audio_path", "")))
    if stream == null:
        push_error("P64 missing voice clip: " + str(_line().get("line_id", "")))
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
        _emit_sync("VOICE_START", "P64 camera and SVG presented")
    _voice.play()

func camera_committed(delta: float) -> void:
    if not _active or not is_instance_valid(_owner):
        return
    var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
    if mat == null:
        return
    _p64_hide_legacy()
    var i: int = _director_index()
    var moving: bool = _ru_sequence.phase == "moving" if _locale == "ru" else _phase == "transition"
    var speaking: bool = _ru_sequence.phase == "voice" if _locale == "ru" else _phase == "voice"
    if speaking and _voice.playing:
        _p64_speaking(mat,delta)
        return
    if _panel_done:
        return
    if moving:
        var t: float = _ru_sequence.move_elapsed / maxf(_ru_sequence.move_duration,0.001) if _locale == "ru" else _move_elapsed / maxf(_move_duration,0.001)
        _director_write(mat,_director_origin,_director_arrival,_director_ease(t))
        _p64_hide_card()
        return
    var actual: Vector3 = _ru_actual_shot()
    _director_write(mat,actual,actual,0.0)
    if not _p64_card(str(P64_KEYS[i])):
        return
    if i == 5:
        _p64_silent_commit(delta)
        return
    if _locale == "ru":
        _ru_sequence.commit(_ru_actual_shot(),_ru_visible(),delta)
        if _ru_sequence.can_start(_ru_actual_shot(),_ru_visible()):
            _p64_play_voice()
        return
    if _phase != "framing":
        return
    if not _camera_is_committed() or not _p64_art_visible():
        _camera_commits = 0
        _render_seen = false
        _visible_hold_s = 0.0
        return
    _camera_commits += 1
    _visible_hold_s += maxf(delta,0.0)
    if _render_seen and _camera_commits >= 3 and _visible_hold_s >= maxf(0.12,float(_line().get("camera_visible_lead_s",0.12))):
        _p64_play_voice()

func _on_clip_finished() -> void:
    if _active:
        _camera_now = _director_last
        if _locale == "ru":
            _ru_sequence.current = _director_last
            _ru_sequence.target = _director_last
    super._on_clip_finished()

func stop_sequence() -> void:
    if is_instance_valid(_p64_overlay):
        _p64_overlay.hide()
        _p64_overlay.queue_free()
    _p64_overlay = null
    _p64_key = ""
    _p64_cockpit_seen = false
    _p64_time = 0.0
    if _director_shader_on and is_instance_valid(_owner):
        var mat: ShaderMaterial = _owner.get("_material") as ShaderMaterial
        if mat != null:
            mat.set_shader_parameter("director_enabled",false)
    _director_shader_on = false
    _director_valid = false
    super.stop_sequence()
