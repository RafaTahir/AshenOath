extends RefCounted

const RIBBON := "res://assets_external/characters_prepared/characters/senn_cut_oath_ribbon.res"
const HAND := "res://assets/characters/senn_healed_little_finger.scn"
const CLOTHING_SURFACE := 1

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C07_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.skin == null or body.mesh == null:
		return
	_fit_hand(body)
	if body.mesh.resource_path == RIBBON:
		return
	if not ResourceLoader.exists(RIBBON, "ArrayMesh"):
		return
	var fitted := load(RIBBON) as ArrayMesh
	if fitted == null or fitted.get_surface_count() != body.mesh.get_surface_count():
		return
	body.mesh = fitted
	body.set_surface_override_material(CLOTHING_SURFACE, fitted.surface_get_material(CLOTHING_SURFACE))

static func _fit_hand(body: MeshInstance3D) -> void:
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or rig.has_node(^"SennHealedLittleFinger") or not ResourceLoader.exists(HAND, "PackedScene"):
		return
	var fit := load(HAND) as PackedScene
	if fit != null:
		rig.add_child(fit.instantiate())
