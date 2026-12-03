extends MeshInstance3D

const ART := "res://assets/narrative_props/field/tor_sack_cheek.res"

## Bound to Tor's gallery pose. On release the shared body can immediately
## return to its legitimate resident or escort job without the fleeting mark.
static func lend(actor: Node3D, pose: SkeletonModifier3D) -> void:
	if not is_instance_valid(pose) or not is_instance_valid(actor) or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var body := actor.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.mesh == null or body.skin == null or body.layers == 0: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or rig != pose.get_skeleton(): return
	var original := body.mesh as ArrayMesh
	if original == null: return
	var slot := original.surface_find_by_name("Blacksmith_Tor_C04_PrivateAnatomyAtlas")
	if slot < 0: return
	var face := body.get_active_material(slot) as StandardMaterial3D
	if face == null or face.albedo_texture == null: return
	var detail := load(ART) as ArrayMesh
	if detail == null or detail.get_surface_count() != 1: return
	var stamp := new()
	stamp.name = "TorAfterTheFreightStore"
	stamp.mesh = detail
	stamp.skin = body.skin
	stamp.layers = body.layers
	stamp.visibility_range_begin = body.visibility_range_begin
	stamp.visibility_range_end = body.visibility_range_end
	stamp.lod_bias = body.lod_bias
	stamp.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	stamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var finish := detail.surface_get_material(0).duplicate() as ShaderMaterial
	finish.set_shader_parameter("face",face.albedo_texture)
	finish.set_shader_parameter("skin_tint",face.albedo_color)
	finish.set_shader_parameter("roughness",face.roughness)
	finish.set_shader_parameter("sheen",face.metallic_specular)
	stamp.set_surface_override_material(0,finish)
	body.add_child(stamp)
	stamp.skeleton = stamp.get_path_to(rig)
	pose.tree_exiting.connect(stamp._return_body, CONNECT_ONE_SHOT)

func _return_body() -> void:
	hide()
	queue_free()
