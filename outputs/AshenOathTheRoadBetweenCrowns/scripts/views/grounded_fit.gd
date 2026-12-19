extends RefCounted
## Bind the offline fitting to the very same skeleton as the prepared mesh.
## No socket ticking, scene reload or edits to a library material.
const Finish := preload("res://scripts/views/fitted_finish.gd")
const BASE := "res://assets/grounded/"

static func resource_for(source: String) -> String:
	return BASE + source.get_file().left(3).to_lower() + "_torso.res"

static func attach(root: Node3D, source: String) -> void:
	if not source.begins_with("res://assets_external/design_pack_v1/"):
		return
	var key := source.get_file().left(3).to_lower()
	if not key.begins_with("m"):
		Finish.native_person(root,key)
	if key == "c01":
		# These layers also belong to the shrine pilgrim and late aliases.
		preload("res://scripts/views/anwen_keeper_groom.gd").attach(root)
		preload("res://scripts/views/anwen_shawl_mend.gd").attach(root)
		return
	var resource := resource_for(source)
	if not ResourceLoader.exists(resource, "ArrayMesh"):
		return
	for item in root.find_children("*", "MeshInstance3D", true, false):
		var body := item as MeshInstance3D
		if body.mesh == null or body.skin == null:
			continue
		if key == "m08" and body.name != &"Stag":
			continue
		if body.has_node("GroundedFit"):
			return
		var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
		if rig == null:
			continue
		var cloth := load(resource) as ArrayMesh
		if cloth == null:
			push_error("Missing fitted mesh for " + source)
			return
		var part := MeshInstance3D.new()
		part.name = "GroundedFit"
		part.skin = body.skin
		part.mesh = cloth
		Finish.dress(part,key)
		part.layers = body.layers
		part.lod_bias = body.lod_bias
		part.cast_shadow = body.cast_shadow
		part.visibility_range_end = body.visibility_range_end
		part.visibility_range_end_margin = body.visibility_range_end_margin
		part.visibility_range_fade_mode = body.visibility_range_fade_mode
		var frame := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
		part.custom_aabb = frame.merge(cloth.get_aabb()).grow(.055)
		body.add_child(part)
		part.skeleton = part.get_path_to(rig)
		return
