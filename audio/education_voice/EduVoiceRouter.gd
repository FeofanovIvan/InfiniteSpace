extends Node
## Resolve the installed education registry without keeping audio streams in memory.

signal phrase_started(phrase_id: String, locale: String, owner: Node)

const ROUTER_PATH := "res://audio/education_voice/router.json"
const LANGUAGES := ["ru", "en", "pt_BR", "es", "fr", "de"]
var _routes: Dictionary = {}
var _games: Dictionary = {}
var _by_script: Dictionary = {}
var _game: Node


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROUTER_PATH))
	if not data is Dictionary or data.get("schema") != "mika-edu-voice-router-v4-mp3":
		push_error("EduVoice: invalid router.json")
		return
	_routes = data["routes"]
	_games = data["games"]
	for game_id: String in _games:
		var script_path: String = _games[game_id].get("source_scene_script", "")
		if not script_path.is_empty():
			_by_script["res://" + script_path] = game_id


func register_game(game: Node) -> void:
	end_game()
	_game = game


func end_game() -> void:
	if is_instance_valid(_game):
		MikaVoice.stop_for(_game)
	_game = null


func _language(locale: String) -> String:
	if locale.is_empty():
		var mobile := get_node_or_null("/root/MobileLocale")
		locale = str(mobile.get("language")) if mobile != null else "en"
	var base := locale.to_lower().replace("-", "_").get_slice("_", 0)
	return "pt_BR" if base == "pt" else base if LANGUAGES.has(base) else ""


func _entry(phrase_id: String, locale: String) -> Dictionary:
	var route: Dictionary = _routes.get(phrase_id, {})
	var files: Dictionary = route.get("files", {})
	return files.get(locale, {})


func get_clip_path(phrase_id: String, locale: String = "") -> String:
	var entry := _entry(phrase_id, _language(locale))
	if entry.get("status", "") not in ["new_ready", "original_reference"]:
		return ""
	return str(entry.get("asset_path", ""))


func has_phrase(phrase_id: String, locale: String = "") -> bool:
	var path := get_clip_path(phrase_id, locale)
	return not path.is_empty() and ResourceLoader.exists(path, "AudioStream")


func play_id(phrase_id: String, owner: Node, locale: String = "", interrupt: bool = true) -> bool:
	var language := _language(locale)
	var path := get_clip_path(phrase_id, language)
	if path.is_empty():
		return false
	if not MikaVoice.enabled or (not interrupt and MikaVoice.is_reading()):
		return true
	if not MikaVoice.play_recording(path, owner):
		return false
	phrase_started.emit(phrase_id, language, owner)
	return true


func game_id_for(owner: Node) -> String:
	if not is_instance_valid(owner):
		return ""
	var script: Script = owner.get_script() as Script
	while script != null:
		if _by_script.has(script.resource_path):
			return str(_by_script[script.resource_path])
		script = script.get_base_script()
	return ""


func play_game_help(owner: Node, game_id: String = "") -> bool:
	if game_id.is_empty():
		game_id = game_id_for(owner)
	return play_id(str(_games.get(game_id, {}).get("help_id", "")), owner)


func play_game_intro(owner: Node, game_id: String = "") -> bool:
	if game_id.is_empty():
		game_id = game_id_for(owner)
	return play_id(str(_games.get(game_id, {}).get("intro_id", "")), owner)

func play_pair(first_id: String, second_id: String, owner: Node, locale: String = "") -> bool:
	var language := _language(locale)
	var first := get_clip_path(first_id, language)
	var second := get_clip_path(second_id, language)
	if first.is_empty() or second.is_empty() or not ResourceLoader.exists(second, "AudioStream"):
		return false
	if not MikaVoice.enabled:
		return true
	if not MikaVoice.play_recording(first, owner, second):
		return false
	phrase_started.emit(first_id, language, owner)
	return true
