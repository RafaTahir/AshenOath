extends RefCounted

## Only read the candidate's own root and counters. Publication of the report
## stays with ZoneBuildContext so cancelled contexts can never publish it.
static func report(context: RefCounted) -> Dictionary:
	var errors: Array[String] = []
	if context.zone_root != null:
		errors.append_array(preload("res://scripts/character_animation_driver.gd").zone_contract(context.zone_root).errors)
	if context.ground_count < 1:
		errors.append("missing ground")
	if context.bounds_count < 1:
		errors.append("missing play-area bounds")
	if context.gate_count < 1:
		errors.append("missing return gate")
	if context.zone_root == null or context.zone_root.get_child_count() == 0:
		errors.append("empty zone root")
	elif str(context.zone_root.name) != context.zone_id:
		errors.append("zone root identity mismatch")
	return {
		"ok": errors.is_empty(),
		"zone": context.zone_id,
		"errors": errors,
		"ground_count": context.ground_count,
		"bounds_count": context.bounds_count,
		"gate_count": context.gate_count,
		"operation_count": context.operation_count,
		"operations": context.operations.duplicate(),
	}
