extends RefCounted

const Cast = preload("res://scripts/story_cast_profile.gd")
const STEWARD := "vargan_steward"
const APPROACH := "vargan_approach"
const COURT := "vargan_court"
const VISITS := ["counterpart", "weekly_count", "merrow_receipt", "refusal_book"]

## The approach has a waiting-room chessboard. It hosts this conversation
## only when the published sector also contains the steward himself.
static func local_speaker(sector_root: Node3D) -> Node3D:
	if not is_instance_valid(sector_root): return null
	var actor := Cast.registered_actor(sector_root, STEWARD)
	if actor == null: actor = sector_root.get_node_or_null(NodePath(STEWARD)) as Node3D
	if actor == null or actor.is_queued_for_deletion() or not actor.is_visible_in_tree(): return null
	if actor.get("interaction_type") != "dialogue" or not actor.is_interaction_enabled(): return null
	if Cast.canonical_identity(str(actor.get("interaction_id"))) != "merrow": return null
	return actor

static func resolve(beat: Dictionary, state: Node, sector: String, published: Node3D = null) -> Dictionary:
	var host: Node3D
	if sector == APPROACH:
		# Gameplay supplies its source sector directly. Read-only journal models
		# can also run on a detached save with no published game or residents.
		if published == null and is_instance_valid(state):
			var services := state.get_parent()
			if is_instance_valid(services) and services.name == &"RuntimeServices":
				var game := services.get_parent()
				if is_instance_valid(game) and game.get("story_state") == state and game.get("current_zone_id") == APPROACH:
					published = game.get("zone_root") as Node3D
		host = local_speaker(published)
	var bearing := "Speak to Merrow here on the Vargan approach." if host != null else "At Castle Vargan, speak to Merrow at intake just inside the outer gate."
	return beat.merged({"zone":APPROACH if host != null else COURT, "place":bearing, "visit_bearing":bearing, "host_target":str(host.interaction_id) if host != null else STEWARD}, true)
