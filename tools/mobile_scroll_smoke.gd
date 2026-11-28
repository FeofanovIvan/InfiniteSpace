extends SceneTree
## Use a short SubViewport to exercise real Godot GUI routing with no display.
## Run with a disposable MIKA-mobile-QA-* user directory.

const TEST_SUBSCRIPTION := preload("res://scripts/StoryTestEntitlement.gd")
const STORY_PROGRESS := preload("res://scripts/StoryProgress.gd")
var _view: SubViewport
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	print("SCROLL ", "PASS " if ok else "FAIL ", detail)
	_failures += int(not ok)

func _settle(frames: int = 4) -> void:
	for _i in range(frames):
		await process_frame

func _new_surface(script_path: String) -> Control:
	var panel: Control = (load(script_path) as Script).new()
	_view.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return panel

func _touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	_view.push_input(event, true)

func _swipe(start: Vector2, step: float = -22.0) -> void:
	_touch(start, true)
	var point := start
	for _i in range(4):
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2(0.0, step)
		point += drag.relative
		drag.position = point
		drag.velocity = drag.relative * 45.0
		_view.push_input(drag, true)
		await create_timer(0.018).timeout
	_touch(point, false)

func _desktop(scroll: ScrollContainer, name_text: String) -> void:
	scroll.scroll_vertical = 0
	var where := scroll.get_global_rect().get_center()
	var wheel := InputEventMouseButton.new()
	wheel.position = where
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	_view.push_input(wheel, true)
	_check(scroll.scroll_vertical > 0, name_text + " wheel")
	var before: int = scroll.scroll_vertical
	var pan := InputEventPanGesture.new()
	pan.position = where
	pan.delta = Vector2(0, 24)
	_view.push_input(pan, true)
	_check(scroll.scroll_vertical > before, name_text + " trackpad pan")

func _run() -> void:
	if not ProjectSettings.globalize_path("user://").contains("MIKA-mobile-QA-"):
		push_error("This test needs a disposable MIKA-mobile-QA-* user directory.")
		quit(2)
		return
	_view = SubViewport.new()
	_view.size = Vector2i(900, 440)
	root.add_child(_view)

	var settings := _new_surface("res://scripts/SettingsLanguagePopup.gd")
	settings.call("open_settings")
	await _settle()
	var scroll: ScrollContainer = settings.get("_scroll")
	var language: BaseButton = settings.get("_buttons")[4]
	var actions := {"language": 0, "chapter": 0}
	language.pressed.connect(func() -> void: actions["language"] += 1)
	await _swipe(language.get_global_rect().get_center(), -12.0)
	var before_coast: int = scroll.scroll_vertical
	await create_timer(0.14).timeout
	_check(before_coast > 0, "settings and language row finger scroll")
	_check(scroll.scroll_vertical > before_coast, "settings native inertia after release")
	_check(actions["language"] == 0, "swiping on a language button leaves language unchanged")
	await create_timer(1.0).timeout
	scroll.scroll_vertical = 0
	await _settle()
	var language_point := language.get_global_rect().get_center()
	_touch(language_point, true)
	_touch(language_point, false)
	_check(actions["language"] == 1, "stationary language tap activates once")
	_desktop(scroll, "settings")
	var browser: Control = settings.get("_story_browser")
	browser.call("open_browser")
	await _settle()
	var chapters: ScrollContainer = browser.get("_scroll")
	browser.connect("arc_chosen", func(_arc: String) -> void: actions["chapter"] += 1)
	var chapter: BaseButton = browser.get("_list").get_node("Arc_prologue")
	await _swipe(chapter.get_global_rect().get_center(), -12.0)
	_check(chapters.scroll_vertical > 0, "chapter list scrolls on a chapter button")
	_check(actions["chapter"] == 0, "swiping on chapter does not open it")
	_desktop(chapters, "chapter list")
	settings.queue_free()
	await _settle()

	var encyclopedia := _new_surface("res://addons/mika_ency_reader/encyclopedia_ui.gd")
	await _settle()
	var reader: ScrollContainer = encyclopedia.get("_scroll")
	await _swipe(reader.get_global_rect().get_center(), -16.0)
	_check(reader.scroll_vertical > 0 and encyclopedia.get("_mode") == "home", "encyclopedia scrolls without opening a card")
	_desktop(reader, "encyclopedia")
	encyclopedia.queue_free()
	await _settle()

	STORY_PROGRESS.write_mode("free_world")
	var prior_entitlement := TEST_SUBSCRIPTION.is_active()
	TEST_SUBSCRIPTION.set_active(true)
	var catalog := _new_surface("res://simulator_ui/menu/mika_free_world_more_games_v1.gd")
	catalog.call("open_menu", Vector2(_view.size))
	catalog.call("_mika_toggle_more_games")
	await _settle()
	await create_timer(0.55).timeout
	var gallery: ScrollContainer = catalog.get("_gallery")
	gallery.scroll_vertical = 0
	var floating: BaseButton = catalog.get("_mika_more_button")
	var point := floating.get_global_rect().get_center()
	await _swipe(point, -16.0)
	_check(gallery.scroll_vertical > 0, "game catalog accepts drags starting on More Games")
	_check(catalog.get("_mika_extra_expanded") and not catalog.get("_playing"), "game catalog swipe opens no card and leaves catalog expanded")
	_check(catalog.get("_pointer_kind") == "", "game catalog clears the active finger after release")
	_desktop(gallery, "game catalog")
	TEST_SUBSCRIPTION.set_active(prior_entitlement)
	catalog.queue_free()
	await _settle()
	quit(int(_failures > 0))
