extends RefCounted

## Called from named Nessa's wardrobe. Her braid, original headband, facial
## animation and every body material retain their existing ownership.
const ART := "res://assets/characters/nessas_baking_kerchief.res"

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body:=owner.find_child("C11_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.mesh == null or body.skin == null or body.has_node(^"NessasTiedLinen"): return
	var rig:=body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or rig.find_bone(&"Head")<0 or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var linen:=load(ART) as ArrayMesh
	if linen == null: return
	var fitted:=MeshInstance3D.new()
	fitted.name=&"NessasTiedLinen"
	fitted.mesh=linen
	fitted.skin=body.skin
	fitted.layers=body.layers
	fitted.cast_shadow=body.cast_shadow
	fitted.lod_bias=body.lod_bias
	fitted.visibility_range_begin=body.visibility_range_begin
	fitted.visibility_range_end=body.visibility_range_end
	fitted.visibility_range_begin_margin=body.visibility_range_begin_margin
	fitted.visibility_range_end_margin=body.visibility_range_end_margin
	fitted.visibility_range_fade_mode=body.visibility_range_fade_mode
	fitted.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb().grow(.03)
	body.add_child(fitted)
	fitted.skeleton=fitted.get_path_to(rig)
