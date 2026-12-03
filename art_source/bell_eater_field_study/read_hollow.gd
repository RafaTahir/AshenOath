extends SceneTree

const KEY := "bell_eater_boss|res://assets_external/design_pack_v1/creatures/M05_Bell_Eater.glb"
const BRONZE := "res://assets/characters/bell_eaters_swinging_clapper.res"
var bones: Array[Transform3D] = []
var normals: Array[Basis] = []
var parts: Array[Dictionary] = []
var stream: FileAccess

func _initialize() -> void:
	var directory := OS.get_cmdline_user_args()[0]
	var catalogue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var giant := (load(catalogue[KEY].path) as PackedScene).instantiate()
	root.add_child(giant)
	var body := giant.find_child("M05_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var player := giant.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if player == null: push_error("Missing M05 animation player"); quit(1); return
	var idle: Animation
	for name_key in player.get_animation_list():
		if str(name_key).get_file() == "Idle":
			idle = player.get_animation(name_key)
			# The actor has just entered the SceneTree. Sample the authored tracks
			# on the actual skeleton without starting a gameplay frame.
			break
	if idle == null: push_error("Missing M05 Idle"); quit(1); return
	for j in idle.get_track_count():
		var path := idle.track_get_path(j)
		if path.get_subname_count() == 0: continue
		var b := rig.find_bone(path.get_subname(0))
		if b < 0: continue
		var t := .32*idle.length
		match idle.track_get_type(j):
			Animation.TYPE_POSITION_3D: rig.set_bone_pose_position(b,idle.position_track_interpolate(j,t))
			Animation.TYPE_ROTATION_3D: rig.set_bone_pose_rotation(b,idle.rotation_track_interpolate(j,t))
			Animation.TYPE_SCALE_3D: rig.set_bone_pose_scale(b,idle.scale_track_interpolate(j,t))
	for slot in body.skin.get_bind_count():
		var b := rig.find_bone(body.skin.get_bind_name(slot))
		if b < 0: b = body.skin.get_bind_bone(slot)
		var frame := rig.get_bone_global_pose(b)*body.skin.get_bind_pose(slot)
		bones.append(frame)
		normals.append(frame.basis.inverse().transposed())
	var bell := load(BRONZE) as ArrayMesh
	var hollow := bell.get_meta("rib_hollow") as ArrayMesh
	var arc := float(bell.get_meta("strike_radians"))
	stream = FileAccess.open(directory.path_join("clay.bin"),FileAccess.WRITE)
	for s in body.mesh.get_surface_count():
		var mat := body.get_active_material(s) as BaseMaterial3D
		if mat == null: continue
		var kind := str(body.mesh.surface_get_name(s)).to_lower() + " " + str(mat.resource_name).to_lower()
		var fitted: ArrayMesh = body.mesh
		var slot := s
		var drawn: Array[float] = []
		if "clayskin" in kind:
			fitted = hollow
			slot = 0
			drawn = [1.]
		elif "bronze" in kind:
			fitted = bell
			slot = 0
			drawn = [sin(arc), 1.-cos(arc)]
		_write_surface(fitted,slot,mat,kind,drawn)
	stream.close()
	var info := FileAccess.open(directory.path_join("clay.json"), FileAccess.WRITE)
	info.store_string(JSON.stringify(parts))
	info.close()
	giant.free()
	quit()

func _write_surface(mesh: ArrayMesh, slot: int, material: BaseMaterial3D, kind: String, drawn: Array[float]) -> void:
	var a := mesh.surface_get_arrays(slot)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var joints: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var surface_uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var stride := int(joints.size()/p.size())
	var shapes := mesh.surface_get_blend_shape_arrays(slot)
	var tex := material.albedo_texture
	var color := material.albedo_color
	parts.append({"kind":kind,"vertices":p.size(),"indices":indices.size(),"rgb":[color.r,color.g,color.b],
		"map":tex.resource_path if tex != null else ""})
	stream.store_buffer(indices.to_byte_array())
	stream.store_buffer(p.to_byte_array())
	stream.store_buffer(surface_uv.to_byte_array())
	for open_amount: float in [0.,1.]:
		var pp := PackedVector3Array()
		var nn := PackedVector3Array()
		for i in p.size():
			var v := p[i]
			var tangent := n[i]
			for k in drawn.size():
				v += shapes[k][Mesh.ARRAY_VERTEX][i]*drawn[k]*open_amount
				tangent += shapes[k][Mesh.ARRAY_NORMAL][i]*drawn[k]*open_amount
			var at := Vector3.ZERO
			var direction := Vector3.ZERO
			for j in stride:
				var weight := weights[i*stride+j]
				if weight <= 0.: continue
				var bind := joints[i*stride+j]
				at += (bones[bind]*v)*weight
				direction += (normals[bind]*tangent)*weight
			pp.append(at)
			nn.append(direction.normalized())
		stream.store_buffer(pp.to_byte_array())
		stream.store_buffer(nn.to_byte_array())
