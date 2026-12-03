extends SceneTree

const BODY := "res://assets_external/characters_prepared/companions/bracken.scn"
const DEST := "res://assets/companions/bracken_parcel_blink.res"
const SLEEP := "res://assets/companions/brackens_sleeping_lids.res"

func _initialize() -> void:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var model := (load(BODY) as PackedScene).instantiate()
	var mesh := model.find_child("M13_CompiledPrivateBody",true,false) as MeshInstance3D
	var rig := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	var head := rig.find_bone("Head")
	var bind := -1
	for i in mesh.skin.get_bind_count():
		if mesh.skin.get_bind_name(i)==&"Head" or (mesh.skin.get_bind_name(i)==&"" and mesh.skin.get_bind_bone(i)==head):
			bind=i
			break
	if head<0 or bind<0:
		push_error("Bracken’s retained pupil needs its original Head bind.")
		model.free()
		quit(1)
		return
	var blink := _fit_lids(doc,bind)
	blink.set_meta("head_bind",bind)
	blink.set_meta("pupil",_vec3s(doc.eye.point)[0])
	blink.set_meta("pupil_normal",_vec3s(doc.eye.normal)[0])
	var output := DEST
	if "sleep" in OS.get_cmdline_user_args():
		output = SLEEP
		blink.resource_name = "Bracken shuts both eyes at camp"
		blink.surface_set_name(0,"Both upper lids over their own sockets")
	var error := ResourceSaver.save(blink,output,ResourceSaver.FLAG_COMPRESS)
	if error == OK: print("Cooked ",output," ",FileAccess.get_file_as_bytes(output).size()," bytes")
	model.free()
	quit(0 if error==OK else 1)

func _fit_lids(document: Dictionary,head_slot: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.resource_name="Bracken — the single blink over his parcel"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for i in range(1,5): mesh.add_blend_shape("Closing%02d" % (i*25))
	var uv := PackedVector2Array()
	for i in range(0,document.uv.size(),2): uv.append(Vector2(document.uv[i],document.uv[i+1]))
	var binds := PackedInt32Array()
	var shares := PackedFloat32Array()
	for i in uv.size():
		binds.append_array(PackedInt32Array([head_slot,0,0,0]))
		shares.append_array(PackedFloat32Array([1.,0.,0.,0.]))
	var base := []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX]=_vec3s(document.p[0])
	base[Mesh.ARRAY_NORMAL]=_vec3s(document.n[0])
	base[Mesh.ARRAY_TEX_UV]=uv
	base[Mesh.ARRAY_INDEX]=PackedInt32Array(document.tri)
	base[Mesh.ARRAY_BONES]=binds
	base[Mesh.ARRAY_WEIGHTS]=shares
	var shapes: Array[Array]=[]
	for i in range(1,5):
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=_vec3s(document.p[i])
		shape[Mesh.ARRAY_NORMAL]=_vec3s(document.n[i])
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes)
	mesh.surface_set_name(0,"Linen-side upper lid")
	return mesh

func _vec3s(raw: Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(0,raw.size(),3): points.append(Vector3(raw[i],raw[i+1],raw[i+2]))
	return points
