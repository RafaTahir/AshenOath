extends SceneTree

const MODEL := "wychwood_brute_creature|res://assets_external/design_pack_v1/creatures/M20_Wychwood_Brute.glb"
const OUT := "res://assets/characters/wychwood_brute_oathfire_grain.res"

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var actor := (load(people[MODEL].path) as PackedScene).instantiate()
	var body := actor.find_child("M20_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	var slots := {}
	for i in body.skin.get_bind_count(): slots[str(body.skin.get_bind_name(i))]=i
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in data.p.size():
		var binds:=PackedInt32Array()
		for j in data.j[i]: binds.append(slots[data.names[int(j)]])
		st.set_bones(binds)
		st.set_weights(PackedFloat32Array(data.w[i]))
		st.set_uv(Vector2(data.uv[i][0],data.uv[i][1]))
		st.set_normal(Vector3(data.n[i][0],data.n[i][1],data.n[i][2]))
		st.add_vertex(Vector3(data.p[i][0],data.p[i][1],data.p[i][2]))
	for i in data.i: st.add_index(int(i))
	var mesh:=st.commit()
	mesh.resource_name="Fissures in the Brute's dry root"
	var error:=ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS)
	if error==OK: print("Cooked ",data.p.size()," bark vertices, ",FileAccess.get_size(OUT)," bytes")
	actor.free()
	quit(error)
