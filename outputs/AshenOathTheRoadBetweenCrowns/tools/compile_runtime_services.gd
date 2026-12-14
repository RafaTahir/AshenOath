extends SceneTree
## Build-time compilation of demand-loaded services; no instances or gameplay.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--packed-catalog":
		quit(_compile_export(args[1]))
		return
	var registry: Script = load("res://scripts/runtime_service_registry.gd")
	if registry == null or not registry.can_instantiate():
		push_error("Runtime service registry did not compile.")
		quit(1)
		return
	var paths: Dictionary = registry.get_script_constant_map().get("SERVICE_PATHS", {})
	if paths.is_empty():
		push_error("Runtime service registry has no service paths.")
		quit(1)
		return
	var failed := false
	for id: String in paths:
		var path := "res://scripts/%s.gd" % str(paths[id])
		var script := load(path) as Script
		if script == null or not script.can_instantiate():
			push_error("Required service did not compile: %s (%s)" % [id, path])
			failed = true
	if not failed:
		print("Compiled %d required runtime services; none instantiated." % paths.size())
	quit(1 if failed else 0)

## Compile the entry points before any optional pack can mask a missing preload.
## This script never instantiates the game, opens a journey or advances a frame.
func _compile_export(path: String) -> int:
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not catalog is Dictionary or not catalog.get("mounts") is Array or not catalog.get("scripts") is Array:
		push_error("Invalid packed script catalog.")
		return 1
	var failed := false
	for root: String in ["res://scripts/game.gd", "res://scripts/save_manager.gd", "res://scripts/hud.gd"]:
		if not _compile_one(root): failed = true
	if failed: return 1
	for pack: String in catalog.mounts:
		if not ProjectSettings.load_resource_pack(pack, false):
			push_error("Cannot mount " + pack)
			return 1
	for script: String in catalog.scripts:
		if not _compile_one(script): failed = true
	if failed or catalog.scripts.is_empty(): return 1
	print("Compiled %d packaged scripts." % catalog.scripts.size())
	return 0

func _compile_one(path: String) -> bool:
	var code := load(path) as GDScript
	if code != null and code.can_instantiate(): return true
	push_error("Cannot compile " + path)
	return false
