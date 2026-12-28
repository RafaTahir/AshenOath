extends Node
class_name RuntimePackManager

## Transactional split-pack lifecycle. The embedded PCK remains a safe fallback
## when a pack has no configured URL; downloaded packs are verified into a
## temporary user-cache file before they are mounted.
signal pack_progress(pack_id: String, progress: float)
signal pack_ready(pack_id: String)
signal pack_failed(pack_id: String, reason: String)
signal pack_cached(pack_id: String, path: String)
signal pack_mounted(pack_id: String, path: String)
signal pack_cancelled(pack_id: String)

const MANIFEST_PATH := "res://runtime_pack_manifest.json"
const CACHE_ROOT := "user://ashenoath_packs"
const CACHE_INDEX_PATH := "user://ashenoath_packs/cache_index.json"
const DEPLOYMENT_POLICY_PATH := "res://data/deployment_policy.json"
const MAX_RETRIES := 2
const CHUNK_SIZE := 1024 * 1024
const MAX_CONCURRENT_DOWNLOADS := 3
const PackWait = preload("res://scripts/core/pack_preparation_wait.gd")
# Greyfen's geometry and materials must mount before its covered preparation.
# Campaign content remains independent of the first playable settlement.
const STARTUP_PACK_IDS: Array[String] = ["base", "opening"]
const BACKGROUND_PACK_IDS: Array[String] = ["audio"]

var manifest: Dictionary = {}
var requests: Dictionary = {}
var mounted: Dictionary = {}
var cache_index: Dictionary = {}
var source_overrides: Dictionary = {}
var http_request: HTTPRequest
var active_download_id := ""
var downloaders: Dictionary = {}
var active_downloads: Dictionary = {}
var startup_requested := false
var background_requested := false
var scheduling_downloads := false
var quality_preset := "balanced"
var web_preload_wait_started := 0
var shell_poll_elapsed := 0.0
var download_limit := MAX_CONCURRENT_DOWNLOADS
var foreground_pack_ids: Array[String] = []
var _bootstrap_downloads: Array[String] = []
var background_work_allowed: Callable
var _background_mount_frame := -1
var _mobile_library_active := false
var _mobile_library_elapsed := 0.0
var _square_retry_delay := 0.0
var _mobile_library_request := ""
var _mobile_library_retry: Dictionary = {}
var _surface_loader: ResourceFormatLoader

func _enter_tree() -> void:
	if OS.has_feature("web"):
		_surface_loader = preload("res://scripts/core/surface_texture_loader.gd").new()
		ResourceLoader.add_resource_format_loader(_surface_loader, true)

func _exit_tree() -> void:
	if _surface_loader != null:
		ResourceLoader.remove_resource_format_loader(_surface_loader)
		_surface_loader = null

func begin_mobile_library_download() -> void:
	_mobile_library_active = OS.has_feature("web") and download_limit == 1

func mobile_library_status() -> String:
	if not _mobile_library_active:
		return ""
	var total := 0
	var available := 0
	var skipped := 0
	for id: String in manifest.get("packs", {}):
		var bytes := _expected_bytes(id)
		total += bytes
		match get_state(id):
			"cached", "ready": available += bytes
			"cache_skipped": skipped += bytes
	if total <= 0:
		return ""
	if available == total:
		return "Game content downloaded"
	if available + skipped >= total:
		return "Browser storage full or unavailable. Remaining content downloads when needed."
	return "Game content downloaded · %d%%" % int(100.0 * float(available) / total)

func _tick_mobile_library() -> void:
	if not _mobile_library_active or bool(JavaScriptBridge.eval("document.hidden || !navigator.onLine", true)):
		return
	if not _mobile_library_request.is_empty():
		var state := get_state(_mobile_library_request)
		if state in ["queued", "downloading", "shell_loading", "verifying", "verified", "mounting"]:
			return
		if state in ["failed", "cancelled"]:
			_mobile_library_retry[_mobile_library_request] = Time.get_ticks_msec() + 30000
		_mobile_library_request = ""
	if not active_downloads.is_empty():
		return
	var ids: Array = manifest.get("packs", {}).keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(get_pack(a).get("preload_priority", 100)) < int(get_pack(b).get("preload_priority", 100))
	)
	for id: String in ids:
		if get_state(id) in ["ready", "cached", "cache_skipped"]:
			continue
		if Time.get_ticks_msec() < int(_mobile_library_retry.get(id, 0)):
			continue
		_mobile_library_request = id
		_request_required_packs([id], 2500, true, true)
		return

func needs_story_pack(id: String) -> bool:
	return OS.has_feature("web") and manifest.get("packs", {}).has(id) and not is_ready(id)

# The village vignettes poll only while their site is active. Promote any
# mobile cache fill to a real mount, reusing its transfer. Keep the opening
# readiness barrier independent of these nearby, optional interactions.
func square_art_ready() -> bool:
	const ID := "novel_greyfen_square"
	if not needs_story_pack(ID):
		return true
	var state := get_state(ID)
	if state in ["failed", "cancelled"]:
		if _square_retry_delay > 0.0:
			return false
		_square_retry_delay = 30.0
		_request_required_packs([ID], 100, true)
	elif state in ["", "cached", "cache_skipped"] or bool(requests.get(ID, {}).get("cache_only", false)):
		request_pack(ID, 100)
	return is_ready(ID)

func ensure_story_pack(id: String, current: Callable) -> bool:
	if not needs_story_pack(id):
		return true
	_request_required_packs([id], 0, true)
	while current.is_valid() and bool(current.call()):
		if is_ready(id):
			return true
		if get_state(id) in ["failed", "cancelled"]:
			break
		await get_tree().process_frame
	return false

func required_startup_packs() -> Array[String]:
	var ids: Array[String] = STARTUP_PACK_IDS.duplicate()
	if manifest.get("startup_dependencies") is Array:
		ids.assign(manifest.startup_dependencies)
	if manifest.get("packs", {}).has("opening_materials"):
		ids.insert(1, "opening_materials")
	if quality_preset == "quality":
		ids.append("quality_materials")
	var ordered: Array[String] = []
	var marks: Dictionary = {}
	for id in ids:
		var failure := _dependency_order(id, marks, ordered)
		if not failure.is_empty():
			push_error(failure)
			return ids
	return ordered

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_manifest()
	_load_cache_index()
	if OS.has_feature("web"):
		download_limit = int(JavaScriptBridge.eval("window.__ashenOathTouchBrowser ? 1 : 3", true))
		download_limit = clampi(download_limit, 1, MAX_CONCURRENT_DOWNLOADS)

func _downloader_for(id: String) -> HTTPRequest:
	var downloader := downloaders.get(id) as HTTPRequest
	if downloader != null and is_instance_valid(downloader):
		return downloader
	downloader = HTTPRequest.new()
	# Web Fetch has already decoded Content-Encoding before Godot receives
	# the bytes. Native HTTPRequest still needs its ordinary gzip handling.
	downloader.accept_gzip = not OS.has_feature("web")
	downloader.name = "RuntimePackHTTPRequest_%s" % id
	downloader.download_chunk_size = CHUNK_SIZE
	add_child(downloader)
	downloader.request_completed.connect(_on_download_completed.bind(id))
	downloaders[id] = downloader
	# Keep the historical field available for local diagnostics and older
	# tooling, while each pack gets its own request node.
	if http_request == null:
		http_request = downloader
	return downloader

func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		manifest = {}
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	manifest = parsed if parsed is Dictionary else {}

func _load_cache_index() -> void:
	cache_index = {}
	if not FileAccess.file_exists(CACHE_INDEX_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CACHE_INDEX_PATH))
	if parsed is Dictionary:
		cache_index = parsed

func _save_cache_index() -> void:
	_ensure_cache_directory()
	var file := FileAccess.open(CACHE_INDEX_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(cache_index, "  "))
		file.close()

func _ensure_cache_directory() -> void:
	var absolute_root := ProjectSettings.globalize_path(CACHE_ROOT)
	if absolute_root != "":
		DirAccess.make_dir_recursive_absolute(absolute_root)
	# Some browser filesystem backends require the relative user:// mount to be
	# materialized before FileAccess can create its first downloaded artifact.
	var user_directory := DirAccess.open("user://")
	if user_directory != null:
		user_directory.make_dir_recursive("ashenoath_packs")

func _normalise_id(pack_id: String) -> String:
	return pack_id.strip_edges().to_lower()

func get_pack(pack_id: String) -> Dictionary:
	var id := _normalise_id(pack_id)
	var value: Variant = manifest.get("packs", {}).get(id, {})
	return value if value is Dictionary else {}

func get_state(pack_id: String) -> String:
	return str(requests.get(_normalise_id(pack_id), {}).get("state", ""))

func get_last_error(pack_id: String) -> String:
	return str(requests.get(_normalise_id(pack_id), {}).get("error", ""))

func get_progress(pack_id: String) -> float:
	return clampf(float(requests.get(_normalise_id(pack_id), {}).get("progress", 0.0)), 0.0, 1.0)

func is_ready(pack_id: String) -> bool:
	var id := _normalise_id(pack_id)
	return bool(mounted.get(id, false)) or get_state(id) == "ready"

func get_web_preloaded_state(pack_id: String) -> String:
	return str(preload("res://scripts/core/browser_preloaded_packs.gd").metadata(_normalise_id(pack_id)).get("state", ""))

func has_embedded_content(pack_id: String) -> bool:
	# Builder scripts can live in the root PCK even when the scene assets belong
	# to an external pack. The generated manifest is the authority for Web
	# ownership; checking ResourceLoader here would incorrectly bypass a needed
	# streamed-pack request.
	var id := _normalise_id(pack_id)
	if id == "":
		return false
	return str(get_pack(id).get("status", "")).begins_with("embedded")

func is_cached(pack_id: String) -> bool:
	var id := _normalise_id(pack_id)
	if is_ready(id) or get_state(id) == "cached": return true
	var path := _cache_path(id)
	return FileAccess.file_exists(path) and _validate_artifact(id, path, false).is_empty()

func get_cache_path(pack_id: String) -> String:
	return _cache_path(_normalise_id(pack_id))

func request_startup_packs(retry_failed := false) -> bool:
	startup_requested = true
	var accepted := _request_required_packs(required_startup_packs(), 10, retry_failed)
	_emit_startup_progress()
	return accepted

func request_background_packs() -> bool:
	# This is deliberately separate from startup readiness. Callers can use it
	# once the opening is playable without turning a later download into an
	# input lock or a false loading state.
	background_requested = true
	var accepted := true
	for id in BACKGROUND_PACK_IDS:
		if not request_pack(id, 1000):
			accepted = false
	return accepted

func required_zone_packs(zone_id: String, encounter_packs: Array[String] = []) -> Array[String]:
	var result: Array[String] = []
	var declared: Variant = manifest.get("zone_dependencies", {}).get(zone_id)
	if declared is Array:
		result.assign(declared)
	else:
		# Compatibility for older embedded manifests; new exports declare every
		# destination explicitly and are rejected if a destination is missing.
		result = required_startup_packs()
		if zone_id in ["wychwood", "cemetery", "ruins"]:
			result.append("adjacent")
		if zone_id != "greyfen":
			result.append("monsters")
		if zone_id not in ["greyfen", "wychwood", "cemetery", "ruins"]:
			result.append_array(["characters", "campaign"])
	if quality_preset == "quality" and "quality_materials" not in result:
		result.append("quality_materials")
	for id: String in encounter_packs:
		if id not in result:
			result.append(id)
	var ordered: Array[String] = []
	var marks: Dictionary = {}
	for id in result:
		var error := _dependency_order(id, marks, ordered)
		if not error.is_empty() and id not in ordered:
			ordered.append(id)
	return ordered

func actor_pack(role: String) -> String:
	return str(manifest.get("actor_packs", {}).get(role, "monsters"))

func request_zone_packs(zone_id: String, encounter_packs: Array[String] = [], retry_failed: bool = false) -> bool:
	return _request_required_packs(required_zone_packs(zone_id, encounter_packs), 0, retry_failed)

func _request_required_packs(ids: Array[String], priority: int, retry_failed: bool, cache_only: bool = false) -> bool:
	# Validate the batch before starting a transfer. Shared dependencies enter once.
	var marks: Dictionary = {}
	var ordered: Array[String] = []
	for id in ids:
		var failure := _dependency_order(id, marks, ordered)
		if not failure.is_empty():
			_fail(id, failure)
			return false
	var was_scheduling := scheduling_downloads
	scheduling_downloads = true
	var accepted := true
	for id in ordered:
		var state := get_state(id)
		if state == "ready" or (cache_only and state == "cache_skipped"): continue
		if retry_failed and state in ["failed", "cancelled"]: requests.erase(id)
		elif state == "failed":
			accepted = false
			continue
		if not _queue_pack(id, priority, cache_only): accepted = false
	scheduling_downloads = was_scheduling
	_start_pending_downloads()
	for id in ids:
		if get_state(id) == "failed":
			return false
	return accepted

func zone_packs_ready(zone_id: String, encounter_packs: Array[String] = []) -> bool:
	for id in required_zone_packs(zone_id, encounter_packs):
		if not is_ready(id):
			return false
	return true

func zone_pack_progress(zone_id: String, encounter_packs: Array[String] = []) -> float:
	return _required_pack_progress(required_zone_packs(zone_id, encounter_packs))

func _required_pack_progress(ids: Array[String]) -> float:
	var total_bytes := 0.0
	var completed_bytes := 0.0
	for id in ids:
		var weight := maxf(float(get_pack(id).get("bytes", 0)), 1.0)
		total_bytes += weight
		completed_bytes += weight * (1.0 if is_ready(id) else get_progress(id))
	return completed_bytes / maxf(total_bytes, 1.0)

func prioritize_zone(zone_id: String, encounter_packs: Array[String] = []) -> void:
	_prioritize_packs(required_zone_packs(zone_id, encounter_packs))

func prioritize_startup() -> void:
	_prioritize_packs(required_startup_packs())

func _prioritize_packs(ids: Array[String]) -> void:
	foreground_pack_ids.assign(ids)
	_bootstrap_downloads.clear()
	if OS.has_feature("web"):
		var result: Variant = JavaScriptBridge.eval("window.__ashenOathPrioritizePacks && window.__ashenOathPrioritizePacks(%s)" % JSON.stringify(foreground_pack_ids), true)
		if result is String:
			var active: Variant = JSON.parse_string(result)
			if active is Array:
				_bootstrap_downloads.assign(active)
	var was_scheduling := scheduling_downloads
	scheduling_downloads = true
	for id in requests:
		if is_ready(id):
			continue
		requests[id]["priority"] = 0 if id in foreground_pack_ids else 1000
	scheduling_downloads = was_scheduling

func zone_pack_failures(zone_id: String, encounter_packs: Array[String] = []) -> Array[String]:
	var failures: Array[String] = []
	for id in required_zone_packs(zone_id, encounter_packs):
		if get_state(id) == "failed":
			failures.append("%s: %s" % [id, get_last_error(id)])
	return failures

func startup_packs_ready(required: Array[String] = []) -> bool:
	for id in (required_startup_packs() if required.is_empty() else required):
		if not is_ready(id):
			return false
	return true

func startup_pack_failures(required: Array[String] = []) -> Array[String]:
	var failures: Array[String] = []
	for id in (required_startup_packs() if required.is_empty() else required):
		if get_state(id) == "failed":
			failures.append("%s: %s" % [id, get_last_error(id)])
	return failures

func startup_pack_progress() -> float:
	return _required_pack_progress(required_startup_packs())

func set_pack_source(pack_id: String, url: String) -> void:
	var id := _normalise_id(pack_id)
	if id != "" and url.strip_edges() != "":
		source_overrides[id] = url.strip_edges()

func request_pack(pack_id: String, priority: int = 100) -> bool:
	var id := _normalise_id(pack_id)
	if id == "":
		return false
	var order: Array[String] = []
	var graph_error := _dependency_order(id, {}, order)
	if graph_error != "":
		_fail(id, graph_error)
		return false
	for required_id in order:
		if not _queue_pack(required_id, priority):
			if required_id != id:
				_fail(id, "Dependency %s failed: %s" % [required_id, get_last_error(required_id)])
			return false
	_start_pending_downloads()
	return get_state(id) != "failed"

func request_cached_pack(pack_id: String, priority: int = 1500) -> bool:
	var ids: Array[String] = []
	if _dependency_order(_normalise_id(pack_id), {}, ids) != "": return false
	return _request_required_packs(ids, priority, false, true)

func prepare_road_packs(ids: Array[String], approach: bool, retry: bool, travel_requested: bool) -> void:
	set_background_priorities(ids)
	if travel_requested:
		_request_required_packs(ids, 500, retry)
		return
	# Keep distant transports cache-only. Promote at most the next dependency
	# per scheduling turn so changing roads cannot leave a whole region mounting.
	var next_id := ""
	for id in ids:
		if not is_ready(id):
			next_id = id
			break
	if next_id.is_empty(): return
	_request_required_packs(ids, 1500, retry, true)
	if approach and get_state(next_id) != "failed": request_pack(next_id, 500)

func set_background_priorities(pack_ids: Array[String]) -> void:
	for id: String in requests:
		if int(requests[id].get("priority", 0)) >= 500:
			var rank := pack_ids.find(id)
			requests[id]["priority"] = 500 + rank if rank >= 0 else 2000

func _dependency_order(id: String, marks: Dictionary, order: Array[String]) -> String:
	return preload("res://scripts/core/runtime_pack_queue.gd").dependencies(id, manifest.get("packs", {}), marks, order)

func _dependencies_ready(id: String) -> bool:
	for dependency in get_pack(id).get("dependencies", []):
		if not is_ready(str(dependency)):
			return false
	return true

func _queue_pack(id: String, priority: int = 100, cache_only: bool = false) -> bool:
	if is_ready(id):
		return true
	var pack := get_pack(id)
	if pack.is_empty():
		_fail(id, "Unknown runtime pack")
		return false
	if get_state(id) in ["queued", "shell_loading", "downloading", "verifying", "verified", "mounting"]:
		requests[id]["priority"] = mini(priority, int(requests[id].get("priority", 100)))
		if not cache_only:
			var promote := bool(requests[id].get("cache_only",false))
			requests[id]["cache_only"] = false
			if promote and OS.has_feature("web") and get_state(id) == "shell_loading":
				JavaScriptBridge.eval("window.__ashenOathRequestPack && window.__ashenOathRequestPack(%s, %s, %d, %s, false)" % [JSON.stringify(id),JSON.stringify(_expected_hash(id)),_expected_bytes(id),JSON.stringify(str(pack.get("version","")))],true)
		return true
	if get_state(id) == "cached":
		if cache_only: return true
		requests[id]["cache_only"] = false
		requests[id]["priority"] = priority
		requests[id]["state"] = "queued" if OS.has_feature("web") else "verified"
		requests[id]["progress"] = 0.0 if OS.has_feature("web") else 0.97
		return true
	var url := str(source_overrides.get(id, pack.get("url", ""))).strip_edges()
	if url == "" and not has_embedded_content(id):
		_fail(id, "External runtime pack has no download URL")
		return false
	var attempt := int(requests.get(id, {}).get("attempt", 0))
	if get_state(id) == "failed":
		if attempt >= MAX_RETRIES:
			return false
		attempt += 1
	var request := {
		"state": "queued",
		"progress": 0.0,
		"url": url,
		"attempt": attempt,
		"temp_path": _cache_path(id) + ".part",
		"error": "",
		"priority": priority,
		"cache_only": cache_only,
	}
	requests[id] = request
	return true

func retry_pack(pack_id: String, priority: int = 100) -> bool:
	var id := _normalise_id(pack_id)
	var request: Dictionary = requests.get(id, {})
	if request.is_empty() or get_state(id) == "ready":
		return request_pack(id, priority)
	var attempt := int(request.get("attempt", 0))
	if attempt >= MAX_RETRIES:
		return false
	request["attempt"] = attempt + 1
	request["state"] = "retrying"
	request["progress"] = 0.0
	request["error"] = ""
	requests[id] = request
	# Reconstruct the request from the manifest. A failure may have happened
	# before download metadata existed (for example during cache validation).
	return request_pack(id, priority)

func mount_local_pack(pack_id: String, absolute_path: String) -> bool:
	var id := _normalise_id(pack_id)
	var order: Array[String] = []
	var graph_error := _dependency_order(id, {}, order)
	if graph_error != "" or not _dependencies_ready(id):
		_fail(id, graph_error if graph_error != "" else "Runtime pack dependencies are not ready")
		return false
	if not FileAccess.file_exists(absolute_path):
		_fail(id, "Missing local pack: %s" % absolute_path)
		return false
	var validation := _validate_artifact(id, absolute_path, true)
	if not validation.is_empty():
		_fail(id, validation)
		return false
	if not ProjectSettings.load_resource_pack(absolute_path, false):
		_fail(id, "Godot rejected resource pack: %s" % absolute_path)
		return false
	_mark_mounted(id, absolute_path)
	return true

func cancel_request(pack_id: String) -> void:
	var id := _normalise_id(pack_id)
	var request: Dictionary = requests.get(id, {})
	if request.is_empty() or get_state(id) == "ready":
		return
	_stop_pack_transfer(id, request)
	request["state"] = "cancelled"
	request["error"] = ""
	requests[id] = request
	pack_cancelled.emit(id)
	_emit_startup_progress()
	_start_pending_downloads()

func _stop_pack_transfer(id: String, request: Dictionary) -> void:
	if OS.has_feature("web") and get_state(id) == "shell_loading":
		JavaScriptBridge.eval("window.__ashenOathCancelPack && window.__ashenOathCancelPack(%s)" % JSON.stringify(id), true)
	var downloader := downloaders.get(id) as HTTPRequest
	if active_downloads.has(id):
		if downloader != null:
			downloader.cancel_request()
		active_downloads.erase(id)
		if active_download_id == id:
			active_download_id = _first_active_download_id()
	_remove_file(str(request.get("temp_path", "")))

func clear_requests() -> void:
	var was_scheduling := scheduling_downloads
	scheduling_downloads = true
	for id in requests.keys():
		cancel_request(str(id))
	requests.clear()
	active_downloads.clear()
	active_download_id = ""
	startup_requested = false
	background_requested = false
	foreground_pack_ids.clear()
	_bootstrap_downloads.clear()
	scheduling_downloads = was_scheduling

func retire_unneeded_packs(keep_ids: Array[String]) -> void:
	var keep: Dictionary = {}
	for value in keep_ids:
		keep[_normalise_id(str(value))] = true
		var order: Array[String] = []
		if _dependency_order(_normalise_id(value), {}, order) == "":
			for dependency in order:
				keep[dependency] = true
	var was_scheduling := scheduling_downloads
	scheduling_downloads = true
	for value in requests.keys():
		var id := str(value)
		if keep.has(id) or mounted.get(id, false):
			continue
		cancel_request(id)
		requests.erase(id)
	scheduling_downloads = was_scheduling
	_start_pending_downloads()

func deployment_budget_ok(total_bytes: int) -> bool:
	var maximum := int(manifest.get("max_deployment_bytes", 0))
	if maximum <= 0 and FileAccess.file_exists(DEPLOYMENT_POLICY_PATH):
		var policy: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEPLOYMENT_POLICY_PATH))
		if policy is Dictionary:
			maximum = int(policy.get("max_deployment_bytes", 0))
	return total_bytes >= 0 and maximum > 0 and total_bytes < maximum

func _start_pending_downloads() -> void:
	if scheduling_downloads:
		return
	scheduling_downloads = true
	while true:
		var started := false
		var foreground_pending := false
		for id in foreground_pack_ids:
			# Only an outstanding request can reserve a transfer slot.
			if get_state(id) in ["queued", "shell_loading", "downloading", "verifying", "verified", "mounting"]:
				foreground_pending = true
				break
		if _mobile_library_active and active_downloads.has(_mobile_library_request):
			var background := _mobile_library_request
			var may_preempt := bool(requests.get(background, {}).get("cache_only", false))
			var has_demand := foreground_pending
			for id: String in requests:
				if get_state(id) == "queued" and not bool(requests[id].get("cache_only", false)):
					has_demand = true
					break
			if may_preempt and has_demand:
				cancel_request(background)
		var ordered_ids: Array[String] = []
		for id: String in requests:
			if get_state(id) in ["queued", "shell_loading", "downloading", "verifying", "verified", "mounting"]:
				ordered_ids.append(id)
		if ordered_ids.is_empty(): break
		ordered_ids.sort_custom(func(a, b):
			var priority_a := int(requests[a].get("priority", 100))
			var priority_b := int(requests[b].get("priority", 100))
			if priority_a != priority_b:
				return priority_a < priority_b
			var boot_a := _bootstrap_downloads.has(str(a))
			var boot_b := _bootstrap_downloads.has(str(b))
			if boot_a != boot_b:
				return boot_a
			return int(get_pack(str(a)).get("preload_priority", 100)) < int(get_pack(str(b)).get("preload_priority", 100))
		)
		for value in ordered_ids:
			var id := str(value)
			if foreground_pending and id not in foreground_pack_ids:
				continue
			if get_state(id) in ["queued", "shell_loading", "downloading", "verifying", "verified", "mounting"]:
				var failed_dependency := ""
				for dependency in get_pack(id).get("dependencies", []):
					if get_state(str(dependency)) in ["failed", "cancelled"]:
						failed_dependency = "Dependency %s is %s: %s" % [dependency, get_state(str(dependency)), get_last_error(str(dependency))]
						break
				if failed_dependency != "":
					_fail(id, failed_dependency)
					started = true
					break
			if get_state(id) == "verified" and _dependencies_ready(id):
				if not _can_mount_now(id): continue
				_mount_cached_pack(id, str(requests[id].get("path", "")))
				started = true
				break
			if get_state(id) == "queued":
				if active_downloads.size() >= download_limit:
					# One small foreground startup actor may overlap the main
					# download. Gameplay always keeps the single phone slot.
					var small_startup_overlap := download_limit == 1 and not _mobile_library_active \
						and foreground_pending and id in foreground_pack_ids and active_downloads.size() == 1 \
						and _expected_bytes(id) <= 8 * 1024 * 1024
					if not small_startup_overlap:
						continue
				if int(requests[id].get("priority",0)) >= 500:
					var background_active := false
					var speculative := int(requests[id].get("priority",0)) >= 1000
					for active_id in active_downloads:
						var active_priority := int(requests[active_id].get("priority",0))
						if active_priority >= 500 and (active_priority >= 1000) == speculative: background_active = true
					if background_active: continue
				_start_download(id)
				started = true
				break
		if not started:
			break
	scheduling_downloads = false

func _first_active_download_id() -> String:
	for value in requests.keys():
		var id := str(value)
		if active_downloads.has(id):
			return id
	return ""

func _start_download(id: String) -> void:
	_bootstrap_downloads.erase(id)
	var request: Dictionary = requests.get(id, {})
	# Embedded content belongs to the running root, never to an old disk pack.
	if has_embedded_content(id) and str(request.get("url", "")) == "":
		_mark_embedded_ready(id)
		return
	if OS.has_feature("web") and not source_overrides.has(id) and _try_mount_web_preloaded_pack(id):
		return
	if OS.has_feature("web") and not source_overrides.has(id):
		var pack := get_pack(id)
		var joined: bool = bool(JavaScriptBridge.eval(
			"Boolean(window.__ashenOathRequestPack && window.__ashenOathRequestPack(%s, %s, %d, %s, %s))" % [
				JSON.stringify(id), JSON.stringify(_expected_hash(id)), _expected_bytes(id), JSON.stringify(str(pack.get("version", ""))),
				"true" if bool(request.get("cache_only",false)) else "false"
			], true))
		if joined:
			request["state"] = "shell_loading"
			request["transfer_wait"] = PackWait.new(PackWait.clock_msec())
			requests[id] = request
			active_downloads[id] = true
			return
	var cache_path := _cache_path(id)
	if FileAccess.file_exists(cache_path):
		request["state"] = "verifying"
		requests[id] = request
		active_downloads[id] = true
		var validation: String = await _validate_artifact_sliced(id, cache_path)
		if get_state(id) != "verifying" or not is_same(requests.get(id),request): return
		active_downloads.erase(id)
		if validation.is_empty():
			request["state"] = "cached" if bool(request.get("cache_only",false)) else "verified"
			request["path"] = cache_path
			requests[id] = request
			return
		_remove_file(cache_path)
	var url := _resolve_url(str(request.get("url", "")))
	if url == "":
		if has_embedded_content(id):
			_mark_embedded_ready(id)
		else:
			_fail(id, "External runtime pack has no download URL")
		return
	# Native project resources are local; explicit HTTP overrides still exercise
	# downloads. Neither native nor embedded content may bypass its dependencies.
	if not OS.has_feature("web") and not url.begins_with("http://") and not url.begins_with("https://"):
		_mark_embedded_ready(id)
		return
	var temp_path := str(request.get("temp_path", _cache_path(id) + ".part"))
	_ensure_cache_directory()
	_remove_file(temp_path)
	request["state"] = "downloading"
	request["progress"] = 0.0
	request["temp_path"] = temp_path
	requests[id] = request
	var downloader := _downloader_for(id)
	# Web exports cannot hand an HTTPRequest a user:// download_file sink. Keep
	# the response in memory and write it through FileAccess in the completion
	# callback, where Godot's browser filesystem abstraction is available.
	downloader.download_file = "" if OS.has_feature("web") else temp_path
	active_downloads[id] = true
	if active_download_id == "":
		active_download_id = id
	var error := downloader.request(url)
	if error != OK:
		active_downloads.erase(id)
		if active_download_id == id:
			active_download_id = _first_active_download_id()
		_fail(id, "HTTP request failed: %s" % error_string(error))
		_start_pending_downloads()
		return
	print("LOADING: %s downloading id=%s url=%s" % [_pack_log_label(id), id, url])
	pack_progress.emit(id, 0.0)
	_emit_startup_progress()

func _try_mount_web_preloaded_pack(id: String) -> bool:
	var metadata := preload("res://scripts/core/browser_preloaded_packs.gd").metadata(id)
	if str(metadata.get("state", "")) != "preloaded":
		return false
	var result := preload("res://scripts/core/browser_preloaded_packs.gd").inspect(metadata, get_pack(id))
	if not str(result.error).is_empty():
		_reject_web_preloaded_pack(id, str(result.error))
		return true
	var path: String = result.path
	var actual_bytes: int = result.bytes
	var request: Dictionary = requests.get(id, {})
	request["state"] = "mounting"
	request["progress"] = 0.97
	request["path"] = path
	request["browser_verified"] = true
	requests[id] = request
	if bool(request.get("cache_only",false)):
		request["state"] = "cached"
		request["path"] = path
		requests[id] = request
		return true
	if not _dependencies_ready(id) or not _can_mount_now(id):
		requests[id]["state"] = "verified"
		return true
	if _mount_cached_pack(id, path):
		print("LOADING: startup_pack preloaded id=%s bytes=%d" % [id, actual_bytes])
	return true

func _reject_web_preloaded_pack(id: String, message: String) -> void:
	JavaScriptBridge.eval("window.__ashenOathRejectPreloadedPack && window.__ashenOathRejectPreloadedPack(%s)" % JSON.stringify(id), true)
	_fail(id, message)

func _resolve_url(raw_url: String) -> String:
	var url := raw_url.strip_edges()
	if url == "" or url.begins_with("http://") or url.begins_with("https://"):
		return url
	if not OS.has_feature("web"):
		return url
	# Runtime packs are deployed beside the Web candidate. HTTPRequest needs an
	# absolute URL on Web, while keeping the manifest portable for local hosts.
	var origin := ""
	# This branch is reached only by Web exports. The class is still parsed by
	# desktop Godot, so keep the platform check outside the JavaScript call.
	origin = str(JavaScriptBridge.eval("window.location.origin"))
	if origin == "" or origin == "null":
		return url
	return origin.rstrip("/") + "/" + url.trim_prefix("/")

func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, id: String) -> void:
	active_downloads.erase(id)
	if active_download_id == id:
		active_download_id = _first_active_download_id()
	var request: Dictionary = requests.get(id, {})
	if request.is_empty() or get_state(id) == "cancelled":
		_start_pending_downloads()
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		print("LOADING: %s failed id=%s response=%d result=%d" % [_pack_log_label(id), id, response_code, result])
		_fail(id, "Pack download failed (%d, result %d)" % [response_code, result])
		_start_pending_downloads()
		return
	request["state"] = "verifying"
	request["progress"] = 0.92
	requests[id] = request
	active_downloads[id] = true
	pack_progress.emit(id, 0.92)
	var temp_path := str(request.get("temp_path", ""))
	if body.is_empty() and not FileAccess.file_exists(temp_path):
		_fail(id, "Pack download returned an empty body")
		_start_pending_downloads()
		return
	if not body.is_empty():
		_ensure_cache_directory()
		var temp_file := FileAccess.open(temp_path, FileAccess.WRITE)
		if temp_file == null:
			_fail(id, "Unable to open temporary pack cache file")
			_start_pending_downloads()
			return
		temp_file.store_buffer(body)
		temp_file.close()
	var verified_metadata: Dictionary = {}
	var validation: String = await _validate_artifact_sliced(id, temp_path, verified_metadata)
	if get_state(id) != "verifying" or not is_same(requests.get(id),request): return
	active_downloads.erase(id)
	if not validation.is_empty():
		_remove_file(temp_path)
		_fail(id, validation)
		_start_pending_downloads()
		return
	var cache_path := _cache_path(id)
	_remove_file(cache_path)
	var rename_error := DirAccess.rename_absolute(temp_path, cache_path)
	if rename_error != OK:
		_fail(id, "Unable to commit cached pack: %s" % error_string(rename_error))
		_start_pending_downloads()
		return
	cache_index[id] = {
		"version": str(get_pack(id).get("version", "dev")),
		"path": cache_path,
		"bytes": verified_metadata["bytes"],
		"sha256": verified_metadata["sha256"],
	}
	_save_cache_index()
	pack_cached.emit(id, cache_path)
	requests[id]["state"] = "verified"
	requests[id]["path"] = cache_path
	if bool(requests[id].get("cache_only",false)): requests[id]["state"] = "cached"
	_start_pending_downloads()

func _mount_cached_pack(id: String, path: String) -> bool:
	if not _dependencies_ready(id):
		return false
	_note_background_mount(id)
	var request: Dictionary = requests.get(id, {})
	request["state"] = "mounting"
	request["progress"] = 0.97
	request["path"] = path
	requests[id] = request
	if not ProjectSettings.load_resource_pack(path, false):
		if bool(request.get("browser_verified", false)):
			_reject_web_preloaded_pack(id, "Godot rejected the browser pack")
		else:
			_fail(id, "Godot rejected cached resource pack: %s" % path)
		return false
	_mark_mounted(id, path)
	return true

func _can_mount_now(id: String) -> bool:
	if bool(requests.get(id,{}).get("cache_only",false)): return false
	if int(requests.get(id,{}).get("priority",0)) < 500: return true
	return _background_mount_frame != Engine.get_process_frames() \
		and (not background_work_allowed.is_valid() or bool(background_work_allowed.call()))

func _note_background_mount(id: String) -> void:
	if int(requests.get(id,{}).get("priority",0)) >= 500:
		_background_mount_frame = Engine.get_process_frames()

func _mark_embedded_ready(id: String) -> void:
	requests[id] = {"state": "ready", "progress": 1.0, "path": "embedded", "error": ""}
	pack_progress.emit(id, 1.0)
	pack_ready.emit(id)
	_emit_startup_progress()

func _mark_mounted(id: String, path: String) -> void:
	mounted[id] = true
	requests[id] = {"state": "ready", "progress": 1.0, "path": path, "error": ""}
	pack_progress.emit(id, 1.0)
	pack_mounted.emit(id, path)
	pack_ready.emit(id)
	print("LOADING: %s mounted id=%s" % [_pack_log_label(id), id])
	_emit_startup_progress()

func _fail(id: String, reason: String) -> void:
	var request: Dictionary = requests.get(id, {}).duplicate()
	_stop_pack_transfer(id, request)
	request["state"] = "failed"
	request["progress"] = 0.0
	request["error"] = reason
	requests[id] = request
	pack_failed.emit(id, reason)
	print("LOADING: %s error id=%s reason=%s" % [_pack_log_label(id), id, reason])
	_emit_startup_progress()

func _emit_startup_progress() -> void:
	if not startup_requested:
		return
	pack_progress.emit("__startup__", startup_pack_progress())

func _pack_log_label(id: String) -> String:
	return "startup_pack" if STARTUP_PACK_IDS.has(id) else "background_pack"

func _cache_path(id: String) -> String:
	var digest := _expected_hash(id)
	if digest.length() != 64:
		digest = str(get_pack(id).get("version", "dev")).sha256_text()
	return "%s/%s_%s.pck" % [CACHE_ROOT, id, digest]

func _expected_bytes(id: String) -> int:
	var pack := get_pack(id)
	# An embedded pack is supplied by the current root PCK. Candidate metadata
	# belongs to an external build and may legitimately describe a different
	# artifact; using it here can reject a valid cache before the embedded path
	# is selected. Streamed packs retain strict declared/candidate validation.
	if str(pack.get("status", "")).begins_with("embedded"):
		return 0
	var declared := int(pack.get("bytes", 0))
	if declared > 0:
		return declared
	return int(pack.get("candidate_bytes", 0))

func _expected_hash(id: String) -> String:
	var pack := get_pack(id)
	if str(pack.get("status", "")).begins_with("embedded"):
		return ""
	var declared := str(pack.get("sha256", "")).strip_edges().to_lower()
	if declared.length() == 64:
		return declared
	return str(pack.get("candidate_sha256", "")).strip_edges().to_lower()

func _validate_artifact(id: String, path: String, check_magic: bool, verified_metadata: Dictionary = {}) -> String:
	if not FileAccess.file_exists(path):
		return "Missing pack artifact: %s" % path
	var expected_size := _expected_bytes(id)
	var expected_hash := _expected_hash(id)
	if not has_embedded_content(id) and (expected_size <= 0 or expected_hash.length() != 64):
		return "Missing declared identity for external pack: %s" % id
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "Unable to read pack artifact: %s" % path
	var magic := file.get_buffer(4)
	var actual_size := file.get_length()
	file.close()
	if check_magic and magic != PackedByteArray([71, 68, 80, 67]):
		return "Invalid Godot PCK header for %s" % id
	if expected_size > 0 and actual_size != expected_size:
		return "Pack size mismatch for %s: %d != %d" % [id, actual_size, expected_size]
	var actual_hash := _sha256(path)
	if actual_hash == "" or (expected_hash != "" and actual_hash != expected_hash):
		return "Pack SHA-256 mismatch for %s" % id
	verified_metadata["bytes"] = actual_size
	verified_metadata["sha256"] = actual_hash
	return ""

func _sha256(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	while not file.eof_reached():
		var chunk: PackedByteArray = file.get_buffer(CHUNK_SIZE)
		if chunk.is_empty():
			break
		context.update(chunk)
	file.close()
	return context.finish().hex_encode()

func _validate_artifact_sliced(id: String, path: String, metadata: Dictionary = {}) -> String:
	var owner: Dictionary = requests.get(id,{})
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return "Unable to read pack: " + id
	if file.get_buffer(4) != PackedByteArray([71,68,80,67]) or file.get_length() != _expected_bytes(id):
		return "Pack header/size mismatch: " + id
	file.seek(0)
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var slice := Time.get_ticks_usec()
	while file.get_position() < file.get_length():
		if get_state(id) != "verifying" or not is_same(requests.get(id),owner): return "Pack verification cancelled"
		var chunk := file.get_buffer(65536)
		if chunk.is_empty(): return "Incomplete pack: " + id
		digest.update(chunk)
		if Time.get_ticks_usec()-slice >= 500:
			await get_tree().process_frame
			slice = Time.get_ticks_usec()
	var hash := digest.finish().hex_encode()
	if hash != _expected_hash(id): return "Pack SHA-256 mismatch: " + id
	metadata["bytes"] = file.get_length()
	metadata["sha256"] = hash
	file.close()
	return ""

func _remove_file(path: String) -> void:
	if path == "" or not FileAccess.file_exists(path):
		return
	DirAccess.remove_absolute(path)

func _observe_browser_transfer(id: String, metadata: Dictionary, now_msec: int) -> void:
	var request: Dictionary = requests[id]
	if request.transfer_wait.browser_stalled(request, metadata, _expected_bytes(id), now_msec):
		_fail(id, "Pack download stopped making progress; retry this journey")

func _process(delta: float) -> void:
	if _square_retry_delay > 0.0:
		_square_retry_delay -= delta
	if _mobile_library_active:
		_mobile_library_elapsed += delta
		if _mobile_library_elapsed >= 1.0:
			_mobile_library_elapsed = 0.0
			_tick_mobile_library()
	shell_poll_elapsed += delta
	# A verified background pack may be waiting for dialogue/combat to finish
	# even with no network transfer left. It must still receive a mount turn.
	if shell_poll_elapsed >= 0.10:
		shell_poll_elapsed = 0.0
		for value in active_downloads.keys():
			var id := str(value)
			if not OS.has_feature("web") or get_state(id) != "shell_loading":
				continue
			var metadata := preload("res://scripts/core/browser_preloaded_packs.gd").metadata(id)
			var state := str(metadata.get("state", ""))
			if state == "cache_skipped":
				active_downloads.erase(id)
				requests[id]["state"] = "cache_skipped" if bool(requests[id].get("cache_only",false)) else "queued"
				requests[id]["progress"] = 0.0
			elif state == "cached":
				active_downloads.erase(id)
				requests[id]["state"] = "cached" if bool(requests[id].get("cache_only",false)) else "queued"
				requests[id]["progress"] = 1.0 if requests[id].state == "cached" else 0.0
				pack_cached.emit(id, "http_cache")
			elif state == "preloaded":
				active_downloads.erase(id)
				if not _try_mount_web_preloaded_pack(id):
					_fail(id, "Browser pack handoff identity or file mismatch")
			elif state in ["failed", "cancelled"]:
				active_downloads.erase(id)
				_fail(id, str(metadata.get("error", "Browser pack download failed; retry this journey")))
			else:
				_observe_browser_transfer(id, metadata, PackWait.clock_msec())
		_start_pending_downloads()
	if active_downloads.is_empty():
		return
	for value in active_downloads.keys():
		var id := str(value)
		var request: Dictionary = requests.get(id, {})
		var downloader := downloaders.get(id) as HTTPRequest
		if request.is_empty() or get_state(id) != "downloading" or downloader == null:
			continue
		var total := downloader.get_body_size()
		var downloaded := downloader.get_downloaded_bytes()
		if total <= 0: total = _expected_bytes(id)
		var progress := 0.9 * clampf(float(downloaded) / maxi(total, 1), 0.0, 1.0)
		request["progress"] = progress
		requests[id] = request
		pack_progress.emit(id, progress)
	_emit_startup_progress()
