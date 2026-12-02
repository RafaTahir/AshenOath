extends RefCounted

const CLOTH := "res://assets/characters/bera_pale_headcloth.res"
const SOCKET := &"rescue_passenger_head"


static func remember_head(source: Node3D, posed: Node3D, world_to_zone: Transform3D) -> void:
	var body := source.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null:
		return
	var head := rig.find_bone("Head")
	if head >= 0:
		# The posed mesh is baked into these same zone-local coordinates before
		# its rig is released. Only the socket is shared with other passengers.
		posed.set_meta(SOCKET, world_to_zone * rig.global_transform * rig.get_bone_global_pose(head))


static func attach(passenger: Node3D, pose: Node3D) -> void:
	if passenger.name != &"bera" or pose.get_parent() != passenger or not pose.has_meta(SOCKET):
		return
	if pose.has_node("BerasPaleHeadcloth") or not ResourceLoader.exists(CLOTH, "ArrayMesh"):
		return
	var fabric := load(CLOTH) as ArrayMesh
	if fabric == null:
		return
	var cloth := MeshInstance3D.new()
	cloth.name = "BerasPaleHeadcloth"
	cloth.mesh = fabric
	cloth.transform = pose.get_meta(SOCKET)
	pose.add_child(cloth)
