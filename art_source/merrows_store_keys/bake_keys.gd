extends SceneTree
const OUT := "res://assets/characters/merrows_worn_key.res"

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var tris := PackedInt32Array()
	for i in data.p.size():
		p.append(_v(data.p[i]))
		n.append(_v(data.n[i]))
		var rgb := _v(data.colors[i])
		c.append(Color(rgb.x,rgb.y,rgb.z))
	for face: Array in data.tri: tris.append_array(PackedInt32Array([int(face[0]),int(face[2]),int(face[1])]))
	a[Mesh.ARRAY_VERTEX]=p
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_COLOR]=c
	a[Mesh.ARRAY_INDEX]=tris
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var metal := StandardMaterial3D.new()
	metal.resource_name="Thumb-worn store iron"
	metal.vertex_color_use_as_albedo=true
	metal.metallic=0.56
	metal.roughness=0.64
	mesh.surface_set_material(0,metal)
	mesh.surface_set_name(0,"OriginalStoreKeys")
	for key: String in ["ring","edge","edge_end","normal","support","support_normal"]:
		mesh.set_meta(key,_v(data[key]))
	mesh.set_meta("hand",data.hand)
	mesh.set_meta("pelvis_slot",int(data.pelvis))
	var result:=ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if result==OK: print("C10 original ring ",mesh.get_meta("ring"),", outer key ",mesh.get_meta("edge")," to ",mesh.get_meta("edge_end"),"; supporting face ",mesh.get_meta("support"))
	quit(result)

func _v(a: Array)->Vector3:
	return Vector3(a[0],a[1],a[2])
