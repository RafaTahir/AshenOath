extends SceneTree

const Loader = preload("res://scripts/core/surface_texture_loader.gd")

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://input.json"))
	var accepted := {}
	var reader := Loader.new()
	ResourceLoader.add_resource_format_loader(reader, true)
	for name: String in catalog:
		var row: Dictionary = catalog[name]
		var src := FileAccess.get_file_as_bytes("res://" + name)
		for flags: int in [0, 1]:
			var data := PackedByteArray()
			data.resize(8)
			data.encode_u32(0, 0x31534f41)
			data.encode_u16(4, int(row.side))
			data.encode_u16(6, flags)
			data.append_array(src)
			var image := Loader.decode(data)
			if image == null:
				push_error("Cannot import " + name)
				continue
			var ctx := HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			ctx.update(image.get_data())
			var digest := ctx.finish().hex_encode()
			if digest != row.sha:
				continue
			var path := "res://" + str(row.output)
			var dst := FileAccess.open(path, FileAccess.WRITE)
			dst.store_buffer(data)
			dst.close()
			# Confirm the exact extension, UID and import map used in the export.
			var texture := ResourceLoader.load("res://" + name, "Texture2D") as Texture2D
			if texture == null or texture.get_width() != int(row.side) or texture.get_height() != int(row.side):
				push_error("Resource remap failed for " + name)
				break
			accepted[name] = {"flags": flags, "sha": digest}
			break
		if not accepted.has(name):
			print("Preserve native texture ", name)
	ResourceLoader.remove_resource_format_loader(reader)
	var file := FileAccess.open("res://accepted.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(accepted))
	file.close()
	print("Identical terrain mip chains ",accepted.size(), " of ", catalog.size())
	quit()
