extends Node3D

const Core = preload("res://scripts/views/bog_memory_core.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const QUEST := "main_teeth_in_rain"
const OUTCOMES := {
	"destroyed": {
		"subject": "BrokenRoots", "distance": 1.03,
		"caption": "The roots have split apart. Wet ground shows through the break.",
	},
	"preserved": {
		"subject": "WrappedFragment", "distance": 0.75,
		"caption": "The fragment rests in a fold of cloth.",
	},
	"returned": {
		"subject": "EmptyRootHollow", "distance": 0.94,
		"caption": "The roots curve around the hollow where the painted crow lay.",
	},
}

static func present(game: Node, site: Node3D, action: Dictionary) -> void:
	if action.get("type") != "story_choice" or action.get("quest") != QUEST or action.get("objective") != "bog_core_choice":
		return
	if not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(site):
		return
	if site.get("interaction_id") != "bog_core_choice" or not site.is_queued_for_deletion():
		return
	var fate := str(game.story_state.get_flag("bog_core_fate", ""))
	if not OUTCOMES.has(fate) or action.get("sets_flags", {}).get("bog_core_fate") != fate:
		return
	if not game.quests.is_objective_done(QUEST, "fight_bog_wretch") or not game.quests.is_objective_done(QUEST, "bog_core_choice"):
		return
	var core := site.get_node_or_null("BogMemoryCore") as Core
	if not is_instance_valid(core) or core.is_queued_for_deletion():
		return
	Core.project_shed_weed(game, game.zone_root.to_local(core.global_position))
	var aftermath := new()
	aftermath.name = "BogMemoryAftermath"
	game.zone_root.add_child(aftermath)
	var subject: Node3D
	if fate == "destroyed":
		# Keep the same patch of broken roots under the camera and on later visits.
		subject = Core.project_broken_roots(game, game.zone_root.to_local(core.global_position))
	else:
		core.reparent(aftermath, true)
		core.settle(fate)
		subject = core.get_node_or_null(NodePath(OUTCOMES[fate].subject)) as Node3D
	# The transaction's deferred decision receipt runs before this one-shot view.
	aftermath._frame.call_deferred(game, subject, fate)

func _frame(game: Node, subject: Node3D, fate: String) -> void:
	if not is_inside_tree() or not is_instance_valid(game) or not game.game_started or game.resource_shutdown_prepared:
		queue_free()
		return
	if get_parent() != game.zone_root or game.story_state.get_flag("bog_core_fate", "") != fate or game._has_living_enemy("bog_wretch"):
		queue_free()
		return
	var outcome: Dictionary = OUTCOMES[fate]
	if not is_instance_valid(subject) or not subject.is_visible_in_tree():
		queue_free()
		return
	var shot := {
		"subject": "site", "framing": "insert", "seconds": 3.6, "target_height": 0.0,
		"axis": subject.global_basis * Vector3(0.24, 0.0, 1.0), "distance": outcome.distance,
		"caption": outcome.caption,
	}
	var shots := [shot]
	var weed := game.zone_root.get_node_or_null("ShedMarshWeed") as MeshInstance3D
	if is_instance_valid(weed) and weed.is_visible_in_tree() and weed.global_position.distance_squared_to(subject.global_position) < 0.40:
		shots.push_front({
			"subject":"node:ShedMarshWeed", "framing":"insert", "seconds":2.2,
			"axis":shot.axis, "distance":0.42, "target_height":0.012, "elevation_degrees":38.0,
			"caption":"The fork of weed from its wrist lies flat in the mud.",
		})
	if Director.play_landmark_sequence(self, game, "bog_memory_" + fate, 0, subject, shots, "The Bog Wretch's Memory"):
		get_node("CinematicDirection").tree_exiting.connect(queue_free, CONNECT_ONE_SHOT)
	else:
		queue_free()
