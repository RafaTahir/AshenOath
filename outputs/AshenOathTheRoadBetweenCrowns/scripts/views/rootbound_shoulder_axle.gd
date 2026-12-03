extends RefCounted

const ART := "res://assets/characters/rootbound_shoulder_axle.res"
const NAME := ^"TrappedWagonAxle"

static func attach(visual: Node3D) -> void:
	if not is_instance_valid(visual): return
	var trunk := visual.find_child("M06_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	if trunk == null or trunk.skin == null or trunk.has_node(NAME): return
	var rig := trunk.get_node_or_null(trunk.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(ART, "ArrayMesh"): return
	var art := load(ART) as ArrayMesh
	if art == null: return
	var bind := int(art.get_meta(&"shoulder_bind", -1))
	var shoulder := rig.find_bone(&"Arm-1_0")
	if shoulder < 0 or bind < 0 or bind >= trunk.skin.get_bind_count(): return
	if trunk.skin.get_bind_name(bind) != &"Arm-1_0" and trunk.skin.get_bind_bone(bind) != shoulder: return
	var axle := MeshInstance3D.new()
	axle.name = &"TrappedWagonAxle"
	axle.mesh = art
	axle.skin = trunk.skin
	axle.layers = trunk.layers
	axle.lod_bias = trunk.lod_bias
	axle.cast_shadow = trunk.cast_shadow
	axle.visibility_range_begin = trunk.visibility_range_begin
	axle.visibility_range_end = trunk.visibility_range_end
	axle.visibility_range_begin_margin = trunk.visibility_range_begin_margin
	axle.visibility_range_end_margin = trunk.visibility_range_end_margin
	axle.visibility_range_fade_mode = trunk.visibility_range_fade_mode
	axle.custom_aabb = (trunk.custom_aabb if trunk.custom_aabb.has_volume() else trunk.get_aabb()).merge(art.get_aabb()).grow(0.55)
	axle.material_overlay = trunk.material_overlay
	trunk.add_child(axle)
	axle.skeleton = axle.get_path_to(rig)
