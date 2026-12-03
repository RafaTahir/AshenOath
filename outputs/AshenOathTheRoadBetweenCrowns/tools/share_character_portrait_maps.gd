extends SceneTree

## Offline finishing step for the poses of one character in the opening pack.
## Only share already encoded, byte-identical maps across distinct portraits.
## Keep each mesh, blend shape, material and sampler owned by the original shot.
const ROOT := "res://assets/narrative_props/"
const COHORTS := {
	"bera":["greyfen/bera_at_nessas","greyfen/bera_after_supper"],
	"siv":["greyfen/siv_water_pails","greyfen/siv_through_the_gate","greyfen/siv_spare_pail"],
	"oren":["prologue/oren_at_the_porch","prologue/oren_under_the_wagon","prologue/oren_waves_from_the_wagon"],
	"sella":["prologue/sella_gate_figure","prologue/sella_at_the_porch","prologue/sella_on_the_tailboard","prologue/sella_asks_anwen"],
}
const BANK := "res://assets/narrative_props/portrait_maps/"

func _initialize() -> void:
	var error := OK
	for cohort: String in OS.get_cmdline_user_args():
		error = share(cohort)
		if error != OK: break
	quit(error)

static func share(cohort: String) -> Error:
	if not COHORTS.has(cohort): return ERR_INVALID_PARAMETER
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	var meshes := {}
	var textures := {}
	var before := 0
	var folder := BANK + cohort + "/"
	for name_in_set: String in COHORTS[cohort]:
		var path := ROOT + name_in_set + ".res"
		if not FileAccess.file_exists(path): continue # First figure may be authored on its own.
		var mesh := ResourceLoader.load(path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE_DEEP) as ArrayMesh
		if mesh == null: return ERR_FILE_CORRUPT
		meshes[path] = mesh
		before += FileAccess.open(path, FileAccess.READ).get_length()
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null: continue
			for field: Dictionary in mat.get_property_list():
				if int(field.type) != TYPE_OBJECT or not (int(field.usage) & PROPERTY_USAGE_STORAGE): continue
				var map := mat.get(field.name) as PortableCompressedTexture2D
				if map == null or map.resource_local_to_scene or not map.get_meta_list().is_empty(): continue
				var bytes := _mips(map)
				if bytes.is_empty(): continue
				var digest := HashingContext.new()
				digest.start(HashingContext.HASH_SHA256)
				digest.update(bytes)
				digest.update(var_to_bytes(map.size_override))
				var key := digest.finish().hex_encode()
				var entry: Dictionary = textures.get(key,{})
				if entry.is_empty():
					entry = {"bytes":bytes, "source":map, "uses":{}, "bindings":[]}
					textures[key] = entry
				elif PackedByteArray(entry.bytes) != bytes: return ERR_INVALID_DATA
				entry.uses[path] = true
				entry.bindings.append([path,mat,field.name,map.resource_path])
	if meshes.size() < 2: return OK
	var changed := {}
	var shared_count := 0
	var bank_total := 0
	for key: String in textures:
		var entry: Dictionary = textures[key]
		if entry.uses.size() < 2: continue
		var err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		if err != OK: return err
		var path := folder + key + ".res"
		if not FileAccess.file_exists(path):
			err = ResourceSaver.save(entry.source, path, ResourceSaver.FLAG_COMPRESS)
			if err != OK: return err
		var shared := load(path) as PortableCompressedTexture2D
		if shared == null or _mips(shared) != PackedByteArray(entry.bytes): return ERR_INVALID_DATA
		for binding: Array in entry.bindings:
			var mat := binding[1] as BaseMaterial3D
			mat.set(binding[2], shared)
			if str(binding[3]) != path: changed[binding[0]] = true
		shared_count += 1
		bank_total += FileAccess.open(path, FileAccess.READ).get_length()
	# IGNORE_DEEP permits a fresh native bake of either pose. Explicitly
	# rebind even already-external maps before resaving its companion mesh:
	# the cache-ignored texture itself may lack a persistent resource_path.
	var after := bank_total
	for path: String in meshes:
		if changed.has(path):
			var result := ResourceSaver.save(meshes[path], path, ResourceSaver.FLAG_COMPRESS)
			if result != OK: return result
		after += FileAccess.open(path, FileAccess.READ).get_length()
	print(cohort,": ",shared_count," shared encoded maps (",bank_total," bytes), portraits before ",before,", finished portraits + maps ",after)
	return OK

static func _mips(texture: PortableCompressedTexture2D) -> PackedByteArray:
	for property: Dictionary in texture.get_property_list():
		if int(property.type) == TYPE_PACKED_BYTE_ARRAY and (int(property.usage) & PROPERTY_USAGE_STORAGE):
			var bytes: PackedByteArray = texture.get(property.name)
			if not bytes.is_empty(): return bytes
	return PackedByteArray()
