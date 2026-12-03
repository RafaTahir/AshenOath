extends RefCounted
## Installed by LensEmptyWatch after its named-actor and empty-hand checks.
## Missing streamed art leaves the original, sword-free watchman in place.

const PLATE := "res://assets/characters/len_empty_watch_plate.res"
const HEAD := "res://assets/characters/len_unfinished_profile.scn"


static func install(plate: MeshInstance3D, rig: Skeleton3D) -> MeshInstance3D:
	if not is_instance_valid(plate) or not is_instance_valid(rig) or plate.mesh == null or plate.skin == null:
		return null
	var existing := plate.get_node_or_null("LensUnfinishedProfile/UnfinishedFace") as MeshInstance3D
	if existing != null: return existing
	if not ResourceLoader.exists(PLATE) or not ResourceLoader.exists(HEAD): return null
	var body := load(PLATE) as ArrayMesh
	var packed_head := load(HEAD) as PackedScene
	if body == null or packed_head == null or body.get_surface_count() != 2: return null
	var head := packed_head.instantiate() as Node3D
	if head == null: return null
	var visor := head.get_node_or_null("OpenedSallet") as MeshInstance3D
	var cavity := head.get_node_or_null("InsideTheSallet") as MeshInstance3D
	var face := head.get_node_or_null("UnfinishedFace") as MeshInstance3D
	if visor == null or cavity == null or face == null or face.find_blend_shape_by_name("HearingHisName") != 0:
		head.free()
		return null
	var iron := plate.get_active_material(0)
	var linen := plate.get_active_material(1)
	var region := plate.custom_aabb if plate.custom_aabb.has_volume() else plate.get_aabb()
	plate.add_child(head)
	for piece: MeshInstance3D in [visor, cavity, face]:
		piece.skeleton = piece.get_path_to(rig)
		piece.skin = plate.skin
		piece.layers = plate.layers
		piece.cast_shadow = plate.cast_shadow
		piece.visibility_range_begin = plate.visibility_range_begin
		piece.visibility_range_end = plate.visibility_range_end
		piece.visibility_range_begin_margin = plate.visibility_range_begin_margin
		piece.visibility_range_end_margin = plate.visibility_range_end_margin
		piece.visibility_range_fade_mode = plate.visibility_range_fade_mode
		piece.lod_bias = plate.lod_bias
		piece.custom_aabb = region
	visor.set_surface_override_material(0, iron)
	plate.mesh = body
	plate.set_surface_override_material(0, iron)
	plate.set_surface_override_material(1, linen)
	face.set_blend_shape_value(0, 0.28)
	return face


## The same watch/delivery clock that owns the searching hands owns the
## slight displacements. Pausing or opening History holds the current face.
static func advance(face: MeshInstance3D, watch_time: float, name_pause: float,
		settled: bool, reduced_motion: bool, delta: float) -> void:
	if not is_instance_valid(face): return
	if reduced_motion:
		face.set_blend_shape_value(0, 0.28)
		return
	if delta <= 0.0: return
	var target := 0.26 + 0.20 * sin(TAU * watch_time / 4.8)
	if settled:
		target = 0.28
	elif name_pause > 0.0:
		target = 1.0
	var gathered := move_toward(face.get_blend_shape_value(0), target, delta * (2.9 if name_pause > 0.0 else 0.94))
	face.set_blend_shape_value(0, gathered)
