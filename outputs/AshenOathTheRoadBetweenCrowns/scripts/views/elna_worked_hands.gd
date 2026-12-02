extends RefCounted

const FINISH := "res://assets/characters/elna_worked_hands.res"
const HAND_ATLAS := "res://assets_external/design_pack_v1/humans/textures/color_10e8b72d114b29935cfe14a99cfe43b93bfb06242c9023d19519b6d819ea0a6b.png"
const HAND_SURFACE := 2

static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	if body == null or body.mesh == null or body.mesh.get_surface_count() <= HAND_SURFACE:
		return
	var source := body.get_active_material(HAND_SURFACE) as BaseMaterial3D
	if source == null or source.next_pass != null or source.albedo_texture == null or source.albedo_texture.resource_path != HAND_ATLAS:
		return
	if not ResourceLoader.exists(FINISH):
		return
	var paint := load(FINISH) as ShaderMaterial
	if paint == null:
		return
	var hand := source.duplicate(false) as BaseMaterial3D
	hand.next_pass = paint
	body.set_surface_override_material(HAND_SURFACE, hand)
