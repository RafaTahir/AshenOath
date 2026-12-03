extends SceneTree

const BASE := "res://assets/narrative_props/greyfen/"
const DEST := BASE + "tor_after_the_last_stroke.scn"
const C04 := "blacksmith_tor|res://assets_external/design_pack_v1/humans/C04_Blacksmith_Tor.glb"
var palette: Skin
var bind_index := {}
var figure := Node3D.new()
var rig := Skeleton3D.new()
var mesh := ArrayMesh.new()
var animation := Animation.new()
var material_names := PackedStringArray()
var poses: Array[Array] = []

func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _map(a: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(a[0],a[3],a[6]),Vector3(a[1],a[4],a[7]),Vector3(a[2],a[5],a[8])), Vector3(a[9],a[10],a[11]))

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(catalog[C04].path) as PackedScene).instantiate()
	var body := actor.find_child("C04_MotionFittedAssembly", true, false) as MeshInstance3D
	var donor_rig := body.get_node(body.skeleton) as Skeleton3D
	figure.name = "SmithAfterTheLastStroke"
	rig.name = "TorSkeleton"
	figure.add_child(rig)
	rig.owner = figure
	palette = Skin.new()
	for i in body.skin.get_bind_count():
		var key := body.skin.get_bind_name(i)
		if key == &"": key = donor_rig.get_bone_name(body.skin.get_bind_bone(i))
		palette.add_named_bind(key, body.skin.get_bind_pose(i))
		bind_index[key] = i
	_skeleton(donor_rig, data)
	var donor := body.mesh as ArrayMesh
	_append_native(donor)
	for path: String in ["res://assets/characters/tor_silver_beard.res", "res://assets/characters/tor_forge_hair.res"]:
		_append_native(load(path) as ArrayMesh)
	_sleeves(data)
	_waterline(data)
	_cut_links()
	var smith := MeshInstance3D.new()
	smith.name = "C04AtTheFallenChain"
	smith.mesh = mesh
	smith.skin = palette
	smith.custom_aabb = AABB(Vector3(-.90,-.08,-1.05),Vector3(1.90,1.70,2.15))
	rig.add_child(smith)
	smith.owner = figure
	smith.skeleton = smith.get_path_to(rig)
	var player := AnimationPlayer.new()
	player.name = "HandsAndFace"
	figure.add_child(player)
	player.owner = figure
	var library := AnimationLibrary.new()
	library.add_animation(&"Unclasp", animation)
	player.add_animation_library(&"", library)
	for key: String in data.marks:
		figure.set_meta(key, _vec(data.marks[key]))
	figure.set_meta("material_names", material_names)
	var pc := PackedScene.new()
	var err := pc.pack(figure)
	if err == OK: err = ResourceSaver.save(pc, DEST, ResourceSaver.FLAG_COMPRESS)
	print("Tor after the last stroke: ",error_string(err), " · ",FileAccess.get_file_as_bytes(DEST).size(), " native bytes · eyes ",figure.get_meta("eyes_stares"), " thumb ",figure.get_meta("thumb_held"), " released index ",figure.get_meta("index_opens"))
	actor.free()
	figure.free()
	quit(err)

func _skeleton(source: Skeleton3D, data: Dictionary) -> void:
	for i in source.get_bone_count():
		rig.add_bone(source.get_bone_name(i))
		rig.set_bone_parent(i, source.get_bone_parent(i))
	for frame: Dictionary in data.poses:
		var global_poses: Array[Transform3D] = []
		var local_poses: Array[Transform3D] = []
		for i in source.get_bone_count():
			var id := rig.get_bone_name(i)
			var parent := rig.get_bone_parent(i)
			var parent_world := global_poses[parent] if parent >= 0 else Transform3D.IDENTITY
			var world := parent_world * source.get_bone_rest(i)
			if frame.has(String(id)) and bind_index.has(id):
				world = _map(frame[String(id)]) * palette.get_bind_pose(bind_index[id]).affine_inverse()
			global_poses.append(world)
			local_poses.append(parent_world.affine_inverse() * world)
		poses.append(local_poses)
	animation.resource_name = "His fingers open"
	animation.length = float(data.times[-1])
	for i in rig.get_bone_count():
		var rest: Transform3D = poses[0][i]
		rig.set_bone_rest(i, rest)
		rig.reset_bone_pose(i)
		var path := NodePath("TorSkeleton:" + String(rig.get_bone_name(i)))
		var moves := false
		var turns := false
		for frame: Array in poses:
			var local: Transform3D = frame[i]
			moves = moves or rest.origin.distance_squared_to(local.origin) > 0.0000000001
			turns = turns or rest.basis.orthonormalized().get_rotation_quaternion().angle_to(local.basis.orthonormalized().get_rotation_quaternion()) > .0003
		if moves: _track(path, i, Animation.TYPE_POSITION_3D, data.times)
		if turns: _track(path, i, Animation.TYPE_ROTATION_3D, data.times)

func _track(path: NodePath, bone: int, type: Animation.TrackType, times: Array) -> void:
	var track := animation.add_track(type)
	animation.track_set_path(track, path)
	for t in poses.size():
		var local: Transform3D = poses[t][bone]
		if type == Animation.TYPE_ROTATION_3D:
			animation.rotation_track_insert_key(track, float(times[t]), local.basis.orthonormalized().get_rotation_quaternion())
		else:
			animation.position_track_insert_key(track, float(times[t]), local.origin)

func _append_native(source: ArrayMesh) -> void:
	for i in source.get_surface_count():
		var label := source.surface_get_name(i)
		if label == "ForgeFilings": continue
		var arrays := source.surface_get_arrays(i)
		var flags := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if arrays[Mesh.ARRAY_NORMAL] != null and arrays[Mesh.ARRAY_TANGENT] != null else 0
		if source.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS: flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_name(mesh.get_surface_count()-1, label)
		material_names.append(label)

func _sleeves(data: Dictionary) -> void:
	# Matched rings, pattern, rolled cuffs and stitching from the earlier
	# cemetery C04. Each cuff ends above the moving wrist.
	var linen := load(BASE + "tors_clean_shirt_sleeves.res") as ArrayMesh
	var arrays := linen.surface_get_arrays(0)
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in pos.size():
		var bone := "lowerarm_l" if i < pos.size()/2 else "lowerarm_r"
		var undo := _map(data.sleeve_from[bone]).affine_inverse()
		pos[i] = undo * pos[i]
		normals[i] = (undo.basis * normals[i]).normalized()
		bones.append_array([bind_index[StringName(bone)],0,0,0])
		weights.append_array([1.,0.,0.,0.])
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_name(mesh.get_surface_count()-1, "CleanShirt")
	material_names.append("CleanShirt")

func _waterline(data: Dictionary) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var slots := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for side: String in ["L","R"]:
		var samples: Array = data.waterline.get(side,[])
		var first := points.size()
		for j in samples.size():
			var v: Array = samples[j]
			var p := _vec(v[0])
			var n := _vec(v[1])
			var width := .00006+.00046*sin(PI*j/float(samples.size()-1))
			for offset: float in [-1.,0.,1.]:
				points.append(p + n*.00037 + Vector3.UP*offset*width)
				normals.append((n+Vector3.UP*offset*.62).normalized())
				for k in 4:
					slots.append(bind_index[StringName(v[2][k][0])] if k < v[2].size() else 0)
					weights.append(float(v[2][k][1]) if k < v[2].size() else 0.)
			if j > 0:
				for k in 2:
					var a := first+3*(j-1)+k
					indices.append_array([a,a+1,a+3,a+1,a+4,a+3])
	if indices.is_empty(): return
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=points
	ar[Mesh.ARRAY_NORMAL]=normals
	ar[Mesh.ARRAY_BONES]=slots
	ar[Mesh.ARRAY_WEIGHTS]=weights
	ar[Mesh.ARRAY_INDEX]=indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var damp := StandardMaterial3D.new()
	damp.resource_name = "Moist lower lid"
	damp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	damp.albedo_color=Color(.48,.36,.32,.22)
	damp.roughness=.095
	damp.metallic_specular=.74
	damp.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(mesh.get_surface_count()-1,damp)
	mesh.surface_set_name(mesh.get_surface_count()-1,"LowerLid")
	material_names.append("LowerLid")

func _cut_links() -> void:
	# Take the welded middle link and its plain neighbour directly from
	# the yew iron. Local +X is the long axis; both patterns use an XY loop.
	var length := load(BASE+"tors_repaired_chain.res") as ArrayMesh
	var a := length.surface_get_arrays(0)
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var count := pts.size() / 51
	for j in 2:
		var start := (24 + j) * count
		var p := pts.slice(start,start+count)
		var n := nrm.slice(start,start+count)
		var undo := Basis(Vector3.RIGHT,-PI*.5*j)
		for k in count:
			p[k] = undo*(p[k]-Vector3(.049*j,.91,.189))
			n[k] = undo*n[k]
		var faces := PackedInt32Array()
		for k in idx:
			if k>=start and k<start+count: faces.append(k-start)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=p
		arrays[Mesh.ARRAY_NORMAL]=n
		arrays[Mesh.ARRAY_COLOR]=col.slice(start,start+count)
		arrays[Mesh.ARRAY_INDEX]=faces
		var link := ArrayMesh.new()
		link.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		link.surface_set_material(0,length.surface_get_material(0).duplicate(false))
		var pattern := MeshInstance3D.new()
		pattern.mesh=link
		pattern.name="BrightMend" if j==0 else "PlainLink"
		pattern.hide()
		figure.add_child(pattern)
		pattern.owner=figure
