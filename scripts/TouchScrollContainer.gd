extends ScrollContainer
## Godot 4.7.1 ScrollContainer handles mouse wheel and pan natively.
## Bridge raw screen touches locally so gameplay can keep mouse emulation off.

const MIN_COAST_SPEED := 20.0
const MAX_COAST_SPEED := 2600.0
const FRICTION := 7.0
const RELEASE_GRACE_MS := 100

var _finger := -1
var _distance := Vector2.ZERO
var _dragging := false
var _velocity := 0.0
var _last_drag_ms := 0
var _coasting := false


func _ready() -> void:
	set_process(false)
	visibility_changed.connect(_on_visibility_changed)


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_stop_coasting()
			_finger = event.index
			_distance = Vector2.ZERO
			_last_drag_ms = Time.get_ticks_msec()
		elif not event.pressed and event.index == _finger:
			_finish_touch(event.canceled)
	elif event is InputEventScreenDrag and event.index == _finger:
		_drag_touch(event)
	elif event is InputEventPanGesture or (event is InputEventMouseButton and event.pressed):
		_stop_coasting()


func _drag_touch(event: InputEventScreenDrag) -> void:
	_distance += event.relative
	if not _dragging:
		if _distance.length() <= scroll_deadzone:
			return
		_dragging = true
		propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		scroll_started.emit()
	var bar := get_v_scroll_bar()
	if vertical_scroll_mode != SCROLL_MODE_DISABLED:
		bar.value -= event.relative.y
	var now := Time.get_ticks_msec()
	var seconds := maxf(float(now - _last_drag_ms) / 1000.0, 0.008)
	var speed := -event.velocity.y
	if is_zero_approx(speed):
		speed = -event.relative.y / seconds
	_velocity = clampf(speed, -MAX_COAST_SPEED, MAX_COAST_SPEED)
	_last_drag_ms = now
	accept_event()


func _finish_touch(canceled: bool) -> void:
	_finger = -1
	if not _dragging:
		return
	_dragging = false
	if not canceled and Time.get_ticks_msec() - _last_drag_ms <= RELEASE_GRACE_MS and absf(_velocity) >= MIN_COAST_SPEED:
		_coasting = true
		set_process(true)
	else:
		_end_scroll()


func _process(delta: float) -> void:
	var bar := get_v_scroll_bar()
	var previous := bar.value
	bar.value += _velocity * delta
	_velocity *= exp(-FRICTION * delta)
	if absf(_velocity) < MIN_COAST_SPEED or (is_equal_approx(bar.value, previous) and (bar.value <= bar.min_value or bar.value >= bar.max_value - bar.page)):
		_stop_coasting()


func _stop_coasting() -> void:
	if _coasting:
		_end_scroll()


func _end_scroll() -> void:
	_coasting = false
	_velocity = 0.0
	set_process(false)
	propagate_notification(NOTIFICATION_SCROLL_END)
	scroll_ended.emit()


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		return
	if _finger != -1:
		_finish_touch(true)
	_stop_coasting()
