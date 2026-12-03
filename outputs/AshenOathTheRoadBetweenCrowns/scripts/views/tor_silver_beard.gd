extends RefCounted

const GROOM := "res://assets/characters/tor_silver_beard.res"
const CHEEK := "res://assets/characters/tors_healed_cheek.res"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C04_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("TorClippedBeard"):
		return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton == null or not ResourceLoader.exists(GROOM, "ArrayMesh"):
		return
	var cut := load(GROOM) as ArrayMesh
	if cut == null:
		return
	var hair := MeshInstance3D.new()
	hair.name = "TorClippedBeard"
	hair.mesh = cut
	hair.skin = body.skin
	hair.layers = body.layers
	hair.lod_bias = body.lod_bias
	hair.visibility_range_begin = body.visibility_range_begin
	hair.visibility_range_end = body.visibility_range_end
	hair.visibility_range_begin_margin = body.visibility_range_begin_margin
	hair.visibility_range_end_margin = body.visibility_range_end_margin
	hair.visibility_range_fade_mode = body.visibility_range_fade_mode
	hair.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	# The native chin already casts the beard's silhouette. Its clipped fibres
	# sit within a millimetre of it and do not need a second shadow pass.
	hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(hair)
	hair.skeleton = hair.get_path_to(skeleton)
	_fit_cheek(body,skeleton)

static func _fit_cheek(body: MeshInstance3D, rig: Skeleton3D) -> void:
	var skin := body.get_active_material(0) as BaseMaterial3D
	if skin==null or skin.albedo_texture==null or not ResourceLoader.exists(CHEEK,"ArrayMesh"): return
	var cut := load(CHEEK) as ArrayMesh
	if cut==null: return
	var finish := cut.surface_get_material(0).duplicate(false) as ShaderMaterial
	finish.set_shader_parameter(&"native_skin",skin.albedo_texture)
	finish.set_shader_parameter(&"native_tint",skin.albedo_color)
	finish.set_shader_parameter(&"skin_roughness",skin.roughness)
	var cheek := MeshInstance3D.new()
	cheek.name = &"TorsHealedCheek"
	cheek.mesh = cut
	cheek.set_surface_override_material(0,finish)
	cheek.skin = body.skin
	cheek.layers = body.layers
	cheek.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cheek.lod_bias = body.lod_bias
	cheek.visibility_range_end = body.visibility_range_end
	cheek.visibility_range_end_margin = body.visibility_range_end_margin
	cheek.visibility_range_fade_mode = body.visibility_range_fade_mode
	cheek.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(cheek)
	cheek.skeleton = cheek.get_path_to(rig)
