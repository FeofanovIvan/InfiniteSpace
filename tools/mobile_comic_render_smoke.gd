extends SceneTree
## Run with the graphical Godot executable and the --script option.
## Pass a locale or "all" after --. Optional page IDs limit the run.

const PROLOGUE := "res://scripts/ComicPrologue.gd"
const COMIC := "res://mika_motion_comic/"
const LANGUAGES := ["ru", "en", "pt_BR", "es", "fr", "de"]

var _frames_drawn := 0


func _initialize() -> void:
	_run.call_deferred()


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(COMIC + path)) as Dictionary


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Run the comic smoke with a graphical display.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var selection := args[0] if not args.is_empty() else "ru"
	if selection != "all" and selection not in LANGUAGES:
		push_error("Unknown comic locale: " + selection)
		quit(2)
		return
	var languages: Array = LANGUAGES if selection == "all" else [selection]
	var page_ids := args.slice(1)
	var locale := root.get_node("MobileLocale")
	var comic: CanvasLayer = (load(PROLOGUE) as Script).new()
	root.add_child(comic)
	RenderingServer.frame_post_draw.connect(func() -> void: _frames_drawn += 1)
	paused = true
	var failures := 0
	for language: String in languages:
		locale.call("set_language", language, false)
		for page: Dictionary in _json("data/comic_catalog.json")["pages"]:
			var id: String = page["id"]
			if not page_ids.is_empty() and id not in page_ids:
				continue
			var started_at := Time.get_ticks_msec()
			var prior_frames := _frames_drawn
			if id == "ch01_p01":
				comic.call("begin")
			else:
				comic.call("show_panels", _sample_panels(page, language))
			var passed := await _hear_cue(comic, id)
			passed = passed and _frames_drawn > prior_frames
			print("COMIC_SMOKE %s %s %s probe_ms=%d frames=%d video_bytes=%d static_bytes=%d" % [
				language, id, "PASS" if passed else "FAIL", Time.get_ticks_msec() - started_at,
				_frames_drawn - prior_frames, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
				int(Performance.get_monitor(Performance.MEMORY_STATIC)),
			])
			failures += int(not passed)
			comic.call("finish")
			await process_frame
	comic.queue_free()
	await process_frame
	quit(int(failures > 0))


func _sample_panels(page: Dictionary, language: String) -> Array:
	var id: String = page["id"]
	if id == "ch08_p02":
		return ["p82_portal"]
	if id == "ch08_final":
		return ["p82_new_space"]
	var timeline := _json("ch%02d_timeline/%s/%s.json" % [page["chapter"], language, id])
	var panels: Array = timeline["native_scene_panels"]
	for cue: Dictionary in timeline["lines"]:
		if not str(cue.get("audio_path", "")).is_empty() and cue.get("panel_id") in panels:
			return [cue["panel_id"]]
	return panels.slice(0, 1)


func _hear_cue(comic: CanvasLayer, page: String) -> bool:
	var deadline := Time.get_ticks_msec() + 20000
	var audio: AudioStreamPlayer
	var state := {"finished": false}
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if audio != null:
			if state["finished"]:
				return true
			continue
		for node in comic.find_children("*", "AudioStreamPlayer", true, false):
			var candidate := node as AudioStreamPlayer
			if not candidate.playing or candidate.get_playback_position() <= 0.0:
				continue
			if String(candidate.name).contains("TransitionEffect"):
				continue
			if page == "ch08_final" and not bool(comic.get("_panels").get("_ch08_finale_bridge").get("_final")):
				continue
			audio = candidate
			audio.finished.connect(func() -> void: state["finished"] = true, CONNECT_ONE_SHOT)
			break
	var panels: Control = comic.get("_panels")
	print("COMIC_TIMEOUT ", page, " mode=", comic.get("_mode"), " panel_sequence=", panels.get("_sequence"))
	for child in panels.get_children():
		if child.has_method("is_active_for") and child.get("_active"):
			var voice: AudioStreamPlayer = child.get("_voice")
			print("COMIC_TIMEOUT_ACTIVE ", child.name, " phase=", child.get("_phase"),
				" playback=", voice.get_playback_position() if voice != null else -1.0,
				" playing=", voice.playing if voice != null else false)
	return false
