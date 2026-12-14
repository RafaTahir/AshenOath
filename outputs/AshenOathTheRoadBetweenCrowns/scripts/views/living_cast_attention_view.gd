extends RefCounted
var _life: Node
func _init(life: Node) -> void:
	_life = life
func _begin_scene_attention(entry: Dictionary, raw: Variant) -> void:
	entry.erase("scene_attention")
	if not raw is Dictionary: return
	var mode: Variant = str(raw.get("mode", "actor"))
	var seconds: Variant = clampf(float(raw.get("seconds", 1.0)),0.0,2.0)
	if not is_finite(seconds) or seconds <= 0.0: return
	if mode == "neutral":
		entry.scene_attention = {"mode":"neutral","remaining":seconds}
		return
	if mode != "point": return
	var target: Variant = Vector3.INF
	var offset: Variant = raw.get("offset")
	if offset is Array and offset.size() == 3:
		var point: Variant = Vector3(float(offset[0]),float(offset[1]),float(offset[2]))
		if point.is_finite() and point.length() <= 6.0:
			target = entry.node.to_global(point)
	elif str(raw.get("anchor", "")) != "":
		var nearest: Variant = 36.0
		for anchor: Node3D in _life.host.zone_root.find_children("LifeAttention_*", "Marker3D", true, false):
			if str(_life.read_tag(anchor, "attention_anchor", "")) != str(raw.anchor) or not bool(_life.read_tag(anchor, "geometry_verified", false)): continue
			var distance: float = entry.node.global_position.distance_squared_to(anchor.global_position)
			if distance < nearest:
				nearest = distance
				target = anchor.global_position
	if target.is_finite(): entry.scene_attention = {"mode":"point","point":target,"remaining":seconds}

func _apply_scene_attention(entry: Dictionary, focus: Node3D, delta: float) -> void:
	if not is_instance_valid(entry.get("face")): return
	var intent: Dictionary = entry.get("scene_attention", {})
	if intent.is_empty() or float(intent.get("remaining",0.0)) <= 0.0:
		entry.face.set_focus_target(focus)
		entry.erase("scene_attention")
		return
	intent.remaining = maxf(0.0,float(intent.remaining)-delta)
	entry.face.set_attention(str(intent.mode), null, intent.get("point",Vector3.ZERO))

func _story_workstation_valid(record: Dictionary) -> bool:
	var station: Dictionary = record.get("workstation", {})
	if station.is_empty(): return true
	var node: Node3D = station.node_ref.get_ref()
	var prop: Node3D = station.prop_ref.get_ref()
	if not is_instance_valid(node) or not is_instance_valid(prop) or not prop.is_visible_in_tree() or not _life.host.zone_root.is_ancestor_of(node): return false
	if str(_life.read_tag(node, "work_identity", "")) != str(station.identity) or not bool(_life.read_tag(prop, "grip_geometry_verified", false)): return false
	var bound: WeakRef = _life.read_tag(node, "task_prop") if node.has_meta("task_prop") else null
	if bound == null or bound.get_ref() != prop or _life.station_actor(str(station.reservation)) != record.entry.node: return false
	var stand: Variant = node.get_node_or_null("WorkStand") as Marker3D
	var contact: Variant = node.get_node_or_null("WorkContact") as Marker3D
	return stand != null and contact != null and stand.global_position.is_equal_approx(station.stand) and contact.global_position.is_equal_approx(station.point)

func _release_story_workstation(record: Dictionary) -> void:
	var station: Dictionary = record.get("workstation", {})
	if not station.is_empty() and _life.station_actor(str(station.reservation)) == record.entry.node:
		_life.release_station(str(station.reservation))

func _story_workstation_aligned(record: Dictionary) -> bool:
	var station: Dictionary = record.get("workstation", {})
	if station.is_empty(): return false
	var actor: Node3D = record.entry.node
	if actor.global_position.distance_to(station.stand) > 0.035: return false
	var facing: Vector3 = station.point - actor.global_position
	facing.y = 0.0
	return facing.length_squared() > 0.0001 and absf(wrapf(_life._wanted_yaw(actor,facing) - actor.rotation.y, -PI, PI)) <= 0.01

func _story_workstation_action(record: Dictionary) -> bool:
	var driver: Node = record.entry.driver
	return not record.get("workstation", {}).is_empty() and is_instance_valid(driver) and bool(driver.action_active) and str(driver.current_state) == "story_settle_ledger"

func _world_walk_to(entry: Dictionary, target: Vector3, delta: float, arrival_radius: float = 0.2) -> bool:
	var offset: Vector3 = target - entry.node.global_position
	offset.y = 0
	if offset.length() <= arrival_radius + 0.005 and float(entry.motion_speed) < 0.12:
		entry.route = []
		entry.motion_speed = 0.0
		_life._set_motion(entry, 0.0)
		return true
	if entry.route.is_empty():
		if _life.model.milliseconds() < int(entry.get("world_route_due", 0)): return false
		entry.world_route_due = _life.model.milliseconds() + 750
		entry.route = _life.spatial_service.build_route(entry.node.global_position, target, 0.72) if _life.spatial_service != null else []
		entry.route_index = 1 if entry.route.size() > 1 else 0
	if entry.route.is_empty(): return false
	var point: Vector3 = entry.route[int(entry.route_index)]
	offset = point - entry.node.global_position
	offset.y = 0
	var final_point: bool = int(entry.route_index) + 1 >= entry.route.size()
	if not final_point and offset.length() < 0.2:
		entry.route_index = int(entry.route_index) + 1
		return false
	_life._walk_scripted_step(entry, point, 0.7, 0.5, arrival_radius if final_point else 0.0, delta)
	return false
