# MIKA adaptive layout full. Only UI transforms at runtime; SVG import is offline.
extends RefCounted

const INDEX := "res://mika_motion_comic/adaptive_pilot/index.json"
const ASSEMBLER = preload("res://mika_motion_comic/scripts/comic_page_assembler.gd")
static var _index: Dictionary = {}
static var _base_requested: Dictionary = {}
var _host: Control
var _bubble: TextureRect
var _extra_nodes: Array[TextureRect] = []
var _page_key := ""
var _rows: Dictionary = {}
static var _requests: Dictionary = {}
var _wanted: Dictionary = {}
var _last_requested_line := ""
var _wait_started: int = 0
var _timed_out := false
var _failed_paths: Dictionary = {}
var _textures: Dictionary = {}
var _shown := ""
var _last_size := Vector2.ZERO
var _ready := false
var _error := ""

static func index_data() -> Dictionary:
	if _index.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		if parsed is Dictionary:
			_index = parsed
	return _index

static func page_enabled(pid: String) -> bool:
	return index_data().get("pages", {}).has(pid)

static func base_path(pid: String) -> String:
	return "res://mika_motion_comic/unified_pages/%s/base.webp" % pid

static func prefetch_base(pid: String) -> void:
	if not page_enabled(pid):
		return
	var path := base_path(pid)
	for raw in _base_requested.keys():
		var previous := str(raw)
		if previous == path:
			continue
		var state := ResourceLoader.load_threaded_get_status(previous)
		if state == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(previous)
			_base_requested.erase(previous)
		elif state == ResourceLoader.THREAD_LOAD_FAILED or state == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_base_requested.erase(previous)
	if not _base_requested.has(path) and not ResourceLoader.has_cached(path) and ResourceLoader.exists(path):
		if ResourceLoader.load_threaded_request(path, "Texture2D", false) == OK:
			_base_requested[path] = true

static func base_from_legacy(path: String) -> Texture2D:
	var name := path.get_file().get_basename().to_lower()
	var pid := name.substr(0, 10) if name.begins_with("ch08_final_") else name.substr(0, 8)
	if not page_enabled(pid):
		return ASSEMBLER.from_legacy(path)
	if pid == "ch08_final":
		var white := Image.create(248, 351, false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		return ImageTexture.create_from_image(white)
	var base := base_path(pid)
	if _base_requested.has(base):
		if ResourceLoader.load_threaded_get_status(base) == ResourceLoader.THREAD_LOAD_LOADED:
			_base_requested.erase(base)
			return ResourceLoader.load_threaded_get(base) as Texture2D
	# First entry / manual jump may load one base synchronously, never in a line animation.
	# Do not wait on an unfinished threaded request.
	if _base_requested.has(base):
		return ResourceLoader.load(base, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
	return ResourceLoader.load(base, "Texture2D") as Texture2D

func attach(host: Control) -> void:
	if not is_instance_valid(host):
		return
	if is_instance_valid(_bubble):
		if _host == host:
			return
		_bubble.hide()
		_bubble.queue_free()
		for node in _extra_nodes:
			if is_instance_valid(node):
				node.queue_free()
		_extra_nodes.clear()
	_host = host
	_bubble = TextureRect.new()
	_bubble.name = "MIKAAdaptiveBubble"
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bubble.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bubble.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bubble.hide()
	host.add_child(_bubble)

func _request(path: String) -> void:
	if path.is_empty() or _requests.has(path) or _textures.has(path) or _failed_paths.has(path):
		return
	if ResourceLoader.load_threaded_request(path, "Texture2D", false) == OK:
		_requests[path] = true
	else:
		_failed_paths[path] = true
		_error = "Cannot request " + path
		push_error("MIKA adaptive: " + _error)

func _poll() -> void:
	for raw in _requests.keys():
		var path := str(raw)
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var tex := ResourceLoader.load_threaded_get(path) as Texture2D
			_requests.erase(path)
			if tex != null and _wanted.has(path):
				_textures[path] = tex
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_requests.erase(path)
			_failed_paths[path] = true
			_error = "Cannot load " + path
			push_error("MIKA adaptive: " + _error)

func prepare(pid: String, lang: String) -> void:
	var page_key := pid + "/" + ASSEMBLER.normalized_language(lang)
	if page_key == _page_key:
		return
	clear()
	_page_key = page_key
	var pages: Dictionary = index_data().get("pages", {})
	var entry: Dictionary = pages.get(pid, {})
	_rows = entry.get(ASSEMBLER.normalized_language(lang), {})
	# Prefetch at most first two bubbles; following lines are queued on demand.
	var keys: Array = _rows.keys()
	if not keys.is_empty():
		_window(str(keys[0]))
	# Next page is prepared while the current page plays. Never join unfinished requests.
	var all_pages: Array = index_data().get("pages", {}).keys()
	var next_index: int = all_pages.find(pid) + 1
	if next_index > 0 and next_index < all_pages.size():
		var next_pid := str(all_pages[next_index])
		if next_pid != "ch08_final":
			prefetch_base(next_pid)

func _window(line_id: String) -> void:
	if line_id == _last_requested_line:
		return
	_last_requested_line = line_id
	_wait_started = Time.get_ticks_msec()
	_timed_out = false
	_wanted.clear()
	var keys: Array = _rows.keys()
	var at: int = keys.find(line_id)
	if at < 0:
		return
	for i in range(at, mini(keys.size(), at + 2)):
		var row: Dictionary = _rows[keys[i]]
		var path := str(row.get("texture", ""))
		if not path.is_empty():
			_wanted[path] = true
			_request(path)
		for extra in row.get("extras", []):
			var ep: String = str(extra.get("texture", ""))
			if not ep.is_empty():
				_wanted[ep] = true
				_request(ep)
	for raw in _textures.keys():
		if not _wanted.has(raw):
			_textures.erase(raw)

func clear() -> void:
	_hide_extras()
	if is_instance_valid(_bubble):
		_bubble.hide()
		_bubble.texture = null
	_page_key = ""
	_rows = {}
	_wanted.clear()
	_last_requested_line = ""
	_timed_out = false
	_poll()
	_textures.clear()
	_failed_paths.clear()
	# In-flight requests are polled on a later use, never joined on UI thread.
	_shown = ""
	_ready = false
	_error = ""

func hide_bubble() -> void:
	_hide_extras()
	if is_instance_valid(_bubble):
		_bubble.hide()
	_ready = false

func ready_for(line_id: String) -> bool:
	return (_ready and _shown == line_id) or (_timed_out and _last_requested_line == line_id)

func update_line(line_id: String, shot: Vector3, moving: bool) -> void:
	if not is_instance_valid(_host) or not is_instance_valid(_bubble):
		return
	if line_id.is_empty():
		hide_bubble()
		return
	_window(line_id)
	if not _requests.is_empty():
		_poll()
	if moving:
		hide_bubble()
		return
	var view := _host.size
	if view.x < 30.0 or view.y < 30.0:
		hide_bubble()
		return
	if _ready and _shown == line_id and _last_size == view:
		return
	# The active and look-ahead textures are already requested.
	var row: Dictionary = _rows.get(line_id, {})
	if row.is_empty():
		hide_bubble()
		if not _timed_out:
			push_warning("MIKA adaptive: missing line mapping; allowing existing audio: " + line_id)
		_timed_out = true
		return
	if bool(row.get("silent", false)):
		_bubble.hide()
		_bubble.texture = null
		_shown = line_id
		_last_size = view
		_ready = _show_extras(row, view, Rect2())
		return
	var path := str(row.get("texture", ""))
	var texture: Texture2D = _textures.get(path) as Texture2D
	if texture == null:
		hide_bubble()
		if _failed_paths.has(path) or Time.get_ticks_msec() - _wait_started > 2500:
			_allow_missing_overlay("unavailable texture " + path)
		else:
			_request(path)
		return
	var raw: Array = row.get("bounds", [])
	if raw.size() != 4 or texture.get_width() <= 0 or texture.get_height() <= 0:
		hide_bubble()
		_allow_missing_overlay("invalid bounds or texture for " + line_id)
		return
	var bounds := Rect2(float(raw[0]), float(raw[1]), float(raw[2]), float(raw[3]))
	var crop_h := maxf(0.001, shot.z)
	var crop_w := crop_h * (view.x / view.y) / (2480.0 / 3508.0)
	var camera := Rect2(Vector2(shot.x, shot.y) - Vector2(crop_w, crop_h) * 0.5, Vector2(crop_w, crop_h))
	var projected := (bounds.get_center() - camera.position) / camera.size
	# Preserve art-side association. Zone is an authored default, not a forced grid cell.
	var anchor: Array = row.get("anchor", [0.5, 0.2])
	var preferred := Vector2(float(anchor[0]), float(anchor[1]))
	var normalized := projected.clamp(Vector2(0.0, 0.0), Vector2.ONE).lerp(preferred, 0.40)
	if _page_key.begins_with("ch08_final/"):
		normalized = preferred
	# Host already follows game layout; add conservative screen inset.
	var inset := Vector2(maxf(12.0, view.x * 0.045), maxf(12.0, view.y * 0.045))
	var available := view - inset * 2.0
	var natural := texture.get_size()
	var desired_width := clampf(bounds.size.x / crop_w * view.x, view.x * 0.22, view.x * 0.56)
	var height_limit := 0.42
	if _page_key.begins_with("ch08_final/"):
		desired_width = view.x * 0.78
		height_limit = 0.25
	var scale_factor := minf(desired_width / natural.x, minf(available.x / natural.x, view.y * height_limit / natural.y))
	var target := natural * scale_factor
	var pos := (normalized * view - target * 0.5).clamp(inset, view - inset - target)
	_bubble.texture = texture
	_bubble.position = pos
	_bubble.size = target
	_bubble.show()
	_shown = line_id
	_last_size = view
	_ready = _show_extras(row, view, Rect2(pos, target))
	if not _ready:
		return
	print("MIKA_ADAPTIVE_LAYOUT ", _page_key, " ", line_id, " view=", view, " rect=", Rect2(pos, target))

# Display-only SVGs are not audio cues. Keep them in the current panel, as
# separate screen-space textures. Never add, change or synthesize audio.
func _allow_missing_overlay(reason: String) -> void:
	if not _timed_out:
		push_warning("MIKA adaptive %s/%s: %s" % [_page_key, _last_requested_line, reason])
	_timed_out = true

func _hide_extras() -> void:
	for node in _extra_nodes:
		if is_instance_valid(node):
			node.hide()
			node.texture = null

func _show_extras(row: Dictionary, view: Vector2, primary: Rect2) -> bool:
	var extras: Array = row.get("extras", [])
	_hide_extras()
	if extras.is_empty():
		return true
	var textures: Array[Texture2D] = []
	for extra in extras:
		var path: String = str(extra.get("texture", ""))
		var tex: Texture2D = _textures.get(path) as Texture2D
		if tex == null:
			if Time.get_ticks_msec() - _wait_started > 2500:
				if not _timed_out:
					push_warning("MIKA adaptive: display-only texture unavailable: " + path)
				_timed_out = true
				continue
			return false
		textures.append(tex)
	if textures.is_empty():
		return true
	var inset: Vector2 = Vector2(maxf(12.0, view.x * 0.045), maxf(12.0, view.y * 0.045))
	var safe: Rect2 = Rect2(inset, view - inset * 2.0)
	var gap: float = maxf(8.0, view.y * 0.015)
	var regions: Array[Rect2] = []
	if primary.has_area():
		regions.append(Rect2(safe.position, Vector2(primary.position.x - safe.position.x - gap, safe.size.y)))
		regions.append(Rect2(Vector2(primary.end.x + gap, safe.position.y), Vector2(safe.end.x - primary.end.x - gap, safe.size.y)))
		regions.append(Rect2(safe.position, Vector2(safe.size.x, primary.position.y - safe.position.y - gap)))
		regions.append(Rect2(Vector2(safe.position.x, primary.end.y + gap), Vector2(safe.size.x, safe.end.y - primary.end.y - gap)))
	else:
		regions.append(safe)
	var best: Rect2 = Rect2()
	var best_scale: float = -1.0
	var widths: float = 0.0
	var heights: float = 0.0
	for tex in textures:
		widths = maxf(widths, tex.get_size().x)
		heights += tex.get_size().y
	for region in regions:
		if region.size.x <= 1.0 or region.size.y <= gap * (textures.size() - 1):
			continue
		var factor: float = minf(minf(region.size.x, view.x * 0.33) / maxf(widths, 1.0), (region.size.y - gap * (textures.size() - 1)) / maxf(heights, 1.0))
		factor = minf(factor, view.y * 0.52 / maxf(heights, 1.0))
		if factor > best_scale:
			best_scale = factor
			best = region
	if best_scale <= 0.0:
		return true
	var total_h: float = heights * best_scale + gap * (textures.size() - 1)
	var y: float = best.position.y + (best.size.y - total_h) * 0.5
	for i in range(textures.size()):
		if i >= _extra_nodes.size():
			var created: TextureRect = TextureRect.new()
			created.name = "MIKAAdaptiveDisplayOnly%d" % i
			created.mouse_filter = Control.MOUSE_FILTER_IGNORE
			created.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			created.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			created.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_host.add_child(created)
			_extra_nodes.append(created)
		var node: TextureRect = _extra_nodes[i]
		var target: Vector2 = textures[i].get_size() * best_scale
		node.texture = textures[i]
		node.position = Vector2(best.position.x + (best.size.x - target.x) * 0.5, y)
		node.size = target
		node.show()
		y += target.y + gap
	return true
