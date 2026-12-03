extends SceneTree
## Independent native asset cook; all finished material maps travel inside the mesh.
const FINISHES := {
	"hands":["#f5e5d6","skin",.71],
	"sleeves":["#89715b","cut_cloth",.93],
	"cuffs":["#c0ab90","weave",.92],
	"flax welt":["#a9997c","weave",.92],
	"skirt":["#6d584b","weave",.97],
	"brown shawl":["#76533e","yellowweave",.96],
	"ochre selvedge":["#b49657","yellowweave",.94],
	"edge wool":["#9c804c","yellowweave",.96],
	"bracken stem":["#6c6042","",.95],
	"bracken russet":["#846e50","",.94],
	"bracken olive":["#747554","",.92],
	"dead leaves":["#6d5b45","",.93]
}

func _initialize() -> void:
	var dir:=ProjectSettings.globalize_path("res://")
	var source: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("source.json")))
	var textures: Dictionary={}
	var mesh:=ArrayMesh.new()
	mesh.resource_name="Sella — the yellow-edged shawl in the bracken"
	for name: String in source.geometry:
		var part: Dictionary=source.geometry[name]
		var arrays: Array=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=_points(part.p)
		arrays[Mesh.ARRAY_NORMAL]=_points(part.n)
		var coords:=PackedVector2Array()
		for i in range(0,part.uv.size(),2): coords.append(Vector2(part.uv[i],part.uv[i+1]))
		arrays[Mesh.ARRAY_TEX_UV]=coords
		arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(part.i)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var finish: Array=FINISHES[name]
		var mat:=StandardMaterial3D.new()
		mat.resource_name="Wychwood — "+name
		mat.albedo_color=Color(finish[0])
		mat.roughness=finish[2]
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		if not str(finish[1]).is_empty():
			var key: String=finish[1]
			if not textures.has(key):
				var im:=Image.load_from_file(dir.path_join(key+".png"))
				im.generate_mipmaps()
				var tex:=PortableCompressedTexture2D.new()
				tex.set_keep_compressed_buffer(true)
				tex.create_from_image(im,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY,false,.92)
				tex.resource_name="Sella "+key
				textures[key]=tex
			mat.albedo_texture=textures[key]
		var slot:=mesh.get_surface_count()-1
		mesh.surface_set_name(slot,name)
		mesh.surface_set_material(slot,mat)
	for key: String in source.marks:
		var p: Array=source.marks[key]
		mesh.set_meta(key,Vector3(p[0],p[1],p[2]))
		print(key," ",mesh.get_meta(key))
	var result:=ResourceSaver.save(mesh,OS.get_cmdline_user_args()[0],ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	print("Wychwood shawl native ",mesh.get_aabb()," ",error_string(result))
	quit(result)

func _points(values: Array) -> PackedVector3Array:
	var out:=PackedVector3Array()
	for i in range(0,values.size(),3): out.append(Vector3(values[i],values[i+1],values[i+2]))
	return out
