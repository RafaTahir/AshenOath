extends RefCounted

## The village awareness tick finds a carried object. The ordinary face timer
## can follow it for one glance without claiming attention from a conversation.
const RANGE := 4.8
const NORTH_LANE := Rect2(-10.1, 4.8, 8.6, 8.8)
const SIV := ^"GreyfenGateHandcart/SivAndTheSecondPail/SivThroughTheGate"
const Injury = preload("res://scripts/views/novel_rook_performance.gd")

var next_scan := 0
var next_glance := 0
var until := 0
var noticed := {}
var life: Node
var entry: Dictionary
var cargo: MeshInstance3D
var carrier_node: Node3D
var local_mark := Vector3.ZERO
var clear_at := Vector3.ZERO

func notice(village: Node, resident: Dictionary) -> void:
	life = village
	entry = resident
	var now := Time.get_ticks_msec()
	if now < until and _shown(cargo) and is_instance_valid(carrier_node):
		var position := cargo.to_global(local_mark)
		if _available() and _in_front(position) and _clear(position, carrier_node):
			clear_at = position
		else:
			cargo = null
		return
	if now < next_scan:
		return
	next_scan = now + 650
	if not _available():
		cargo = null
		return
	for id: int in noticed.keys():
		if now - int(noticed[id]) > 2200:
			noticed.erase(id)
	var player: Node3D = life.player
	if bool(life.host.story_state.get_flag("cart_sack_carried", false)):
		_consider(player.get_node_or_null(^"StoryWorkBundle") as MeshInstance3D, player, now)
	for other: Dictionary in life._crowd_index.nearby(entry.node.global_position, RANGE):
		var driver: Node = other.get("driver")
		if other.node == entry.node or not is_instance_valid(driver):
			continue
		var hands: Node = driver.life_modifier
		if not is_instance_valid(hands) or hands.carried_activity != "carry" or hands.tool_kind not in ["bread", "supply"]:
			continue
		var tool: Node3D = hands.tool
		if not is_instance_valid(tool) or not tool.get_meta("life_generated_activity_tool", false) or tool.get_child_count() == 0:
			continue
		var grip := tool.get_child(0)
		if grip.get_child_count() > 0:
			_consider(grip.get_child(0) as MeshInstance3D, other.node, now)
	var siv := life.host.zone_root.get_node_or_null(SIV) as MeshInstance3D
	if is_instance_valid(siv) and siv.mesh != null and siv.mesh.has_meta("left_grip"):
		# The fuller pail's meniscus lies just below its wooden rim in Siv's mesh.
		var hand: Vector3 = siv.mesh.get_meta("left_grip")
		_consider(siv, siv, now, hand + Vector3.DOWN * 0.151)

func _consider(mesh: MeshInstance3D, carrier: Node3D, now: int, mark := Vector3.INF) -> void:
	if not _shown(mesh):
		return
	if not mark.is_finite():
		mark = mesh.get_aabb().get_center()
	var target := mesh.to_global(mark)
	if not _in_front(target):
		return
	var id := mesh.get_instance_id()
	if noticed.has(id):
		noticed[id] = now
		return
	if now < next_glance or not _clear(target, carrier):
		return
	cargo = mesh
	carrier_node = carrier
	local_mark = mark
	clear_at = target
	noticed[id] = now
	until = now + 1400
	next_glance = now + 3100

func point() -> Vector3:
	if Time.get_ticks_msec() < until and _shown(cargo) and _available():
		var target := cargo.to_global(local_mark)
		# A carrier can turn a corner between the two physics samples.
		if target.distance_squared_to(clear_at) < 2.56 and _in_front(target):
			return target
	cargo = null
	return Vector3.INF

func _available() -> bool:
	if not is_instance_valid(life) or not is_instance_valid(life.host) or not is_instance_valid(life.player):
		return false
	var game: Node = life.host
	var rook: Node3D = entry.node
	var face: Node = entry.face
	var driver: Node = entry.driver
	if game.current_zone_id != "greyfen" or game.zone_transition_pending or not is_instance_valid(game.zone_root) or not is_instance_valid(rook) or not rook.is_visible_in_tree():
		return false
	if not game.zone_root.is_ancestor_of(rook) or not life.player.can_control or not is_instance_valid(game.input_router) or not game.input_router.is_gameplay_context():
		return false
	var position: Vector3 = game.zone_root.to_local(rook.global_position)
	if not NORTH_LANE.has_point(Vector2(position.x, position.z)):
		return false
	var preferences: Node = game.input_router.settings_manager
	if is_instance_valid(preferences) and bool(preferences.settings.get("reduced_motion", false)):
		return false
	if not is_instance_valid(face) or not face.face_on_screen or not face.face_pose_eligible or face.conversation_active or face.attention_mode not in ["auto", "actor"]:
		return false
	if face.attention_mode == "actor" and face.focus_target != life.player:
		return false
	if not is_instance_valid(face.head_modifier) or not face.head_modifier.has_living_face() or face.head_modifier.gesture_time > 0.0:
		return false
	if not is_instance_valid(driver) or driver.dead or driver.story_dialogue_active or driver.has_active_action() or Injury.injured(entry):
		return false
	if life.Presence.protected(rook) or rook.has_meta("cast_social_owner") or str(rook.get_meta("locomotion_owner", "")) not in ["", "greyfen_life"]:
		return false
	return not entry.get("activity_active", false) and not entry.get("reaction_active", false) and float(entry.get("social_time", 0.0)) <= 0.0 and float(entry.get("greeting_remaining", 0.0)) <= 0.0

func _in_front(target: Vector3) -> bool:
	var difference: Vector3 = target - entry.node.global_position
	difference.y = 0.0
	return difference.length_squared() < RANGE * RANGE and entry.driver.get_visible_forward().dot(difference.normalized()) > 0.4

func _clear(target: Vector3, carrier: Node3D) -> bool:
	var face: Node = entry.face.head_modifier
	var rig := face.get_parent() as Skeleton3D
	var left: int = face.facial_bones["Eye_L"]
	var right: int = face.facial_bones["Eye_R"]
	var eyes := rig.to_global(rig.get_bone_global_pose(left).origin.lerp(rig.get_bone_global_pose(right).origin, 0.5))
	var ray := PhysicsRayQueryParameters3D.create(eyes, target, 1)
	if entry.node is CollisionObject3D:
		ray.exclude = [entry.node.get_rid()]
	var hit := rig.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or (hit.collider is Node and (hit.collider == carrier or carrier.is_ancestor_of(hit.collider)))

static func _shown(mesh: MeshInstance3D) -> bool:
	return is_instance_valid(mesh) and not mesh.is_queued_for_deletion() and mesh.mesh != null and mesh.is_visible_in_tree() and mesh.layers != 0 and mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
