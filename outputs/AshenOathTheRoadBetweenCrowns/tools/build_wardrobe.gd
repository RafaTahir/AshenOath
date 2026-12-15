extends SceneTree
const Loader = preload("res://scripts/core/surface_texture_loader.gd")

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://patch.json"))
	var reader := Loader.new()
	ResourceLoader.add_resource_format_loader(reader, true)
	var results := {}
	for path: String in catalog:
		var row: Dictionary = catalog[path]
		if str(row.path).ends_with(".aosurface"):
			var image := Loader.decode(FileAccess.get_file_as_bytes("res://" + str(row.path)))
			if image == null:
				push_error("Unreadable shared atlas " + path)
				continue
			var ctx := HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			ctx.update(image.get_data())
			if ctx.finish().hex_encode() != row.pixels:
				push_error("Pixel mismatch for " + path)
				continue
		elif str(row.path).ends_with(".import"):
			var texture := ResourceLoader.load("res://" + path.trim_suffix(".import"), "Texture2D") as Texture2D
			if texture == null or texture.get_size() != Vector2(1024, 1024):
				push_error("Import mismatch " + path)
				continue
		results[path] = row.sha
	ResourceLoader.remove_resource_format_loader(reader)
	var file := FileAccess.open("res://wardrobe.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results))
	file.close()
	print("Compiled ", results.size(), " of ", catalog.size(), " costume import and atlas resources.")
	quit(0 if results.size() == catalog.size() else 1)
