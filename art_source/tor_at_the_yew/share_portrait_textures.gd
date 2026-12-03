extends SceneTree

## Both Chapter 5 portraits wear the same C04 materials. Keep their original
## encoded mip chains once while retaining the materials on the mesh itself.
const BANK := "res://assets/narrative_props/greyfen/tor_costume/"
var maps := {}

func _initialize() -> void:
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BANK))
	if err != OK:
		quit(err)
		return
	for path: String in OS.get_cmdline_user_args():
		err = _portrait(path)
		if err != OK:
			push_error("Could not share Tor’s portrait textures for "+path+": "+error_string(err))
			break
	quit(err)

func _portrait(path: String) -> Error:
	var body := load(path) as ArrayMesh
	if body == null: return ERR_CANT_OPEN
	var before := FileAccess.get_file_as_bytes(path).size()
	var count := 0
	for i in body.get_surface_count():
		var material := body.surface_get_material(i) as BaseMaterial3D
		if material == null: continue
		# Imported materials also include their samplers and channel choices.
		# Only replace portable maps; sampler properties and all other
		# material values still belong to the same original material.
		for property: Dictionary in material.get_property_list():
			if int(property.type) != TYPE_OBJECT or not (int(property.usage) & PROPERTY_USAGE_STORAGE): continue
			var texture := material.get(property.name) as PortableCompressedTexture2D
			if texture == null: continue
			var shared := _texture(texture)
			if shared == null: return ERR_CANT_CREATE
			material.set(property.name,shared)
			count += 1
	if count == 0: return ERR_INVALID_DATA
	var saved := ResourceSaver.save(body,path,ResourceSaver.FLAG_COMPRESS)
	print("Tor portrait ",path,": ",count," native texture bindings, mesh ",before," → ",FileAccess.get_file_as_bytes(path).size()," bytes")
	return saved

func _texture(texture: PortableCompressedTexture2D) -> Texture2D:
	var existing := texture.resource_path
	if existing.begins_with(BANK) and not existing.contains("::"): return texture
	var data := PackedByteArray()
	for property: Dictionary in texture.get_property_list():
		if int(property.type) == TYPE_PACKED_BYTE_ARRAY and (int(property.usage) & PROPERTY_USAGE_STORAGE):
			data = texture.get(property.name)
			if not data.is_empty(): break
	if data.is_empty(): return null
	var hash_ctx := HashingContext.new()
	hash_ctx.start(HashingContext.HASH_SHA256)
	# The native stream contains format, dimensions, compression and mipmaps.
	hash_ctx.update(data)
	var path := BANK+"map_"+hash_ctx.finish().hex_encode()+".res"
	if maps.has(path): return maps[path]
	if not FileAccess.file_exists(path):
		var made := ResourceSaver.save(texture,path,ResourceSaver.FLAG_COMPRESS)
		if made != OK: return null
	var result := load(path) as PortableCompressedTexture2D
	if result != null: maps[path] = result
	return result
