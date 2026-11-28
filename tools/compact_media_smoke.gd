extends SceneTree

const COMIC := "res://scripts/ComicPrologue.gd"
const ASSEMBLER := preload("res://mika_motion_comic/scripts/comic_page_assembler.gd")
const NEURAL_MATH := "res://planet_hub/games/neural_math/scenes/NeuralMath.tscn"
const LOCALES := ["ru", "en", "pt_BR", "es", "de", "fr"]
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	print("COMPACT_MEDIA ", "PASS " if ok else "FAIL ", message)
	failures += int(not ok)

func _starts_playing(player: AudioStreamPlayer, require_mp3: bool = true) -> bool:
	var deadline := Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if player.stream != null and (not require_mp3 or player.stream is AudioStreamMP3) and player.playing and player.get_playback_position() > 0.0:
			return true
	return false

func _run() -> void:
	if not ProjectSettings.globalize_path("user://").contains("MIKA-mobile-QA-"):
		push_error("A disposable MIKA-mobile-QA-* directory is required.")
		quit(2)
		return
	var args := OS.get_cmdline_user_args()
	var output := args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	var locale := root.get_node("MobileLocale")
	var comic: CanvasLayer = (load(COMIC) as Script).new()
	root.add_child(comic)
	locale.call("set_language", "ru", false)
	comic.call("begin")
	var deadline := Time.get_ticks_msec() + 6500
	var overlay_drawn := false
	while Time.get_ticks_msec() < deadline:
		await process_frame
		for overlay in comic.find_children("MIKAAdaptiveBubble", "TextureRect", true, false):
			if not overlay.is_visible_in_tree() or overlay.texture == null or overlay.size.x < 100:
				continue
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			overlay_drawn = image.save_png(output.path_join("compact-comic-preview.png")) == OK
			break
		if overlay_drawn:
			break
	_check(overlay_drawn, "drawn comic and adaptive speech bubble")
	comic.call("finish")
	comic.queue_free()
	await process_frame

	for language in LOCALES:
		locale.call("set_language", language, false)
		var fallback := ASSEMBLER.from_legacy("res://mika_motion_comic/assets/pages/ch04_p05_story.webp", language)
		_check(fallback != null and fallback.get_height() == ASSEMBLER.HEIGHT, language + " localized comic fallback")
		var router := root.get_node("EduVoice")
		var voice := root.get_node("MikaVoice")
		var neural := (load(NEURAL_MATH) as PackedScene).instantiate()
		router.call("register_game", neural)
		root.add_child(neural)
		await process_frame
		neural.call("_v4_speak_instruction")
		var player := voice.get_node("SharedRecordedSpeech") as AudioStreamPlayer
		_check(await _starts_playing(player, false), language + " Neural Math current scene intro")
		var routed := bool(router.call("play_id", "H_L1_01_1", neural, language))
		var audible := await _starts_playing(player)
		_check(routed and audible, language + " Neural Math converted hint via original voice ID")
		root.remove_child(neural)
		router.call("end_game")
		neural.queue_free()
		await process_frame
		var legacy := Control.new()
		legacy.set_script(load("res://planet_hub/games/neural_math/scripts/NeuralMath.gd"))
		root.add_child(legacy)
		await process_frame
		legacy.set("learning_locale", "pt" if language == "pt_BR" else language)
		var speaker := legacy.get("speaker") as AudioStreamPlayer
		legacy.call("_play_problem_audio")
		_check(await _starts_playing(speaker), language + " Neural Math problem")
		legacy.call("_next_hint")
		_check(await _starts_playing(speaker), language + " Neural Math hint")
		legacy.queue_free()
		await process_frame
	quit(int(failures > 0))
