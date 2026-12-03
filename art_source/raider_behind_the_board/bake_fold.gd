extends SceneTree

const ACTOR := "res://assets_external/characters_prepared/monsters/6402484f7fbcf29644f7b96f.scn"
const OUT := "res://assets/characters/wychwood_raider_shadowed_cheek.res"

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://fold.json"))
	var actor := (load(ACTOR) as PackedScene).instantiate()
	var body := actor.find_child("M19_Connected_Anatomy_SkinnedAssembly",true,false) as MeshInstance3D
	var by_name := {}
	for i in body.skin.get_bind_count(): by_name[String(body.skin.get_bind_name(i))] = i
	actor.free()
	var points := PackedVector3Array()
	var changed := PackedVector3Array()
	var normals := PackedVector3Array()
	var color := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for sample: Dictionary in data.points:
		points.append(_vec(sample.p))
		normals.append(_vec(sample.n))
		changed.append(_vec(sample.d))
		color.append(Color(sample.c[0],sample.c[1],sample.c[2]))
		for i in 4:
			bones.append(by_name[sample.bones[i]] if i < sample.bones.size() else 0)
			weights.append(sample.weights[i] if i < sample.weights.size() else 0.)
	var index := PackedInt32Array(data.indices)
	var before := _directions(points,index)
	var after := PackedVector3Array()
	for i in points.size(): after.append(points[i]+changed[i])
	var turned := _directions(after,index)
	var difference := PackedVector3Array()
	for i in points.size():
		difference.append(turned[i]-before[i])
	var base := []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX] = points
	base[Mesh.ARRAY_NORMAL] = normals
	base[Mesh.ARRAY_INDEX] = index
	base[Mesh.ARRAY_COLOR] = color
	base[Mesh.ARRAY_BONES] = bones
	base[Mesh.ARRAY_WEIGHTS] = weights
	var raised := []
	raised.resize(Mesh.ARRAY_MAX)
	raised[Mesh.ARRAY_VERTEX] = changed
	raised[Mesh.ARRAY_NORMAL] = difference
	var mesh := ArrayMesh.new()
	mesh.resource_name = "A wet fold behind the cart Raider’s face board"
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	mesh.add_blend_shape("UnderTheTimber")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,[raised])
	var skin := StandardMaterial3D.new()
	skin.resource_name = "Wet olive skin in the shadow of split wood"
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = .31
	skin.metallic_specular = .47
	mesh.surface_set_material(0,skin)
	var error := ResourceSaver.save(mesh,OUT,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	if error == OK: print("Baked ",index.size()/3," cheek triangles into the opening in M19's original board.")
	quit(error)

func _vec(v: Array) -> Vector3:
	return Vector3(v[0],v[1],v[2])

func _directions(points: PackedVector3Array, index: PackedInt32Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	result.resize(points.size())
	for i in range(0,index.size(),3):
		var a := index[i]
		var b := index[i+1]
		var c := index[i+2]
		var normal := (points[c]-points[a]).cross(points[b]-points[a])
		for j: int in [a,b,c]: result[j] += normal
	for i in result.size(): result[i] = result[i].normalized()
	return result
