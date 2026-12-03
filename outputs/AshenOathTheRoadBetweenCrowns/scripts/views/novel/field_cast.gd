extends RefCounted
## A short-lived visual lease. Existing people keep their interaction and registry.
const Cast = preload("res://scripts/story_cast_profile.gd")
const Presence = preload("res://scripts/character_presence.gd")
const Area = preload("res://scripts/interactable.gd")
const Presentation = preload("res://scripts/character_presentation.gd")
const ActorMark = preload("res://scripts/views/novel/field_actor_mark.gd")
const AnimationDriver = preload("res://scripts/character_animation_driver.gd")
const Injury = preload("res://scripts/views/novel_cast_injury_view.gd")
const Pose = preload("res://scripts/views/novel/field_body_pose.gd")
const MeasuringSill = preload("res://scripts/views/novel/mark_the_gallery_sill.gd")
const CaughtCoat = preload("res://scripts/views/novel/wheelkeepers_caught_coat.gd")

var actor: Node3D
var driver: AnimationDriver
var mark: ActorMark
var relay: RemoteTransform3D
var alias_area: Node3D
var mill_escort_body := false
var alias_rest_offset := Vector3.ZERO
var alias_relay: RemoteTransform3D
var alias_injury: Injury
var revealed_resident := false
var visual_process_mode := -1
var pose: Pose
var temporary := false
var prior_transform := Transform3D.IDENTITY
var prior_clock := {}
var hidden: Array[Node3D] = []
var interrupted := false
var id := ""
var last_foot := Vector3.INF
var bearer_yaw_offset := 0.0

static func resident(zone: Node3D, identity: String) -> Node3D:
	var person := Cast.registered_actor(zone, identity)
	if person == null:
		person = zone.get_node_or_null(NodePath(identity)) as Area
	return person

## Promote the source pack once, including an in-flight cache-only preload.
## The shared pack manager owns mounting, retries and other consumers.
static func request_missing_actor(game: Node, role: String, path: String, requested: Dictionary) -> void:
	var packs = game.get("runtime_packs")
	if packs == null or path.is_empty(): return
	var pack_id: String = packs.actor_pack(role)
	if requested.has(pack_id) or not path in packs.get_pack(pack_id).get("contents", []): return
	requested[pack_id] = true
	packs.request_pack(pack_id, 20)

func take(game: Node, parent: Node3D, point: ActorMark, identity: String, role: String, requested: Dictionary = {}, allow_hidden_resident: bool = false) -> bool:
	id = identity
	mark = point
	actor = resident(game.zone_root, id)
	if actor != null:
		if actor.is_queued_for_deletion() or Presence.has_protected_owner(actor):
			return false
		# A saga interaction can register the identity while its body lives in a
		# different branch. Borrow the same person that ordinary dialogue uses.
		var body_id := int(game.player.read_presentation_tag(actor, &"saga_actor_instance", 0))
		if body_id != 0:
			if not actor.is_visible_in_tree() or not is_instance_id_valid(body_id): return false
			var body := instance_from_id(body_id) as Node3D
			if body == null or not game.zone_root.is_ancestor_of(body) or body.is_queued_for_deletion() or Presence.has_protected_owner(body): return false
			mill_escort_body = game.player.read_presentation_tag(body, &"locomotion_owner", "") == "mill_escort"
			if escort_has_priority(game): return false
			alias_area = actor
			alias_rest_offset = body.to_local(alias_area.global_position)
			actor = body
		if not actor.is_visible_in_tree():
			var ancestor := actor.get_parent_node_3d()
			if not allow_hidden_resident or actor.visible or (ancestor != null and not ancestor.is_visible_in_tree()): return false
			if not str(game.player.read_presentation_tag(actor, &"locomotion_owner", "")).is_empty(): return false
			revealed_resident = true
		driver = actor.find_child("CharacterAnimationDriver", true, false) as AnimationDriver
	else:
		# Prepared native packs may mount after the beat is reconstructed.
		var path: String = game.asset_helper.role_resource_path(role, true)
		if path.is_empty() or not ResourceLoader.exists(path):
			request_missing_actor(game, role, path, requested)
			return false
		var visual: Node3D = game.asset_helper.spawn_visual_role(role, "characters")
		if visual == null: return false
		temporary = true
		var body := Area.new()
		body.setup(id, "presentation", "")
		body.name = "FieldActor_" + id
		body.collision_layer = 0
		body.collision_mask = 0
		body.input_ray_pickable = false
		body.set_interaction_enabled(false)
		body.visible = false
		parent.add_child(body)
		body.global_position = point.global_position
		body.add_child(visual)
		actor = body
		Presentation.apply_npc(body, id if Cast.canonical_identity(id) != "" else role, false)
		if game._configure_npc_animation(visual, id):
			driver = visual.get_node_or_null("CharacterAnimationDriver") as AnimationDriver
	if not is_instance_valid(driver) or not driver.is_valid() or driver.dead or driver.story_dialogue_active or driver.has_active_action():
		_discard_temporary()
		return false
	if not Presence.claim(actor, "work", get_instance_id()):
		_discard_temporary()
		return false
	if alias_area != null:
		if not Presence.claim(alias_area, "work", get_instance_id()):
			Presence.release(actor, "work", get_instance_id())
			return false
		game.player.write_presentation_tag(alias_area, &"cast_work_cancel", _yield_to_dialogue)
	game.player.write_presentation_tag(actor, &"cast_work_cancel", _yield_to_dialogue)
	prior_transform = actor.transform
	prior_clock = driver.capture_clock()
	driver.set_distance_suspended(false)
	driver.set_external_tick(false)
	if revealed_resident and actor.process_mode == Node.PROCESS_MODE_DISABLED:
		# The shift owns the interaction. Wake only the animated character.
		visual_process_mode = driver.character_root.process_mode
		driver.character_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	if temporary or revealed_resident: actor.show()
	if alias_area != null and id == "blacksmith_tor" and driver.novel_injury == &"" and not driver.has_node("NovelCastInjury"):
		alias_injury = Injury.new()
		driver.add_child(alias_injury)
		alias_injury.setup(driver, game.story_state, Injury.FLAGS[id])
	# Transform the actor only while this marker owns it. Its original parent,
	# interaction registration and capsule remain in place throughout.
	var facing: Vector3 = driver.get_visible_forward()
	var wanted := -point.global_basis.z.slide(Vector3.UP).normalized()
	var yaw := facing.signed_angle_to(wanted, Vector3.UP) if not facing.is_zero_approx() else 0.0
	var basis := Basis(Vector3.UP, yaw) * actor.global_basis.orthonormalized()
	bearer_yaw_offset = wanted.signed_angle_to(-basis.z.slide(Vector3.UP).normalized(), Vector3.UP)
	relay = RemoteTransform3D.new()
	point.add_child(relay)
	relay.global_basis = basis
	relay.update_scale = false
	relay.remote_path = relay.get_path_to(actor)
	actor.global_transform = Transform3D(basis.scaled_local(actor.global_basis.get_scale()), point.global_position)
	if alias_area != null:
		alias_relay = RemoteTransform3D.new()
		actor.add_child(alias_relay)
		alias_relay.update_rotation = false
		alias_relay.update_scale = false
		alias_relay.remote_path = alias_relay.get_path_to(alias_area)
		alias_area.global_position = actor.global_position
	match point.support:
		"mill_keeper", "mill_belt": pose = CaughtCoat.new()
		"mill_square", "mill_timber": pose = MeasuringSill.new()
		_: pose = Pose.new()
	pose.name = "FieldContactPose"
	driver.skeleton.add_child(pose)
	pose.bind(point, driver)
	for label in ["OccupationEquipment", "SupportedStaffEquipment", "InteractionWorldLabel"]:
		var item := actor.find_child(label, true, false) as Node3D
		if item != null and item.visible:
			hidden.append(item)
			item.hide()
	return true

func escort_has_priority(game: Node) -> bool:
	if not mill_escort_body: return false
	var state: Node = game.story_state
	if state.get_flag("mill_escort_started", false) == true: return true
	if state.get_flag("mill_workers_rescued", false) != true or state.get_flag("ashwing_defeated", false) == true: return false
	# The idle gallery is visible across this small sector. It can borrow Tor
	# from the yard when Kael attends his work, then release him back there.
	if id != "blacksmith_tor": return true
	var activities := game.zone_root.get_node_or_null("StoryActivities") as Node
	if activities == null or activities.get_node_or_null("CinematicDirection") != null: return true
	var novel := activities.get_node_or_null("NovelScenes")
	if novel == null: return true
	var film := novel.get_node_or_null("CinematicDirection")
	if film != null: return film.scene_id != "tor_wrist"
	if novel.pending.get("key", "") == "tor_wrist" or novel.menu.get("key", "") == "tor_wrist": return false
	var station := game.active_interactable as Area
	return not is_instance_valid(station) or not station.is_visible_in_tree() or not str(station.interaction_id).begins_with("novel_tor_wrist_")

func has_protected_subject() -> bool:
	return (is_instance_valid(actor) and Presence.has_protected_owner(actor)) or (is_instance_valid(alias_area) and Presence.has_protected_owner(alias_area))

func _yield_to_dialogue() -> void:
	# A higher-priority owner can use this person at the spot where Kael spoke.
	interrupted = true
	detach()

func follow_bearer(floor_y: float, delta: float) -> void:
	if not is_instance_valid(relay) or not is_instance_valid(actor) or delta <= 0.0: return
	var floor_point := mark.global_position
	floor_point.y = floor_y
	var forward := -mark.global_basis.z.slide(Vector3.UP).normalized()
	if not forward.is_zero_approx():
		relay.global_basis = Basis(Vector3.UP, bearer_yaw_offset) * Basis.looking_at(forward, Vector3.UP)
	relay.global_position = floor_point
	var velocity := (floor_point - last_foot) / delta if last_foot.is_finite() else Vector3.ZERO
	velocity.y = 0.0
	driver.set_locomotion_motion(velocity.limit_length(4.0), true)
	last_foot = floor_point

func detach() -> void:
	if is_instance_valid(alias_relay):
		alias_relay.remote_path = NodePath()
		alias_relay.free()
	if is_instance_valid(alias_injury):
		alias_injury.free()
		if is_instance_valid(driver):
			driver.novel_injury = &""
			Injury.TorPerformance.sync(driver, false)
	if is_instance_valid(relay):
		relay.remote_path = NodePath()
		relay.free()
	if is_instance_valid(pose):
		pose.active = false
		pose.free()
	if is_instance_valid(alias_area): Presence.release(alias_area, "work", get_instance_id())
	if not is_instance_valid(actor): return
	Presence.release(actor, "work", get_instance_id())
	for item in hidden:
		if is_instance_valid(item): item.show()
	hidden.clear()
	if is_instance_valid(driver) and not prior_clock.is_empty():
		if visual_process_mode >= 0 and is_instance_valid(driver.character_root):
			driver.character_root.process_mode = visual_process_mode
		driver.restore_clock(prior_clock)
		prior_clock.clear()

func release() -> void:
	detach()
	if is_instance_valid(actor):
		if temporary:
			_discard_temporary()
		elif not actor.is_queued_for_deletion() and not has_protected_subject() and (not is_instance_valid(driver) or not driver.dead):
			actor.transform = prior_transform
			if revealed_resident: actor.hide()
			if is_instance_valid(alias_area) and alias_area.is_inside_tree() and actor.is_inside_tree():
				alias_area.global_position = actor.to_global(alias_rest_offset)
	actor = null

func _discard_temporary() -> void:
	if temporary and is_instance_valid(actor):
		actor.hide()
		actor.queue_free()
	actor = null
