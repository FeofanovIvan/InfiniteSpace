extends SceneTree
## Run in an isolated MIKA-mobile-QA-* user directory.
## Tests the persisted active phase and cold-resume selection on every save.

const PROGRESS := preload("res://scripts/StoryProgress.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ProjectSettings.globalize_path("user://").contains("MIKA-mobile-QA-"):
		push_error("This test needs a disposable MIKA-mobile-QA-* user directory.")
		quit(2)
		return
	if not PROGRESS.restart_story() or not PROGRESS.write_mode("story"):
		quit(2)
		return
	var failed := 0
	var previous_resume := PROGRESS.read_beat()
	for beat: String in PROGRESS.VALID_BEATS:
		var saved: bool = PROGRESS.save_beat(beat)
		var disk := ConfigFile.new()
		var loaded := disk.load(PROGRESS.CHECKPOINT_FILE) == OK
		var active: String = str(disk.get_value("story", "active_beat", ""))
		var resume: String = str(disk.get_value("story", "resume_beat", ""))
		var expected: String = beat if PROGRESS._is_safe_resume(beat) else previous_resume
		PROGRESS._runtime_story_beat = ""
		if saved and loaded and active == beat and resume == expected and PROGRESS.read_beat() == expected:
			print("STORY_SAVE PASS ", beat, " resumes=", resume)
		else:
			print("STORY_SAVE FAIL ", beat, " active=", active, " resumes=", resume, " expected=", expected)
			failed += 1
		previous_resume = expected
	quit(int(failed > 0))
