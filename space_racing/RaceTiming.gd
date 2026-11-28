extends RefCounted
## Time gap to the current leader at the same cumulative course distance.
## All times use the existing physics race clock, never wall clock or speed guesses.
var _history: Dictionary = {}

func reset() -> void:
	_history.clear()

func _sample(key: int, distance: float, seconds: float) -> void:
	if not _history.has(key):
		_history[key] = []
	var points: Array = _history[key]
	var point := Vector2(distance, seconds)
	if points.is_empty():
		points.append(point)
		return
	var last: Vector2 = points[-1]
	point.x = maxf(point.x, last.x)
	point.y = maxf(point.y, last.y)
	if point.x == last.x:
		if point.y == last.y:
			return
		# Preserve first arrival and latest departure during a stop.
		if points.size() >= 2 and Vector2(points[-2]).x == point.x:
			points[points.size() - 1] = point
		else:
			points.append(point)
	else:
		points.append(point)

func _arrival(key: int, distance: float) -> float:
	# Match the precision of Vector2 samples at exact ties.
	distance = Vector2(distance, 0.0).x
	var points: Array = _history.get(key, [])
	if points.is_empty() or distance < Vector2(points[0]).x or distance > Vector2(points[-1]).x:
		return -1.0
	var lo: int = 0
	var hi: int = points.size() - 1
	while lo < hi:
		var mid: int = (lo + hi) >> 1
		if Vector2(points[mid]).x < distance:
			lo = mid + 1
		else:
			hi = mid
	var right: Vector2 = points[lo]
	if lo == 0 or right.x == distance:
		return right.y
	var left: Vector2 = points[lo - 1]
	return lerpf(left.y, right.y, clampf((distance - left.x) / maxf(right.x - left.x, 0.00001), 0.0, 1.0))

func _ahead(a: Dictionary, b: Dictionary) -> bool:
	var af: float = float(a["finish_time"])
	var bf: float = float(b["finish_time"])
	if af >= 0.0 or bf >= 0.0:
		if af < 0.0:
			return false
		if bf < 0.0:
			return true
		if af != bf:
			return af < bf
		# Campaign already counts rivals with <= Mika's finish time.
		return int(a["key"]) < int(b["key"])
	var ap: float = float(a["progress"])
	var bp: float = float(b["progress"])
	if ap != bp:
		return ap > bp
	# Stable tie order. Mika first on an exact live tie.
	if bool(a["mika"]) != bool(b["mika"]):
		return bool(a["mika"])
	return int(a["key"]) < int(b["key"])

func update(rows: Array[Dictionary], elapsed: float, started: bool, frozen: bool) -> Array[Dictionary]:
	for row in rows:
		var finish: float = float(row["finish_time"])
		_sample(int(row["key"]), float(row["progress"]), finish if finish >= 0.0 else elapsed)
	rows.sort_custom(_ahead)
	if rows.is_empty():
		return rows
	var leader: Dictionary = rows[0]
	var leader_finish: float = float(leader["finish_time"])
	leader["time"] = leader_finish if leader_finish >= 0.0 else elapsed
	for i in range(1, rows.size()):
		var row: Dictionary = rows[i]
		var finish: float = float(row["finish_time"])
		var gap: float = -1.0
		if finish >= 0.0 and leader_finish >= 0.0:
			gap = maxf(0.0, finish - leader_finish)
		elif started and not frozen and float(row["progress"]) >= 0.0:
			var crossing: float = _arrival(int(leader["key"]), float(row["progress"]))
			if crossing >= 0.0:
				gap = maxf(0.0, elapsed - crossing)
		row["gap"] = gap
	return rows
