extends RefCounted

const Watch = preload("res://scripts/models/hearthward_first_watch.gd")
const Post = preload("res://scripts/builders/hearthward_watch_post.gd")
const Rules = preload("res://scripts/community_campaign.gd")
const Director = preload("res://scripts/views/novel/cinematic_direction.gd")
const Text = preload("res://scripts/source_text.gd")
const QUEST := "main_what_we_promise"
const PARTS := {"notch":0, "open":1, "mixed":2, "covered":3}

static func is_watch(action: Dictionary) -> bool:
	return action.get("operation") == "aftermath" and action.get("quest") == QUEST

static func present(owner: Node, station: Node3D, revisit := false) -> bool:
	if not is_instance_valid(owner) or not is_instance_valid(station) or station.is_queued_for_deletion(): return false
	var host: Node = owner.host
	var game: Node = host.coordinator if host is ZoneConstructionApi else host
	if not is_instance_valid(game) or not is_instance_valid(game.zone_root) or not is_instance_valid(game.player) or not is_instance_valid(game.hud): return false
	if game.current_zone_id != "hearthward" or owner.get_parent() != game.zone_root or game.zone_root.get_node_or_null(Post.STATION) != station: return false
	if station.get("interaction_id") != "community:aftermath:" + QUEST or not is_watch(station.get_meta("community_action", {})): return false
	if not Watch.kept(game.story_state) or (revisit and not Watch.can_revisit(game.story_state)): return false
	if station.global_position.distance_squared_to(game.player.global_position) > 9.0 or game.hud._gameplay_surface_blocked(): return false
	var work := game.zone_root.get_node_or_null("CommunityWork") as Node3D
	if work == null: return false
	Post.project(game.zone_root, work, game.story_state)
	var post := work.get_node_or_null(Post.SITE) as Post
	if post == null or not _visible(post.tally): return false
	var text: Dictionary = Rules.data().get("first_watch_scene", {})
	if text.is_empty(): return false
	var posted := Watch.posted(game.story_state)
	var axis := post.global_basis.z.slide(Vector3.UP).normalized()
	var shots: Array[Dictionary] = []
	var subject := "notch"
	if not revisit or not posted:
		var groove_angle := (axis - post.global_basis.x.normalized() * 0.14).normalized()
		shots.append(_shot(post, post.tally, groove_angle, 0.75, str(text.notch.text)))
	if posted:
		if not _visible(post.board): return false
		subject = Post.coverage(game.story_state)
		var words: String = text[subject].text
		var viewport: Vector2 = game.get_viewport().get_visible_rect().size
		var fit := 2.10
		if viewport.x > 0.0 and viewport.y > viewport.x:
			var aspect := viewport.x / viewport.y
			# The notice and outside post extend about 0.88 m to either side.
			# The native camera already pulls back for portrait up to 1.7x.
			fit = maxf(fit, 0.94 / (tan(deg_to_rad(20.0)) * aspect * minf(1.7, 1.0 / aspect)))
		shots.append(_shot(post, post.board, axis, fit, words))
	if shots.is_empty(): return false
	var part := int(PARTS[subject]) + (4 if revisit else 0)
	return Director.play_landmark_sequence(owner, game, "hearthward_first_watch", part, post, shots, Text.localize(str(text.title)))

static func _visible(piece: MeshInstance3D) -> bool:
	return is_instance_valid(piece) and piece.mesh != null and piece.is_inside_tree() and piece.is_visible_in_tree() and not piece.is_queued_for_deletion()

static func _shot(post: Node3D, piece: Node3D, axis: Vector3, distance: float, raw: String) -> Dictionary:
	var caption := Text.localize(raw)
	return {"subject":"part:" + str(post.get_path_to(piece)), "framing":"reaction", "include_player":false,
		"axis":axis, "distance":distance, "target_height":0.0, "seconds":Text.reading_seconds(caption) + 0.45, "caption":caption}
