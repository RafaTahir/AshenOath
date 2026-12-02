extends "res://scripts/builders/novel/community_work_geometry.gd"

const Held = preload("res://scripts/held_prop_geometry.gd")
const Craft = preload("res://scripts/prop_craft_geometry.gd")
const MEAL := "promise_meal"
const RECORDS := "promise_records"
const SETTING := "PracticeSetting"
const BOWL := "PracticeSetting/PortionBowl"
const COPY := "PracticeSetting/HandoverCopy"
const PAPER := Color("#d2c4a1")
const INK := Color("#63594b")
const CLAY := Color("#895b40")
const WAX := Color("#984d39")

## The work edge and its collision still belong to the existing station.
static func build(host: Object, assembly: Node3D, id: String) -> void:
	if id not in [MEAL, RECORDS] or assembly.has_node(SETTING): return
	var setting := _group(assembly, SETTING, Vector3.ZERO)
	if id == MEAL:
		_table(host, assembly)
		setting.position.y = 0.84
		_bowl_at(setting, "SpareBowlLeft", Vector3(-0.47, 0, -0.18), 0.72)
		_bowl_at(setting, "SpareBowlRight", Vector3(-0.14, 0, -0.16), 0.72)
		_part(setting, "ReceivingCloth", Craft.box(Vector3(0.39, 0.009, 0.34)), Vector3(0.435, 0.0045, 0.075), LINEN, "cloth")
		var serving := _bowl_at(setting, "PortionBowl", Vector3.ZERO, 1.0)
		var food := SphereMesh.new()
		food.radius = 0.5
		food.height = 1.0
		food.radial_segments = 16
		food.rings = 5
		_part(serving, "Portion", food, Vector3.UP * 0.09, Color("#b78e55")).scale = Vector3(0.257, 0.015, 0.257)
	else:
		for x: float in [-0.6, 0.6]:
			_box(host, assembly, Vector3(x, 0.8, 0), Vector3(0.09, 1.6, 0.4), WOOD)
		for height: float in [0.35, 0.85, 1.35]:
			_box(host, assembly, Vector3(0, height, 0), Vector3(1.25, 0.07, 0.5), WOOD)
		setting.position.y = 1.385
		_public_copy(setting, "ReferenceCopy", Vector3(-0.29, 0, -0.025))
		_public_copy(setting, "HandoverCopy", Vector3.ZERO)
		# The closed packets stay on the shelf below. Their wax faces the
		# work edge, so the closures can be seen without lifting a cover.
		_packet(assembly, "ClosedPacketLeft", Vector3(-0.26, 0.885, 0.065))
		_packet(assembly, "ClosedPacketRight", Vector3(0.22, 0.885, 0.045))
	_pose(assembly, id, 0.0)

static func project(assembly: Node3D, id: String, state) -> void:
	if id not in [MEAL, RECORDS]: return
	var receipt: Variant = state.get_flag("community_work:" + id, false) if state != null else false
	_pose(assembly, id, 1.0 if receipt is bool and receipt else 0.0)

## Progress comes from the native four-second work clock. Reduced Motion
## holds the starting arrangement until project() receives the actual result.
static func animate(assembly: Node3D, id: String, fraction: float, reduced_motion: bool) -> void:
	if id in [MEAL, RECORDS]:
		_pose(assembly, id, 0.0 if reduced_motion else clampf(fraction, 0.0, 1.0))

static func _pose(assembly: Node3D, id: String, progress: float) -> void:
	if id == MEAL:
		var bowl := assembly.get_node_or_null(BOWL) as Node3D
		if bowl == null: return
		var pass_over := smoothstep(0.14, 0.82, progress)
		var lift := smoothstep(0.08, 0.24, progress) * (1.0 - smoothstep(0.74, 0.91, progress))
		bowl.position = Vector3(lerpf(-0.43, 0.435, pass_over), 0.031 * lift + 0.009 * pass_over, lerpf(0.12, 0.075, pass_over))
	else:
		var sheet := assembly.get_node_or_null(COPY) as Node3D
		if sheet == null: return
		var align := smoothstep(0.09, 0.40, progress)
		var pass_over := smoothstep(0.67, 0.94, progress)
		# Clear the reference sheet, hold matching rows side by side, then
		# pass only the upper copy towards the receiving side of the shelf.
		var lift := smoothstep(0.04, 0.15, progress) * (1.0 - smoothstep(0.28, 0.40, progress))
		sheet.position = Vector3(-0.255 + 0.285 * align + 0.34 * pass_over,
			0.021 * (1.0 - smoothstep(0.34, 0.40, progress)) + 0.027 * lift, 0.014 - 0.039 * align + 0.062 * pass_over)
		sheet.rotation.y = 0.105 * (1.0 - align) - 0.11 * pass_over

static func _bowl_at(parent: Node3D, id: String, at: Vector3, size: float) -> Node3D:
	var bowl := _group(parent, id, at)
	bowl.scale = Vector3.ONE * size
	_part(bowl, "Earthenware", Held.vessel(0.151, 0.087, 0.110, 0.009), Vector3.UP * 0.055, CLAY)
	return bowl

static func _public_copy(parent: Node3D, id: String, at: Vector3) -> void:
	var sheet := _group(parent, id, at)
	_part(sheet, "Backing", Craft.box(Vector3(0.275, 0.010, 0.316)), Vector3.UP * 0.005, Color("#846e53"))
	_part(sheet, "OpenLeaf", Craft.box(Vector3(0.266, 0.009, 0.305)), Vector3.UP * 0.0145, PAPER, "cloth")
	# The same three marks appear on each public copy, with a shorter last row.
	# No names, signatures or contents of the protected packets are exposed.
	for index in 3:
		var length := 0.112 if index == 2 else 0.180
		_part(sheet, "Row%d" % index, Craft.box(Vector3(length, 0.0016, 0.005)),
			Vector3(-0.086 + length * 0.5, 0.0199, -0.066 + index * 0.049), INK)

static func _packet(parent: Node3D, id: String, at: Vector3) -> void:
	var packet := _group(parent, id, at)
	_part(packet, "ClosedFolds", Craft.box(Vector3(0.35, 0.081, 0.274)), Vector3.UP * 0.0405, Color("#ae9b78"), "cloth")
	_part(packet, "Wrap", Craft.box(Vector3(0.055, 0.084, 0.277)), Vector3.UP * 0.042, LINEN, "cloth")
	var seal := CylinderMesh.new()
	seal.top_radius = 0.026
	seal.bottom_radius = 0.030
	seal.height = 0.010
	seal.radial_segments = 9
	var wax := _part(packet, "UnbrokenWax", seal, Vector3(0, 0.044, 0.143), WAX)
	wax.rotation.x = PI * 0.5

static func _group(parent: Node3D, id: String, at: Vector3) -> Node3D:
	var group := Node3D.new()
	group.name = id
	group.position = at
	parent.add_child(group)
	return group

static func _part(parent: Node3D, id: String, mesh: Mesh, at: Vector3, color: Color, surface: String = "timber") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = id
	part.mesh = mesh
	part.material_override = Craft.material(color, surface)
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
