extends BoneAttachment3D

const Baskets = preload("res://scripts/views/greyfen_household_baskets.gd")
const Relief = preload("res://scripts/models/greyfen_relief.gd")
const Joinery = preload("res://scripts/prop_craft_geometry.gd")
const SOCKET := ^"GreyfenHouseholdCarrierBelt"
const HIPS: Array[String] = ["pelvis", "Hips", "hips", "DEF-hips", "mixamorig:Hips"]
const RECEIPTS := ["relief_shares_carried", "relief_west_delivered", "relief_east_delivered",
	"relief_deliveries_completed", "relief_kitchen_report_pending", "relief_kitchen_reported"]

var _state: Node
var _other_load := false
var _belt: Node3D
var _west: Node3D
var _east: Node3D
var _west_share: MeshInstance3D
var _east_share: MeshInstance3D
var _west_strap: MeshInstance3D
var _east_strap: MeshInstance3D

static func sync(player: CharacterBody3D, state: Node, other_load: bool) -> void:
	if not is_instance_valid(player.visual_root) or not is_instance_valid(player.animation_driver): return
	var skeleton: Skeleton3D = player.animation_driver.get_skeleton()
	if not is_instance_valid(skeleton) or not player.visual_root.is_ancestor_of(skeleton): return
	var kit = skeleton.get_node_or_null(SOCKET)
	if kit == null:
		if not bool(state.get_flag("relief_shares_carried", false)) and not bool(state.get_flag("relief_kitchen_report_pending", false)): return
		var model := Relief.describe(state)
		if int(model.carried) == 0 and not model.report_pending: return
		var hip: int = player._find_bone_index(skeleton, HIPS)
		if hip < 0: return
		kit = new()
		kit.name = "GreyfenHouseholdCarrierBelt"
		kit.bone_name = skeleton.get_bone_name(hip)
		skeleton.add_child(kit)
		kit._build(player, skeleton, hip)
	kit._watch(state, other_load)

func _build(player: CharacterBody3D, skeleton: Skeleton3D, hip: int) -> void:
	_belt = Node3D.new()
	_belt.name = "CarrierStraps"
	# Convert the player's axes and metre-sized baskets into the actual rest
	# frame of the pelvis. The socket then follows the animated belt.
	var rest_basis := skeleton.global_basis * skeleton.get_bone_global_rest(hip).basis
	_belt.basis = rest_basis.inverse() * (player.visual_root as Node3D).global_basis.orthonormalized()
	add_child(_belt)
	_west = Baskets.make_carrier(_belt, "West")
	_east = Baskets.make_carrier(_belt, "East")
	for carrier: Node3D in [_west, _east]:
		carrier.scale = Vector3.ONE * Baskets.PACK_SCALE
	_west_share = Baskets.add_measure(_west, Vector3(0, 0.141, 0))
	_east_share = Baskets.add_measure(_east, Vector3(0, 0.141, 0))
	_west_strap = _strap()
	_east_strap = _strap()
	# New geometry can arrive while first person already owns the body mask.
	# Register the original shadow modes so the normal camera restores them.
	if player._camera_close_view:
		player._cache_camera_body(_belt)
		for mesh: GeometryInstance3D in _belt.find_children("*", "GeometryInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

func _strap() -> MeshInstance3D:
	var strap := MeshInstance3D.new()
	strap.mesh = Joinery.box(Vector3(0.025, 1.0, 0.009))
	strap.material_override = Joinery.material(Color("#746049"), "cloth")
	_belt.add_child(strap)
	return strap

func _watch(state: Node, other_load: bool) -> void:
	if state == _state and other_load == _other_load: return
	if state != _state:
		if is_instance_valid(_state): _state.state_changed.disconnect(_changed)
		_state = state
		_state.state_changed.connect(_changed)
	_other_load = other_load
	_arrange()

func _changed(changes: Dictionary) -> void:
	var flags: Dictionary = changes.get("flags", {})
	if changes.has("*") or flags.has("*"):
		_arrange()
		return
	for receipt in RECEIPTS:
		if flags.has(receipt):
			_arrange()
			return

func _arrange() -> void:
	var model := Relief.describe(_state)
	var empty: bool = model.report_pending
	visible = empty or int(model.carried) > 0
	if not visible: return
	_west_share.visible = not empty and not model.west_delivered
	_east_share.visible = not empty and not model.east_delivered
	if empty:
		_west.position = Vector3(0.19, -0.17, 0.27)
		_east.position = _west.position + Vector3(0.018, 0.054, -0.012)
	elif _other_load:
		# The existing work sack hangs at the left hip. Hang the filled
		# carriers at two heights on the rear right so all three can travel.
		_west.position = Vector3(0.10, 0.09, 0.31)
		_east.position = Vector3(0.23, -0.15, 0.32)
	else:
		_west.position = Vector3(-0.19, -0.12, 0.26)
		_east.position = Vector3(0.19, -0.12, 0.26)
	_west.rotation.y = -0.08
	_east.rotation.y = 0.20 if empty else 0.08
	_tie(_west_strap, _west, -1.0 if not _other_load and not empty else 1.0)
	_tie(_east_strap, _east, 1.0)
	_east_strap.visible = not empty

func _tie(strap: MeshInstance3D, carrier: Node3D, side: float) -> void:
	var top := Vector3(0.13 * side, 0.18, 0.13)
	var handle := carrier.position + Vector3(-side * 0.145, 0.096, 0)
	var span := handle - top
	strap.position = (top + handle) * 0.5
	strap.basis = Basis(Quaternion(Vector3.UP, span.normalized()))
	strap.scale = Vector3(1, span.length(), 1)

func _exit_tree() -> void:
	if is_instance_valid(_state) and _state.state_changed.is_connected(_changed):
		_state.state_changed.disconnect(_changed)
	_state = null
