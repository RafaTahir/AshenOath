extends SceneTree
## Offline surface and pigment interchange from the native, accepted road call.
const M19 := "res://assets_external/characters_prepared/monsters/6402484f7fbcf29644f7b96f.scn"
const ART := "res://assets/characters/wychwood_raider_"
var transforms: Array[Transform3D] = []
var normal_frames: Array[Basis] = []
var foot_links := PackedFloat32Array()
var output: Array[Dictionary] = []
var directory := ""

func _initialize() -> void:
	directory = OS.get_cmdline_user_args()[0]
	var figure := (load(M19) as PackedScene).instantiate()
	var body := figure.find_child("M19_Connected_Anatomy_SkinnedAssembly", true, false) as MeshInstance3D
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var idle := (load(ART + "motion.res") as AnimationLibrary).get_animation("Idle")
	var yielding := load(ART + "road_answer.res") as Animation
	rig.reset_bone_poses()
	_sample(rig, idle, 0.)
	_sample(rig, yielding, yielding.length)
	var foot_frame := Basis.IDENTITY
	var shoulder_frame := Basis.IDENTITY
	for i in body.skin.get_bind_count():
		var bone := String(body.skin.get_bind_name(i))
		var index := rig.find_bone(bone)
		if index < 0:
			index = body.skin.get_bind_bone(i)
			bone = rig.get_bone_name(index)
		var frame := rig.get_bone_global_pose(index) * body.skin.get_bind_pose(i)
		transforms.append(frame)
		normal_frames.append(frame.basis.inverse().transposed())
		foot_links.append(1. if bone in ["foot_l","ball_l","calf_l"] or bone.begins_with("toe") and bone.ends_with("_l") else 0.)
		if bone == "foot_l": foot_frame = frame.basis.orthonormalized()
		if bone == "spine_03": shoulder_frame = frame.basis.orthonormalized()
	_export(body.mesh, "body")
	for part in ["regalia","freight_boards","shadowed_cheek","bound_foot"]:
		_export(load(ART + part + ".res") as ArrayMesh, part)
	var file := FileAccess.open(directory.path_join("passage.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"surfaces":output, "foot_side":_vec(foot_frame.x), "foot_front":_vec(foot_frame.z),
		"chest_side":_vec(shoulder_frame.x), "chest_front":_vec(shoulder_frame.z)}))
	file.close()
	figure.free()
	quit()

func _sample(skeleton: Skeleton3D, clip: Animation, time: float) -> void:
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		if path.get_subname_count() == 0: continue
		var id := skeleton.find_bone(path.get_subname(0))
		if id < 0: continue
		match clip.track_get_type(i):
			Animation.TYPE_POSITION_3D: skeleton.set_bone_pose_position(id,clip.position_track_interpolate(i,time))
			Animation.TYPE_ROTATION_3D: skeleton.set_bone_pose_rotation(id,clip.rotation_track_interpolate(i,time))
			Animation.TYPE_SCALE_3D: skeleton.set_bone_pose_scale(id,clip.scale_track_interpolate(i,time))

func _vec(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func _export(mesh: ArrayMesh, kind: String) -> void:
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty(): indices = PackedInt32Array(range(points.size()))
		var material := mesh.surface_get_material(s) as BaseMaterial3D
		var color := material.albedo_color if material != null else Color.WHITE
		var map := ""
		if material != null and material.albedo_texture != null:
			var image := material.albedo_texture.get_image()
			if image != null:
				if image.is_compressed(): image.decompress()
				map = "%s_%d.png" % [kind,s]
				image.save_png(directory.path_join(map))
		var stride := int(bones.size()/points.size())
		var vertices := []
		var directions := []
		var pigments := []
		var amount := []
		var uvs := []
		for i in points.size():
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			var left := 0.
			for k in stride:
				var j := i*stride + k
				if weights[j] <= 0.: continue
				var bone := bones[j]
				p += transforms[bone] * points[i] * weights[j]
				n += normal_frames[bone] * normals[i] * weights[j]
				left += foot_links[bone] * weights[j]
			vertices.append(_vec(p))
			directions.append(_vec(n.normalized()))
			amount.append(left)
			var tint := color
			if a[Mesh.ARRAY_COLOR] != null and (material == null or material.vertex_color_use_as_albedo):
				tint *= a[Mesh.ARRAY_COLOR][i]
			pigments.append([tint.r,tint.g,tint.b,1.])
			var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][i] if a[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO
			uvs.append([uv.x,uv.y])
		output.append({"group":kind,"p":vertices,"n":directions,"uv":uvs,"pigment":pigments,
			"left":amount,"map":map,"tri":Array(indices)})
