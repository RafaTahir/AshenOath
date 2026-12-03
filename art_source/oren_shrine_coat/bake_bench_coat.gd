extends SceneTree
## The three porch finishes are borrowed at authoring time. Re-embed the
## original wool weave locally so these assets do not require the portrait.
const ORIGIN := "res://assets/narrative_props/prologue/oren_at_the_porch.res"
const OUT := "res://assets/narrative_props/greyfen/oren_bench_coat_%s.res"
const EXTRA := {
	"UnweatheredWool":["#9a917e",.91],"OldFold":["#807766",.95],
	"PocketSeam":["#574c43",.96],"RedDarning":["#a45240",.94],"ReplacementHorn":["#9d8969",.63]}
var finishes := {}


func _initialize() -> void:
	var portrait := load(ORIGIN) as ArrayMesh
	if portrait == null:
		push_error("Missing Oren's porch wool and horn.")
		quit(1)
		return
	for i in portrait.get_surface_count():
		var key := portrait.surface_get_name(i)
		if key in ["DampWool","CoatFacing","HornButtons"]:
			var source := portrait.surface_get_material(i) as StandardMaterial3D
			var mat := source.duplicate() as StandardMaterial3D
			if source.albedo_texture is PortableCompressedTexture2D:
				var original := source.albedo_texture as PortableCompressedTexture2D
				var tex := PortableCompressedTexture2D.new()
				tex.set_keep_compressed_buffer(true)
				var image := original.get_image()
				if not image.has_mipmaps(): image.generate_mipmaps()
				tex.create_from_image(image,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
				tex.resource_name = "Oren's familiar coat weave"
				mat.albedo_texture = tex
			finishes[key] = mat
	if finishes.size()!=3:
		push_error("Missing an original coat surface.")
		quit(1)
		return
	for key: String in EXTRA:
		var m := StandardMaterial3D.new()
		m.resource_name=key
		m.albedo_color=Color(EXTRA[key][0])
		m.roughness=EXTRA[key][1]
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		if key in ["UnweatheredWool","OldFold"]: m.albedo_texture=finishes.DampWool.albedo_texture
		if key=="ReplacementHorn": m.vertex_color_use_as_albedo=true
		finishes[key]=m
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	for key in ["open","folded","button"]:
		var row: Dictionary=payload[key]
		var mesh := ArrayMesh.new()
		for finish: String in row.parts:
			var s: Dictionary=row.parts[finish]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX]=_vectors(s.p)
			arr[Mesh.ARRAY_NORMAL]=_vectors(s.n)
			arr[Mesh.ARRAY_INDEX]=PackedInt32Array(s.i)
			var uv := PackedVector2Array()
			for i in range(0,s.uv.size(),2): uv.append(Vector2(s.uv[i],s.uv[i+1]))
			arr[Mesh.ARRAY_TEX_UV]=uv
			if s.has("color"):
				var col := PackedColorArray()
				for i in range(0,s.color.size(),3): col.append(Color(s.color[i],s.color[i+1],s.color[i+2]))
				arr[Mesh.ARRAY_COLOR]=col
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
			var idx := mesh.get_surface_count()-1
			mesh.surface_set_material(idx,finishes[finish])
			mesh.surface_set_name(idx,finish)
		for marker: String in row.marks:
			var p: Array=row.marks[marker]
			mesh.set_meta(marker,Vector3(p[0],p[1],p[2]))
		mesh.resource_name="Oren's coat · "+str(key)
		var err := ResourceSaver.save(mesh,OUT%key,ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
		if err!=OK:
			push_error(error_string(err))
			quit(err)
			return
		print("Baked ",key," ",mesh.get_aabb()," ",row.marks)
	quit(0)


func _vectors(source: Array) -> PackedVector3Array:
	var v := PackedVector3Array()
	for i in range(0,source.size(),3): v.append(Vector3(source[i],source[i+1],source[i+2]))
	return v
