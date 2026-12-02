extends RefCounted

const Band = preload("res://scripts/views/elna_wedding_band.gd")
const Presence = preload("res://scripts/character_presence.gd")

var elna: Node3D

static func passage(state: Node) -> Dictionary:
	if state.get_flag("novel_done_elna_ring", false) != true: return {}
	if state.get_flag("novel_elna_account", "") != "paragraph" or state.get_flag("senn_fate", "") != "testimony": return {}
	var insert := new()
	return {"shots":[{"site_arrangement":insert, "framing":"insert", "subject":"site", "target_height":0.0,
		"distance":0.29, "seconds":3.5, "caption":"Elna wears her ring again."}]}

func bind_site(game: Node, site: Node3D, shot: Dictionary) -> bool:
	if game.current_zone_id != "greyfen" or site.get("interaction_id") != "widow_elna": return false
	if not site.is_visible_in_tree() or Presence.has_protected_owner(site): return false
	var driver := site.find_child("CharacterAnimationDriver", true, false)
	if driver == null or not driver.is_valid() or driver.dead or driver.story_dialogue_active or driver.has_active_action(): return false
	var ring := Band.project(site, game.story_state) as Node3D
	if not is_instance_valid(ring) or not site.is_ancestor_of(ring) or not ring.is_visible_in_tree(): return false
	var outside := (ring.global_position - site.global_position).slide(Vector3.UP).normalized()
	var forward: Vector3 = driver.get_visible_forward().slide(Vector3.UP).normalized()
	var axis := (outside + forward * 0.35).normalized()
	if axis.is_zero_approx() or not Presence.claim(site, "work", get_instance_id()): return false
	elna = site
	shot.subject = "part:" + str(site.get_path_to(ring))
	shot.axis = axis
	return true

func dress(stage: Node3D) -> void:
	# The band belongs to Elna's wardrobe. Only the camera's claim ends here.
	stage.tree_exiting.connect(_release, CONNECT_ONE_SHOT)

func _release() -> void:
	if is_instance_valid(elna): Presence.release(elna, "work", get_instance_id())
