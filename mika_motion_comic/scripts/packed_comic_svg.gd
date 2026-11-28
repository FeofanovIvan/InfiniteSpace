extends ResourceFormatLoader
## Resolves an image pointer against the compressed SVGs for its comic page.

const EXTENSION := "mikasvg"
const MAX_PAGE_BYTES := 8 * 1024 * 1024

func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray([EXTENSION])

func _handles_type(type: StringName) -> bool:
	return type == &"Texture2D" or type == &"ImageTexture"

func _get_resource_type(path: String) -> String:
	return "ImageTexture" if path.get_extension() == EXTENSION else ""

func _load(path: String, _original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
	var pointer := FileAccess.open(path, FileAccess.READ)
	if pointer == null or pointer.get_length() != 12:
		return ERR_FILE_CORRUPT
	var start := pointer.get_32()
	var length := pointer.get_32()
	var scale := pointer.get_float()
	var bundle_path := path.get_base_dir().get_base_dir().path_join("overlays.mikasvgpack")
	var bundle := FileAccess.open(bundle_path, FileAccess.READ)
	if bundle == null or bundle.get_length() <= 4:
		return ERR_FILE_CANT_OPEN
	var unpacked_size := bundle.get_32()
	if unpacked_size > MAX_PAGE_BYTES or length == 0 or start + length > unpacked_size or scale <= 0.0 or scale > 1.0:
		return ERR_FILE_CORRUPT

	# Only the requested SVG is rasterized. Each page bundle is temporary CPU data.
	var compressed := bundle.get_buffer(bundle.get_length() - 4)
	var raw := compressed.decompress(unpacked_size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != unpacked_size:
		return ERR_FILE_CORRUPT
	var image := Image.new()
	var result := image.load_svg_from_buffer(raw.slice(start, start + length), scale)
	if result != OK:
		return result
	return ImageTexture.create_from_image(image)
