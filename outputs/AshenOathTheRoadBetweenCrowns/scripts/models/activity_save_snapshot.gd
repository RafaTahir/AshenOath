extends RefCounted

const Fields = preload("res://scripts/models/save_payload_fields.gd")
const RangeActivity = preload("res://scripts/greyfen_archery_range.gd")
const Companion = preload("res://scripts/companion_controller.gd")

## The live activity keeps its equipment, controls and participants. Only the
## returnable position and loadout belong in the journey being written.
static func project(game: Node, data: Dictionary) -> void:
	var root := game.get("zone_root") as Node3D
	if not is_instance_valid(root): return
	var flags: Variant = data.story_state.get("flags")
	if flags is Dictionary: Companion.capture(game, flags)
	var practice := root.get_node_or_null(RangeActivity.RANGE_NAME) as RangeActivity
	if practice != null and practice.running:
		data.equipment = practice.equipment_before.duplicate(true)
	var activities := root.get_node_or_null("StoryActivities")
	if activities == null or activities.get("community") == null: return
	var landing: Vector3 = activities.community.ferry_landing_for_save()
	if not landing.is_finite(): return
	# Continue decodes world_position; the streaming service also keeps a
	# separate last position. All three must describe the same safe bank.
	data.player_position = [landing.x, landing.y, landing.z]
	data.world_position = Fields._local_to_world(data.player_position, str(data.world_sector))
	if data.seamless_world.has("last_world_position"):
		data.seamless_world.last_world_position = data.world_position.duplicate()
