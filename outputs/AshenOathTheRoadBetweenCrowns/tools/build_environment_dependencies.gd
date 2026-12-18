extends SceneTree

const PREFIX := "res://assets_external/environment/"
const OUTPUT := "res://data/environment_material_dependencies.json"
const RETIREMENTS := "res://data/environment_export_retirements.json"
var visited: Dictionary = {}
var textures: Dictionary = {}
var errors: Array[String] = []
var retired_sources: Dictionary = {}

func _initialize() -> void:
	_load_export_retirements()
	if not errors.is_empty():
		for error in errors:
			push_error(error)
		quit(1)
		return
	var config := ConfigFile.new()
	if config.load("res://export_presets.cfg") != OK:
		quit(1)
		return
	var inventory: Array[String] = []
	_inventory(PREFIX, inventory)
	for section in config.get_sections():
		var name: String = config.get_value(section, "name", "")
		if name not in ["Runtime Pack Opening", "Runtime Pack Adjacent", "Runtime Pack Campaign", "Runtime Pack Joinery", "Runtime Pack Masonry"]:
			continue
		var owner := name.trim_prefix("Runtime Pack ").to_lower()
		var selections: PackedStringArray = config.get_value(section, "export_files", PackedStringArray())
		var includes := str(config.get_value(section, "include_filter", "")).split(",", false)
		var excludes := str(config.get_value(section, "exclude_filter", "")).split(",", false)
		for path in inventory:
			var relative := path.trim_prefix("res://")
			if _matches(relative, excludes):
				continue
			if path in selections or _matches(relative, includes):
				_collect(path, owner)
	var records: Dictionary = {}
	var actor_consumers := {}
	var actor_catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	for actor: Dictionary in actor_catalog.values():
		for dependency: String in actor.get("resource_dependencies", []):
			var owners: Array = actor_consumers.get(dependency, [])
			if str(actor.owner) not in owners:
				owners.append(str(actor.owner))
			actor_consumers[dependency] = owners
	var paths := textures.keys()
	paths.sort()
	for path: String in paths:
		var consumers: Array = textures[path]
		for actor_owner: String in actor_consumers.get(path, []):
			if actor_owner not in consumers:
				consumers.append(actor_owner)
		consumers.sort()
		var owner := "campaign"
		for preferred: String in ["opening", "characters", "monsters", "adjacent", "campaign", "joinery", "masonry"]:
			if preferred in consumers:
				owner = preferred
				break
		records[path] = {"owner": owner, "consumers": consumers}
	_retire_previous_selections(config, records)
	if not errors.is_empty():
		for error in errors:
			push_error(error)
		quit(1)
		return
	var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify({"schema_version": 1, "textures": records}, "  ", true) + "\n")
	file.close()
	print("ENVIRONMENT DEPENDENCIES: %d textures from selected environment resources" % records.size())
	quit()

func _load_export_retirements() -> void:
	if not FileAccess.file_exists(RETIREMENTS):
		errors.append("Environment export retirement policy missing: " + RETIREMENTS)
		return
	var policy: Variant = JSON.parse_string(FileAccess.get_file_as_string(RETIREMENTS))
	if not policy is Dictionary or policy.get("schema_version") != 1 or not policy.get("retired_source_roots") is Array or policy["retired_source_roots"].is_empty():
		errors.append("Invalid environment export retirement policy: " + RETIREMENTS)
		return
	for source: Variant in policy["retired_source_roots"]:
		if not source is String or not source.begins_with(PREFIX) or not source.ends_with(".obj") or ".." in source.split("/"):
			errors.append("Invalid retired environment source in " + RETIREMENTS + ": " + str(source))
			continue
		retired_sources[source] = source
		if not FileAccess.file_exists(source + ".import"):
			continue
		var remap := ConfigFile.new()
		if remap.load(source + ".import") != OK:
			errors.append("Cannot read retired environment import: " + source)
			continue
		var imported: String = str(remap.get_value("remap", "path", ""))
		if not imported.begins_with("res://.godot/imported/"):
			errors.append("Invalid retired environment import remap: " + source)
			continue
		retired_sources[imported] = source

func _reject_retired_dependency(path: String, owner: String, via: String) -> bool:
	if not retired_sources.has(path):
		return false
	errors.append("Retired environment source is still required: %s (source %s; consumer %s; via %s)" % [path, retired_sources[path], owner, via])
	return true

func _retire_previous_selections(config: ConfigFile, records: Dictionary) -> void:
	if not errors.is_empty() or not FileAccess.file_exists(OUTPUT):
		return
	var previous: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUTPUT))
	if not previous is Dictionary or not previous.get("textures") is Dictionary:
		errors.append("Cannot reconcile prior environment dependency catalog: " + OUTPUT)
		return
	var changed := false
	for path: String in previous["textures"]:
		if records.has(path):
			continue
		# Only retire exact entries generated for previously cataloged textures;
		# unrelated authored selections and wildcard policies remain untouched.
		for section in config.get_sections():
			if not config.has_section_key(section, "name"):
				continue
			var selections: PackedStringArray = config.get_value(section, "export_files", PackedStringArray())
			if path in selections:
				selections.remove_at(selections.find(path))
				config.set_value(section, "export_files", selections)
				changed = true
			for field in ["include_filter", "exclude_filter"]:
				var patterns := str(config.get_value(section, field, "")).split(",", false)
				var relative := path.trim_prefix("res://")
				if relative in patterns:
					patterns.remove_at(patterns.find(relative))
					config.set_value(section, field, ",".join(patterns))
					changed = true
	if changed and config.save("res://export_presets.cfg") != OK:
		errors.append("Could not retire obsolete generated environment selections")

func _inventory(directory: String, paths: Array[String]) -> void:
	for name in DirAccess.get_directories_at(directory):
		_inventory(directory.path_join(name), paths)
	for name in DirAccess.get_files_at(directory):
		if name.get_extension() in ["gltf", "glb", "obj", "fbx", "res", "tres", "scn", "tscn"]:
			paths.append(directory.path_join(name))

func _matches(path: String, patterns: PackedStringArray) -> bool:
	for pattern in patterns:
		if path.match(pattern):
			return true
	return false

func _collect(path: String, owner: String, via: String = "export root") -> void:
	# Exclusions remove obsolete roots, but must never hide a live dependency.
	if _reject_retired_dependency(path, owner, via):
		return
	var key := owner + ":" + path
	if visited.has(key):
		return
	visited[key] = true
	if not ResourceLoader.exists(path):
		errors.append("Environment dependency missing: %s (consumer %s)" % [path, owner])
		return
	if path.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp", "svg"]:
		# Environment resources can retain an atlas from a retired actor family.
		# Record actual references; active actor owners are reconciled above.
		var consumers: Array = textures.get(path, [])
		if owner not in consumers:
			consumers.append(owner)
		textures[path] = consumers
		return
	var dependency_source := path
	if FileAccess.file_exists(path + ".import"):
		var remap := ConfigFile.new()
		if remap.load(path + ".import") != OK:
			errors.append("Cannot read environment import: " + path)
			return
		dependency_source = str(remap.get_value("remap", "path", path))
	if _reject_retired_dependency(dependency_source, owner, path):
		return
	if path.get_extension() == "obj":
		_collect_obj_materials(path, owner)
	for dependency in ResourceLoader.get_dependencies(dependency_source):
		# Godot includes UID/type fields when available; the final field is the
		# retained resource path, which remains portable across native/Web imports.
		var dependency_path := dependency.get_slice("::", dependency.get_slice_count("::") - 1)
		if dependency_path.begins_with("res://"):
			_collect(dependency_path, owner, path)

func _collect_obj_materials(path: String, owner: String) -> void:
	# Include-only OBJ sources can load their MTL at runtime. Their import's
	# dependency list does not describe those source-material texture requests.
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("Cannot read selected environment OBJ: " + path)
		return
	while not file.eof_reached():
		var line := file.get_line().strip_edges()
		if not line.begins_with("mtllib "):
			continue
		var material_path := path.get_base_dir().path_join(line.trim_prefix("mtllib ").strip_edges().trim_prefix('"').trim_suffix('"'))
		var material := FileAccess.open(material_path, FileAccess.READ)
		if material == null:
			errors.append("Environment material library missing: " + material_path)
			continue
		while not material.eof_reached():
			var entry := material.get_line().strip_edges()
			var command := entry.get_slice(" ", 0)
			if not command.begins_with("map_") and command != "bump":
				continue
			var texture := entry.substr(command.length()).strip_edges()
			if texture.begins_with("-bm "):
				texture = texture.trim_prefix("-bm ").strip_edges()
				texture = texture.substr(texture.get_slice(" ", 0).length()).strip_edges()
			if texture.begins_with("-"):
				errors.append("Unsupported texture-map options in %s: %s" % [material_path, entry])
				continue
			_collect(material_path.get_base_dir().path_join(texture.trim_prefix('"').trim_suffix('"')), owner, material_path)
		material.close()
	file.close()
