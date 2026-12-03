extends RefCounted

const MODEL := "res://assets/characters/nera_drawn_back_hair.res"
const BODY := "C12_MotionFittedAssembly"
const STYLE := ^"NeraDrawnBackHair"

static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var native := owner.find_child(BODY,true,false) as MeshInstance3D
	if native == null or native.skin == null or native.has_node(STYLE): return
	var rig := native.get_node_or_null(native.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(MODEL,"ArrayMesh"): return
	var groom := load(MODEL) as ArrayMesh
	if groom == null: return
	var bind := int(groom.get_meta("head_bind",-1))
	if bind < 0 or bind >= native.skin.get_bind_count() or native.skin.get_bind_name(bind) != &"Head" or rig.find_bone("Head") < 0: return
	var hair := MeshInstance3D.new()
	hair.name = "NeraDrawnBackHair"
	hair.mesh = groom
	hair.skin = native.skin
	hair.layers = native.layers
	hair.lod_bias = native.lod_bias
	hair.visibility_range_begin = native.visibility_range_begin
	hair.visibility_range_end = native.visibility_range_end
	hair.visibility_range_begin_margin = native.visibility_range_begin_margin
	hair.visibility_range_end_margin = native.visibility_range_end_margin
	hair.visibility_range_fade_mode = native.visibility_range_fade_mode
	hair.custom_aabb = native.custom_aabb if native.custom_aabb.has_volume() else native.get_aabb()
	hair.cast_shadow = native.cast_shadow
	native.add_child(hair)
	hair.skeleton = hair.get_path_to(rig)
	var attachment := BoneAttachment3D.new()
	attachment.name = "NeraHairBindingSocket"
	attachment.bone_name = &"Head"
	rig.add_child(attachment)
	var marker := Marker3D.new()
	marker.name = "NeraBraidTie"
	attachment.add_child(marker)
	var inverse_bind := native.skin.get_bind_pose(bind)
	var outward: Vector3 = groom.get_meta("tie_normal")
	var up := Vector3.UP.slide(outward).normalized()
	var point: Vector3 = groom.get_meta("tie_point")
	marker.transform = inverse_bind * Transform3D(Basis(up.cross(outward),up,outward).orthonormalized(),point)
	hair.tree_exiting.connect(attachment.queue_free,CONNECT_ONE_SHOT)
