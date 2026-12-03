extends RefCounted

## Providers describe the shot for a deliberate action and its recorded result.
const SIGNATURE := ["willow_frame", "tor_wrist", "omitted_return", "old_gate_memory"]
const SHORT := ["bakery_copy", "brush_and_button", "loaded_ground", "coast_money", "wooden_spoon", "kitchen_water", "cold_hands", "jem_crumbs", "counterpart", "weekly_count", "north_drain", "workers_count", "above_the_flour", "mira_basin", "mira_fresh_linen", "three_marks_after_supper", "pell_drawing", "gate_hub", "boots_and_supper", "alarm_test", "first_tenant", "under_the_bracket", "elna_ring", "twenty_nine", "short_track", "bracken_brick", "graves_in_spring", "two_doors", "chain_wedge", "blanket_count", "loaned_bell", "bell_return", "tally_house", "freight_sill", "west_relief", "levy_inventory", "weather_paragraph", "rook_schedule", "culvert", "vale_splinter", "seals", "pear_and_broth", "grain_lane", "dry_floor", "open_road_ferry", "spring_witness", "spring_mercy", "spring_duty", "spring_ash", "spring_concord", "spring_open_road"]
const SHORT_BEFORE_BEATS := {"bakery_copy":0, "west_relief":0, "vale_splinter":0, "levy_inventory":1, "weekly_count":1, "weather_paragraph":1, "pell_drawing":0, "mira_basin":0, "boots_and_supper":1}
const SIGNATURE_PATH := "res://scripts/views/novel/cinematic_signature_scenes.gd"
const SHORT_PATH := "res://scripts/views/novel/cinematic_short_scenes.gd"

static func provider(scene_id: String) -> GDScript:
	return load(SIGNATURE_PATH if scene_id in SIGNATURE else SHORT_PATH) as GDScript

static func resolve(scene_id: String, beat_index: int, phase: String, state: Node) -> Dictionary:
	if phase not in ["before", "after"] or beat_index < 0 or not is_instance_valid(state):
		return {}
	if state.get_flag("novel_edition", 0) != 1 or (scene_id not in SIGNATURE and scene_id not in SHORT): return {}
	if scene_id not in SIGNATURE and phase == "before":
		if beat_index != SHORT_BEFORE_BEATS.get(scene_id, -1): return {}
	if scene_id != "open_road_ferry":
		var expected := beat_index + (1 if phase == "after" else 0)
		if int(state.get_flag("novel_step_" + scene_id, 0)) != expected: return {}
	var source := provider(scene_id)
	return source.resolve(scene_id, beat_index, phase, state) if source else {}
