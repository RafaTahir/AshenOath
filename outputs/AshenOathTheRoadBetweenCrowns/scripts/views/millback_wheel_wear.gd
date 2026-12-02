extends RefCounted

const CARAPACE := "res://assets/characters/millback_wheel_wear.res"


static func dress(actor: Node3D) -> void:
	var shell := actor.find_child("M10_RuntimeAssembly", true, false) as MeshInstance3D
	if shell == null or shell.skin == null or shell.has_node("WheelWornShell"): return
	var rig := shell.get_node_or_null(shell.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(CARAPACE): return
	var wear := load(CARAPACE) as ArrayMesh
	if wear == null: return
	var edge := MeshInstance3D.new()
	edge.name = "WheelWornShell"
	edge.mesh = wear
	edge.skin = shell.skin
	edge.layers = shell.layers
	edge.visibility_range_begin = shell.visibility_range_begin
	edge.visibility_range_end = shell.visibility_range_end
	edge.visibility_range_begin_margin = shell.visibility_range_begin_margin
	edge.visibility_range_end_margin = shell.visibility_range_end_margin
	edge.visibility_range_fade_mode = shell.visibility_range_fade_mode
	edge.lod_bias = shell.lod_bias
	edge.custom_aabb = shell.custom_aabb if shell.custom_aabb.has_volume() else shell.get_aabb()
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_child(edge)
	edge.skeleton = edge.get_path_to(rig)
