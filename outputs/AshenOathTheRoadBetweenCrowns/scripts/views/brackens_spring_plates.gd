extends RefCounted

const ART := "res://assets/companions/brackens_spring_plates.res"
const PRIVATE_BODY := "M13_CompiledPrivateBody"
const FIT := ^"BrackensSpringPlates"
const SOCKET := ^"BrackensSpringShoulder"
const MARK := ^"CopperPlateEdge"

## Only the registered companion (or an instance of that same private visual)
## has this contract. Other hearthscales can share the underlying species rig.
static func set_spring(visual: Node3D, enabled: bool) -> void:
	var body := _private_body(visual)
	if body == null: return
	var shell := body.get_node_or_null(FIT) as MeshInstance3D
	if shell != null:
		shell.visible = enabled
		var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
		var socket := rig.get_node_or_null(SOCKET) as BoneAttachment3D if rig != null else null
		if socket != null: socket.visible = enabled
		return
	if not enabled or body.skin == null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var coat := body.get_active_material(0) as BaseMaterial3D
	if rig == null or coat == null or coat.albedo_texture == null: return
	var plate := load(ART) as ArrayMesh
	if plate == null: return
	var mineral := plate.surface_get_material(0) as ShaderMaterial
	if mineral == null: return
	var finish := mineral.duplicate(false) as ShaderMaterial
	finish.set_shader_parameter("autumn_coat",coat.albedo_texture)
	finish.set_shader_parameter("old_tint",coat.albedo_color)
	shell = MeshInstance3D.new()
	shell.name = &"BrackensSpringPlates"
	shell.mesh = plate
	shell.set_surface_override_material(0,finish)
	shell.skin = body.skin
	shell.layers = body.layers
	shell.cast_shadow = body.cast_shadow
	shell.lod_bias = body.lod_bias
	shell.visibility_range_begin = body.visibility_range_begin
	shell.visibility_range_end = body.visibility_range_end
	shell.visibility_range_begin_margin = body.visibility_range_begin_margin
	shell.visibility_range_end_margin = body.visibility_range_end_margin
	shell.visibility_range_fade_mode = body.visibility_range_fade_mode
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	shell.custom_aabb = bounds.grow(.03)
	body.add_child(shell)
	shell.skeleton = shell.get_path_to(rig)

## Body is the sole native skin influence at this exposed shoulder-plate lip.
## A real skeletal socket follows locomotion, the basket pose and rest alike.
static func marker(visual: Node3D) -> Marker3D:
	var body := _private_body(visual)
	if body == null or body.skin == null or body.layers == 0: return null
	var shell := body.get_node_or_null(FIT) as MeshInstance3D
	if shell == null or not shell.is_visible_in_tree(): return null
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null: return null
	var socket := rig.get_node_or_null(SOCKET) as BoneAttachment3D
	if socket != null: return socket.get_node_or_null(MARK) as Marker3D
	var sample: Dictionary = shell.mesh.get_meta(&"dorsal_edge")
	var slot := int(sample.joint)
	if slot < 0 or slot >= body.skin.get_bind_count(): return null
	var joint := rig.find_bone(body.skin.get_bind_name(slot))
	if joint < 0: joint = body.skin.get_bind_bone(slot)
	if joint < 0 or rig.get_bone_name(joint) != &"Body": return null
	var native_to_joint := body.skin.get_bind_pose(slot)
	var native_normal: Vector3 = sample.normal
	var native_point: Vector3 = sample.point
	var outward := (native_to_joint.basis.inverse().transposed()*native_normal).normalized()
	var up := Vector3.UP if absf(outward.dot(Vector3.UP)) < .98 else Vector3.BACK
	socket = BoneAttachment3D.new()
	socket.name = &"BrackensSpringShoulder"
	rig.add_child(socket)
	socket.bone_idx = joint
	var pin := Marker3D.new()
	pin.name = &"CopperPlateEdge"
	pin.transform = Transform3D(Basis.looking_at(-outward,up),native_to_joint*native_point)
	socket.add_child(pin)
	return pin

static func _private_body(visual: Node3D) -> MeshInstance3D:
	if not is_instance_valid(visual) or not visual.has_meta(&"companion_contract"): return null
	return visual.find_child(PRIVATE_BODY,true,false) as MeshInstance3D
