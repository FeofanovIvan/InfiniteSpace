extends "res://planet_hub/games/space_rebus/scripts/space_rebus_mika_blocks_v1_3_2.gd"
## Isolated native test scene. No change to the original game or story adapter.
const TEST_DATA := "res://planet_hub/games/space_rebus/data/crossroads_test_v1.json"
const TEST_LANGS := ["ru", "en", "pt", "es", "fr", "de"]
const TEST_TABS := ["RU", "EN", "PT-BR", "ES", "FR", "DE"]
const TEST_COPY := {
    "ru": ["СОБЕРИ НАЗВАНИЕ", "ЗАНОВО", "Выбери выделенную карточку"],
    "en": ["BUILD THE NAME", "RESTART", "Choose the highlighted card"],
    "pt": ["MONTE O NOME", "RECOMEÇAR", "Escolha a carta destacada"],
    "es": ["FORMA EL NOMBRE", "REINICIAR", "Elige la ficha resaltada"],
    "fr": ["CONSTRUIS LE NOM", "REJOUER", "Choisis la carte en surbrillance"],
    "de": ["BAUE DEN NAMEN", "NEUSTART", "Wähle die markierte Karte"]
}
var _test_tabs: Array[Rect2] = []
var _test_reset := Rect2()
var _test_hint_card: int = -1
var _test_hint_slot: int = -1

func _start_game(reset_score: bool) -> void:
    var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_DATA))
    if not raw is Dictionary:
        push_error("Crossroads test: invalid puzzle data")
        return
    var d: Dictionary = raw
    _puzzles = {_locale: [d.get(_locale, d.get("en", {}))]}
    _test_hint_card = -1
    _test_hint_slot = -1
    super._start_game(reset_score)

func _start_puzzle() -> void:
    super._start_puzzle()
    # Parent limits the visible pool to four (or the number of required cards).
    # This test deliberately keeps ALL decoys and all required cards.
    _cards.clear()
    var all_pieces: Array = _current().get("pieces", [])
    for i in range(all_pieces.size()):
        var c: Dictionary = all_pieces[i].duplicate(true)
        c["source_id"] = i
        _cards.append(c)
    _cards.shuffle()
    _test_hint_card = -1
    _test_hint_slot = -1
    _relayout()

func _on_mobile_language_changed(_new_locale: String) -> void:
    # Test language selection is local to this scene, not the saved app language.
    pass

func _test_switch_language(code: String) -> void:
    if code == _locale:
        return
    _locale = code
    if _m33_action_voice != null:
        _m33_action_voice.stop_feedback()
        _m33_action_voice.prime_locale(_locale)
    _start_game(true)

func _relayout() -> void:
    super._relayout()
    if _toolbar_back == null or _stage.size.x < 80.0:
        return
    var w: float = _stage.size.x
    var h: float = _stage.size.y
    var x: float = _stage.position.x
    var y: float = _stage.position.y
    var gap: float = clampf(w * 0.009, 3.0, 12.0)
    _test_tabs.clear()
    var tab_w: float = w * 0.078
    for i in range(TEST_LANGS.size()):
        _test_tabs.append(Rect2(x + w * 0.022 + i * (tab_w + gap), y + h * 0.025, tab_w, h * 0.068))
    _test_reset = Rect2(x + w * 0.68, y + h * 0.025, w * 0.135, h * 0.068)
    _hint_rect = Rect2(x + w * 0.83, y + h * 0.025, w * 0.145, h * 0.068)
    _slot_rects.clear()
    var n: int = _slots.size()
    var slot_w: float = minf(w * 0.16, (w * 0.94 - gap * maxf(0.0, n - 1)) / maxf(1.0, n))
    var slot_x: float = x + (w - (slot_w * n + gap * (n - 1))) * 0.5
    for i in range(n):
        _slot_rects.append(Rect2(slot_x + i * (slot_w + gap), y + h * 0.245, slot_w, h * 0.205))
    _choice_rects.clear()
    var count: int = _cards.size()
    var columns: int = mini(6, maxi(1, count))
    var card_w: float = (w * 0.94 - gap * (columns - 1)) / columns
    var card_h: float = h * 0.176
    var row_gap: float = h * 0.014
    for i in range(count):
        var row_index: int = floori(float(i) / columns)
        var in_row: int = mini(columns, count - row_index * columns)
        var start_x: float = x + (w - (card_w * in_row + gap * (in_row - 1))) * 0.5
        _choice_rects.append(Rect2(start_x + (i % columns) * (card_w + gap), y + h * 0.548 + row_index * (card_h + row_gap), card_w, card_h))
    queue_redraw()

func _test_equivalent(a: Dictionary, b: Dictionary) -> bool:
    return str(a.get("op", "add")) == str(b.get("op", "add")) and str(a.get("value", "")) == str(b.get("value", "")) and str(a.get("from", "")) == str(b.get("from", "")) and str(a.get("label", "")) == str(b.get("label", ""))

func _put(slot_index: int, card_index: int) -> void:
    if _solved or slot_index < 0 or slot_index >= _slots.size() or card_index < 0 or card_index >= _cards.size():
        return
    if int(_slots[slot_index]) < 0 and not _slots.has(card_index):
        # EN has two visually identical +S cards. Accept either one in either S slot.
        var wanted: int = int(_required[slot_index])
        var actual: int = int(_cards[card_index].get("source_id", -1))
        if actual != wanted:
            for i in range(_cards.size()):
                if not _slots.has(i) and int(_cards[i].get("source_id", -1)) == wanted and _test_equivalent(_cards[i], _cards[card_index]):
                    _cards[i]["source_id"] = actual
                    _cards[card_index]["source_id"] = wanted
                    break
    super._put(slot_index, card_index)
    if int(_slots[slot_index]) == card_index:
        _test_hint_card = -1
        _test_hint_slot = -1
    queue_redraw()

func _assembled_word() -> String:
    # Show only the contiguous solved prefix; distant slots do not reorder letters.
    var word: String = ""
    for card_index in _slots:
        var i: int = int(card_index)
        if i < 0 or i >= _cards.size():
            break
        var p: Dictionary = _cards[i]
        var op: String = str(p.get("op", "add"))
        var value: String = str(p.get("value", ""))
        if op == "add":
            word += value
        elif op == "remove" and not value.is_empty() and word.ends_with(value):
            word = word.substr(0, word.length() - value.length())
        elif op == "replace":
            var old: String = str(p.get("from", ""))
            if not old.is_empty():
                var pos: int = word.find(old) if str(p.get("where", "last")) == "first" else word.rfind(old)
                if pos >= 0:
                    word = word.substr(0, pos) + value + word.substr(pos + old.length())
    return word

func _handle_press(pos: Vector2) -> void:
    for i in range(_test_tabs.size()):
        if _test_tabs[i].has_point(pos):
            _test_switch_language(TEST_LANGS[i])
            return
    if _test_reset.has_point(pos):
        _start_game(true)
        return
    if _hint_rect.has_point(pos):
        if not _solved:
            _test_hint_slot = _slots.find(-1)
            if _test_hint_slot >= 0:
                var wanted: int = int(_required[_test_hint_slot])
                for i in range(_cards.size()):
                    if not _slots.has(i) and int(_cards[i].get("source_id", -1)) == wanted:
                        _test_hint_card = i
                        break
            queue_redraw()
        return
    super._handle_press(pos)

func _advance_after_success() -> void:
    # Remain on the solved screen so the tester can inspect it or switch languages.
    _success_delay = 0.0
    queue_redraw()

func _test_text(index: int) -> String:
    return str(TEST_COPY.get(_locale, TEST_COPY["en"])[index])

func _draw() -> void:
    var view: Vector2 = get_viewport_rect().size
    if _stage.size.x < 80.0:
        draw_rect(Rect2(Vector2.ZERO, view), Color("#040d20"))
        return
    # Same native moving cosmic background and frame as the base scene.
    var void_fill := Color("#040d20")
    var sx: float = clampf(_stage.position.x, 0.0, view.x)
    var sy: float = clampf(_stage.position.y, 0.0, view.y)
    var ex: float = clampf(_stage.end.x, sx, view.x)
    var ey: float = clampf(_stage.end.y, sy, view.y)
    draw_rect(Rect2(0.0, 0.0, view.x, sy), void_fill)
    draw_rect(Rect2(0.0, ey, view.x, view.y - ey), void_fill)
    draw_rect(Rect2(0.0, sy, sx, ey - sy), void_fill)
    draw_rect(Rect2(ex, sy, view.x - ex, ey - sy), void_fill)
    _rounded(_stage, Color(0, 0, 0, 0), Color("#63c9e8"), 25, 3)
    _rounded(_stage.grow(-maxf(3.0, _stage.size.y * 0.014)), Color(0, 0, 0, 0), Color(0.19, 0.44, 0.68, 0.42), 20, 1)
    var x: float = _stage.position.x
    var y: float = _stage.position.y
    var w: float = _stage.size.x
    var h: float = _stage.size.y
    var scale: float = minf(w / 1150.0, h / 570.0)
    var small: int = maxi(11, roundi(15.0 * scale))
    for i in range(_test_tabs.size()):
        var selected: bool = TEST_LANGS[i] == _locale
        _rounded(_test_tabs[i], Color("#234d6a") if selected else Color("#132a47"), Color("#a1f4ff") if selected else Color("#4fb8de"), 9, 2)
        _center(TEST_TABS[i], _test_tabs[i], small, Color("#e6fbff"))
    _rounded(_test_reset, Color("#18365a"), Color("#5ed7ec"), 10, 2)
    _center(_test_text(1), _test_reset, small, Color("#d6ffff"))
    _rounded(_hint_rect, Color("#18365a"), Color("#5ed7ec"), 10, 2)
    _center(_copy(8), _hint_rect, small, Color("#d6ffff"))
    _center(_test_text(0), Rect2(x + w * 0.04, y + h * 0.105, w * 0.92, h * 0.07), maxi(15, roundi(25.0 * scale)), Color("#e9fbff"))
    _center(str(_current().get("hint", "")), Rect2(x + w * 0.04, y + h * 0.18, w * 0.92, h * 0.05), maxi(11, roundi(17.0 * scale)), Color("#b6d9ef"))
    for i in range(_slot_rects.size()):
        var r: Rect2 = _slot_rects[i]
        var full: bool = int(_slots[i]) >= 0
        var rejected: bool = _wrong_delay > 0.0 and _wrong_slot == i
        var fill: Color = Color("#623047") if rejected else (Color("#274d6e") if full else Color("#1d385e"))
        var edge: Color = Color("#ff829a") if rejected else (Color("#85f0cb") if full else (Color("#f4d47b") if i == _test_hint_slot else Color("#61bed6")))
        _rounded(r, fill, edge, 15, 3 if i == _test_hint_slot else 2)
        if full:
            _draw_piece(_cards[int(_slots[i])], r.grow(-minf(r.size.x, r.size.y) * 0.05), true)
        else:
            _center(str(i + 1), r, maxi(16, roundi(29.0 * scale)), Color(0.58, 0.76, 0.90, 0.43))
    var preview: String = _assembled_word()
    var message: String = preview if not preview.is_empty() else "···"
    var message_color := Color("#b8edfb")
    if _solved:
        message = _copy(4) + "  " + str(_current().get("answer", ""))
        message_color = Color("#93ffd8")
    elif _wrong_delay > 0.0:
        message_color = Color("#ffd5a1")
    var out_rect := Rect2(x + w * 0.03, y + h * 0.466, w * 0.94, h * 0.067)
    _rounded(out_rect, Color("#101f3b"), Color("#85f0cb") if _solved else Color("#365e7a"), 12, 2)
    _center(message, out_rect, maxi(14, roundi(24.0 * scale)), message_color)
    if not _solved:
        for i in range(_choice_rects.size()):
            var r: Rect2 = _choice_rects[i]
            var used: bool = _slots.has(i)
            var active: bool = _active_card == i or _test_hint_card == i
            _rounded(r, Color("#173857") if not active else Color("#3e5a7a"), Color("#f4d47b") if active else Color("#4fb8de"), 14, 3 if active else 2)
            if used:
                _center("✓", r, maxi(20, roundi(30.0 * scale)), Color("#7ce7b8"))
            else:
                _draw_piece(_cards[i], r.grow(-minf(r.size.x, r.size.y) * 0.055), false)
        var footer: String = _copy(5) if _wrong_delay > 0.0 else (_test_text(2) if _test_hint_card >= 0 else _copy(3))
        _center(footer, Rect2(x + w * 0.02, y + h * 0.931, w * 0.96, h * 0.052), small, Color("#89b2d2"))
        if _dragging and _active_card >= 0 and _active_card < _cards.size() and not _choice_rects.is_empty():
            var drag_size: Vector2 = _choice_rects[0].size * 0.88
            var drag_rect := Rect2(_drag_at - drag_size * 0.5, drag_size)
            _rounded(drag_rect, Color("#29496a"), Color("#f9e69a"), 12, 2)
            _draw_piece(_cards[_active_card], drag_rect.grow(-5.0), false)
    else:
        var tex: Texture2D = _get_texture("res://planet_hub/games/space_rebus/assets/story_ch06/connected_worlds.webp")
        if tex != null:
            var bounds := Rect2(x + w * 0.12, y + h * 0.55, w * 0.76, h * 0.39)
            var ts: Vector2 = tex.get_size()
            var fitted: Vector2 = ts * minf(bounds.size.x / ts.x, bounds.size.y / ts.y)
            draw_texture_rect(tex, Rect2(bounds.get_center() - fitted * 0.5, fitted), false)
