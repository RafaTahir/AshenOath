extends SceneTree

const RIG := "res://assets_external/characters_prepared/monsters/5da1537a47b82ffbd14adf0d.scn"

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var src: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var actor:=load(RIG).instantiate() as Node3D
	var plate:=actor.find_child("M04_FittedArmourAssembly",true,false) as MeshInstance3D
	var head:=-1
	for k in plate.skin.get_bind_count():
		if plate.skin.get_bind_name(k)==&"Head": head=k
	actor.free()
	if head<0:
		quit(1)
		return
	var mesh:=ArrayMesh.new()
	mesh.resource_name="Halvern's tired upper eyelids"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("UpperLidsHalfway")
	mesh.add_blend_shape("EyesAtRest")
	var v:=_p(src.poses[0].p)
	var n:=_p(src.poses[0].n)
	var uv:=PackedVector2Array()
	var bone:=PackedInt32Array()
	var weight:=PackedFloat32Array()
	for i in v.size():
		uv.append(Vector2(src.uv[2*i],src.uv[2*i+1]))
		bone.append_array(PackedInt32Array([head,0,0,0]))
		weight.append_array(PackedFloat32Array([1,0,0,0]))
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_INDEX]=PackedInt32Array(src.tri)
	a[Mesh.ARRAY_BONES]=bone
	a[Mesh.ARRAY_WEIGHTS]=weight
	var shapes: Array[Array]=[]
	for pose in src.poses.slice(1):
		var vertices:=_p(pose.p)
		var normals:=_p(pose.n)
		for i in v.size():
			vertices[i]-=v[i]
			normals[i]-=n[i]
		var shape:=[]
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=vertices
		shape[Mesh.ARRAY_NORMAL]=normals
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
	mesh.surface_set_name(0,"Original eye apertures and upper folds")
	var err:=ResourceSaver.save(mesh,args[1],ResourceSaver.FLAG_COMPRESS)
	print("Halvern's eyelids: ",error_string(err),". ",v.size()," native vertices.")
	quit(err)

func _p(src:Array)->PackedVector3Array:
	var v:=PackedVector3Array()
	for i in range(0,src.size(),3):v.append(Vector3(src[i],src[i+1],src[i+2]))
	return v
