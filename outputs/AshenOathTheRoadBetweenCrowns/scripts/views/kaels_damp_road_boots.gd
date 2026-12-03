extends RefCounted

const ART := "res://assets/characters/kaels_damp_road_boots.res"
const FINISH := preload("res://scripts/views/kaels_damp_road_boots.gdshader")
const LABEL := ^"KaelsDampRoadBoots"

static func wear(visual: Node3D, early_road: bool, player: CharacterBody3D) -> void:
	var weak_boots := visual.get_meta("road_boot_finish", null) as WeakRef if visual.has_meta("road_boot_finish") else null
	var boots := weak_boots.get_ref() as MeshInstance3D if weak_boots != null else null
	if is_instance_valid(boots):
		boots.visible = early_road
		return
	if not early_road or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var original := visual.find_child("P01_MotionFittedAssembly",true,false) as MeshInstance3D
	if original == null or original.skin == null or original.mesh == null: return
	var rig := original.get_node_or_null(original.skeleton) as Skeleton3D
	var native := original.mesh as ArrayMesh
	if rig == null or native == null: return
	var slot := native.surface_find_by_name("Kael_MI_Peasant")
	if slot < 0: return
	var coat := original.get_active_material(slot) as StandardMaterial3D
	if coat == null or coat.albedo_texture == null: return
	var mesh := load(ART) as ArrayMesh
	if mesh == null: return
	var wet := ShaderMaterial.new()
	wet.shader = FINISH
	wet.render_priority = -2
	wet.set_shader_parameter("leather",coat.albedo_texture)
	wet.set_shader_parameter("tint",coat.albedo_color)
	wet.set_shader_parameter("leather_scale",Vector2(coat.uv1_scale.x,coat.uv1_scale.y))
	wet.set_shader_parameter("leather_offset",Vector2(coat.uv1_offset.x,coat.uv1_offset.y))
	wet.set_shader_parameter("original_roughness",coat.roughness)
	boots = MeshInstance3D.new()
	boots.name = LABEL.get_name(0)
	boots.mesh = mesh
	boots.set_surface_override_material(0,wet)
	boots.skin = original.skin
	boots.cast_shadow = original.cast_shadow
	boots.layers = original.layers
	boots.lod_bias = original.lod_bias
	boots.custom_aabb = original.custom_aabb if original.custom_aabb.has_volume() else original.get_aabb()
	original.add_child(boots)
	boots.skeleton = boots.get_path_to(rig)
	visual.set_meta("road_boot_finish", weakref(boots))
	# A streamed P01 can arrive after close view cached its regular geometry.
	# Give this new detail the same restoration point as the leather beneath it.
	if player._camera_close_view:
		player._camera_body_shadows[boots] = player._camera_body_shadows.get(original,GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
