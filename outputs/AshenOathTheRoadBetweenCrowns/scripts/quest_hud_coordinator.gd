class_name QuestHudCoordinator
extends RefCounted

const FirstLoad = preload("res://scripts/models/lantern_first_load.gd")
const SectorManifest = preload("res://scripts/world_sector_manifest.gd")
const RouteDistance = preload("res://scripts/core/route_distance.gd")
const RouteCatalog = preload("res://scripts/story_route_catalog.gd")
const BridgeContract = preload("res://scripts/bridge_surface_contract.gd")

var presentation: Node
var quests: Node
var story_state: Node
var dirty := true
var cache_valid := false
var last_position := Vector3.ZERO
var last_zone := ""
var last_signature := ""
var _dial_geometry_key := ""
var _dial_geometry: Dictionary = {}
var _route_steps: Dictionary = {}
var _shift_target := ""
var _shift_root_id := 0
var _shift_refresh_at := 0
var _shift_hours := ""

func reset_navigation_dial(hud: Node) -> void:
	_dial_geometry_key = ""
	_dial_geometry.clear()
	if is_instance_valid(hud) and hud.has_method("set_world_navigation"):
		hud.call("set_world_navigation", {})

func update_navigation_dial(hud: Node, player: Node3D, zone_id: String, candidates: Array, spatial_source: Node, zone_root: Node3D = null, game: Node = null) -> void:
	if not is_instance_valid(hud) or not hud.has_method("set_world_navigation"):
		return
	if not is_instance_valid(player) or not player.is_inside_tree() or zone_id == "":
		reset_navigation_dial(hud)
		return
	var local_position: Vector3 = zone_root.to_local(player.global_position) if is_instance_valid(zone_root) else player.global_position
	var forward: Vector3 = -player.global_basis.z
	if is_instance_valid(zone_root):
		forward = zone_root.global_basis.inverse() * forward
	var snapshot: Dictionary = _navigation_dial_geometry(zone_id, spatial_source, zone_root).duplicate()
	snapshot["zone_id"] = zone_id
	snapshot["zone_label"] = RouteCatalog.zone_name(zone_id)
	snapshot["player_xz"] = Vector2(local_position.x, local_position.z)
	snapshot["player_forward"] = Vector2(forward.x, forward.z).normalized()
	snapshot["radius_m"] = 22.0
	var markers := _navigation_dial_markers(_view(), player, zone_id, candidates, zone_root)
	if is_instance_valid(game) and is_instance_valid(zone_root) and not game.zone_transition_pending and not game.zone_load_request_pending:
		_append_pinned_visit(markers, game, zone_root)
	snapshot["markers"] = markers
	hud.call("set_world_navigation", snapshot)

func _navigation_dial_geometry(zone_id: String, spatial_source: Node, zone_root: Node3D) -> Dictionary:
	if not is_instance_valid(spatial_source) or str(spatial_source.get("zone_id")) != zone_id:
		return {"bounds": Rect2(), "terrain": []}
	var half_extents: Vector2 = spatial_source.get("half_extents")
	var river_center: float = float(spatial_source.get("river_center"))
	var root_id: int = zone_root.get_instance_id() if is_instance_valid(zone_root) else 0
	var key: String = "%s:%d:%d:%s:%s:%d" % [zone_id, spatial_source.get_instance_id(), root_id, str(half_extents), str(river_center), int(spatial_source.get("data_revision"))]
	if key == _dial_geometry_key:
		return _dial_geometry
	var bridges: Dictionary = spatial_source.get("bridges")
	var exclusions: Array = spatial_source.get("exclusions")
	var corridors: Array = spatial_source.get("reserved_corridors")
	var bounds: Rect2 = Rect2(-half_extents, half_extents * 2.0)
	var terrain: Array[Dictionary] = []
	if half_extents.x > 0.0 and half_extents.y > 0.0:
		terrain.append({"kind": "ground", "points": _dial_rect_points(bounds)})
	# These IDs explicitly describe authored road approaches. Spawn cushions,
	# combat clearances and generic recovery corridors are not map roads.
	for raw_corridor: Variant in corridors:
		if not raw_corridor is Dictionary:
			continue
		if str(raw_corridor.get("id", "")) not in ["main_road", "spawn_to_wychwood", "long_road_approach", "vargan_boundary_approach"]:
			continue
		var road_center: Vector3 = raw_corridor.get("center", Vector3.ZERO)
		var road_half: Vector2 = raw_corridor.get("half_size", Vector2.ZERO)
		terrain.append({"kind": "road", "points": _dial_rect_points(Rect2(Vector2(road_center.x, road_center.z) - road_half, road_half * 2.0))})
	if river_center < 900.0:
		var river_half: float = float(BridgeContract.RIVER_HALF_SPAN)
		terrain.append({"kind": "water", "points": _dial_rect_points(Rect2(Vector2(-half_extents.x, river_center - river_half), Vector2(half_extents.x * 2.0, river_half * 2.0)))})
	for raw_bridge: Variant in bridges.values():
		if not raw_bridge is Dictionary:
			continue
		var bank_a: Vector3 = raw_bridge.get("bank_a", Vector3.ZERO)
		var bank_b: Vector3 = raw_bridge.get("bank_b", Vector3.ZERO)
		var bridge_center: Vector2 = Vector2((bank_a.x + bank_b.x) * 0.5, float(raw_bridge.get("center_z", (bank_a.z + bank_b.z) * 0.5)))
		var bridge_half: Vector2 = Vector2(float(raw_bridge.get("half_width", 0.0)), float(raw_bridge.get("half_length", absf(bank_a.z - bank_b.z) * 0.5)))
		terrain.append({"kind": "bridge", "points": _dial_rect_points(Rect2(bridge_center - bridge_half, bridge_half * 2.0))})
	for raw_exclusion: Variant in exclusions:
		if not raw_exclusion is Dictionary:
			continue
		var center: Vector3 = raw_exclusion.get("center", Vector3.ZERO)
		var half_size: Vector2 = raw_exclusion.get("half_size", Vector2.ZERO)
		terrain.append({"kind": "obstacle", "points": _dial_rect_points(Rect2(Vector2(center.x, center.z) - half_size, half_size * 2.0))})
	for edge: Dictionary in SectorManifest.connections(zone_id,story_state):
		terrain.append({"kind": "road", "points": SectorManifest.connector_polygon(edge)})
	# The dial moves over one published sector drawing. Roads and terrain
	# stay fixed until the spatial service supplies a different revision.
	for shape: Dictionary in terrain:
		var points: PackedVector2Array = shape.points
		if not points.is_empty():
			var envelope := Rect2(points[0], Vector2.ZERO)
			for point: Vector2 in points: envelope = envelope.expand(point)
			shape["bounds_xz"] = envelope
		shape.make_read_only()
	terrain.make_read_only()
	_dial_geometry_key = key
	_dial_geometry = {"bounds": bounds, "terrain": terrain, "spatial_revision": key}
	return _dial_geometry

func _dial_rect_points(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])

func _navigation_dial_markers(view: Dictionary, player: Node3D, zone_id: String, candidates: Array, zone_root: Node3D) -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	if str(view.get("zone_id", zone_id)) != zone_id:
		return markers
	var destination: String = str(view.get("destination_zone", ""))
	var selected: Node3D = null
	var narrative_target := ""
	var nearest: float = INF
	var kind: String = "objective"
	if destination == "" or destination == zone_id:
		if not bool(view.get("pinpoint", false)):
			return markers
		var target_ids: Array = view.get("target_ids", [])
		for candidate: Variant in candidates:
			if not _dial_candidate_eligible(candidate, zone_root): continue
			var id := str(candidate.get("interaction_id"))
			var target := "saga_nera" if id == "saga_maren" and "saga_nera" in target_ids and candidate.get("interaction_type") == "dialogue" else id
			if target not in target_ids: continue
			var distance: float = candidate.global_position.distance_squared_to(player.global_position)
			if distance < nearest:
				nearest = distance
				selected = candidate
				narrative_target = target
	else:
		kind = "passage"
		var local_position: Vector3 = zone_root.to_local(player.global_position) if is_instance_valid(zone_root) else player.global_position
		var connection := _physical_connection(zone_id, destination, local_position)
		if not connection.is_empty():
			markers.append({"id": "road_" + str(connection.target), "kind": kind,
				"position": _connector_waypoint(connection, local_position),
				"label": "Road to " + RouteCatalog.zone_name(str(connection.target))})
			return markers
		var best_steps: int = 999
		var available := SectorManifest.available_neighbors(zone_id, quests, story_state)
		for candidate: Variant in candidates:
			if not _dial_candidate_eligible(candidate, zone_root) or str(candidate.get("interaction_type")) != "zone":
				continue
			var target_zone: String = str(candidate.get("zone_target"))
			if target_zone == "" or target_zone not in available:
				continue
			var steps: int = _steps_from_exit(target_zone, destination, zone_id)
			var distance: float = candidate.global_position.distance_squared_to(player.global_position)
			if steps >= 0 and (steps < best_steps or (steps == best_steps and distance < nearest)):
				best_steps = steps
				nearest = distance
				selected = candidate
	if not is_instance_valid(selected):
		return markers
	var position: Vector3 = zone_root.to_local(selected.global_position) if is_instance_valid(zone_root) else selected.global_position
	markers.append({"id": str(selected.get("interaction_id")), "target_id": narrative_target, "kind": kind, "position": Vector2(position.x, position.z), "label": str(selected.call("get_context_prompt"))})
	return markers

func _append_pinned_visit(markers: Array[Dictionary], game: Node, root: Node3D) -> void:
	var layer := root.get_node_or_null("StoryActivities/NovelScenes")
	if layer == null or layer.refresh_queued: return
	var entry: Dictionary = layer.pinned_entry
	if entry.is_empty(): return
	var zone := str(game.current_zone_id)
	var view := {"destination_zone":entry.destination_zone, "pinpoint":true, "target_ids":entry.target_ids}
	var visits := _navigation_dial_markers(view, game.player, zone, game.interaction_area_cache, root)
	var subject := ""
	if visits.is_empty():
		if zone != entry.destination_zone or zone not in ["hearthward", "lantern_reach"] or entry.target_ids.size() != 1: return
		if game.day_night == null or game.day_night.time_locked: return
		var target := str(entry.target_ids[0])
		var now := Time.get_ticks_msec()
		if _shift_target != target or _shift_root_id != root.get_instance_id() or now >= _shift_refresh_at:
			_shift_target = target
			_shift_root_id = root.get_instance_id()
			_shift_refresh_at = now + 1000
			_shift_hours = _visit_shift_hours(game, target)
		if _shift_hours.is_empty(): return
		visits = _shelter_markers(game, zone, root)
		if visits.is_empty(): return
		subject = "Shelter bench · " + _shift_hours
	else:
		subject = str(entry.target_labels.get(visits[0].get("target_id", visits[0].id), entry.action)) if zone == entry.destination_zone else str(visits[0].label).trim_suffix(".")
	var visit := visits[0]
	var label := "%s · %s" % [entry.title, subject]
	for marker: Dictionary in markers:
		if marker.id == visit.id:
			marker["also_pinned"] = true
			marker["pinned_label"] = label
			return
	visit["pinned"] = true
	visit["label"] = label
	markers.append(visit)

func _dial_candidate_eligible(candidate: Variant, zone_root: Node3D) -> bool:
	if not _eligible(candidate):
		return false
	if (bool(candidate.get_meta("seamless_exterior_gate", false)) and not bool(candidate.get_meta("interactive_road_entrance", false))) or str(candidate.get("interaction_type")) == "blocked_zone":
		return false
	return not is_instance_valid(zone_root) or zone_root.is_ancestor_of(candidate)

## A journal bearing is a reading of the live dial at the player's feet.
## It does not change the tracked objective.
func bearing_to_journal_entry(game: Node, entry: Dictionary) -> String:
	if not is_instance_valid(game) or not is_instance_valid(game.player) or not is_instance_valid(game.zone_root):
		return ""
	var zone := str(game.current_zone_id)
	var destination := str(entry.get("destination_zone", ""))
	var target_id := str(entry.get("target_id", ""))
	var targets: Array = entry.get("target_ids", [])
	if targets.is_empty() and not target_id.is_empty(): targets = [target_id]
	if targets.is_empty() or destination.is_empty() or game.zone_transition_pending or game.zone_load_request_pending:
		return ""
	var root: Node3D = game.zone_root
	var view := {"destination_zone": destination, "target_ids": targets, "pinpoint": true}
	var markers := _navigation_dial_markers(view, game.player, zone, game.interaction_area_cache, root)
	if markers.is_empty(): return off_shift_bearing(game, entry)
	var point: Vector2 = markers[0].position
	var local := root.to_local(game.player.global_position)
	var here := Vector2(local.x, local.z)
	if destination != zone:
		return "%s. %s" % [str(markers[0].label).trim_suffix("."), _bearing_sentence("The next passage", point - here)]
	var names: Dictionary = entry.get("target_labels", {})
	var target := str(names.get(markers[0].get("target_id", markers[0].id), entry.get("target_label", "The destination")))
	if zone == FirstLoad.ZONE and entry.get("id", "") == FirstLoad.ENTRY:
		var approach := FirstLoad.footway_approach(str(markers[0].id), local)
		if not approach.is_empty():
			var offset: Vector2 = approach.point - here
			var footway_step := "Follow the service footway to the %s bank." % approach.direction
			return footway_step if offset.length() < 2.0 else _bearing_sentence("The service footway", offset) + " " + footway_step
	var spatial = game.spatial_service
	var there := Vector3(point.x, local.y, point.y)
	if is_instance_valid(spatial) and spatial.zone_id == zone and spatial.bank_for(local) != spatial.bank_for(there):
		var bridge: Dictionary = spatial.nearest_bridge(local, there)
		if bridge.is_empty(): return target + " is on the opposite bank."
		var north_bank: bool = spatial.bank_for(there) < 0
		var crossing := "Cross to the %s bank." % ("north" if north_bank else "south")
		var landing: Vector3 = bridge.bank_a if spatial.bank_for(bridge.bank_a) == spatial.bank_for(local) else bridge.bank_b
		var to_landing := Vector2(landing.x, landing.z) - here
		if spatial.is_on_bridge(local) or to_landing.length() < 2.0:
			return crossing
		return _bearing_sentence("The bridge", to_landing) + " " + crossing
	return _bearing_sentence(target, point - here)

func off_shift_bearing(game: Node, entry: Dictionary) -> String:
	var zone := str(game.current_zone_id)
	if zone not in ["hearthward", "lantern_reach"] or entry.get("destination_zone", "") != zone: return ""
	var targets: Array = entry.get("target_ids", [])
	if targets.size() != 1 or not is_instance_valid(game.player) or not is_instance_valid(game.zone_root): return ""
	var hours := _visit_shift_hours(game, str(targets[0]))
	if hours.is_empty() or game.day_night.time_locked: return hours
	var root := game.zone_root as Node3D
	var benches := _shelter_markers(game, zone, root)
	if benches.is_empty(): return hours
	var local := root.to_local(game.player.global_position)
	var to_bench: Vector2 = benches[0].position - Vector2(local.x, local.z)
	return hours + " " + _bearing_sentence("The shelter bench where you can wait", to_bench)

func _shelter_markers(game: Node, zone: String, root: Node3D) -> Array[Dictionary]:
	var rest_id := "rest_hearthward" if zone == "hearthward" else "rest_lantern"
	var view := {"destination_zone":zone, "target_ids":[rest_id], "pinpoint":true}
	return _navigation_dial_markers(view, game.player, zone, game.interaction_area_cache, root)

func _visit_shift_hours(game: Node, target: String) -> String:
	var shifts = load("res://scripts/views/novel/community_conversation.gd")
	if shifts == null: return ""
	var next: Dictionary = shifts.next_visit_shift(game, target)
	return str(next.get("hours", ""))

static func _bearing_sentence(subject: String, offset: Vector2) -> String:
	if offset.length() < 2.0:
		return subject + " is within a few steps."
	var directions := ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"]
	var octant := posmod(roundi(atan2(offset.x, -offset.y) / (PI / 4.0)), 8)
	return "%s is about %d m %s of you." % [subject, roundi(offset.length()), directions[octant]]

func configure(view_source: Node, quest_manager: Node, state: Node = null) -> void:
	for source: Node in [quests, story_state]:
		if is_instance_valid(source) and source.has_signal("changed") and source.is_connected("changed", _forget_routes):
			source.disconnect("changed", _forget_routes)
	presentation = view_source
	quests = quest_manager
	story_state = state
	_forget_routes()
	for source: Node in [quests, story_state]:
		if is_instance_valid(source) and source.has_signal("changed") and not source.is_connected("changed", _forget_routes):
			source.connect("changed", _forget_routes)

func _forget_routes() -> void:
	_route_steps.clear()
	_shift_refresh_at = 0

## Only sector-to-sector distances survive a HUD tick. Gate eligibility, the
## player's position and the nearest actual entrance are read from the world.
func _steps_from_exit(neighbor: String, destination: String, current: String) -> int:
	var key := current + "|" + neighbor + "|" + destination
	if not _route_steps.has(key):
		_route_steps[key] = RouteDistance.steps_to(neighbor, destination, current, quests, story_state)
	return int(_route_steps[key])

func _physical_connection(zone_id: String, destination: String, position: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_steps := 999
	var nearest := INF
	for edge: Dictionary in SectorManifest.connections(zone_id,story_state):
		if not SectorManifest.edge_available(edge, quests, story_state):
			continue
		var steps := _steps_from_exit(str(edge.target), destination, zone_id)
		if steps < 0:
			continue
		var distance := position.distance_squared_to(SectorManifest.connector_points(edge)[0])
		if steps < best_steps or (steps == best_steps and distance < nearest):
			best = edge
			best_steps = steps
			nearest = distance
	return best

func _connector_waypoint(edge: Dictionary, position: Vector3) -> Vector2:
	var points := SectorManifest.connector_points(edge)
	var player := Vector2(position.x, position.z)
	if not Geometry2D.is_point_in_polygon(player, SectorManifest.connector_polygon(edge, 0.4)):
		return Vector2(points[0].x, points[0].z)
	var closest_segment := 0
	var distance := INF
	for index in range(points.size() - 1):
		var a := Vector2(points[index].x, points[index].z)
		var b := Vector2(points[index + 1].x, points[index + 1].z)
		var candidate := player.distance_squared_to(Geometry2D.get_closest_point_to_segment(player, a, b))
		if candidate < distance:
			distance = candidate
			closest_segment = index
	var next := closest_segment + 1
	if next < points.size() - 1 and player.distance_to(Vector2(points[next].x, points[next].z)) < 0.8:
		next += 1
	return Vector2(points[next].x, points[next].z)

func refresh_tracker(hud: Node, refresh_presentation: Callable) -> void:
	dirty = true
	var view := _view()
	var text := "No objective in this area."
	if refresh_presentation.is_valid():
		text = str(refresh_presentation.call())
	elif not view.is_empty():
		text = str(view.get("tracker_text", text))
	elif quests != null:
		text = str(quests.get_tracker_text())
	hud.set_tracker(text)

func show_guidance(hud: Node, seconds: float) -> void:
	if hud == null or presentation == null or not presentation.has_method("get_objective_view_model"):
		return
	var guidance := str(_view().get("contextual_text", "")).strip_edges()
	if guidance != "" and not str(hud.tracker_label.text).contains(guidance):
		hud.set_guidance_hint(guidance, seconds)

func update_compass(hud: Node, player: Node3D, zone_id: String, candidates: Array, zone_label: String) -> void:
	if hud == null or player == null:
		return
	var model := build_navigation_model(player, zone_id, candidates)
	if str(model.get("primary", "")) == "":
		model["primary"] = zone_label
	if hud.has_method("set_navigation_model"):
		hud.set_navigation_model(model)
	else:
		var text: String = str(model.get("primary", zone_label))
		var distance: int = int(model.get("distance_m", -1))
		hud.set_compass(text if distance < 0 else "%s | %dm" % [text, distance])
	dirty = false
	cache_valid = true
	last_position = player.global_position
	last_zone = zone_id
	last_signature = state_signature()

func build_navigation_model(player: Node3D, zone_id: String, candidates: Array) -> Dictionary:
	var view := _view()
	var destination: String = str(view.get("destination_zone", ""))
	var scope: String = str(view.get("guidance_scope", "exploration"))
	var distant: bool = destination != "" and destination != zone_id
	var primary: String = str(view.get("zone_name", RouteCatalog.zone_name(zone_id)))
	var action: String = str(view.get("tracker_action", view.get("next_action", "")))
	if action == "":
		action = str(view.get("objective_text", "Explore the road and revisit known promises"))
	var route_hint: String = str(view.get("route_hint", ""))
	var destination_name := str(view.get("destination_name", RouteCatalog.zone_name(destination))) if distant else ""
	var route_short := destination_name
	var next_zone := ""
	if distant:
		# The homecoming has a direct authored handoff from the ending screen.
		# Do not turn it into a request to retrace the castle's interiors.
		if scope != "aftermath":
			var position := player.global_position if is_instance_valid(player) else Vector3.ZERO
			var exit_info := _next_exit_guidance(zone_id, destination, candidates, position)
			route_hint = str(exit_info.get("hint", route_hint))
			route_short = str(exit_info.get("short", route_short))
			next_zone = str(exit_info.get("next_zone", ""))
		if scope != "aftermath":
			scope = "destination"
	var nearby_work: Array[Dictionary] = []
	for raw_work in view.get("nearby_work", []):
		if raw_work is Dictionary and str(raw_work.get("destination_zone", "")) == zone_id:
			nearby_work.append(raw_work.duplicate(true))
			if nearby_work.size() >= 2:
				break
	return {
		"category":str(view.get("category","")), "primary":primary, "action":action, "scope":scope, "quest_title":str(view.get("quest_title", "")),
		"destination": destination_name, "destination_zone":destination, "next_zone": next_zone,
		"landmark": str(SectorManifest.road_landmark(zone_id, next_zone).get("name", "")) if next_zone != "" else "",
		"distance_m":-1 if distant else objective_distance(view, player, candidates),
		"route_hint":route_hint, "route_short":route_short, "purpose":str(view.get("purpose", "")),
		"nearby_work":nearby_work
	}

func needs_refresh(player: Node3D, zone_id: String) -> bool:
	if dirty or not cache_valid or player == null:
		return true
	if zone_id != last_zone or state_signature() != last_signature:
		return true
	return player.global_position.distance_squared_to(last_position) >= 0.0625

func state_signature() -> String:
	if presentation != null and presentation.has_method("get_objective_view_model"):
		var view := _view()
		return "%s|%s|%s|%s|%s|%s|%s" % [str(view.get("quest_id", "")), str(view.get("objective_id", "")), str(view.get("tracker_text", "")), str(view.get("next_action", "")), str(view.get("destination_zone", "")), str(view.get("route_hint", "")), JSON.stringify(view.get("nearby_work", []))]
	if quests != null:
		var tracked_id := str(quests.get_tracked_quest()) if quests.has_method("get_tracked_quest") else ""
		var objective_id := ""
		var active: Dictionary = quests.get("active")
		if active.has(tracked_id):
			for objective in active[tracked_id].get("objectives", []):
				if not bool(objective.get("done", false)):
					objective_id = str(objective.get("id", ""))
					break
		return "%s|%s" % [tracked_id, objective_id]
	return ""

func objective_distance(view: Dictionary, player: Node3D, candidates: Array) -> int:
	if player == null or not bool(view.get("pinpoint", false)):
		return -1
	var destination: String = str(view.get("destination_zone", ""))
	if destination != "" and destination != str(view.get("zone_id", "")):
		return -1
	var targets: Array = view.get("target_ids", [])
	if targets.is_empty():
		return -1
	var distance := INF
	for candidate in candidates:
		if not _eligible(candidate):
			continue
		if str(candidate.get("interaction_id")) in targets:
			distance = minf(distance, candidate.global_position.distance_to(player.global_position))
	return -1 if is_inf(distance) else int(distance)

func _eligible(candidate) -> bool:
	if candidate == null or not is_instance_valid(candidate) or not candidate is Area3D:
		return false
	if not candidate.is_inside_tree() or candidate.is_queued_for_deletion() or not candidate.is_visible_in_tree():
		return false
	if candidate.has_method("is_interaction_enabled") and not candidate.is_interaction_enabled():
		return false
	return candidate.has_method("get_context_prompt")

func _next_exit_guidance(zone_id: String, destination: String, candidates: Array, position: Vector3) -> Dictionary:
	var connection := _physical_connection(zone_id, destination, position)
	if not connection.is_empty():
		return _road_guidance(connection, destination)
	var best_gate = null
	var best_steps := 999
	var best_distance := INF
	var available := SectorManifest.available_neighbors(zone_id, quests, story_state)
	for candidate in candidates:
		if not _eligible(candidate) or str(candidate.get("interaction_type")) != "zone":
			continue
		var target: String = str(candidate.get("zone_target"))
		if target == "" or target not in available:
			continue
		var steps: int = _steps_from_exit(target, destination, zone_id)
		var distance: float = candidate.global_position.distance_squared_to(position)
		if steps >= 0 and (steps < best_steps or (steps == best_steps and distance < best_distance)):
			best_steps = steps
			best_distance = distance
			best_gate = candidate
	if best_gate == null:
		return {"hint": "No open route to %s yet" % RouteCatalog.zone_name(destination), "short": "Route closed"}
	var next_zone: String = str(best_gate.get("zone_target"))
	var edge: Dictionary = SectorManifest.edge_between(zone_id, next_zone)
	if not edge.is_empty():
		return _road_guidance(edge, destination)
	var prompt: String = str(best_gate.get("prompt"))
	return {"hint": prompt if prompt != "" else "Use the passage toward %s" % RouteCatalog.zone_name(destination),
		"short": "Passage to %s" % RouteCatalog.zone_name(next_zone), "next_zone": next_zone}

func _road_guidance(edge: Dictionary, destination: String) -> Dictionary:
	var direction := str(edge.id)
	var place := RouteCatalog.zone_name(str(edge.target))
	var onward := " for " + RouteCatalog.zone_name(destination) if edge.target != destination else ""
	return {"hint":"Take the %s road to %s%s" % [direction,place,onward], "short":"%s · %s" % [direction.capitalize(),place], "next_zone":str(edge.target)}

func _view() -> Dictionary:
	if presentation != null and presentation.has_method("get_navigation_view_model"):
		return presentation.get_navigation_view_model()
	return presentation.get_objective_view_model() if presentation != null and presentation.has_method("get_objective_view_model") else {}
