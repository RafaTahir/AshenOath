extends RefCounted

const APRON_PATH := "res://assets/characters/mira_stillroom_apron.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C03_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("MiraSortingPockets"):
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(APRON_PATH):
		return
	var mesh := load(APRON_PATH) as ArrayMesh
	if mesh == null:
		return
	var apron := MeshInstance3D.new()
	apron.name = "MiraSortingPockets"
	apron.mesh = mesh
	apron.skin = body.skin
	apron.layers = body.layers
	apron.cast_shadow = body.cast_shadow
	apron.visibility_range_end = body.visibility_range_end
	apron.lod_bias = body.lod_bias
	apron.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(apron)
	apron.skeleton = apron.get_path_to(rig)
