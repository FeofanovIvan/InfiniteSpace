# MIKA unified source composer v1. No localized full-page resources needed here.
extends RefCounted

const CATALOG := "res://mika_motion_comic/data/comic_catalog.json"
const WIDTH := 2480
const HEIGHT := 3508
static var _catalog: Dictionary = {}

static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		if parsed is Dictionary:
			_catalog = parsed
	return _catalog

static func image_at(path: String) -> Image:
	if ResourceLoader.exists(path):
		var texture: Texture2D = ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
		if texture != null:
			var image: Image = texture.get_image()
			if image != null and not image.is_empty():
				if image.is_compressed() and image.decompress() != OK:
					return null
				return image
	if FileAccess.file_exists(path):
		var raw := Image.load_from_file(path)
		if raw != null and not raw.is_empty():
			return raw
	return null

static func normalized_language(code: String) -> String:
	if code.to_lower().begins_with("pt"):
		return "pt_BR"
	return code.to_lower().substr(0, 2)

static func compose(page: Dictionary, language: String, drawing: Image = null, print_quality: bool = false) -> Image:
	var lang := normalized_language(language)
	var overlays: Dictionary = page.get("overlays", {})
	var overlay_path := str(overlays.get(lang, ""))
	if overlay_path.is_empty():
		push_error("MIKA: missing language layer %s / %s" % [page.get("id", ""), lang])
		return null
	var image: Image
	if bool(page.get("blank_base", false)):
		image = Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
	else:
		image = image_at(str(page.get("base_path", "")))
		if image == null:
			return null
		if image.get_size() != Vector2i(WIDTH, HEIGHT):
			image.resize(WIDTH, HEIGHT, Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGBA8)
	var layer: Image = _print_layer(overlay_path) if print_quality else image_at(overlay_path)
	if layer == null:
		push_error("MIKA: missing overlay texture " + overlay_path)
		return null
	if layer.get_size() != image.get_size():
		layer.resize(image.get_width(), image.get_height(), Image.INTERPOLATE_LANCZOS)
	layer.convert(Image.FORMAT_RGBA8)
	image.blend_rect(layer, Rect2i(Vector2i.ZERO, layer.get_size()), Vector2i.ZERO)
	if str(page.get("section", "")) == "child_art" and drawing != null and not drawing.is_empty():
		var box: Array = page.get("drawing_rect", [180, 600, 2120, 2680])
		if box.size() == 4:
			var artwork: Image = drawing.duplicate()
			artwork.convert(Image.FORMAT_RGBA8)
			var target := Rect2i(int(box[0]), int(box[1]), int(box[2]), int(box[3]))
			var factor := minf(float(target.size.x) / artwork.get_width(), float(target.size.y) / artwork.get_height())
			var fitted := Vector2i(maxi(1, roundi(artwork.get_width() * factor)), maxi(1, roundi(artwork.get_height() * factor)))
			artwork.resize(fitted.x, fitted.y, Image.INTERPOLATE_LANCZOS)
			image.blend_rect(artwork, Rect2i(Vector2i.ZERO, fitted), target.position + (target.size - fitted) / 2)
	return image

static func texture_for(page_id: String, language: String) -> Texture2D:
	for raw in catalog().get("pages", []):
		var page: Dictionary = raw
		if str(page.get("id", "")) == page_id.to_lower():
			var image := compose(page, language)
			if image != null:
				return ImageTexture.create_from_image(image)
			return null
	push_error("MIKA: unknown page " + page_id)
	return null

static func from_legacy(path: String, language: String = "") -> Texture2D:
	var name := path.get_file().get_basename().to_lower()
	var re := RegEx.new()
	re.compile("^(ch[0-9]{2}_(?:p[0-9]{2}|final))_(ru|en|pt_br|es|fr|de|story|full)$")
	var found := re.search(name)
	if found == null:
		push_error("MIKA: unrecognized legacy page key " + path)
		return null
	var lang := found.get_string(2)
	if lang == "story" or lang == "full":
		lang = language
	return texture_for(found.get_string(1), lang)

# MIKA_PRINT_HQ_V1: rasterize native SVG only for PDF.
static func _print_layer(path: String) -> Image:
	var packed_path := path + ".mikaprint"
	var file := FileAccess.open(packed_path, FileAccess.READ)
	if file == null or file.get_length() <= 8:
		push_error("MIKA PDF: missing print SVG " + packed_path)
		return null
	var unpacked_size := file.get_32()
	var raster_scale := file.get_float()
	if unpacked_size <= 0 or unpacked_size > 8 * 1024 * 1024 or raster_scale <= 0.0 or raster_scale > 16.0:
		push_error("MIKA PDF: invalid print SVG header " + packed_path)
		return null
	var compressed := file.get_buffer(file.get_length() - 8)
	file.close()
	var raw := compressed.decompress(unpacked_size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != unpacked_size:
		push_error("MIKA PDF: invalid print SVG data " + packed_path)
		return null
	var image := Image.new()
	if image.load_svg_from_buffer(raw, raster_scale) != OK or image.is_empty():
		push_error("MIKA PDF: could not render print SVG " + packed_path)
		return null
	return image
