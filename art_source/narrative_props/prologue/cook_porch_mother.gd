extends "res://cook_sella_gate.gd"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0]=="contacts":
		var boy := load("res://oren.res") as ArrayMesh
		var marks := {}
		for id in ["chin_mark","chin_edge"]:
			var v: Vector3=boy.get_meta(id)
			marks[id]=[v.x,v.y,v.z]
		var out := FileAccess.open("res://contacts.json",FileAccess.WRITE)
		out.store_string(JSON.stringify(marks))
		out.close()
		quit()
		return
	var poses := []
	for id in ["Before","Touch","Wipe"]:
		poses.append(JSON.parse_string(FileAccess.get_file_as_string("res://"+id+".json")))
	var mesh := ArrayMesh.new()
	mesh.resource_name="Sella wiping her son's chin on the porch"
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("Touch")
	mesh.add_blend_shape("Wipe")
	for key: String in poses[0]:
		var source: Dictionary=poses[0][key]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var p := _vectors(source.p)
		var n := _vectors(source.n)
		a[Mesh.ARRAY_VERTEX]=p
		a[Mesh.ARRAY_NORMAL]=n
		var uv := PackedVector2Array()
		for i in range(0,source.uv.size(),2): uv.append(Vector2(source.uv[i],source.uv[i+1]))
		a[Mesh.ARRAY_TEX_UV]=uv
		a[Mesh.ARRAY_INDEX]=PackedInt32Array(source.i)
		var shapes: Array[Array] = []
		for pose in poses.slice(1):
			var part: Dictionary=pose[key]
			var moved := _vectors(part.p)
			var turned := _vectors(part.n)
			for i in p.size():
				moved[i]-=p[i]
				turned[i]-=n[i]
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX]=moved
			shape[Mesh.ARRAY_NORMAL]=turned
			shapes.append(shape)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
		var slot := mesh.get_surface_count()-1
		mesh.surface_set_name(slot,key)
		mesh.surface_set_material(slot,_material(key))
	var marks: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://mother_marks.json"))
	for key: String in marks:
		var v: Array=marks[key]
		mesh.set_meta(key,Vector3(v[0],v[1],v[2]))
	var result := ResourceSaver.save(mesh,args[0],ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Baked Sella's porch gesture: ",error_string(result)," thumb=",mesh.get_meta("thumb_contact"))
	quit(result)
