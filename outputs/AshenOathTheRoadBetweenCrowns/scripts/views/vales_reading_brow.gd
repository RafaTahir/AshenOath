extends RefCounted
## Retain Vale's own speaking-skin color, lighting, and tangent frame. The
## supplementary UV channel carries only the short forehead relief.

const SCULPT := "res://assets/characters/vales_reading_brow.res"

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C09_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node(^"ValesReadingBrow"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var skin_material := body.get_active_material(0) as BaseMaterial3D
	if rig == null or skin_material == null or skin_material.detail_enabled or skin_material.next_pass != null: return
	if not ResourceLoader.exists(SCULPT,"ArrayMesh"): return
	var surface := load(SCULPT) as ArrayMesh
	if surface == null: return
	var drawing := surface.surface_get_material(0) as StandardMaterial3D
	if drawing == null: return
	var skin := skin_material.duplicate(false) as BaseMaterial3D
	skin.detail_enabled = true
	skin.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	skin.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	skin.detail_albedo = drawing.detail_albedo
	skin.detail_normal = drawing.detail_normal
	var brow := MeshInstance3D.new()
	brow.name = "ValesReadingBrow"
	brow.mesh = surface
	brow.skin = body.skin
	brow.set_surface_override_material(0,skin)
	brow.layers = body.layers
	brow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	brow.lod_bias = body.lod_bias
	brow.visibility_range_begin = body.visibility_range_begin
	brow.visibility_range_end = body.visibility_range_end
	brow.visibility_range_begin_margin = body.visibility_range_begin_margin
	brow.visibility_range_end_margin = body.visibility_range_end_margin
	brow.visibility_range_fade_mode = body.visibility_range_fade_mode
	brow.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(brow)
	brow.skeleton = brow.get_path_to(rig)
