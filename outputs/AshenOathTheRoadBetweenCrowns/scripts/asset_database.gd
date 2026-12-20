extends Node

const CURATED_RUNTIME_PATH = "res://curated_runtime_assets.json"
const VISUAL_UPGRADE_PATH = "res://visual_upgrade_manifest.json"
const RUNTIME_ACCEPTANCE_PATH = "res://runtime_asset_manifest.json"
const RolePolicy = preload("res://scripts/core/asset_role_policy.gd")
const PreparedActorCatalog = preload("res://scripts/prepared_actor_catalog.gd")
const PreparedForestTrees = preload("res://scripts/prepared_forest_trees.gd")

var manifest = {}
var role_mapping = {}
var visual_upgrade = {}
var runtime_acceptance = {}

# Player and enemy helpers have independent node lifetimes and material
# caches. Their exported manifests, however, come from the same root pack.
# Keep no strong reference after the last consumer leaves the tree.
class Tables:
	var assets: Dictionary
	var visuals: Dictionary
	var policy: Dictionary

static var _web_tables: WeakRef
var _tables: Tables

# Runtime manifests use concise production role ids while gameplay and visual
# manifests retain historical aliases. Keeping the alias table here makes the
# acceptance decision identical for every lookup path.
const ACCEPTANCE_ROLE_ALIASES := {
	"player_kael": "kael",
	"player_human": "kael",
	"sister_anwen": "anwen",
	"sister_anwen_human": "anwen",
	"mira_human": "villager",
	"rook_human": "traveler",
	"villager_human": "villager",
	"villager_female_human": "villager",
	"villager_worker_human": "villager",
	"villager_hooded_human": "villager",
	"castle_guard_human": "guard",
	"road_ranger": "road_ranger_human",
	"bandit": "bandit_deserter",
	"ghoulkin_skeleton": "ghoulkin",
	"ghoulkin_creature": "ghoulkin",
	"wychwood_stalker": "ghoulkin",
	"wychwood_stalker_creature": "ghoulkin",
	"wychwood_raider": "ghoulkin",
	"wychwood_raider_creature": "ghoulkin",
	"wychwood_brute": "ghoulkin",
	"wychwood_brute_creature": "ghoulkin",
	"bog_wretch_creature": "bog_wretch",
	"gravebound_knight_creature": "gravebound_knight",
	"bell_eater_boss": "bell_eater",
	"rootbound_colossus_boss": "rootbound_colossus",
	"halvern_boss": "halvern",
	"ashwing_creature": "ashwing",
	"ashwing_boss": "ashwing",
	"white_hart_avatar": "white_hart",
	"white_hart_boss": "white_hart",
}

func _ready() -> void:
	ensure_loaded()

func ensure_loaded(shared: bool = OS.has_feature("web")) -> void:
	if _tables != null:
		return
	var existing: Tables = _web_tables.get_ref() if shared and _web_tables != null else null
	if existing != null:
		_use_tables(existing)
		return
	reload()
	if shared and not manifest.is_empty() and not visual_upgrade.is_empty() and not runtime_acceptance.is_empty():
		_web_tables = weakref(_tables)

func reload() -> void:
	# Explicit reloads and native editing always own their own snapshot.
	var fresh := Tables.new()
	fresh.assets = _read_json(CURATED_RUNTIME_PATH)
	fresh.visuals = _read_json(VISUAL_UPGRADE_PATH)
	fresh.policy = _read_json(RUNTIME_ACCEPTANCE_PATH)
	_use_tables(fresh)

func _use_tables(tables: Tables) -> void:
	_tables = tables
	manifest = tables.assets
	role_mapping = manifest
	visual_upgrade = tables.visuals
	runtime_acceptance = tables.policy

func get_asset_for_role(role_name: String) -> Dictionary:
	var roles = role_mapping.get("roles", {})
	for group in roles.keys():
		var entry = roles[group].get(role_name)
		if typeof(entry) == TYPE_DICTIONARY:
			var path = str(entry.get("path", ""))
			if _role_resource_exists(role_name, path):
				var resolved: Dictionary = entry.duplicate(true)
				resolved["group"] = group
				return _with_runtime_acceptance(role_name, resolved)
			return _with_runtime_acceptance(role_name, _placeholder_entry(role_name, group, entry))
	return _with_runtime_acceptance(role_name, _placeholder_entry(role_name, "", {}))

func has_asset_for_role(role_name: String) -> bool:
	var entry = get_asset_for_role(role_name)
	var path = str(entry.get("path", ""))
	return _role_resource_exists(role_name, path)

func get_visual_asset_for_role(role_name: String) -> Dictionary:
	var found = _find_visual_entry(role_name)
	if typeof(found) == TYPE_DICTIONARY:
		var path = str(found.get("path", ""))
		if _role_resource_exists(role_name, path):
			return _with_runtime_acceptance(role_name, found)
		return _with_runtime_acceptance(role_name, _placeholder_entry(role_name, str(found.get("group", "")), found))
	return _with_runtime_acceptance(role_name, _placeholder_entry(role_name, "", {}))

func has_visual_asset_for_role(role_name: String) -> bool:
	var entry = get_visual_asset_for_role(role_name)
	var path = str(entry.get("path", ""))
	return _role_resource_exists(role_name, path)

func _role_resource_exists(role_name: String, source: String) -> bool:
	if source.is_empty():
		return false
	if PreparedForestTrees.is_source(source):
		# A present authoring OBJ is not a substitute for required compiled runtime
		# geometry. Keep the source path in the returned role metadata.
		var forest_path := PreparedForestTrees.resource_path(source)
		return not PreparedForestTrees.entry(source).is_empty() and not forest_path.is_empty() and ResourceLoader.exists(forest_path)
	if ResourceLoader.exists(source) or FileAccess.file_exists(source):
		return true
	# Compiled actors retain their authored source identity in the manifests,
	# while the export only needs the self-contained prepared scene.
	var prepared := PreparedActorCatalog.entry(role_name, source)
	var path := str(prepared.get("path", source))
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)

func get_visual_upgrade_roles() -> Dictionary:
	return visual_upgrade.get("roles", {}).duplicate(true)

func get_runtime_acceptance(role_name: String) -> Dictionary:
	return _acceptance_record(role_name).duplicate(true)

func _acceptance_record(role_name: String) -> Dictionary:
	var roles: Dictionary = runtime_acceptance.get("roles", {})
	var canonical := str(ACCEPTANCE_ROLE_ALIASES.get(role_name.to_lower(), role_name.to_lower()))
	var entry = roles.get(role_name, roles.get(canonical, {}))
	return entry if typeof(entry) == TYPE_DICTIONARY else {}

func get_runtime_policy(role_name: String, category: String = "") -> Dictionary:
	return RolePolicy.describe(_acceptance_record(role_name), category)

func is_release_eligible(role_name: String) -> bool:
	return bool(get_runtime_policy(role_name).get("approved", false))

func get_assets_by_category(category: String) -> Array:
	var results = []
	for bucket_name in ["models", "characters", "enemies", "environment", "animations", "textures", "audio", "ui"]:
		for asset in manifest.get(bucket_name, []):
			if str(asset.get("category", "")) == category:
				results.append(asset.duplicate(true))
	return results

func get_model_path(role_name: String) -> String:
	return _path_for_role(role_name, [".glb", ".gltf", ".fbx", ".obj", ".dae"])

func get_audio_path(role_name: String) -> String:
	return _path_for_role(role_name, [".wav", ".ogg", ".mp3"])

func get_texture_path(role_name: String) -> String:
	return _path_for_role(role_name, [".png", ".jpg", ".jpeg", ".webp", ".tga"])

func _path_for_role(role_name: String, allowed_exts: Array) -> String:
	var entry = get_asset_for_role(role_name)
	var path = str(entry.get("path", ""))
	if path == "":
		return ""
	var ext = path.get_extension().to_lower()
	if allowed_exts.has("." + ext) and _role_resource_exists(role_name, path):
		return path
	return ""

func _placeholder_entry(role_name: String, group: String, existing: Dictionary) -> Dictionary:
	var result = existing.duplicate(true)
	result["status"] = "placeholder"
	result["role"] = role_name
	result["group"] = group
	if not result.has("placeholder_type"):
		result["placeholder_type"] = "primitive_scene_required"
	return result

func _with_runtime_acceptance(role_name: String, entry: Dictionary) -> Dictionary:
	# All callers already supply a detached role or placeholder. Read the
	# catalog record once and only return newly constructed policy fields.
	var result := entry
	var acceptance := _acceptance_record(role_name)
	var category := str(result.get("group", ""))
	result["runtime_policy"] = RolePolicy.describe(acceptance, category)
	if not acceptance.is_empty():
		result["runtime_acceptance_status"] = str(acceptance.get("status", "unknown"))
		result["runtime_approved"] = bool(acceptance.get("approved", false))
		result["runtime_export_eligible"] = bool(acceptance.get("export_eligible", false))
		result["runtime_blocked_reason"] = str(acceptance.get("blocked_reason", ""))
	return result

func _find_visual_entry(role_name: String):
	var roles = visual_upgrade.get("roles", {})
	for group in roles.keys():
		var entry = roles[group].get(role_name)
		if typeof(entry) == TYPE_DICTIONARY:
			var result = entry.duplicate(true)
			result["role"] = role_name
			result["group"] = group
			return result
	return null

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file = FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}
