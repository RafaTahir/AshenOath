extends ResourceFormatLoader
## Native surface and costume sources selected by the pack compiler. Keep Godot's logical texture
## paths and UID remaps so materials, threaded prewarm and cached loads agree.
const EXTENSION := "aosurface"

func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray([EXTENSION])

func _handles_type(type: StringName) -> bool:
	return type in [&"", &"Resource", &"Texture", &"Texture2D", &"CompressedTexture2D", &"ImageTexture"]

func _get_resource_type(path: String) -> String:
	return "ImageTexture" if path.get_extension() == EXTENSION else ""

# A reference is always a standard one-level lossless CTEX in actor_shared,
# never another patch. Read its CPU bytes directly to avoid a GPU readback.
static func _wardrobe(bytes: PackedByteArray) -> Image:
	var length := bytes.decode_u32(4)
	if length < 16 or length > 512 or bytes.size() < 28 + length:
		return null
	var path := bytes.slice(8, 8 + length).get_string_from_utf8()
	if not path.begins_with("res://.godot/imported/color_") or not path.ends_with(".ctex") or ".." in path:
		return null
	var base := FileAccess.get_file_as_bytes(path)
	if base.size() < 72 or base.decode_u32(52) != base.size() - 56:
		return null
	var image := Image.new()
	if image.load_webp_from_buffer(base.slice(56)) != OK or image.get_format() != Image.FORMAT_RGB8:
		return null
	var mask := Image.new()
	if mask.load_webp_from_buffer(bytes.slice(8 + length)) != OK or mask.get_format() != Image.FORMAT_RGBA8:
		return null
	if image.get_size() != Vector2i(1024, 1024) or mask.get_size() != image.get_size():
		return null
	var colors := mask.duplicate() as Image
	colors.convert(Image.FORMAT_RGB8)
	image.blit_rect_mask(colors, mask, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	return image

static func decode(bytes: PackedByteArray) -> Image:
	if bytes.size() >= 8 and bytes.decode_u32(0) == 0x31504f41:
		return _wardrobe(bytes)
	# Only 1024-square RGB terrain maps are eligible. Store import size and
	# normal-map renormalization in the file, independent of the user's preset.
	if bytes.size() < 12 or bytes.decode_u32(0) != 0x31534f41:
		return null
	var side := bytes.decode_u16(4)
	var flags := bytes.decode_u16(6)
	if side not in [512, 1024] or flags > 1:
		return null
	var image := Image.new()
	if image.load_jpg_from_buffer(bytes.slice(8)) != OK:
		return null
	if image.get_size() != Vector2i(1024, 1024) or image.get_format() != Image.FORMAT_RGB8:
		return null
	if side != image.get_width():
		image.resize(side, side, Image.INTERPOLATE_CUBIC)
	if image.generate_mipmaps(flags == 1) != OK:
		return null
	return image

func _load(path: String, _original: String, _sub_threads: bool, _cache_mode: int) -> Variant:
	var image := decode(FileAccess.get_file_as_bytes(path))
	if image == null:
		return ERR_FILE_CORRUPT
	return ImageTexture.create_from_image(image)
