extends "res://planet_hub/games/space_rebus/scripts/CrossroadsRebusTestV1.gd"
## MIKA_CROSSROADS_REBUS_STORY_TEST_V1: native mission adapter only.
## Main owns the real story checkpoint, reward and continuation.
signal story_crossroads_solved
const CROSSROADS_NAMES: Script = preload("res://scripts/MIKACrossroadsNames.gd")
var _ch06_emitted: bool = false

func _detect_locale() -> void:
    var mobile: Node = get_node_or_null("/root/MobileLocale")
    var lang: String = str(mobile.get("language")) if mobile != null else TranslationServer.get_locale()
    _locale = CROSSROADS_NAMES.locale(lang)

func _ready() -> void:
    super._ready()
    if is_instance_valid(_toolbar_back):
        _toolbar_back.disabled = true
        _toolbar_back.hide()

func _relayout() -> void:
    super._relayout()
    if not OS.is_debug_build():
        _test_tabs.clear()
    if is_instance_valid(_toolbar_back):
        _toolbar_back.disabled = true
        _toolbar_back.hide()

func _on_mobile_language_changed(_new_locale: String) -> void:
    if _solved or _ch06_emitted:
        return
    var previous := _locale
    _detect_locale()
    var selected := _locale
    _locale = previous
    _test_switch_language(selected)

func _on_back_pressed() -> void:
    pass

func _handle_press(pos: Vector2) -> void:
    # Keep the temporary language and reset controls before victory, but
    # do not allow them to cancel a completed mission during praise.
    if _solved or _ch06_emitted:
        return
    super._handle_press(pos)

func _advance_after_success() -> void:
    if not _solved or _ch06_emitted:
        return
    _ch06_emitted = true
    _success_delay = 0.0
    story_crossroads_solved.emit()

func _settle_rewards() -> void:
    # The existing mission callback in Main grants exactly one crystal.
    # Never additionally settle the test HUD counter through a host.
    _settled = true
