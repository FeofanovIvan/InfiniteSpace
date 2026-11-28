extends SceneTree
## Run against an isolated project with a custom user directory named MIKA-mobile-QA-*.

const MAIN := "res://scenes/main.tscn"
const STORY_PROGRESS := preload("res://scripts/StoryProgress.gd")
const TEST_SCRIPT := "res://planet_hub/games/space_rebus/scripts/MIKAStoryCrossroadsRebus.gd"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, detail: String) -> void:
	if condition:
		print("STORY_ROUTE PASS ", detail)
	else:
		_failures += 1
		push_error("STORY_ROUTE FAIL " + detail)


func _run() -> void:
	if not ProjectSettings.globalize_path("user://").contains("MIKA-mobile-QA-"):
		push_error("This smoke test requires a disposable MIKA-mobile-QA-* user directory.")
		quit(2)
		return
	var main := (load(MAIN) as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	_check(STORY_PROGRESS.write_mode("story"), "isolated story mode saved")
	var locale := root.get_node("MobileLocale")
	for language in ["ru", "en", "pt_BR", "es", "fr", "de"]:
		locale.call("set_language", language, false)
		main.set("_fuel_units", 10.0)
		main.call("_ch06_open_gate_rebus")
		var layer := main.get("_ch06_rebus_layer") as CanvasLayer
		_check(is_instance_valid(layer), "%s Main opens Last Gates" % language)
		if not is_instance_valid(layer):
			break
		var game := layer.get_child(0)
		_check(game.get_script().resource_path == TEST_SCRIPT, "%s installed story adapter" % language)
		_check(game.get("_locale") == ("pt" if language == "pt_BR" else language), "%s global locale" % language)
		var cards: Array = game.get("_cards")
		var required: Array = game.get("_required")
		_check(not required.is_empty(), "%s localized puzzle loaded" % language)
		for slot in range(required.size()):
			for card in range(cards.size()):
				if int(cards[card].get("source_id", -1)) == int(required[slot]):
					game.call("_put", slot, card)
					break
		_check(bool(game.get("_solved")), "%s correct native input solves puzzle" % language)
		await create_timer(1.1).timeout
		_check(main.get("_story_phase") == "m33_gate_exit_panels", "%s automatically enters the exit comic" % language)
		_check(is_equal_approx(float(main.get("_fuel_units")), 11.0), "%s Main awarded one crystal" % language)
		main.call("_ch06_gate_rebus_solved")
		_check(is_equal_approx(float(main.get("_fuel_units")), 11.0), "%s duplicate callback ignored" % language)
		main.call("_story_on_panels_finished")
		_check(main.get("_story_phase") == "m33_gate_transfer", "%s exit comic triggers transfer" % language)
		await create_timer(0.65).timeout
		_check(main.get("_story_phase") == "m33_crossroads_arrived", "%s native docking reaches Crossroads" % language)
		_check(STORY_PROGRESS.read_beat() == "m33_crossroads_arrived", "%s arrival checkpoint reads back" % language)
	await _check_endings(main)
	main.queue_free()
	await process_frame
	quit(int(_failures > 0))

func _check_endings(main: Node) -> void:
	main.call("_ch07_open_choice")
	main.call("_ch07_ending_selected", "ending_1")
	await process_frame
	_check(main.get("_story_phase") == "crossroads_ending1_panels", "ending 1 chooses the reunion comic")
	main.call("_story_on_panels_finished")
	var completion := main.get("_ch08_completion_layer") as CanvasLayer
	_check(is_instance_valid(completion), "ending 1 opens completion")
	if not is_instance_valid(completion):
		return
	completion.get_child(0).emit_signal("continue_pressed")
	await process_frame
	_check(STORY_PROGRESS.completed_ending_beat() == "crossroads_ending1_returned", "ending 1 checkpoint saved")
	_check(STORY_PROGRESS.read_mode() == "free_world" and STORY_PROGRESS.mika_onboard(), "ending 1 returns with Mika aboard")

	STORY_PROGRESS.write_mode("story")
	main.call("_ch06_enter_crossroads")
	main.call("_ch07_open_choice")
	main.call("_ch07_ending_selected", "ending_2")
	await process_frame
	_check(main.get("_story_phase") == "crossroads_ending2_panels", "ending 2 chooses the storm comic")
	main.call("_story_on_panels_finished")
	var drawing_layer := main.get("_ch08_draw_layer") as CanvasLayer
	_check(is_instance_valid(drawing_layer), "ending 2 opens the white note and Draw It")
	if not is_instance_valid(drawing_layer):
		return
	var draw := drawing_layer.get_child(0)
	draw.call("_begin_drawing")
	_check(main.get("_story_phase") == "crossroads_ending2_draw", "ending 2 advances from note to canvas")
	var sample := Image.create(24, 24, false, Image.FORMAT_RGB8)
	sample.fill(Color.DARK_ORCHID)
	draw.set("_drawing_snapshot", sample)
	draw.call("_finish", true)
	await process_frame
	_check(FileAccess.file_exists("user://mika_story_ending2_drawing.png"), "ending 2 retains the confirmed drawing")
	var saved := Image.load_from_file("user://mika_story_ending2_drawing.png")
	_check(saved != null and saved.get_size() == sample.get_size(), "saved drawing decodes as a PNG")
	completion = main.get("_ch08_completion_layer") as CanvasLayer
	_check(is_instance_valid(completion), "ending 2 opens completion")
	if not is_instance_valid(completion):
		return
	completion.get_child(0).emit_signal("continue_pressed")
	await process_frame
	_check(STORY_PROGRESS.completed_ending_beat() == "crossroads_ending2_returned", "ending 2 checkpoint saved")
	_check(STORY_PROGRESS.read_mode() == "free_world" and not STORY_PROGRESS.mika_onboard(), "ending 2 returns with the companions")
