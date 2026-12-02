extends SceneTree

## Bundle C10's UV-fitted deposit and its powder colour as a single pack resource.
const OUT := "res://assets/characters/merrow_flour_boots.res"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var mask := Image.load_from_file(args[0])
	if mask == null or mask.is_empty():
		quit(1)
		return
	mask.convert(Image.FORMAT_L8)
	mask.generate_mipmaps()
	var grain := Image.create(4, 4, false, Image.FORMAT_RGB8)
	grain.fill(Color("#cbbfa5"))
	var finish := StandardMaterial3D.new()
	finish.resource_name = "Merrow — flour caught in boot welts and toe creases"
	finish.detail_enabled = true
	finish.detail_mask = _texture(mask)
	finish.detail_albedo = _texture(grain)
	var result := ResourceSaver.save(finish, OUT, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result != OK:
		push_error(error_string(result))
	quit(result)


func _texture(image: Image) -> PortableCompressedTexture2D:
	var texture := PortableCompressedTexture2D.new()
	texture.set_keep_compressed_buffer(true)
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture
