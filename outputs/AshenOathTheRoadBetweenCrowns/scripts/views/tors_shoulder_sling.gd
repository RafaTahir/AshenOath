extends Node3D

## The splints belong on the left forearm socket. The sling shares Tor's body
## skin so its knot stays on his opposite shoulder as the supported arm moves.
@export var shoulder_cloth: ArrayMesh
var cloth: MeshInstance3D

func mount_on(smith: Node3D, rig: Skeleton3D) -> void:
	if cloth != null or shoulder_cloth == null or not is_instance_valid(smith): return
	var body := smith.find_child("C04_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.get_node_or_null(body.skeleton) != rig: return
	cloth = MeshInstance3D.new()
	cloth.name = "LinenOverTorsRightShoulder"
	cloth.mesh = shoulder_cloth
	cloth.skin = body.skin
	cloth.layers = body.layers
	cloth.lod_bias = body.lod_bias
	cloth.cast_shadow = body.cast_shadow
	cloth.visibility_range_begin = body.visibility_range_begin
	cloth.visibility_range_end = body.visibility_range_end
	cloth.visibility_range_begin_margin = body.visibility_range_begin_margin
	cloth.visibility_range_end_margin = body.visibility_range_end_margin
	cloth.visibility_range_fade_mode = body.visibility_range_fade_mode
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	cloth.custom_aabb = bounds.merge(shoulder_cloth.get_aabb())
	body.add_child(cloth)
	cloth.skeleton = cloth.get_path_to(rig)
	visibility_changed.connect(_follow_splint_visibility)
	_follow_splint_visibility()

func _follow_splint_visibility() -> void:
	if is_instance_valid(cloth): cloth.visible = is_visible_in_tree()

func _exit_tree() -> void:
	if is_instance_valid(cloth):
		cloth.hide()
		cloth.queue_free()
	cloth = null
