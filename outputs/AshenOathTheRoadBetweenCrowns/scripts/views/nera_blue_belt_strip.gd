extends RefCounted
## Called by the named Nera wardrobe route; the opening pack can hydrate
## independently of the optional C12 mesh.

const STRIP := "res://assets/characters/nera_blue_belt_strip.res"


static func attach(owner: Node3D) -> void:
	var body := owner.find_child("C12_MotionFittedAssembly",true,false) as MeshInstance3D
	if body == null or body.skin == null or body.has_node("NerasBlueBeltStrip"): return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(STRIP,"ArrayMesh"): return
	var cloth := load(STRIP) as ArrayMesh
	if cloth == null: return
	var strip := MeshInstance3D.new()
	strip.name="NerasBlueBeltStrip"
	strip.mesh=cloth
	strip.skin=body.skin
	strip.layers=body.layers
	strip.cast_shadow=body.cast_shadow
	strip.visibility_range_begin=body.visibility_range_begin
	strip.visibility_range_end=body.visibility_range_end
	strip.visibility_range_begin_margin=body.visibility_range_begin_margin
	strip.visibility_range_end_margin=body.visibility_range_end_margin
	strip.visibility_range_fade_mode=body.visibility_range_fade_mode
	strip.lod_bias=body.lod_bias
	strip.custom_aabb=body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	body.add_child(strip)
	strip.skeleton=strip.get_path_to(rig)
