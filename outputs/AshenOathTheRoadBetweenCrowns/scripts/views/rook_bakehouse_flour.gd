extends RefCounted

const FLOUR := "res://assets/characters/rook_bakehouse_flour.res"
const CURLS := "res://assets/characters/rook_travel_curls.res"
const PART := ^"BakehouseFlour"
const HEAD_PIN := ^"RookFlourInHair"

## The wardrobe owns the C02 curls. The calling story/work owner decides when
## this particular Rook has actually been carrying flour.
static func set_dusted(owner: Node3D, enabled: bool) -> void:
	var curls := _curls(owner)
	if curls == null: return
	var part := curls.get_node_or_null(PART) as MeshInstance3D
	if part == null:
		if not enabled or curls.skin == null or not ResourceLoader.exists(FLOUR, "ArrayMesh"): return
		var rig := curls.get_node_or_null(curls.skeleton) as Skeleton3D
		if rig == null: return
		var pattern := load(FLOUR) as ArrayMesh
		if pattern == null: return
		part = MeshInstance3D.new()
		part.name = "BakehouseFlour"
		part.mesh = pattern
		part.skin = curls.skin
		part.layers = curls.layers
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_begin = curls.visibility_range_begin
		part.visibility_range_end = curls.visibility_range_end
		part.visibility_range_begin_margin = curls.visibility_range_begin_margin
		part.visibility_range_end_margin = curls.visibility_range_end_margin
		part.visibility_range_fade_mode = curls.visibility_range_fade_mode
		part.lod_bias = curls.lod_bias
		# The same skin now reaches all the way to the left fingers.
		var person := curls.get_parent() as MeshInstance3D
		part.custom_aabb = person.custom_aabb if person.custom_aabb.has_volume() else person.get_aabb().grow(.14)
		curls.add_child(part)
		part.skeleton = part.get_path_to(rig)
	part.visible = enabled
	var pin: BoneAttachment3D = part.get_meta(&"flour_pin", null) as BoneAttachment3D if part.has_meta(&"flour_pin") else null
	if is_instance_valid(pin): pin.visible = enabled

## The pin is attached only when a camera actually requests it. Local +Z is
## the exterior crown normal at the brightest lodged flour on an original curl.
static func marker(owner: Node3D) -> Marker3D:
	var curls := _curls(owner)
	if curls == null: return null
	var part := curls.get_node_or_null(PART) as MeshInstance3D
	if part == null or not part.is_visible_in_tree(): return null
	var rig := curls.get_node_or_null(curls.skeleton) as Skeleton3D
	if rig == null: return null
	var seat := rig.get_node_or_null(HEAD_PIN) as BoneAttachment3D
	if seat != null: return seat.get_node_or_null(^"FlourOnCurl") as Marker3D
	var sample: Dictionary = part.mesh.get_meta(&"flour_mark", {})
	var bone := StringName(sample.get("bone", ""))
	var bind := int(sample.get("bind", -1))
	if bind < 0 or bind >= curls.skin.get_bind_count() or curls.skin.get_bind_name(bind) != bone or rig.find_bone(bone) < 0: return null
	var native_to_head := curls.skin.get_bind_pose(bind)
	var native_outward: Vector3 = sample.normal
	var native_point: Vector3 = sample.point
	var outward := (native_to_head.basis.inverse().transposed() * native_outward).normalized()
	var up := Vector3.UP if absf(outward.dot(Vector3.UP)) < .98 else Vector3.FORWARD
	seat = BoneAttachment3D.new()
	seat.name = "RookFlourInHair"
	rig.add_child(seat)
	seat.bone_name = bone
	var pin := Marker3D.new()
	pin.name = "FlourOnCurl"
	pin.transform = Transform3D(Basis.looking_at(-outward, up), native_to_head * native_point)
	seat.add_child(pin)
	part.set_meta(&"flour_pin", seat)
	return pin

static func _curls(owner: Node3D) -> MeshInstance3D:
	if not is_instance_valid(owner): return null
	var body: Node = owner if owner.name == &"C02_MotionFittedAssembly" else owner.find_child("C02_MotionFittedAssembly", true, false)
	if body == null: return null
	var curls := body.get_node_or_null(^"RookTravelCurls") as MeshInstance3D
	return curls if curls != null and curls.mesh != null and curls.mesh.resource_path == CURLS else null
