extends SceneTree
## Pure timing assertions. Does not open the game or modify any save.
const Timing = preload("res://space_racing/RaceTiming.gd")
var _failed: int = 0

func row(key: int, progress: float, finish: float = -1.0) -> Dictionary:
	return {"key": key, "name": str(key), "progress": progress, "lap": 1, "finish_time": finish, "mika": key == 4}

func rows(a: float, b: float, af: float = -1.0, bf: float = -1.0) -> Array[Dictionary]:
	return [row(0, a, af), row(4, b, bf)]

func expect(ok: bool, message: String) -> void:
	if not ok:
		_failed += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: " + message)

func _initialize() -> void:
	var t = Timing.new()
	var r: Array[Dictionary] = t.update(rows(-10.0, -20.0), 0.0, false, false)
	expect(float(r[1]["gap"]) < 0.0, "before start: no invented gap")
	t.update(rows(0.0, -10.0), 1.0, true, false)
	t.update(rows(100.0, 0.0), 2.0, true, false)
	r = t.update(rows(200.0, 100.0), 3.0, true, false)
	expect(int(r[0]["key"]) == 0 and is_equal_approx(float(r[1]["gap"]), 1.0), "one second gap at same distance")
	r = t.update(rows(300.0, 100.0), 4.0, true, false)
	expect(is_equal_approx(float(r[1]["gap"]), 2.0), "stopped follower loses time")
	r = t.update(rows(320.0, 400.0), 5.0, true, false)
	expect(int(r[0]["key"]) == 4 and float(r[1]["gap"]) > 0.0, "leader change uses new leader history")
	r = t.update(rows(600.0, 600.0, 7.0, 6.5), 7.0, true, true)
	expect(int(r[0]["key"]) == 4 and is_equal_approx(float(r[0]["time"]), 6.5) and is_equal_approx(float(r[1]["gap"]), 0.5), "finished racers: real finish times")
	t.reset()
	r = t.update(rows(600.0, 500.0, 10.0), 12.0, true, true)
	expect(float(r[1]["gap"]) < 0.0 and is_equal_approx(float(r[0]["time"]), 10.0), "unfinished rival: no made-up result")
	t.reset()
	r = t.update(rows(0.0, 0.0), 0.0, false, false)
	expect(is_equal_approx(float(r[0]["time"]), 0.0), "reset clears previous race")
	print("RACE TIMING SMOKE: ", "PASS" if _failed == 0 else "FAIL")
	quit(0 if _failed == 0 else 1)
