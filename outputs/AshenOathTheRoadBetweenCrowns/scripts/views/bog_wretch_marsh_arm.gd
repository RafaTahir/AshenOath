extends RefCounted

## The creature's arm growth and the smaller fallen portion have the same torn
## fork. The encounter owner controls when the latter actually reaches ground.
const LIMB := "res://assets/characters/bog_wretch/bog_wretch_marsh_arm.res"
const SHED := "res://assets/characters/bog_wretch/shed_marsh_weed.res"
const HIDE := "M03_WaterloggedOliveHide"
const ARM := ^"WretchForearmWeed"
const SOCKET := ^"RightMarshForkSocket"
const FORK := ^"ForkInWeed"
const FALLEN := ^"ShedMarshWeed"

static func attach(mapped: Node3D) -> void:
	if not is_instance_valid(mapped): return
	var body := _hide(mapped)
	if body == null or body.has_node(ARM) or body.skin == null: return
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null or not ResourceLoader.exists(LIMB,"ArrayMesh"): return
	var cut := load(LIMB) as ArrayMesh
	if cut == null or StringName(cut.get_meta(&"source_mesh",&"")) != body.name: return
	var sleeve := MeshInstance3D.new()
	sleeve.name = ARM.get_name(0)
	sleeve.mesh = cut
	sleeve.skin = body.skin
	sleeve.cast_shadow = body.cast_shadow
	sleeve.layers = body.layers
	sleeve.visibility_range_begin = body.visibility_range_begin
	sleeve.visibility_range_end = body.visibility_range_end
	sleeve.visibility_range_begin_margin = body.visibility_range_begin_margin
	sleeve.visibility_range_end_margin = body.visibility_range_end_margin
	sleeve.visibility_range_fade_mode = body.visibility_range_fade_mode
	sleeve.lod_bias = body.lod_bias
	var bounds := body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	sleeve.custom_aabb = bounds.grow(.055)
	body.add_child(sleeve)
	sleeve.skeleton = sleeve.get_path_to(rig)

static func marker(mapped: Node3D) -> Marker3D:
	if not is_instance_valid(mapped): return null
	var body := _hide(mapped)
	if body == null or body.skin == null or body.layers == 0: return null
	var sleeve := body.get_node_or_null(ARM) as MeshInstance3D
	if sleeve == null or not sleeve.is_visible_in_tree(): return null
	var rig := body.get_node_or_null(body.skeleton) as Skeleton3D
	if rig == null: return null
	var socket := rig.get_node_or_null(SOCKET) as BoneAttachment3D
	if socket != null: return socket.get_node_or_null(FORK) as Marker3D
	var sample: Dictionary = sleeve.mesh.get_meta(&"fork")
	var slot := int(sample.bind)
	if slot < 0 or slot >= body.skin.get_bind_count(): return null
	var joint := rig.find_bone(body.skin.get_bind_name(slot))
	if joint < 0: joint = body.skin.get_bind_bone(slot)
	if joint < 0 or rig.get_bone_name(joint) != &"lowerarm_r": return null
	socket = BoneAttachment3D.new()
	socket.name = SOCKET.get_name(0)
	rig.add_child(socket)
	socket.bone_idx = joint
	return _add_pin(socket,sample,body.skin.get_bind_pose(slot))

static func leave_weed(parent: Node3D) -> Node3D:
	if not is_instance_valid(parent): return null
	var settled := parent.get_node_or_null(FALLEN) as MeshInstance3D
	if settled != null: return settled
	if not ResourceLoader.exists(SHED,"ArrayMesh"): return null
	var clump := load(SHED) as ArrayMesh
	if clump == null: return null
	settled = MeshInstance3D.new()
	settled.name = FALLEN.get_name(0)
	settled.mesh = clump
	parent.add_child(settled)
	_add_pin(settled,clump.get_meta(&"fork"),Transform3D.IDENTITY)
	return settled

static func _hide(mapped: Node3D) -> MeshInstance3D:
	for body: MeshInstance3D in mapped.find_children("*","MeshInstance3D",true,false):
		if body.mesh is ArrayMesh and (body.mesh as ArrayMesh).surface_find_by_name(HIDE)>=0: return body
	return null

static func _add_pin(parent: Node3D,sample: Dictionary,space: Transform3D) -> Marker3D:
	var point: Vector3 = sample.point
	var direction: Vector3 = sample.normal
	var outward := (space.basis.inverse().transposed()*direction).normalized()
	var up := Vector3.UP if absf(outward.dot(Vector3.UP)) < .985 else Vector3.BACK
	var pin := Marker3D.new()
	pin.name = FORK.get_name(0)
	pin.transform = Transform3D(Basis.looking_at(-outward,up),space*point)
	parent.add_child(pin)
	return pin
