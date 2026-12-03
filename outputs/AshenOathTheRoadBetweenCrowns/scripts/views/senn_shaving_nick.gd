extends RefCounted
## Skin finish for the senn/captain_senn named wardrobe slot. The original
## C07 skin, native grey crop, eye pass and jaw animation remain the owners.
const ART := "res://assets/characters/senn_shaving_nick.res"
const FIT := &"SennsRazorPass"
const CHIN := &"SennShavingNick"
const PULP := &"SennRightIndexPad"
const CACHE := &"senn_fitted_shaving_pass"


class Contact:
	extends Marker3D
	var rig: Skeleton3D
	var surface: MeshInstance3D
	var skin_body: MeshInstance3D
	var joints := PackedInt32Array()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var weights := PackedFloat32Array()
	var following := false

	func bind(data: Dictionary, body: MeshInstance3D, skeleton: Skeleton3D, piece: MeshInstance3D, chin: bool) -> bool:
		rig = skeleton
		surface = piece
		skin_body = body
		var bind_by_name := {}
		for i in body.skin.get_bind_count():
			var key := body.skin.get_bind_name(i)
			if key == &"" and body.skin.get_bind_bone(i)>=0: key = rig.get_bone_name(body.skin.get_bind_bone(i))
			bind_by_name[key] = body.skin.get_bind_pose(i)
		for corner: Dictionary in data.get("samples",[]):
			var name_on_rig := StringName(corner.bone)
			if not bind_by_name.has(name_on_rig): return false
			var bone := rig.find_bone(name_on_rig)
			if bone<0: return false
			var inverse: Transform3D = bind_by_name[name_on_rig]
			var position_on_mesh: Vector3 = corner.point
			var normal_on_mesh: Vector3 = corner.normal
			# The chin film lies 0.115 mm above this face. Each original
			# triangle corner carries its own exact animated sample.
			if chin: position_on_mesh += normal_on_mesh*.000115
			joints.append(bone)
			points.append(inverse*position_on_mesh)
			normals.append(inverse.basis.inverse().transposed()*normal_on_mesh)
			weights.append(float(corner.weight))
		return not joints.is_empty()

	func available() -> bool:
		return is_instance_valid(surface) and surface.is_inside_tree() and surface.is_visible_in_tree() and surface.layers!=0 and is_instance_valid(skin_body) and skin_body.layers!=0 and skin_body.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and is_instance_valid(rig) and not surface.is_queued_for_deletion()

	func locate() -> Transform3D:
		if not available(): return Transform3D(Basis.IDENTITY,Vector3.INF)
		var center := Vector3.ZERO
		var normal := Vector3.ZERO
		var total := 0.
		for i in joints.size():
			var pose := rig.get_bone_global_pose(joints[i])
			center += (pose*points[i])*weights[i]
			normal += (pose.basis.inverse().transposed()*normals[i])*weights[i]
			total += weights[i]
		normal = (rig.global_basis.inverse().transposed()*normal).normalized()
		if normal.is_zero_approx() or total<=0.: return Transform3D(Basis.IDENTITY,Vector3.INF)
		var up := Vector3.UP if absf(normal.dot(Vector3.UP))<.96 else Vector3.BACK
		return Transform3D(Basis.looking_at(-normal,up),rig.to_global(center/total))

	func start() -> void:
		following = true
		_refresh()
		if not rig.skeleton_updated.is_connected(_refresh): rig.skeleton_updated.connect(_refresh)

	func stop() -> void:
		following = false
		if is_instance_valid(rig) and rig.skeleton_updated.is_connected(_refresh): rig.skeleton_updated.disconnect(_refresh)

	func _refresh() -> void:
		if not available():
			stop()
			return
		var now := locate()
		if now.origin.is_finite(): global_transform = now

	func _exit_tree() -> void:
		stop()


static func attach(owner: Node3D) -> void:
	if not is_instance_valid(owner): return
	var body := owner.find_child("C07_MotionFittedAssembly",true,false) as MeshInstance3D
	if body==null or body.skin==null or body.mesh==null or body.has_node(NodePath(FIT)): return
	var skeleton := body.get_node_or_null(body.skeleton) as Skeleton3D
	if skeleton==null or not ResourceLoader.exists(ART,"ArrayMesh"): return
	var art := load(ART) as ArrayMesh
	if art==null or not art.has_meta("chin") or not art.has_meta("right_index_pad"): return
	var original := art.surface_get_material(0) as ShaderMaterial
	if original==null: return
	var piece := MeshInstance3D.new()
	piece.name = FIT
	piece.mesh = art
	piece.skin = body.skin
	piece.layers = body.layers
	piece.lod_bias = body.lod_bias
	piece.custom_aabb = body.custom_aabb if body.custom_aabb.has_volume() else body.get_aabb()
	piece.visibility_range_begin = body.visibility_range_begin
	piece.visibility_range_end = body.visibility_range_end
	piece.visibility_range_end_margin = body.visibility_range_end_margin
	piece.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.set_surface_override_material(0,original.duplicate(false) as ShaderMaterial)
	for key: StringName in [CHIN,PULP]:
		var pin := Contact.new()
		pin.name = key
		if not pin.bind(art.get_meta("chin" if key==CHIN else "right_index_pad"),body,skeleton,piece,key==CHIN):
			pin.free()
			piece.free()
			return
		piece.add_child(pin)
	body.add_child(piece)
	piece.skeleton = piece.get_path_to(skeleton)
	owner.set_meta(CACHE,weakref(piece))


static func _piece(owner: Node3D) -> MeshInstance3D:
	if not is_instance_valid(owner): return null
	var cached: WeakRef = owner.get_meta(CACHE,null) if owner.has_meta(CACHE) else null
	var mesh := cached.get_ref() as MeshInstance3D if cached!=null else null
	if is_instance_valid(mesh) and not mesh.is_queued_for_deletion(): return mesh
	mesh = owner.find_child(str(FIT),true,false) as MeshInstance3D
	if mesh!=null: owner.set_meta(CACHE,weakref(mesh))
	return mesh


static func _contact(owner: Node3D, key: StringName) -> Marker3D:
	var mesh := _piece(owner)
	if mesh==null: return null
	var pin := mesh.get_node_or_null(NodePath(key)) as Contact
	if pin==null or not pin.available(): return null
	if not pin.following: pin.start()
	else: pin._refresh()
	return pin


static func marker(owner: Node3D) -> Marker3D:
	return _contact(owner,CHIN)


static func index_pad(owner: Node3D) -> Marker3D:
	return _contact(owner,PULP)


## Synchronous sampling for an arm modifier running before skeleton_updated.
static func sample(pin: Marker3D) -> Transform3D:
	var contact := pin as Contact
	return contact.locate() if is_instance_valid(contact) else Transform3D(Basis.IDENTITY,Vector3.INF)


static func set_fresh(owner: Node3D, amount: float) -> void:
	var mesh := _piece(owner)
	if mesh==null: return
	var finish := mesh.get_surface_override_material(0) as ShaderMaterial
	if finish!=null: finish.set_shader_parameter("fresh",clampf(amount,0.,1.) if is_finite(amount) else 0.)


static func rest(owner: Node3D) -> void:
	var mesh := _piece(owner)
	if mesh==null: return
	for key: StringName in [CHIN,PULP]:
		var pin := mesh.get_node_or_null(NodePath(key)) as Contact
		if pin!=null: pin.stop()
