extends RefCounted

const MODEL := "res://assets/narrative_props/bandit_road/senn_west_post.tscn"
const STATION := "novel_west_relief_0"
const POST := ^"StoolAtTheWestPost"
const QUEST := "main_soldier_without_banner"
var ring: Node3D

static func relieved(quests: Node) -> bool:
	return quests.is_objective_done(QUEST, "senn_confrontation") or quests.is_completed(QUEST)

static func place(game: Node, beat: Dictionary) -> void:
	var zone: Node3D = game.zone_root
	var post := zone.get_node_or_null(POST) as Node3D
	if post == null:
		if not ResourceLoader.exists(MODEL, "PackedScene"): return
		var packed := load(MODEL) as PackedScene
		if packed == null: return
		post = packed.instantiate() as Node3D
		post.name = POST.get_name(0)
		var at: Array = beat.at
		post.position = game.river_safe_position(Vector3(at[0], 0, at[1]), .80)
		zone.add_child(post)
	# Rook retrieves the ring after the stand-down. Its new resting place
	# survives reopening the zone regardless of whether Kael inspected it.
	post.set_relieved(relieved(game.quests))

static func passage() -> Dictionary:
	return {"shots":[{"site_arrangement":new(), "subject":"node:TheThirdRing", "framing":"insert",
		"include_player":false, "target_height":0.0, "distance":.56, "seconds":2.65,
		"elevation_degrees":30.0, "caption":"A single narrow ring lies in the dust beside the stool."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "bandit_road" or site.get("interaction_id") != STATION: return false
	var post := game.zone_root.get_node_or_null(POST) as Node3D
	if post == null or not post.is_visible_in_tree() or site.global_position.distance_squared_to(post.global_position) > 1.0: return false
	ring = post.find_child("LooseRing", true, false) as Node3D
	if ring == null or not ring.is_visible_in_tree(): return false
	var outside := (ring.global_position - post.global_position).slide(Vector3.UP).normalized()
	var polished := ring.get_node_or_null("RubbedIron") as Marker3D
	if polished != null: ring = polished
	if relieved(game.quests):
		shot.caption = "Rook has set the loose ring on the stool."
		shot.elevation_degrees = 38.0
	if outside.is_zero_approx(): outside = post.global_basis.z.slide(Vector3.UP).normalized()
	shot.axis = outside
	return true

func dress(stage: Node3D) -> void:
	if not is_instance_valid(ring): return
	var mark := Marker3D.new()
	mark.name = "TheThirdRing"
	stage.add_child(mark)
	mark.global_position = ring.global_position
