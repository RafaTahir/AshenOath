extends SceneTree

## The Web boot pack mounts alone. Story direction becomes available with the
## opening pack on every playable route, before a regional field set is needed.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not ProjectSettings.load_resource_pack(args[0]):
		push_error("Expected the decoded opening pack")
		quit(1)
		return
	var catalog := load("res://scripts/core/novel/cinematic_catalog.gd") as GDScript
	var state_script := load("res://scripts/story_state.gd") as GDScript
	if catalog == null or state_script == null or not catalog.can_instantiate() or not state_script.can_instantiate():
		quit(1)
		return
	var state: Node = state_script.new()
	state.set_flag("novel_edition", 1)
	state.set_flag("novel_step_two_doors", 2)
	var failures: Array[String] = []
	for sample: Array in [["two_doors", 1, "after"], ["tor_wrist", 0, "before"]]:
		var result: Dictionary = catalog.resolve(sample[0], sample[1], sample[2], state)
		if result.get("shots", []).is_empty():
			failures.append(sample[0])
	state.free()
	print("PACKED CINEMATICS: ", "PASS" if failures.is_empty() else str(failures))
	quit(0 if failures.is_empty() else 1)
