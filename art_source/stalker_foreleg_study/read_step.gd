extends SceneTree
## Offline interchange of the two native skins in the same held step.

const M02 := "res://assets_external/characters_prepared/monsters/9b917237c5f1da73cb1ee634.scn"
const HUNTERS := "res://assets/characters/wychwood_hunters/"
const WAGON := "res://assets/narrative_props/prologue/brams_departing_wagon.scn"
const LANDMARKS := ["Chest","Neck","Head","Shoulder.R","Arm1.R","Arm2.R","Hand.R","FingB1.R","FingC1.R"]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(ERR_INVALID_PARAMETER)
		return
	var actor := (load(M02) as PackedScene).instantiate()
	var body := actor.find_child("Body_lod0",true,false) as MeshInstance3D
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var movement := load(HUNTERS+"m02_motion.res") as AnimationLibrary
	var idle := movement.get_animation(&"Idle")
	var step := load(HUNTERS+"m02_interrupted_step.res") as Animation
	rig.reset_bone_poses()
	_pose(rig,idle,idle.length*.32,false)
	_pose(rig,step,step.length,true)
	var transforms: Array[Transform3D] = []
	var rest_points := {}
	var right := PackedFloat32Array()
	for i in body.skin.get_bind_count():
		var key := String(body.skin.get_bind_name(i))
		var joint := rig.find_bone(key) if key != "" else body.skin.get_bind_bone(i)
		if key == "": key = str(rig.get_bone_name(joint))
		transforms.append(rig.get_bone_global_pose(joint)*body.skin.get_bind_pose(i))
		if key in ["Arm1.R","Arm2.R"]:
			rest_points[key] = [body.skin.get_bind_pose(i).affine_inverse().origin, rig.get_bone_global_rest(joint).origin]
		right.append(1. if key.ends_with(".R") and (key.begins_with("Shoulder") or key.begins_with("Arm") or key.begins_with("Hand") or key.begins_with("Fing")) else 0.)
	var upper: Array = rest_points["Arm1.R"]
	var lower: Array = rest_points["Arm2.R"]
	var metres_per_rig_unit := Vector3(upper[0]).distance_to(lower[0])/Vector3(upper[1]).distance_to(lower[1])
	var marks := {}
	for name_: String in LANDMARKS:
		marks[name_] = _array(rig.get_bone_global_pose(rig.find_bone(name_)).origin)
	var sections: Array = []
	sections.append_array(_surface_rows(body.mesh,"body",transforms,right))
	sections.append_array(_surface_rows(load(HUNTERS+"m02_vanes.res"),"vanes",transforms,right))
	sections.append_array(_surface_rows(load(HUNTERS+"m02_closed_eye.res"),"socket",transforms,right))
	actor.free()
	var wagon := (load(WAGON) as PackedScene).instantiate()
	var rim := wagon.get_node(^"Cart/RightWheel") as MeshInstance3D
	sections.append_array(_surface_rows(rim.mesh,"wheel",[],PackedFloat32Array()))
	wagon.free()
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if file == null:
		quit(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({"marks":marks,"metres_per_rig_unit":metres_per_rig_unit,"surfaces":sections}))
	file.close()
	print("Original M02 landmarks at the arrested step ",marks)
	quit()

func _pose(rig: Skeleton3D, clip: Animation, time: float, additive: bool) -> void:
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		if path.get_subname_count() == 0: continue
		var bone := rig.find_bone(path.get_subname(0))
		if bone < 0: continue
		match clip.track_get_type(i):
			Animation.TYPE_POSITION_3D: rig.set_bone_pose_position(bone,clip.position_track_interpolate(i,time))
			Animation.TYPE_SCALE_3D: rig.set_bone_pose_scale(bone,clip.scale_track_interpolate(i,time))
			Animation.TYPE_ROTATION_3D:
				var sampled := clip.rotation_track_interpolate(i,time)
				if additive: sampled = (rig.get_bone_pose_rotation(bone)*sampled).normalized()
				rig.set_bone_pose_rotation(bone,sampled)

func _array(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func _surface_rows(mesh: Mesh, kind: String, transforms: Array, right: PackedFloat32Array) -> Array:
	var result := []
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var vertices := []
		var normals := []
		var arm_weight := []
		var uvs := []
		var colors := []
		var material := mesh.surface_get_material(surface) as BaseMaterial3D
		var color := material.albedo_color if material != null else Color(.37,.32,.25)
		var skinned := not transforms.is_empty()
		var stride := int(arrays[Mesh.ARRAY_BONES].size()/p.size()) if skinned else 0
		for i in p.size():
			var point := p[i]
			var normal := n[i]
			var limb := 0.
			if skinned:
				point = Vector3.ZERO
				normal = Vector3.ZERO
				for k in stride:
					var index := i*stride+k
					var weight: float = arrays[Mesh.ARRAY_WEIGHTS][index]
					if weight <= 0.: continue
					var slot: int = arrays[Mesh.ARRAY_BONES][index]
					var frame: Transform3D = transforms[slot]
					point += (frame*p[i])*weight
					normal += (frame.basis.inverse().transposed()*n[i])*weight
					limb += right[slot]*weight
			vertices.append(_array(point))
			normals.append(_array(normal.normalized()))
			arm_weight.append(limb)
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
				uvs.append([uv.x,uv.y])
			if kind != "body":
				var pigment := color
				if arrays[Mesh.ARRAY_COLOR] != null: pigment *= arrays[Mesh.ARRAY_COLOR][i]
				colors.append([pigment.r,pigment.g,pigment.b,pigment.a])
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null: indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty(): indices = PackedInt32Array(range(p.size()))
		result.append({"kind":kind,"surface":(mesh as ArrayMesh).surface_get_name(surface),"p":vertices,
			"n":normals,"arm":arm_weight,"uv":uvs,"color":colors,"tri":Array(indices)})
	return result
