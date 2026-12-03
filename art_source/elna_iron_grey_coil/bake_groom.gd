extends SceneTree

const ACTOR := "widow_elna|res://assets_external/design_pack_v1/humans/C05_Widow_Elna.glb"
const OUTPUT := "res://assets/characters/elna_iron_grey_coil.res"

func _initialize() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var actors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/prepared_actors.json"))
	var elna := (load(actors[ACTOR].path) as PackedScene).instantiate()
	var body := elna.find_child("C05_MotionFittedAssembly", true, false) as MeshInstance3D
	var head := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head":
			head = i
			break
	elna.free()
	if head < 0 or source.indices.is_empty():
		push_error("The C05 groom needs the original head bind and fitted locks.")
		quit(ERR_INVALID_DATA)
		return
	var hair := SurfaceTool.new()
	hair.begin(Mesh.PRIMITIVE_TRIANGLES)
	var binding := PackedInt32Array([head,0,0,0])
	var weights := PackedFloat32Array([1.,0.,0.,0.])
	for i in source.positions.size():
		var p: Array = source.positions[i]
		var n: Array = source.normals[i]
		var c: Array = source.colors[i]
		hair.set_normal(Vector3(n[0],n[1],n[2]))
		hair.set_color(Color(c[0],c[1],c[2]))
		hair.set_bones(binding)
		hair.set_weights(weights)
		hair.add_vertex(Vector3(p[0],p[1],p[2]))
	for i in source.indices:
		hair.add_index(int(i))
	var fibers := StandardMaterial3D.new()
	fibers.resource_name = "Combed iron grey with intermittent pale hairs"
	fibers.vertex_color_is_srgb = true
	fibers.vertex_color_use_as_albedo = true
	fibers.roughness = .83
	fibers.metallic_specular = .34
	hair.set_material(fibers)
	var mesh := hair.commit()
	mesh.resource_name = "Elna's swept crown and low twist"
	var error := ResourceSaver.save(mesh,OUTPUT,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK: print("Cooked ",OUTPUT," (",FileAccess.open(OUTPUT,FileAccess.READ).get_length()," bytes; ",source.indices.size()/3," triangles)")
	quit(error)
