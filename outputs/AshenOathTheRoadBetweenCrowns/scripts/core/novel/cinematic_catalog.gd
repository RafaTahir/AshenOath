extends RefCounted

## Providers describe the shot for a deliberate action and its recorded result.
const SIGNATURE := ["willow_frame", "tor_wrist", "omitted_return", "old_gate_memory"]
const SHORT := ["two_doors", "loaned_bell", "tally_house", "rook_schedule", "culvert", "seals", "pear_and_broth", "grain_lane", "open_road_ferry", "spring_witness", "spring_mercy", "spring_duty", "spring_ash", "spring_concord", "spring_open_road"]
const SIGNATURE_PATH := "res://scripts/views/novel/cinematic_signature_scenes.gd"
const SHORT_PATH := "res://scripts/views/novel/cinematic_short_scenes.gd"

static func provider(scene_id: String) -> GDScript:
	return load(SIGNATURE_PATH if scene_id in SIGNATURE else SHORT_PATH) as GDScript

static func resolve(scene_id: String, beat_index: int, phase: String, state: Node) -> Dictionary:
	if phase not in ["before", "after"] or beat_index < 0 or not is_instance_valid(state):
		return {}
	if state.get_flag("novel_edition", 0) != 1 or (scene_id not in SIGNATURE and scene_id not in SHORT): return {}
	if scene_id not in SIGNATURE and phase == "before": return {}
	if scene_id != "open_road_ferry":
		var expected := beat_index + (1 if phase == "after" else 0)
		if int(state.get_flag("novel_step_" + scene_id, 0)) != expected: return {}
	var source := provider(scene_id)
	return source.resolve(scene_id, beat_index, phase, state) if source else {}
