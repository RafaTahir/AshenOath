extends RefCounted

const GROOM := "res://assets_external/characters_prepared/opening/anwen_keeper_groom.res"

static func attach(owner: Node3D) -> void:
	var hair := owner.find_child("Anwen_Review_hair",true,false) as MeshInstance3D
	if hair == null or hair.mesh == null or hair.skin == null or hair.mesh.resource_path == GROOM: return
	var rig := hair.get_node_or_null(hair.skeleton) as Skeleton3D
	if rig == null or rig.find_bone("Head") < 0 or not ResourceLoader.exists(GROOM,"ArrayMesh"): return
	var finish := load(GROOM) as ArrayMesh
	if finish == null: return
	# The original named node continues to own skin, LOD bias, visibility,
	# and every animated head pose. Nothing is attached to the face or eyes.
	hair.mesh = finish
	for i in finish.get_surface_count():
		if hair.get_surface_override_material(i) != null:
			hair.set_surface_override_material(i,null)
