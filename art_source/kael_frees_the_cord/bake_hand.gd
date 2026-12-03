extends SceneTree

const OUTPUT := "res://assets/narrative_props/wychwood/kael_frees_the_cord.res"

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var hand := ArrayMesh.new()
	hand.resource_name = "Kael's gloved right hand at the thorn"
	for part: Dictionary in data.parts:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = vectors(part.p)
		a[Mesh.ARRAY_NORMAL] = vectors(part.n)
		var uv := PackedVector2Array()
		for point: Array in part.uv: uv.append(Vector2(point[0],point[1]))
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(part.i)
		hand.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		hand.surface_set_name(hand.get_surface_count()-1,part.name)
	# An illustrative sliver of the existing grey stage blade between the
	# wooden thorn and the grip. Its single break in tone follows the old edge.
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := StandardMaterial3D.new()
	iron.vertex_color_use_as_albedo = true
	iron.vertex_color_is_srgb = true
	iron.roughness = .63
	iron.metallic = .58
	iron.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade.set_material(iron)
	for side: float in [-1.,1.]:
		var p := [Vector3(.002,.008,side*.0017),Vector3(-.116,.009,side*.00145),
			Vector3(-.157,-.004,0.),Vector3(-.093,-.011,side*.00035),
			Vector3(.002,-.009,side*.0006),Vector3(-.085,-.004,side*.002)]
		for face: Array in [[0,1,5],[1,2,5],[2,3,5],[3,4,5],[4,0,5]]:
			var n: Vector3=(p[face[1]]-p[face[0]]).cross(p[face[2]]-p[face[0]]).normalized()
			if n.z*side<0.: n=-n
			for id: int in face:
				blade.set_color(Color("#afb8af") if id in [2,3,4] else Color("#647272"))
				blade.set_normal(n)
				blade.add_vertex(p[id])
	blade.commit(hand)
	hand.surface_set_name(hand.get_surface_count()-1,"RoadIron")
	for key: String in data.marks:
		var p: Array=data.marks[key]
		hand.set_meta(key,Vector3(p[0],p[1],p[2]))
	hand.set_meta("wood_contact",Vector3(-.101,-.0104,.00035))
	var err := ResourceSaver.save(hand,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	if err == OK: print("Cooked ",OUTPUT," (",FileAccess.get_size(OUTPUT)," bytes), skin contacts ",data.marks)
	else: push_error(error_string(err))
	quit(err)

func vectors(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in list: out.append(Vector3(p[0],p[1],p[2]))
	return out
