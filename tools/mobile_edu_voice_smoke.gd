extends SceneTree
## The normal game scenes must start recordings, not just resolve manifest paths.

const GROW_TREE := "res://planet_hub/games/mycelium_race/grow_tree/GrowLittleTree.tscn"
const SOLUTION_LAB := "res://planet_hub/games/solution_lab/SolutionLab.tscn"
const SUNBEAM := "res://planet_hub/games/catch_sunbeam/CatchSunbeamArtV54.tscn"
const LANGUAGES := ["ru", "en", "pt_BR", "es", "fr", "de"]

var _events: Array[Array] = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	print("EDU_VOICE ", "PASS " if ok else "FAIL ", message)
	_failures += int(not ok)


func _saw(id: String, language: String, owner: Node) -> bool:
	return [id, language, owner.get_instance_id()] in _events


func _mount(path: String, router: Node) -> Node:
	var game := (load(path) as PackedScene).instantiate()
	router.call("register_game", game)
	root.add_child(game)
	return game


func _check_mixed_speech(voice: Node, owner: Node, title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player := voice.get_node("SharedRecordedSpeech") as AudioStreamPlayer
	var bus := AudioServer.get_bus_index("Voice")
	var deadline := Time.get_ticks_msec() + 1300
	while Time.get_ticks_msec() < deadline and voice.call("has_recording_for", owner):
		await process_frame
		if bus >= 0 and player.get_playback_position() > 0.0 and AudioServer.get_bus_peak_volume_left_db(bus, 0) > -65.0:
			_check(true, title + " speech reached the Voice bus")
			return
	_check(false, title + " speech reached the Voice bus")


func _run() -> void:
	if not ProjectSettings.globalize_path("user://").contains("MIKA-mobile-QA-"):
		push_error("This test needs a disposable MIKA-mobile-QA-* user directory.")
		quit(2)
		return
	var router := root.get_node("EduVoice")
	var mobile := root.get_node("MobileLocale")
	var voice := root.get_node("MikaVoice")
	router.connect("phrase_started", func(phrase: String, language: String, owner: Node) -> void:
		_events.append([phrase, language, owner.get_instance_id()]))
	for language: String in LANGUAGES:
		mobile.call("set_language", language, false)
		var game := _mount(GROW_TREE, router)
		await process_frame
		game.call("_play_intro")
		_check(_saw("G_LMC_GROW_TREE_INTRO", language, game), language + " Grow Tree native intro")
		game.set("_expected", "water")
		game.call("_speak_next_step")
		_check(_saw("G_LMC_GROW_TREE_WATER", language, game), language + " Grow Tree current tool instruction")
		await _check_mixed_speech(voice, game, language + " Grow Tree")
		_check(voice.call("has_recording_for", game), language + " shared player owns the active cue")
		root.remove_child(game)
		_check(not bool(voice.call("is_reading")), language + " removing game stops its voice")
		game.queue_free()

		var lab := _mount(SOLUTION_LAB, router)
		await process_frame
		lab.call("_speak_color", "mint", -1, true)
		_check(_saw("G_SMC_SOLUTION_LAB_TARGET_MINT", language, lab), language + " Solution Lab target color")
		await _check_mixed_speech(voice, lab, language + " Solution Lab")
		mobile.call("set_language", language, false)
		_check(not bool(voice.call("is_reading")), language + " language refresh stops previous recording")
		lab.queue_free()
		await process_frame

		var sunbeam := _mount(SUNBEAM, router)
		await process_frame
		sunbeam.call("_speak_intro_once")
		_check(_saw("G_LMC_SUNBEAM_CATCHER_INTRO", language, sunbeam), language + " Sunbeam native intro")
		await _check_mixed_speech(voice, sunbeam, language + " Sunbeam")
		router.call("end_game")
		_check(not bool(voice.call("is_reading")), language + " embedded-game return stops voice")
		sunbeam.queue_free()
		await process_frame

	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/education_voice/router.json"))
	var available := 0
	for id: String in manifest["routes"]:
		var route: Dictionary = manifest["routes"][id]
		for language: String in LANGUAGES:
			if route["files"][language]["status"] not in ["new_ready", "original_reference"]:
				continue
			available += int(bool(router.call("has_phrase", id, language)))
	_check(available == 2274, "all 2,274 available phrase/locale routes import as AudioStream")
	quit(int(_failures > 0))
