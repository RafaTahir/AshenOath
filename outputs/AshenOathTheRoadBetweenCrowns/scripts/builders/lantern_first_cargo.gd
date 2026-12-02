extends RefCounted
## A route's own weighing bench, Kael's existing work sack and the east bank
## are successive appearances of the same public load. The later households
## and protected records own a separate journey through this landing.
const Passage = preload("res://scripts/models/lantern_first_load.gd")
const Ending = preload("res://scripts/community_ending.gd")
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const DELIVERY := "community_delivery"
const PICKUP := "community_aftermath_main_road_kept_open"
const BENCH_CENTER := Vector3(0, 0.60, 0)
const FAR_OFFSET := Vector3(0.80, 0.26, -1.48)
const CLOTH := Color(0.57, 0.47, 0.29)
const CORD := Color("#766246")
static var _sack: ArrayMesh
static var _binding: TorusMesh

static func make_workpiece(assembly: Node3D) -> Node3D:
	var workpiece := Node3D.new()
	workpiece.name = "WorkingPart"
	workpiece.position = BENCH_CENTER
	assembly.add_child(workpiece)
	# The width, height and cloth match Kael's StoryWorkBundle. The tucked
	# mouth and tied cord remain legible at either end of its short journey.
	if _sack == null:
		_sack = _sack_mesh()
	if _binding == null:
		_binding = TorusMesh.new()
		_binding.inner_radius = 0.119
		_binding.outer_radius = 0.135
		_binding.rings = 16
		_binding.ring_segments = 5
	_part(workpiece, "Canvas", _sack, Vector3.ZERO, CLOTH)
	var binding := _part(workpiece, "TiedCord", _binding, Vector3(0.016, 0.188, -0.003), CORD)
	binding.scale.z = 0.86
	var tail := _part(workpiece, "CordEnd", Craft.box(Vector3(0.012, 0.083, 0.014)), Vector3(0.086, 0.156, 0.098), CORD)
	tail.rotation.z = 0.25
	return workpiece

static func project(zone_root: Node3D, work: Node3D, state) -> void:
	var route := Passage.route(state)
	var delivered := Passage.delivered(state)
	var households_using_landing := not delivered and Ending.journey_open(state)
	for kind: String in ["crossing", "ferry"]:
		var station := work.get_node_or_null(NodePath(kind + "_load")) as Node3D
		if station == null: continue
		var load := station.get_node_or_null("WorkingPart") as Node3D
		if load == null: continue
		load.visible = kind == route and not households_using_landing and not Passage.carrying(state)
		if not load.visible: continue
		if delivered:
			var destination := zone_root.get_node_or_null(DELIVERY) as Node3D
			if destination == null:
				load.hide()
				continue
			# East of the rails and outside both the ferry's disembarking space
			# and the later households' positions to its north and south.
			load.position = station.transform.affine_inverse() * (work.transform.affine_inverse() * (destination.position + FAR_OFFSET))
			load.rotation = Vector3(0, -0.42, 0)
		elif Passage.crossed(state):
			# Crossing alone cannot put anything on the far bank for Kael.
			load.hide()
		elif Passage.ready(state):
			var at: Vector3
			if route == "crossing":
				var bridge := work.get_node_or_null("PublicRoute_crossing") as Node3D
				var plank := work.get_node_or_null("PublicRoute_crossing/WestDeckBoard") as MeshInstance3D
				if bridge == null or plank == null or not bridge.visible:
					load.hide()
					continue
				# Half the actual plank's thickness, then the sack's bottom.
				var top := plank.get_aabb().end.y
				at = bridge.transform * (plank.transform * Vector3(-0.10, top + 0.26, -0.55))
			else:
				var pickup := zone_root.get_node_or_null(PICKUP) as Node3D
				if pickup == null:
					load.hide()
					continue
				at = work.transform.affine_inverse() * (pickup.position + Vector3(-0.91, 0.26, -0.22))
			load.position = station.transform.affine_inverse() * at
			load.rotation = Vector3(0, 0.28, 0)
		else:
			# CommunityWork's existing animator owns the balancing tilt.
			load.position = BENCH_CENTER

static func delivered_subject(zone_root: Node3D, state) -> MeshInstance3D:
	if not is_instance_valid(zone_root) or not Passage.delivered(state) or Passage.carrying(state): return null
	var route := Passage.route(state)
	if route.is_empty(): return null
	var body := zone_root.get_node_or_null(NodePath("CommunityWork/" + route + "_load/WorkingPart/Canvas")) as MeshInstance3D
	var destination := zone_root.get_node_or_null(DELIVERY) as Node3D
	if not _visible(body) or not is_instance_valid(destination): return null
	if body.global_position.distance_squared_to(destination.global_position + zone_root.global_basis * FAR_OFFSET) > 0.04: return null
	return body

static func route_subject(zone_root: Node3D, state) -> MeshInstance3D:
	var cargo := delivered_subject(zone_root, state)
	if cargo == null: return null
	var bridge := Passage.route(state) == "crossing"
	var path := "CommunityWork/PublicRoute_crossing/EastDeckBoard" if bridge else "CommunityWork/PublicRoute_ferry/Ferry/EastFerrySide"
	var support := zone_root.get_node_or_null(NodePath(path)) as MeshInstance3D
	# The boat can be back on the other bank on a much later visit.
	return support if _visible(support) and cargo.global_position.distance_squared_to(support.global_position) < 10.0 else null

static func _visible(part: MeshInstance3D) -> bool:
	return is_instance_valid(part) and part.mesh != null and part.is_inside_tree() and part.is_visible_in_tree() and not part.is_queued_for_deletion()

static func _sack_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A flat base, a loaded belly, a gathered shoulder and a turned-down lip.
	var rings := [Vector2(0, -0.26), Vector2(0.19, -0.26), Vector2(0.245, -0.18),
		Vector2(0.235, -0.022), Vector2(0.185, 0.11), Vector2(0.124, 0.187),
		Vector2(0.139, 0.242), Vector2(0.112, 0.26), Vector2(0, 0.249)]
	const SIDES := 12
	for row in range(rings.size() - 1):
		var lower: Vector2 = rings[row]
		var upper: Vector2 = rings[row + 1]
		for index in SIDES:
			var a := TAU * index / SIDES
			var b := TAU * (index + 1) / SIDES
			var vertices := [_fold(lower, a), _fold(lower, b), _fold(upper, b), _fold(upper, a)]
			var mid := (a + b) * 0.5
			var outward := Vector3(cos(mid) * (upper.y - lower.y), lower.x - upper.x, sin(mid) * (upper.y - lower.y)).normalized()
			if lower.x > 0.0: Craft._triangle(surface, vertices[0], vertices[1], vertices[2], outward)
			if upper.x > 0.0: Craft._triangle(surface, vertices[0], vertices[2], vertices[3], outward)
	return surface.commit()

static func _fold(profile: Vector2, angle: float) -> Vector3:
	var shoulder := clampf((profile.y + 0.02) * 4.0, 0.0, 1.0)
	var radius := profile.x * (1.0 + (0.018 + shoulder * 0.036) * cos(angle * 5.0))
	return Vector3(cos(angle) * radius + 0.016 * shoulder, profile.y, sin(angle) * radius * 0.86)

static func _part(parent: Node3D, id: String, geometry: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = geometry
	part.position = at
	part.material_override = Craft.material(color, "cloth")
	parent.add_child(part)
	return part
