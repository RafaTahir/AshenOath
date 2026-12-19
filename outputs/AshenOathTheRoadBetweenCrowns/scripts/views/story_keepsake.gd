extends RefCounted
## Story objects are rigid children of the existing pelvis, including the
## travelling knot. The actor keeps its own materials and story identity.

static func mount(owner: Node3D, profile: Dictionary) -> BoneAttachment3D:
	var skeleton: Skeleton3D
	for candidate in owner.find_children("*", "Skeleton3D", true, false):
		skeleton = candidate as Skeleton3D
		break
	if skeleton == null:
		return null
	var index := -1
	for alias in ["pelvis", "Hips", "hips", "DEF-hips"]:
		index = skeleton.find_bone(alias)
		if index >= 0:
			break
	if index < 0:
		return null
	var attachment := BoneAttachment3D.new()
	attachment.name = "StoryKeepsake"
	attachment.bone_idx = index
	attachment.bone_name = skeleton.get_bone_name(index)
	skeleton.add_child(attachment)
	var pivot := Node3D.new()
	pivot.position = Vector3(0.19, -0.06, 0.085)
	attachment.add_child(pivot)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(str(profile.accent))
	material.roughness = 0.91
	var token := str(profile.token)
	# Small, deliberate story objects follow the actual pelvis socket. They do
	# not alter anatomical silhouettes or require another skinned mesh/material.
	if token == "broken_oath" and str(profile.id) == "kael" and owner.find_child("P01_MotionFittedAssembly", true, false) != null:
		# The small woven token belongs on the stock hip ring. Like the
		# ring it follows the real pelvis. When Kael lends his satchel to
		# a station, the knot and its existing story identity stay with him.
		var kit := load("res://assets/characters/kaels_bow_and_baldric.res") as MeshLibrary
		if kit == null or not kit.get_item_mesh(2):
			push_error("Kael's oath knot is missing from his travelling kit")
		else:
			pivot.transform = skeleton.get_bone_global_rest(index).affine_inverse()
			material.vertex_color_use_as_albedo = true
			material.vertex_color_is_srgb = true
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			_piece(pivot, kit.get_item_mesh(2), material, Vector3.ZERO, Vector3.ZERO)
	elif token in ["broken_oath", "road_knot", "root"]:
		var ribbon := BoxMesh.new()
		ribbon.size = Vector3(0.044, 0.23 if token == "broken_oath" else 0.15, 0.018)
		_piece(pivot, ribbon, material, Vector3(0, -0.09, 0), Vector3(0, 0, 0.15))
		if token == "road_knot":
			_piece(pivot, ribbon, material, Vector3(0.026, -0.07, 0.02), Vector3(0, 0, -0.3))
	elif token in ["seal", "bell", "iron"]:
		var medal := CylinderMesh.new()
		medal.top_radius = 0.047
		medal.bottom_radius = 0.055 if token == "bell" else 0.047
		medal.height = 0.07 if token == "bell" else 0.018
		medal.radial_segments = 8
		_piece(pivot, medal, material, Vector3(0, -0.03, 0), Vector3(PI * 0.5, 0, 0))
	else:
		var packet := BoxMesh.new()
		packet.size = Vector3(0.11, 0.14, 0.033)
		_piece(pivot, packet, material, Vector3(0, -0.04, 0), Vector3(0, 0, -0.12))
	return attachment

static func _piece(parent: Node3D, mesh: Mesh, material: Material, position: Vector3, rotation: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = 14.0
	parent.add_child(instance)
