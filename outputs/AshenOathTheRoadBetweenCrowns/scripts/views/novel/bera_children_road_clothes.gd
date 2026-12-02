extends RefCounted

const Siblings = preload("res://scripts/views/novel/bera_grandchildren.gd")
const GARMENTS := {
	Siblings.OLDER: "res://assets/characters/bera_older_smock.res",
	Siblings.YOUNGER: "res://assets/characters/bera_younger_smock.res",
}
const OUTER := 1


static func dress_source(source: Node3D, child: String) -> void:
	if not GARMENTS.has(child):
		return
	var body := source.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.mesh == null or body.has_node("ChildsTravellingSmock"):
		return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	var path: String = GARMENTS[child]
	if rig == null or not ResourceLoader.exists(path, "ArrayMesh"):
		return
	var cut := load(path) as ArrayMesh
	if cut == null:
		return
	var smock := MeshInstance3D.new()
	smock.name = "ChildsTravellingSmock"
	smock.mesh = cut
	smock.skin = body.skin
	smock.layers = body.layers
	smock.cast_shadow = body.cast_shadow
	body.add_child(smock)
	smock.skeleton = smock.get_path_to(rig)
	var yoke := cut.get_meta("shoulder_yoke", null) as StandardMaterial3D
	var native := body.get_active_material(OUTER) as BaseMaterial3D
	if native != null and yoke != null and not native.detail_enabled:
		var dyed := native.duplicate(false) as BaseMaterial3D
		dyed.detail_enabled = true
		dyed.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		dyed.detail_albedo = yoke.detail_albedo
		dyed.detail_mask = yoke.detail_mask
		body.set_surface_override_material(OUTER, dyed)
