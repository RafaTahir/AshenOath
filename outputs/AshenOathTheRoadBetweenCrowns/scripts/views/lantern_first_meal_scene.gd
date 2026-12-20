extends RefCounted

const Rules = preload("res://scripts/community_campaign.gd")
const Meal = preload("res://scripts/models/lantern_first_meal.gd")
const Table = preload("res://scripts/builders/lantern_first_table.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Text = preload("res://scripts/source_text.gd")
const QUEST := "main_empty_tables"

static func is_serving(action: Dictionary) -> bool:
	return action.get("operation") == "aftermath" and action.get("quest") == QUEST

static func words(state: Variant) -> Dictionary:
	return Rules.data().get("first_meal", {}).get(Meal.arrangement(state), {})

# The working pose borrows the existing empty bowl or piece of wrapping linen.
# The persistent portion belongs to the completed serving recorded by the rules.
static func begin_work(game: Variant) -> Dictionary:
	var choice := Meal.arrangement(game.story_state)
	if choice.is_empty() or Meal.served(game.story_state): return {}
	var settings = game.input_router.settings_manager if game.input_router != null else null
	if settings != null and settings.settings.get("reduced_motion", false): return {}
	var setting: Node = game.zone_root.get_node_or_null(NodePath("CommunityWork/Arrangement_" + choice + "/MealSetting"))
	if not is_instance_valid(setting): return {}
	var bowl := choice == "central"
	var part := setting.get_node_or_null("ServingBowl" if bowl else "WrappingCloth") as Node3D
	if not is_instance_valid(part) or not part.is_visible_in_tree(): return {}
	var offset: Vector3 = part.global_position - game.player.global_position
	if Vector2(offset.x, offset.z).length_squared() > 1.45 * 1.45: return {}
	return {"part": weakref(part), "rest": part.transform, "bowl": bowl}

static func work_pose(motion: Dictionary, progress: float) -> void:
	var part := motion.part.get_ref() as Node3D
	if not is_instance_valid(part): return
	var pose: Transform3D = motion.rest
	var contact := smoothstep(0.04, 0.32, progress) * (1.0 - smoothstep(0.74, 1.0, progress))
	if motion.bowl:
		pose.origin.z += 0.075 * contact
	else:
		# Lift the near fold against the table, then lay it back under the parcel.
		pose.basis = Basis(Vector3.RIGHT, -0.14 * contact) * pose.basis
		pose.origin.y += 0.026 * contact
	part.transform = pose

static func release_work(motion: Dictionary) -> void:
	var part := motion.part.get_ref() as Node3D
	if is_instance_valid(part): part.transform = motion.rest

static func present(owner: Node, station: Node3D) -> bool:
	if not is_instance_valid(owner) or not is_instance_valid(station): return false
	var host: Node = owner.host
	var game: Node = preload("res://scripts/core/zone_owner.gd").resolve(host)
	if not is_instance_valid(game) or not is_instance_valid(game.zone_root) or not is_instance_valid(game.player): return false
	if owner.get_parent() != game.zone_root or str(game.current_zone_id) != "lantern_reach" or not game.zone_root.is_ancestor_of(station): return false
	if station.global_position.distance_squared_to(game.player.global_position) > 9.0 or not Meal.served(game.story_state): return false
	if game.hud._gameplay_surface_blocked(): return false
	var text := words(game.story_state)
	if text.is_empty(): return false
	var serving := Table.served_subject(game.zone_root, game.story_state)
	var arrangement := Table.arrangement_subject(game.zone_root, game.story_state)
	if not is_instance_valid(serving) or not is_instance_valid(arrangement): return false
	var table := serving.find_common_parent(arrangement) as Node3D
	if table == null or not table.is_visible_in_tree(): return false
	var central := Meal.arrangement(game.story_state) == "central"
	var shots := [
		_insert(table, serving, (str(text.portion.text) + " " + Meal.supply_note(game.story_state)).strip_edges(), Vector3(-0.18, 0, 1), 0.71 if central else 0.79),
		_insert(table, arrangement, str(text.arrangement.text), Vector3(0.32, 0, 1), 1.14 if central else 1.28)
	]
	return Director.play_landmark_sequence(owner, game, "lantern_first_meal_" + Meal.arrangement(game.story_state), 0, table, shots, Text.localize(str(text.title)))

static func _insert(table: Node3D, part: Node3D, caption: String, axis: Vector3, distance: float) -> Dictionary:
	var words := Text.localize(caption)
	return {"subject": "part:" + str(table.get_path_to(part)), "framing": "insert", "include_player": false,
		"axis": axis, "distance": distance, "target_height": 0.0,
		"seconds": Text.reading_seconds(words) + 0.55, "caption": words}
