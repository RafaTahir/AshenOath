extends RefCounted

const Presence = preload("res://scripts/character_presence.gd")
const Direction = preload("res://scripts/views/novel/cinematic_direction.gd")
const AnimationDriver = preload("res://scripts/character_animation_driver.gd")
const WorkersInCleanAir = preload("res://scripts/views/mill_workers_catch_their_breath.gd")

static func owns_motion(body: Node3D) -> bool:
	if not is_instance_valid(body) or Presence.has_protected_owner(body): return false
	var node: Node = body
	while node != null and not node.has_meta("locomotion_owner"):
		node = node.get_parent()
	return node != null and node.get_meta("locomotion_owner") == "mill_escort"

static func settle(group: Node3D, bodies: Array[Node3D], drivers: Array[Node], returned_to_work: bool) -> void:
	group.show()
	var guide := group.get_node_or_null("InteractionWorldLabel") as Label3D
	if guide != null: guide.hide()
	for driver: AnimationDriver in drivers:
		if not is_instance_valid(driver) or not owns_motion(driver.character_root): continue
		if driver.distance_suspended: driver.set_distance_suspended(false)
		if driver.current_speed_mps > 0.0:
			driver.set_locomotion_motion(Vector3.ZERO, true)
	if not returned_to_work: return
	for body in bodies:
		if not is_instance_valid(body): continue
		_release_escort(body)
		for child in body.get_children():
			_release_escort(child)

static func _release_escort(node: Node) -> void:
	if node.get_meta("locomotion_owner", "") == "mill_escort":
		node.remove_meta("locomotion_owner")

static func present(owner: Node, group: Node3D, bodies: Array[Node3D], destination: Vector3) -> void:
	var game: Node = owner.host.coordinator if owner.host is ZoneConstructionApi else owner.host
	if not is_instance_valid(game) or str(game.current_zone_id) != "old_mill" or not is_instance_valid(game.player): return
	if not is_instance_valid(group) or group.get_parent() != game.zone_root or not group.is_visible_in_tree() or bodies.size() != 2: return
	if not game.story_state.has_evidence("mill_worker_account") or group.position.distance_to(destination) > 0.25: return
	var center := Vector3.ZERO
	for body in bodies:
		if not is_instance_valid(body) or body.get_parent() != group or not body.is_visible_in_tree() or Presence.has_protected_owner(body): return
		var driver := body.find_child("CharacterAnimationDriver", true, false) as AnimationDriver
		if driver == null or not driver.is_valid() or driver.dead or not driver.character_root.is_visible_in_tree(): return
		if body.global_position.distance_to(group.global_position) > 1.25: return
		center += body.global_position
	center *= 0.5
	if game.player.global_position.distance_to(center) > 7.0: return
	var view := Marker3D.new()
	view.name = "WorkersInTheSouthYard"
	group.add_child(view)
	view.global_position = center + Vector3.UP * 1.18
	var shot := {"subject":"site", "framing":"reaction", "include_player":false, "axis":Vector3(0.28, 0.0, 1.0),
		"distance":3.0, "target_height":0.0, "seconds":4.3, "caption":"The two workers stop in the clean air of the south yard."}
	if Direction.look_at_landmark(owner, game, "mill_workers_arrive", view, shot, "The mill’s south yard"):
		var film := owner.get_node_or_null("CinematicDirection")
		if film != null:
			var settings: Node = game.input_router.settings_manager
			var reduced := settings != null and bool(settings.settings.get("reduced_motion", false))
			for worker in bodies:
				WorkersInCleanAir.begin(film, worker, reduced)
			film.tree_exited.connect(view.queue_free, CONNECT_ONE_SHOT)
			return
	view.queue_free()
