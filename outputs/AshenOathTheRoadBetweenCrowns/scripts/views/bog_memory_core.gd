extends Node3D

const MarshArm = preload("res://scripts/views/bog_wretch_marsh_arm.gd")
const Body = preload("res://scripts/views/bog_wretch_exposure.gd")
const Props = preload("res://scripts/builders/novel/tabletop.gd")
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const Terrain = preload("res://scripts/spatial_surface_contract.gd")
const SITE := "bog_memory_core_site"
const BARK := Color("#66503a")
const PEAT := Color("#443c31")
var _settled := ""

static func expose(enemy: Node3D) -> void:
	Body.show_core(enemy)

static func saved_position(state: Object, zone: String, fallback: Vector3) -> Vector3:
	var site: Variant = state.get_flag(SITE, {})
	if not site is Dictionary or site.get("zone") != zone: return fallback
	var raw: Variant = site.get("at")
	if not raw is Array or raw.size() != 3: return fallback
	for value: Variant in raw:
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(value)): return fallback
	var p := Vector3(raw[0], raw[1], raw[2])
	var bounds := Terrain.zone_half_extents(zone)
	return p if absf(p.x) <= bounds.x and absf(p.z) <= bounds.y and absf(p.y) <= 4.0 else fallback

## The split roots stay where the vessel fell. An old save with no recorded
## site can still use the actual fragment position during the original choice.
static func project_broken_roots(game: Node, fallback := Vector3.INF) -> Node3D:
	var root: Node3D = game.zone_root
	var zone := str(game.current_zone_id)
	if not is_instance_valid(root) or zone not in ["wychwood", "deep_wood"]: return null
	var remains := root.get_node_or_null("BogWretchBrokenRoots") as Node3D
	if game.story_state.get_flag("bog_core_fate", "") != "destroyed" or not game.quests.is_objective_done("main_teeth_in_rain", "bog_core_choice"):
		if is_instance_valid(remains): remains.queue_free()
		return null
	if is_instance_valid(remains) and not remains.is_queued_for_deletion():
		return remains.get_node_or_null("BrokenRoots") as Node3D
	var at := saved_position(game.story_state, zone, fallback)
	if not at.is_finite(): return null
	var ground = new()
	ground.name = "BogWretchBrokenRoots"
	root.add_child(ground)
	ground.position = at
	return ground._broken_roots()

## A piece of the striking arm can still be seen beside the core after the
## player chooses its fate. Loading this small mesh never mounts the boss.
static func project_shed_weed(game: Node, fallback := Vector3.INF) -> void:
	var root := game.zone_root as Node3D
	var zone := str(game.current_zone_id)
	if not is_instance_valid(root) or not root.is_inside_tree() or zone not in ["wychwood", "deep_wood"]: return
	var old := root.get_node_or_null("ShedMarshWeed") as Node3D
	var site: Variant = game.story_state.get_flag(SITE, {})
	var at := Vector3.INF
	var quarter := 0
	if game.quests.is_objective_done("main_teeth_in_rain", "fight_bog_wretch"):
		if site is Dictionary and not site.is_empty():
			at = saved_position(game.story_state, zone, Vector3.INF)
			if typeof(site.get("weed_quarter")) == TYPE_INT or typeof(site.get("weed_quarter")) == TYPE_FLOAT:
				quarter = posmod(int(site.weed_quarter), 4)
		elif fallback.is_finite():
			at = fallback
		else:
			var core := root.find_child("bog_core_choice", true, false) as Node3D
			if is_instance_valid(core) and core.is_inside_tree():
				at = root.to_local(core.global_position)
			elif is_instance_valid(old):
				# A legacy choice can remove its only surviving position cue.
				return
	if is_instance_valid(old):
		if at == old.get_meta("core_site", Vector3.INF) and quarter == old.get_meta("weed_quarter", 0): return
		root.remove_child(old)
		old.queue_free()
	if not at.is_finite(): return
	var world := root.get_world_3d()
	if world == null: return
	for offset: Vector3 in [Vector3(0.32, 0, 0.10), Vector3(-0.32, 0, 0.10), Vector3(0.10, 0, -0.32)]:
		var center := root.to_global(at + offset.rotated(Vector3.UP, quarter * PI * 0.5))
		var hit := Terrain.support_hit(world.direct_space_state, center + Vector3.UP * 0.24, center - Vector3.UP * 0.24, [], root)
		if hit.is_empty() or not (hit.collider is StaticBody3D): continue
		var normal: Vector3 = hit.normal
		var point: Vector3 = hit.position
		var side := normal.cross(Vector3.BACK).normalized()
		var along := side.cross(normal).normalized()
		# Both ends of the flattened fork need the same floor under them.
		var supported := true
		for end: float in [-0.09, 0.09]:
			var tip := point + side * end
			var contact := Terrain.support_hit(world.direct_space_state, tip + Vector3.UP * 0.05, tip - Vector3.UP * 0.05, [], root)
			if contact.is_empty() or contact.collider != hit.collider or tip.distance_to(contact.position) > 0.02:
				supported = false
				break
		if not supported: continue
		var weed := MarshArm.leave_weed(root) as Node3D
		if is_instance_valid(weed):
			weed.set_meta("weed_quarter", quarter)
			weed.set_meta("core_site", at)
			weed.global_transform = Transform3D(Basis(side, normal, along), point + normal * 0.001)
		return

static func drop(game: Node, enemy: CharacterBody3D) -> void:
	Body.show_core(enemy, true)
	if not is_instance_valid(game.zone_root) or not game.zone_root.is_ancestor_of(enemy): return
	if str(game.story_state.get_flag("bog_core_fate", "")) != "" or game.quests.is_objective_done("main_teeth_in_rain", "bog_core_choice"): return
	var zone := str(game.current_zone_id)
	var root: Node3D = game.zone_root
	var pos := root.to_local(enemy.global_position)
	# The normal arenas have level ground. For a Wretch on a real walkable
	# support, keep its actual floor height as well as its sector-local X/Z.
	pos.y = 0.0
	for index in enemy.get_slide_collision_count():
		var contact := enemy.get_slide_collision(index)
		if contact.get_normal().dot(Vector3.UP) >= 0.65:
			pos.y = root.to_local(contact.get_position()).y
			break
	pos = game.river_safe_position(saved_position(game.story_state, zone, pos), 0.8)
	var site := {"zone":zone, "at":[pos.x, pos.y, pos.z]}
	var fork := MarshArm.marker(enemy.visual_root)
	if is_instance_valid(fork):
		var reach := root.to_local(fork.global_position) - root.to_local(enemy.global_position)
		if reach.slide(Vector3.UP).length_squared() > 0.01:
			site.weed_quarter = posmod(roundi(atan2(-reach.z, reach.x) / (PI * 0.5)), 4)
	game.story_state.set_flag(SITE, site)
	var existing := root.find_child("bog_core_choice", true, false) as Node3D
	if existing != null:
		existing.global_position = root.to_global(pos)
	else:
		game._make_named_interactable("bog_core_choice", "dialogue", "Examine the Wretch’s memory core", pos, Color(0.35,0.58,0.52), Vector3.ONE * 0.4)

	project_shed_weed(game, pos)

static func dress(area: Node3D, exposed: bool) -> void:
	if area.has_node("BogMemoryCore"): return
	var core = new()
	core.name = "BogMemoryCore"
	area.add_child(core)
	area.display_name = "The Wretch’s memory core"
	area.state_label = "Examine"
	core._build(exposed)

func _build(exposed: bool) -> void:
	var knot := _base("RootKnot", Vector3(0, 0.13, 0))
	for strand in 3:
		_coil(knot, strand, 0.1 + strand * 1.95, TAU * 0.86, Vector3.ZERO)
	var amber := SphereMesh.new()
	amber.radius = 0.13
	amber.height = 0.23
	amber.radial_segments = 9
	amber.rings = 3
	var amber_mat := ShaderMaterial.new()
	amber_mat.shader = Body.AMBER_SHADER
	amber_mat.set_shader_parameter("loose_stone", true)
	amber_mat.set_shader_parameter("exposure_light", 0.46 if exposed else 0.0)
	var stone := _mesh(knot, amber, Vector3(0, 0.014, 0), amber_mat)
	stone.scale = Vector3(1.02, 0.91, 0.77)
	var painted := _base("PaintedCrow", Vector3(0, 0.19, 0.094))
	painted.rotation.x = -0.50
	painted.rotation.z = -0.15
	var packed := Props.keepsake("oren_crow")
	if packed != null:
		painted.add_child(packed.instantiate())
	else:
		_cut_crow(painted)
	# The loose bindings leave the face visible when exposure was earned.
	var gap := 0.083 if exposed else 0.016
	for side in [-1.0, 1.0]:
		_strand(knot, PackedVector3Array([Vector3(side * 0.22, -0.10, 0.14), Vector3(side * 0.12, -0.025, 0.12),
			Vector3(side * gap, 0.058, 0.11), Vector3(side * (gap + 0.025), 0.11, 0.036)]), 0.016, BARK)

## Called only by a presentation which already owns the committed choice.
## Every outcome stays in the current clearing's coordinate frame.
func settle(fate: String) -> void:
	if not _settled.is_empty() or fate not in ["destroyed", "preserved", "returned"]: return
	_settled = fate
	$PaintedCrow.hide()
	$RootKnot.hide()
	match fate:
		"destroyed":
			_broken_roots()
		"preserved":
			var bundle := _base("WrappedFragment", Vector3(0, 0.13, 0))
			var cloth := Props.keepsake("oren_crow", "wrapped")
			if cloth != null:
				var fold := cloth.instantiate() as Node3D
				bundle.add_child(fold)
				fold.rotation.x = -PI * 0.50
				fold.scale = Vector3(2.7, 2.4, 4.5)
			else:
				var wrapping := SphereMesh.new()
				wrapping.radius = 0.112
				wrapping.height = 0.12
				_mesh(bundle, wrapping, Vector3.ZERO, Craft.material(Color("#a99c82"), "cloth"))
			# A bed of parted roots supports the parcel at the drop site.
			var rest := _base("LoosenedRoots", Vector3(0, 0.052, 0))
			for strand in 2: _coil(rest, strand, 0.7 + strand * PI, 2.65, Vector3.ZERO)
			for side in [-1.0, 1.0]:
				_strand(rest, PackedVector3Array([Vector3(-0.17,-0.035,side*0.09),Vector3(-0.04,0.04,side*0.038),Vector3(0.044,0.047,side*0.03),Vector3(0.14,-0.025,side*0.09)]),0.022,BARK)
		"returned":
			var hollow := _base("EmptyRootHollow", Vector3(0, 0.055, 0))
			for strand in 3: _coil(hollow, strand, strand * 2.06, 1.95, Vector3(0, -0.030, 0))
			var soil := SphereMesh.new()
			soil.radius = 0.126
			soil.height = 0.025
			_mesh(hollow, soil, Vector3(0, -0.047, 0), Craft.material(PEAT))

func _broken_roots() -> Node3D:
	var broken := _base("BrokenRoots", Vector3(0, 0.075, 0))
	var wet_soil := SphereMesh.new()
	wet_soil.radius = 0.18
	wet_soil.height = 0.032
	wet_soil.radial_segments = 12
	wet_soil.rings = 3
	var bed := _mesh(broken, wet_soil, Vector3(0.014, -0.072, 0), Craft.material(PEAT))
	bed.scale = Vector3(1.24, 1, 0.75)
	for strand in 3:
		_coil(broken, strand, strand * 1.84, 1.78, Vector3(0, -0.032, 0))
	return broken

func _base(id: StringName, at: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = id
	holder.position = at
	add_child(holder)
	return holder

func _coil(parent: Node3D, strand: int, start: float, sweep: float, offset: Vector3) -> void:
	var points := PackedVector3Array()
	for i in 13:
		var a := start + sweep * i / 12.0
		var x := 0.20 + 0.031 * strand + 0.024 * sin(3.0 * a)
		var y := sin(2.0 * a + strand) * 0.027
		points.append(offset + Vector3(x * cos(a), y, (0.11 + strand * 0.027) * sin(a)))
	_strand(parent, points, 0.016 + 0.004 * strand, BARK.darkened(0.12 * strand))

func _strand(parent: Node3D, points: PackedVector3Array, width: float, color: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 6
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]).normalized()
		var side := tangent.cross(Vector3.UP).normalized()
		var up := side.cross(tangent).normalized()
		var radius := width * (0.46 + 0.54 * sin(PI * (float(i) + 0.5) / points.size()))
		for j in SIDES:
			var angle := TAU * j / SIDES
			var normal := cos(angle) * up + sin(angle) * side
			tool.set_normal(normal)
			tool.add_vertex(points[i] + normal * radius)
	for i in range(points.size() - 1):
		for j in SIDES:
			var a := i * SIDES + j
			var b := i * SIDES + (j + 1) % SIDES
			for index: int in [a, a + SIDES, b, b, a + SIDES, b + SIDES]: tool.add_index(index)
	_mesh(parent, tool.commit(), Vector3.ZERO, Craft.material(color))

func _cut_crow(parent: Node3D) -> void:
	# A small two-sided wooden profile remains readable when the optional
	# painted mesh is absent from an older asset set.
	var disk := CylinderMesh.new()
	disk.top_radius = 0.032
	disk.bottom_radius = 0.032
	disk.height = 0.004
	disk.radial_segments = 16
	var token := _mesh(parent, disk, Vector3.ZERO, Craft.material(Color("#86765a")))
	token.rotation.x = PI * 0.5
	var outline := PackedVector2Array([Vector2(-0.035,-0.016),Vector2(-0.020,0.004),Vector2(-0.004,0.012),Vector2(0.003,0.022),Vector2(0.017,0.024),Vector2(0.021,0.018),Vector2(0.037,0.014),Vector2(0.017,0.010),Vector2(0.008,-0.006),Vector2(-0.010,-0.013)])
	var triangles := Geometry2D.triangulate_polygon(outline)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in triangles:
		tool.set_normal(Vector3.BACK)
		tool.add_vertex(Vector3(outline[index].x * 0.76, outline[index].y * 0.76, 0.0025))
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#202724")
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(parent, tool.commit(), Vector3.ZERO, paint)

func _mesh(parent: Node3D, mesh: Mesh, point: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = point
	parent.add_child(part)
	return part
